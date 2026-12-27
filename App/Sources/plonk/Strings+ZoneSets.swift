import Foundation

// Zone sets: the picker, the canvas, the palette and the editor. English values
// live in Resources/en.lproj/Localizable.strings.

extension LocalizedStringResource {
    static let zoneSetTemplates = Self.key("zoneSet.templates")
    static let zoneSetHalves = Self.key("zoneSet.halves")
    static let zoneSetThirds = Self.key("zoneSet.thirds")
    static let zoneSetQuarters = Self.key("zoneSet.quarters")
    static let zoneSetPriority = Self.key("zoneSet.priority")
    static let zoneSetCustom = Self.key("zoneSet.custom")
    static let zoneSetEmptyState = Self.key("zoneSet.emptyState")
    static let zoneSetNameField = Self.key("zoneSet.nameField")
    static let zoneSetShowOnScreen = Self.key("zoneSet.showOnScreen")
    static let zoneSetEmptyCard = Self.key("zoneSet.emptyCard")
    static let zoneSetRename = Self.key("zoneSet.rename")
    static let zoneSetEdgeSnapping = Self.key("zoneSet.edgeSnapping")
    static let zoneSetNewSet = Self.key("zoneSet.newSet")
    static let zoneSetMoreSets = Self.key("zoneSet.moreSets")
    static let zoneSetDefaultName = Self.key("zoneSet.defaultName")
    static func zoneSetDeleteTitle(_ name: String) -> LocalizedStringResource {
        Self.key("zoneSet.deleteTitle \(name)")
    }
    static let zoneSetDeleteDetail = Self.key("zoneSet.deleteDetail")
    static let zoneSetEdgeHint = Self.key("zoneSet.edgeHint")
    static let zoneSetPreview = Self.key("zoneSet.preview")
    static let zoneSetPreviewHelp = Self.key("zoneSet.previewHelp")
    static let zoneSetDuplicate = Self.key("zoneSet.duplicate")
    static let zoneSetEdit = Self.key("zoneSet.edit")
    static let zoneSetManage = Self.key("zoneSet.manage")
    static let zoneSetManageHelp = Self.key("zoneSet.manageHelp")
    static let zoneSetTitle = Self.key("zoneSet.title")
    static let zoneSetOnThisScreenNow = Self.key("zoneSet.onThisScreenNow")
    static let zoneSetEditThis = Self.key("zoneSet.editThis")
    static let zoneSetEditCopy = Self.key("zoneSet.editCopy")
    static let zoneSetHintPick = Self.key("zoneSet.hintPick")
    static let zoneSetHintUse = Self.key("zoneSet.hintUse")
    static let zoneSetHintEdit = Self.key("zoneSet.hintEdit")
    static let zoneSetHintNew = Self.key("zoneSet.hintNew")
    static let zoneSetHintClose = Self.key("zoneSet.hintClose")

    static func zoneSetCopyName(_ name: String) -> LocalizedStringResource {
        Self.key("zoneSet.copyName \(name)")
    }

    static func zoneSetScreen(_ number: Int) -> LocalizedStringResource {
        Self.key("zoneSet.screen \(number)")
    }

    /// A zone on the canvas, asked about: which one, its share of the screen
    /// and the gap a window in it keeps.
    static func zoneSetZoneFacts(_ zone: String, _ share: String, _ gap: Int) -> LocalizedStringResource {
        Self.key("zoneSet.zoneFacts \(zone) \(share) \(gap)")
    }

    static func zoneSetZoneCount(_ count: Int) -> LocalizedStringResource {
        Self.key("zoneSet.zoneCount \(count)")
    }

    static let zoneEditorName = Self.key("zoneEditor.name")
    static let zoneEditorHint = Self.key("zoneEditor.hint")
    static let zoneEditorSplit = Self.key("zoneEditor.split")
    static let zoneEditorResize = Self.key("zoneEditor.resize")
    static let zoneEditorDelete = Self.key("zoneEditor.delete")
    static func zoneEditorDeleteZone(_ number: Int) -> LocalizedStringResource {
        Self.key("zoneEditor.deleteZone \(number)")
    }
    static let zoneEditorKeyboard = Self.key("zoneEditor.keyboard")
    static let zoneEditorSaveAndApply = Self.key("zoneEditor.saveAndApply")
    static let zoneEditorGap = Self.key("zoneEditor.gap")
    static let zoneEditorGapOwn = Self.key("zoneEditor.gapOwn")
    static let zoneEditorNames = Self.key("zoneEditor.names")
    static let zoneEditorNamesHelp = Self.key("zoneEditor.namesHelp")
    static func zoneEditorGapDefault(_ points: Int) -> LocalizedStringResource {
        Self.key("zoneEditor.gapDefault \(points)")
    }

    static func zoneEditorNameIsANumber(_ name: String) -> LocalizedStringResource {
        Self.key("zoneEditor.nameIsANumber \(name)")
    }

    static func zoneEditorNameUsedTwice(_ name: String) -> LocalizedStringResource {
        Self.key("zoneEditor.nameUsedTwice \(name)")
    }

    static func zoneEditorNameTaken(_ name: String) -> LocalizedStringResource {
        Self.key("zoneEditor.nameTaken \(name)")
    }
}
