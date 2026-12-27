import CoreGraphics
import Foundation
import Testing

@testable import plonk

private func model(_ change: (inout Config) -> Void = { _ in }) -> AppModel {
    let model = AppModel()
    var config = Config()
    config.workspaces["Work"] = Workspace(items: [
        WorkspaceItem(app: "Safari", screen: 0, x: 0, y: 0, w: 1, h: 1)
    ])
    change(&config)
    model.config = config
    model.accessibilityGranted = true
    model.screenRecordingGranted = true
    return model
}

private func content(
    front: StatusPanelContent.Front = .window(app: "Xcode"), screen: Int = 0, _ model: AppModel = model()
) -> StatusPanelContent {
    StatusPanelContent(model: model, screen: screen, front: front)
}

@Suite struct StatusPanelContentTests {
    @Test func everythingIsThereByDefault() {
        let content = content()
        #expect(content.grants.isEmpty)
        #expect(content.zones?.zones.count == 2)
        #expect(content.zones?.sets.first(where: \.current)?.name == "Halves")
        #expect(content.workspaces == [.init(name: "Work", windows: 1)])
        #expect(content.tiles == [.capture, .text, .ruler, .awake])
        #expect(content.canSend)
    }

    @Test func aSwitchedOffFeatureTakesEverythingOfItsOwn() {
        #expect(content(model { $0.setEnabled(.zones, false) }).zones == nil)
        #expect(content(model { $0.setEnabled(.workspaces, false) }).workspaces.isEmpty)
        #expect(content(model { $0.setEnabled(.shot, false) }).tiles == [.ruler, .awake])
        #expect(content(model { $0.setEnabled(.ruler, false) }).tiles == [.capture, .text, .awake])
        #expect(content(model { $0.setEnabled(.awake, false) }).tiles == [.capture, .text, .ruler])
        let bare = content(model { config in Feature.allCases.forEach { config.setEnabled($0, false) } })
        #expect(bare.isEmpty)
    }

    @Test func eachScreenHasItsOwnSet() {
        let model = model()
        model.screenAssignments = [0: "Priority", 1: "Thirds"]
        #expect(content(screen: 0, model).zones?.title == "Priority")
        #expect(content(screen: 1, model).zones?.title == "Thirds")
        #expect(content(screen: 1, model).zones?.zones.count == 3)
    }

    @Test func edgeSnappingHasNoZonesAndIsStillTheChosenOne() {
        let model = model()
        model.screenAssignments = [0: ""]
        let zones = content(model).zones
        #expect(zones?.zones.isEmpty == true)
        #expect(zones?.sets.last?.name == "")
        #expect(zones?.sets.filter(\.current).map(\.name) == [""])
    }

    @Test func zonesAreOutOfReachWithNothingToSend() {
        #expect(!content(front: .none).canSend)
        #expect(!content(front: .excluded(app: "Steam")).canSend)
        let untrusted = model()
        untrusted.accessibilityGranted = false
        let content = content(untrusted)
        #expect(content.grants == [.accessibility])
        #expect(!content.canSend)
        #expect(!content.rows.flatMap { $0 }.contains(.zone(0)))
    }

    @Test func screenRecordingIsOnlyMissedByWhatUsesIt() {
        var config = Config()
        func missing() -> [StatusPanelContent.Grant] {
            StatusPanelContent.missing(accessibility: true, screenRecording: false, in: config)
        }
        #expect(missing() == [.screenRecording])
        config.setEnabled(.shot, false)
        #expect(missing() == [.screenRecording])
        config.setEnabled(.ruler, false)
        #expect(missing().isEmpty)
    }

    @Test func awakeTellsWaitingFromRunning() {
        let model = model()
        #expect(content(model).awake == .off)
        model.awakeHeld = true
        #expect(content(model).awake == .held)
        model.awakeOn = true
        #expect(content(model).awake == .on)
    }

    @Test func onlyWhatThePanelItselfShowsLeavesItOpen() {
        #expect(!StatusPanelItem.zoneSet("Halves").closesPanel)
        #expect(!StatusPanelItem.tile(.awake).closesPanel)
        for item: StatusPanelItem in [
            .zone(0), .workspace("Work"), .tile(.capture), .tile(.ruler), .grant(.accessibility),
        ] {
            #expect(item.closesPanel)
        }
    }
}

@Suite struct StatusPanelKeyTests {
    @Test func keysReadAsMoves() {
        #expect(StatusPanelKey(code: 48, characters: "\t", shift: false) == .next)
        #expect(StatusPanelKey(code: 48, characters: "\t", shift: true) == .previous)
        #expect(StatusPanelKey(code: 53, characters: nil, shift: false) == .close)
        #expect(StatusPanelKey(code: 36, characters: "\r", shift: false) == .press)
        #expect(StatusPanelKey(code: 19, characters: "2", shift: false) == .digit(2))
        #expect(StatusPanelKey(code: 29, characters: "0", shift: false) == nil)
        #expect(StatusPanelKey(code: 0, characters: "a", shift: false) == nil)
    }

    @Test func theRingWalksTheRowsAndStaysOnThePanel() {
        let content = content()
        #expect(content.item(from: nil, moving: .down) == .zone(0))
        #expect(content.item(from: nil, moving: .previous) == .tile(.awake))
        #expect(content.item(from: .zone(0), moving: .right) == .zone(1))
        #expect(content.item(from: .zone(1), moving: .right) == .zone(1))
        #expect(content.item(from: .zone(1), moving: .down) == .zoneSet("Halves"))
        #expect(content.item(from: .zoneSet("Halves"), moving: .down) == .workspace("Work"))
        #expect(content.item(from: .tile(.awake), moving: .down) == .tile(.awake))
        #expect(content.item(from: .tile(.awake), moving: .next) == .zone(0))
        #expect(content.item(from: .zone(0), moving: .previous) == .tile(.awake))
    }

    @Test func aRingOnSomethingGoneStartsAgain() {
        #expect(content().item(from: .workspace("Gone"), moving: .down) == .zone(0))
        #expect(StatusPanelContent().item(from: nil, moving: .next) == nil)
    }

    @Test func setsWrapIntoRowsAsDrawn() {
        let content = content(
            model { config in
                for index in 1...4 { config.zoneSets["Mine \(index)"] = [ZoneRect(0, 0, 1, 1)] }
            })
        // Four of the user's, five templates, and edge snapping.
        let rows = content.rows.filter { if case .zoneSet = $0[0] { return true } else { return false } }
        #expect(rows.map(\.count) == [6, 4])
    }
}
