import SwiftUI

struct SettingsNumberInput: View {
    let title: LocalizedStringResource
    @ObservedObject var edit: SettingsNumberEdit
    let value: Decimal
    var unit: LocalizedStringResource?
    var allowsStepping = false
    let commit: (Decimal) -> Void

    var body: some View {
        NumberInput(
            title: title, draft: $edit.draft, unit: unit, width: 40, allowsStepping: allowsStepping, quiet: true
        ) { event in
            switch event {
            case .changed: edit.changed(commit: commit)
            case .compositionStarted, .cancelled: edit.cancelPending()
            case .confirmed, .blurred: edit.confirm(commit: commit)
            case .stepped(let result):
                edit.cancelPending()
                if case .value(let value) = result { edit.accept(value, commit: commit) }
            }
        }
        .onAppear { edit.synchronize(with: value) }
        .onChange(of: value, perform: edit.synchronize)
        .onDisappear { edit.cancelPending() }
    }
}
