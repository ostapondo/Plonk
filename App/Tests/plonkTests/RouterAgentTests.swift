import Foundation
import Testing

@testable import plonk

// The /agents routes, and what exclusive mode lets through.
struct RouterAgentTests {

    private let sampleItem: [String: Any] = [
        "app": "Safari",
        "frame": ["x": 0, "y": 0, "w": 0.5, "h": 1],
    ]

    @Test func helloRegistersTheAgent() {
        let h = RouterHarness()
        let response = h.post("/agents/hello", ["name": "cursor", "version": "1.2", "pid": 7])
        #expect(response.status == 200)
        #expect(h.router.agents.onlineNames() == ["cursor"])
    }

    @Test func helloNeedsAName() {
        let h = RouterHarness()
        #expect(h.post("/agents/hello", [:]).status == 400)
    }

    @Test func anyTokenedRequestWithTheAgentHeaderRegistersIt() {
        let h = RouterHarness()
        _ = h.get("/state", headers: ["x-plonk-agent": "openai-test-agent/0.1"])
        #expect(h.router.agents.onlineNames() == ["openai-test-agent"])
    }

    /// `/ping` answers without a token, so it must not be able to write to the
    /// registry: otherwise anything on the machine can invent agents that show
    /// up in the menu bar selector and in `/state`, and the list only grows.
    @Test func pingCannotInventAnAgent() {
        let h = RouterHarness()
        _ = h.get("/ping", headers: ["x-plonk-agent": "not-an-agent/0.1"])
        #expect(h.router.agents.onlineNames().isEmpty)
    }

    @Test func selectStoresAndClearsTheChoice() {
        let h = RouterHarness()
        #expect(h.post("/agents/select", ["name": "claude-code"]).status == 200)
        #expect(h.store.config.selectedAgent == "claude-code")
        #expect(h.post("/agents/select", [:]).status == 200)
        #expect(h.store.config.selectedAgent == nil)
    }

    @Test func exclusiveModeBlocksEveryOtherAgent() {
        let h = RouterHarness()
        _ = h.post("/agents/select", ["name": "claude-code"])
        _ = h.post("/agents/exclusive", ["on": true])

        let fromOther = HTTPRequest(
            method: "POST", path: "/workspaces/save",
            headers: ["x-plonk-agent": "cursor/1.0"],
            body: ["name": "work", "items": [sampleItem]])
        #expect(h.send(fromOther).status == 409)
        #expect(h.store.config.workspaces["work"] == nil)

        let fromSelected = HTTPRequest(
            method: "POST", path: "/workspaces/save",
            headers: ["x-plonk-agent": "claude-code/2.0"],
            body: ["name": "work", "items": [sampleItem]])
        #expect(h.send(fromSelected).status == 200)
        #expect(h.store.config.workspaces["work"]?.items.count == 1)
    }

