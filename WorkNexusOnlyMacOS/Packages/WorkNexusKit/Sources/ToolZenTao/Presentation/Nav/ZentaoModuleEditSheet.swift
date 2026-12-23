/// Not in the Flutter app.
import CoreDomain
import CoreUI
import SwiftUI

/// Changes a module as ZenTao's own edit page does: its name, short name, owner (bug modules) and the module it is in.
/// It reads the module from that page first, so what it shows is what ZenTao has.
struct ZentaoModuleEditSheet: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    let state: ZentaoUIState
    let bugs: Bool
    let moduleId: String
    @State private var form: ZenTaoModuleForm?
    @State private var loadFailure: String?
    @State private var saving = false
    @State private var refused: String?

    var body: some View {
        let c = theme.colors
        VStack(alignment: .leading, spacing: theme.spacing.s12) {
            Text(appString("zentaoEditModuleTitle", "Edit module")).font(theme.typography.title).foregroundStyle(c.tx)
            if let form {
                fields(Binding(get: { form }, set: { self.form = $0 }))
            } else if let loadFailure {
                Text(verbatim: loadFailure).font(theme.typography.caption).foregroundStyle(c.red)
            } else {
                ProgressView().controlSize(.small).frame(maxWidth: .infinity)
            }
            if let wrong = problem ?? refused {
                Text(verbatim: wrong).font(theme.typography.caption).foregroundStyle(c.red)
            }
            HStack {
                Spacer()
                if saving { ProgressView().controlSize(.small) }
                Button(appString("cancel", "Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(appString("save", "Save"), action: save).keyboardShortcut(.defaultAction)
                    .disabled(form == nil || saving || problem != nil)
            }
        }
        .padding(theme.spacing.s16).frame(width: 400)
        .task {
            switch await state.moduleForm(moduleId, bugs: bugs) {
            case .success(let f): form = f
            case .failure(let f): loadFailure = f.message
            }
        }
    }

    private func fields(_ form: Binding<ZenTaoModuleForm>) -> some View {
        Form {
            TextField(appString("zentaoModuleNameHint", "Module name"), text: form.name)
            TextField(appString("zentaoModuleShortName", "Short name"), text: form.short)
            if form.wrappedValue.hasOwner {
                Picker(appString("zentaoModuleOwner", "Owner"), selection: form.owner) {
                    Text(appString("unassigned", "Unassigned")).tag("")
                    ForEach(form.wrappedValue.owners, id: \.value) { Text(verbatim: $0.label).tag($0.value) }
                }
            }
            Picker(appString("zentaoModuleParent", "Inside"), selection: form.parentId) {
                Text(appString("zentaoModuleTopLevel", "Top level")).tag(String?.none)
                ForEach(form.wrappedValue.parents, id: \.value) { Text(verbatim: $0.label).tag(Optional($0.value)) }
            }
        }
        .formStyle(.columns).disabled(saving)
    }

    /// What is wrong with the name where the module would be, or nil.
    private var problem: String? {
        guard let form else { return nil }
        return state.moduleRenameProblem(moduleId, name: form.name, parentId: form.parentId, bugs: bugs).map(ZentaoModuleAddRow.label)
    }

    private func save() {
        guard let form, problem == nil else { return }
        saving = true; refused = nil
        Task {
            let failure = await state.saveModule(moduleId, changes: form.changes, bugs: bugs)
            saving = false
            if let failure { refused = failure.message } else { dismiss() }
        }
    }
}
