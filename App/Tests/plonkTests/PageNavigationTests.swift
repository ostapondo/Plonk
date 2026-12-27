import SwiftUI
import Testing

@testable import plonk

// Which destination and which tab a page id leads to. Every surface that opens
// a page — the palette, the menu, a link on another page — does it by id.
struct PageNavigationTests {
    private func model(off features: [Feature] = []) -> AppModel {
        let model = AppModel()
        model.settingsGroups = SettingsPages.groups
        model.settingsPages = SettingsPages.all
        var config = Config()
        features.forEach { config.setEnabled($0, false) }
        model.config = config
        return model
    }

    @Test func thePageIdsAreTheOnesTheyAlwaysWere() {
        #expect(
            Set(SettingsPages.all.map(\.id)) == [
                "home", "zones", "workspaces", "shot", "mouse", "ruler", "ai", "voice",
                "features", "appearance", "shortcuts", "awake", "update",
            ])
    }

    @Test func everyPageIsOpenedByItsIdInItsDestination() {
        let model = model()
        let expected = [
            "home": ["home"], "zones": ["zones"], "workspaces": ["workspaces"],
            "capture": ["shot", "mouse", "ruler"], "agents": ["ai", "voice"],
            "settings": ["features", "appearance", "shortcuts", "awake", "update"],
        ]
        #expect(model.navigation.destinations.map(\.id) == SettingsPages.groups.map(\.id))
        for (destination, pages) in expected {
            for page in pages {
                model.selectedPage = page
                #expect(model.currentPage?.id == page)
                #expect(model.navigation.destination(ofPage: page)?.id == destination)
                #expect(model.currentTabs?.options.map(\.tag) == (pages.count > 1 ? pages : nil))
            }
        }
    }

    /// The pages HotkeyAction and Feature name are opened by those names.
    @Test func everyActionAndFeatureNamesAPageThatExists() {
        let ids = Set(SettingsPages.all.map(\.id))
        #expect(HotkeyAction.allCases.allSatisfy { ids.contains($0.page) })
        #expect(Feature.allCases.allSatisfy { ids.contains($0.pageID) })
    }

    @Test func anOffFeatureLosesItsTabAndTheOthersStay() {
        let model = model(off: [.mouse, .awake])
        model.selectedPage = "shot"
        #expect(model.currentTabs?.options.map(\.tag) == ["shot", "ruler"])
        model.selectedPage = "update"
        #expect(model.currentTabs?.options.map(\.tag) == ["features", "appearance", "shortcuts", "update"])
    }

    @Test func aDestinationWithNoPageLeftIsNotListed() {
        let model = model(off: [.shot, .mouse, .ruler, .zones])
        #expect(model.navigation.destinations.map(\.id) == ["home", "workspaces", "agents", "settings"])
    }

    /// One tab is not a choice, but the page keeps the destination's name.
    @Test func aDestinationDownToOnePageKeepsItsName() {
        let model = model(off: [.voice])
        model.selectedPage = "ai"
        #expect(model.currentTabs?.options.count == 1)
        #expect(model.currentTabs?.title == .groupAgents)
    }

    @Test func aClickOpensTheFirstTabAndLeavesAnOpenOneAlone() throws {
        let navigation = model(off: [.shot]).navigation
        let capture = try #require(navigation.destination(ofPage: "ruler"))
        #expect(navigation.page(opening: capture, from: "home") == "mouse")
        #expect(navigation.page(opening: capture, from: "ruler") == "ruler")
    }

    @Test func choosingATabOpensItsPage() {
        let model = model()
        model.selectedPage = "shot"
        model.currentTabs?.selection.wrappedValue = "ruler"
        #expect(model.currentPage?.id == "ruler")
    }

    @Test func warningsNameWhatIsMissingAndNothingElse() {
        let model = model()
        model.accessibilityGranted = true
        model.screenRecordingGranted = true
        #expect(model.warnings.isEmpty)
        model.screenRecordingGranted = false
        model.apiWarning = "port taken"
        #expect(model.warnings.map(\.id) == ["screen", "api"])
        #expect(model.warnings.last?.detail == "port taken")
    }
}