    @Test func exclusiveModeLeavesReadsAndHelloOpen() {
        let h = RouterHarness()
        _ = h.post("/agents/select", ["name": "claude-code"])
        _ = h.post("/agents/exclusive", ["on": true])
        let headers = ["x-plonk-agent": "cursor/1.0"]
        #expect(h.get("/ping", headers: headers).status == 200)
        #expect(
            h.send(
                HTTPRequest(
                    method: "POST", path: "/agents/hello", headers: headers,
                    body: ["name": "cursor"])
            ).status == 200)
    }

    /// Handing the wheel to someone else is itself guarded, or any agent could
    /// undo the user's choice.
    @Test func exclusiveModeGuardsTheSelectionItself() {
        let h = RouterHarness()
        _ = h.post("/agents/select", ["name": "claude-code"])
        _ = h.post("/agents/exclusive", ["on": true])
        let steal = HTTPRequest(
            method: "POST", path: "/agents/select",
            headers: ["x-plonk-agent": "cursor/1.0"], body: ["name": "cursor"])
        #expect(h.send(steal).status == 409)
        #expect(h.store.config.selectedAgent == "claude-code")

        let handOff = HTTPRequest(
            method: "POST", path: "/agents/select",
            headers: ["x-plonk-agent": "claude-code/2.0"], body: ["name": "cursor"])
        #expect(h.send(handOff).status == 200)
        #expect(h.store.config.selectedAgent == "cursor")
    }

    @Test func exclusiveModeWithoutASelectionBlocksNothing() {
        let h = RouterHarness()
        _ = h.post("/agents/exclusive", ["on": true])
        let request = HTTPRequest(
            method: "POST", path: "/workspaces/save",
            headers: ["x-plonk-agent": "cursor/1.0"],
            body: ["name": "work", "items": [sampleItem]])
        #expect(h.send(request).status == 200)
    }

    @Test func askQueuesForTheSelectedAgent() {
        let h = RouterHarness()
        _ = h.post("/agents/select", ["name": "claude-code"])
        let response = h.post("/agents/ask", ["prompt": "browser left"])
        #expect(response.status == 200)
        #expect(response.json["queued"] as? Bool == true)
        let inbox = h.get("/agents/inbox?agent=claude-code")
        let tasks = inbox.json["tasks"] as? [[String: Any]]
        #expect(tasks?.first?["prompt"] as? String == "browser left")
    }

    @Test func askWithoutATargetIsRejected() {
        let h = RouterHarness()
        #expect(h.post("/agents/ask", ["prompt": "hi"]).status == 400)
        #expect(h.post("/agents/ask", [:]).status == 400)
    }

    @Test func askRunsAConfiguredAdapterInsteadOfQueueing() {
        let h = RouterHarness()
        h.store.update { $0.agentAdapters = [AgentAdapter(name: "codex-cli", command: "codex exec {prompt}")] }
        var launched: (name: String, prompt: String)?
        h.router.runAdapter = { adapter, prompt in launched = (adapter.name, prompt) }
        let response = h.post("/agents/ask", ["prompt": "terminal right", "agent": "codex-cli"])
        #expect(response.status == 200)
        #expect(response.json["launched"] as? Bool == true)
        #expect(launched?.name == "codex-cli")
        #expect(launched?.prompt == "terminal right")
        #expect(h.router.agents.drain(for: "codex-cli").isEmpty)
    }

    @Test func inboxNeedsAnAgentParameter() {
        let h = RouterHarness()
        #expect(h.get("/agents/inbox").status == 400)
    }

    @Test func queryStringsSplitCleanly() {
        let split = Router.splitQuery("/agents/inbox?agent=claude%2Dcode&wait=25")
        #expect(split.path == "/agents/inbox")
        #expect(split.query["agent"] == "claude-code")
        #expect(split.query["wait"] == "25")
        #expect(Router.splitQuery("/state").path == "/state")
    }

    /// A bare "=" pair used to trap and take the whole app down with it.
    @Test func malformedQueriesDoNotCrash() {
        #expect(Router.splitQuery("/state?=").path == "/state")
        #expect(Router.splitQuery("/state?a=1&=&b=2").query["b"] == "2")
        #expect(Router.splitQuery("/state?").path == "/state")
        #expect(Router.splitQuery("/state?flag").query["flag"] == "")
        let h = RouterHarness()
        #expect(h.get("/state?=").status != 404)
    }

    /// A prompt is a way to move windows by proxy, and can launch an adapter.
    @Test func exclusiveModeGuardsTheAgentChannel() {
        let h = RouterHarness()
        _ = h.post("/agents/select", ["name": "claude-code"])
        _ = h.post("/agents/exclusive", ["on": true])
        let ask = HTTPRequest(
            method: "POST", path: "/agents/ask",
            headers: ["x-plonk-agent": "cursor/1.0"],
            body: ["prompt": "move everything to screen 2"])
        #expect(h.send(ask).status == 409)
    }

    /// Who may read a queue depends on whose queue it is — not on who the
    /// active agent happens to be. Getting that backwards both starved
    /// everyone else of their own prompts and let the active agent take theirs.
    @Test func anAgentMayOnlyReadItsOwnQueue() {
        let h = RouterHarness()
        _ = h.post("/agents/select", ["name": "claude-code"])
        _ = h.post("/agents/exclusive", ["on": true])

        func poll(as caller: String, queue: String) -> Int {
            h.get("/agents/inbox?agent=\(queue)", headers: ["x-plonk-agent": "\(caller)/1.0"]).status
        }
        // Its own, even though it is not the selected agent.
        #expect(poll(as: "cursor", queue: "cursor") == 200)
        #expect(poll(as: "claude-code", queue: "claude-code") == 200)
        // Someone else's, even as the selected agent.
        #expect(poll(as: "claude-code", queue: "cursor") == 409)
        #expect(poll(as: "cursor", queue: "claude-code") == 409)
    }

    @Test func agentChangesNotifyTheUI() {
        let h = RouterHarness()
        var events: [String] = []
        h.router.changes.onEvent = { _, what in events.append(what) }
        _ = h.post("/agents/select", ["name": "claude-code"])
        _ = h.post("/agents/exclusive", ["on": true])
        #expect(events.filter { $0 == "config" }.count == 2)
    }
}
