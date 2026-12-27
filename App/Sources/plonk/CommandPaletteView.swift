import AppKit
import SwiftUI

// ⌘K. Type a few letters of any command and press Return.
//
// Arrow keys come from a local event monitor rather than SwiftUI's move
// commands: the text field wants the arrows for its own cursor, and taking
// them away from it is the only way the list can be driven while typing.

struct CommandPaletteView: View {
    let commands: [PlonkCommand]
    /// The agent a sentence would go to, for the label on the ask row.
    var agent: String?
    let onAsk: (String) -> Void
    let onClose: () -> Void

    @State private var query: String
    @State private var selection = 0
    @State private var monitor: Any?
    @FocusState private var focused: Bool

    init(
        commands: [PlonkCommand], agent: String? = nil, query: String = "",
        onAsk: @escaping (String) -> Void, onClose: @escaping () -> Void
    ) {
        self.commands = commands
        self.agent = agent
        self.onAsk = onAsk
        self.onClose = onClose
        _query = State(initialValue: query)
    }

    /// The commands in the order they are drawn. Selection indexes this, not the
    /// scored list: the rows are grouped after scoring, so the two orders differ
    /// and the arrow keys were stepping through a list nobody could see.
    private var results: [PlonkCommand] { sections.flatMap(\.commands) }

    var body: some View {
        VStack(spacing: 0) {
            field
            Hairline()
            list
            PaletteFooter(hints: [
                (["↑", "↓"], .paletteHintNavigate), (["↩"], .paletteHintRun), (["esc"], .paletteHintClose),
            ])
        }
        .foregroundStyle(Ink.text)
        .frame(width: 680)
        .floatingPanel()
        .onAppear {
            focused = true
            startMonitor()
        }
        .onDisappear(perform: stopMonitor)
    }

    private var field: some View {
        HStack(spacing: 14) {
            Text(verbatim: ">")
                .font(.system(size: 18, weight: .medium, design: .monospaced))
                .foregroundStyle(Ink.accent)
                .accessibilityHidden(true)
            TextField(
                "", text: $query, prompt: Text(.palettePrompt).foregroundStyle(Ink.tertiary)
            )
            .textFieldStyle(.plain)
            .font(.system(size: 17, design: .monospaced))
            .focused($focused)
            .onSubmit(runSelected)
            .onChange(of: query) { selection = 0 }
            .accessibilityLabel(Text(.appRunACommand))
        }
        .padding(.horizontal, 20)
        .frame(height: PaletteMetrics.fieldHeight)
    }

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(sections, id: \.name) { section in
                        Text(section.name)
                            .font(.system(size: 12))
                            .muted()
                            .padding(.horizontal, 12)
                            .padding(.top, 12)
                            .padding(.bottom, 4)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(section.commands) { command in
                            row(command)
                        }
                    }
                    if results.isEmpty {
                        Text(.paletteNoMatch(query))
                            .font(.system(size: 13))
                            .foregroundStyle(Ink.secondary)
                            .padding(12)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
            .frame(height: 354)
            .onChange(of: selection) { _, index in
                guard results.indices.contains(index) else { return }
                proxy.scrollTo(results[index].id, anchor: .center)
            }
        }
    }

    /// Whatever was typed, offered to the agent. Deliberately last: a query
    /// that matches a real command should run it, not send a sentence about it
    /// on a round trip, and ⌘return is there for when that is what was meant.
    private var askRow: PlonkCommand? {
        // The value, not the binding. This runs a runloop turn after onClose()
        // has torn the hosting view down, and reading @State by then can hand
        // back the empty string it started as — which askAgent silently drops.
        let prompt = query
        return PlonkCommand.ask(prompt, agent: agent) { onAsk(prompt) }
    }

    /// Groups in the order the commands arrived, so the list does not reshuffle
    /// itself alphabetically while it is being typed into.
    private var sections: [(name: String, commands: [PlonkCommand])] {
        var result = commands.matching(query).groupedPreservingOrder(by: \.group)
            .map { (name: $0.key, commands: $0.elements) }
        if let askRow {
            result.append((name: askRow.group, commands: [askRow]))
        }
        return result
    }

    private func row(_ command: PlonkCommand) -> some View {
        let index = results.firstIndex { $0.id == command.id } ?? -1
        let selected = index == selection
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: command.icon)
                    .font(.system(size: 13))
                    .foregroundStyle(selected ? Ink.text : Ink.tertiary)
                    .frame(width: 16)
                Text(command.title).font(.system(size: 13)).lineLimit(1)
                Spacer(minLength: 0)
                KeyCaps(parts: command.keys)
            }
            .padding(.horizontal, 12)
            .frame(height: PaletteMetrics.rowHeight)
            .rowHighlight(selected)
            if selected, !command.zones.isEmpty {
                ZoneShape(zones: command.zones, spacing: 4, radius: 6)
                    .frame(width: 268, height: 152)
                    .padding(.leading, 38)
                    .padding(.vertical, 6)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { run(index) }
        .id(command.id)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { run(index) }
    }

    private func run(_ index: Int) {
        selection = index
        runSelected()
    }

    /// Skips the selection entirely: ⌘return means "send what I typed", whatever
    /// the list happens to be highlighting.
    private func askSelected() {
        guard let askRow else { return }
        onClose()
        DispatchQueue.main.async { askRow.run() }
    }

    private func runSelected() {
        guard results.indices.contains(selection) else { return }
        let command = results[selection]
        onClose()
        // After the window is gone, not during: a command that opens a window
        // of its own should not race the teardown of this one.
        DispatchQueue.main.async { command.run() }
    }

    private func move(_ delta: Int) {
        guard !results.isEmpty else { return }
        selection = (selection + delta).clamped(to: 0...(results.count - 1))
    }

    private func startMonitor() {
        stopMonitor()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            switch Int(event.keyCode) {
            case 125:
                move(1)
                return nil  // down
            case 126:
                move(-1)
                return nil  // up
            case 53:
                onClose()
                return nil  // escape
            case 36 where event.modifierFlags.contains(.command):
                askSelected()
                return nil  // return
            default: return event
            }
        }
    }

    private func stopMonitor() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
