import SwiftUI
import Defaults
import UniformTypeIdentifiers

struct ActionEditorView: View {
  @Binding var action: ClipboardAction
  @State private var isFilePickerPresented = false

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      // Name
      LabeledField("NameField", tableName: "ActionsSettings") {
        TextField("", text: $action.name)
          .textFieldStyle(.roundedBorder)
      }

      // Pattern
      LabeledField("PatternField", tableName: "ActionsSettings") {
        TextField("", text: $action.pattern)
          .textFieldStyle(.roundedBorder)
          .font(.system(.body, design: .monospaced))
      }

      // Type
      Picker("", selection: $action.type) {
        ForEach(ActionType.allCases) { type in
          Text(type.description).tag(type)
        }
      }
      .pickerStyle(.segmented)
      .labelsHidden()

      // Type-specific fields
      switch action.type {
      case .replacement:
        LabeledField("ReplacementField", tableName: "ActionsSettings") {
          VStack(alignment: .leading, spacing: 4) {
            TextField("", text: Binding(
              get: { action.replacement ?? "" },
              set: { action.replacement = $0 }
            ))
            .textFieldStyle(.roundedBorder)
            .font(.system(.body, design: .monospaced))
            Text("ReplacementHint", tableName: "ActionsSettings")
              .font(.caption)
              .foregroundStyle(.secondary)
          }
        }

      case .script:
        LabeledField("ScriptPathField", tableName: "ActionsSettings") {
          HStack {
            TextField("", text: Binding(
              get: { action.scriptPath ?? "" },
              set: { action.scriptPath = $0.isEmpty ? nil : $0 }
            ))
            .textFieldStyle(.roundedBorder)
            .font(.system(.body, design: .monospaced))
            Button {
              isFilePickerPresented = true
            } label: {
              Image(systemName: "folder")
            }
            .buttonStyle(.borderless)
          }
        }
        .fileImporter(
          isPresented: $isFilePickerPresented,
          allowedContentTypes: [.script, .shellScript, .item],
          allowsMultipleSelection: false
        ) { result in
          switch result {
          case .success(let urls):
            if let url = urls.first {
              action.scriptPath = url.path
            }
          case .failure:
            break
          }
        }

        LabeledField("InterpreterField", tableName: "ActionsSettings") {
          TextField("", text: Binding(
            get: { action.interpreter ?? "" },
            set: { action.interpreter = $0.isEmpty ? nil : $0 }
          ))
          .textFieldStyle(.roundedBorder)
          .font(.system(.body, design: .monospaced))
          .help(Text("InterpreterPlaceholder", tableName: "ActionsSettings"))
        }
      }

      Divider()

      // Toggles
      Toggle(
        isOn: $action.matchRichText,
        label: { Text("MatchRichText", tableName: "ActionsSettings") }
      )

      Toggle(
        isOn: $action.notify,
        label: { Text("NotifyWhenApplied", tableName: "ActionsSettings") }
      )

      Toggle(
        isOn: $action.enabled,
        label: { Text("Enabled", tableName: "ActionsSettings") }
      )
    }
  }
}

private struct LabeledField<Content: View>: View {
  let label: String
  let table: String?
  let content: () -> Content

  init(_ label: String, tableName: String? = nil, @ViewBuilder content: @escaping () -> Content) {
    self.label = label
    self.table = tableName
    self.content = content
  }

  var body: some View {
    HStack(alignment: .top) {
      Text(LocalizedStringKey(label), tableName: table)
        .frame(width: 100, alignment: .trailing)
        .padding(.top, 4)
      content()
    }
  }
}
