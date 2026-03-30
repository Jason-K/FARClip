import SwiftUI
import Defaults

struct ActionsSettingsPane: View {
  @Default(.clipboardActions) private var actions
  @State private var selectedActionID: UUID?

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      // Action list
      if actions.isEmpty {
        Text("NoActions", tableName: "ActionsSettings")
          .foregroundStyle(.secondary)
          .frame(maxWidth: .infinity, minHeight: 200)
      } else {
        List(selection: $selectedActionID) {
          ForEach($actions) { $action in
            HStack {
              Image(systemName: action.type == .replacement ? "text.replace" : "terminal")
                .foregroundStyle(.secondary)
                .frame(width: 20)
              VStack(alignment: .leading, spacing: 2) {
                Text(action.name.isEmpty ? "Untitled" : action.name)
                  .lineLimit(1)
                Text(action.pattern)
                  .font(.system(size: 11, design: .monospaced))
                  .foregroundStyle(.secondary)
                  .lineLimit(1)
              }
              Spacer()
              Text(action.type.description)
                .font(.caption)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.accentColor.opacity(0.15))
                .clipShape(Capsule())
              if !action.enabled {
                Text("Disabled")
                  .font(.caption)
                  .foregroundStyle(.orange)
              }
            }
            .tag(action.id)
          }
          .onMove { from, to in
            actions.move(fromOffsets: from, toOffset: to)
          }
        }
        .listStyle(.sidebar)
        .frame(minHeight: 200)
      }

      Divider()

      // Add button
      HStack {
        Button {
          let newAction = ClipboardAction(name: "New Action")
          actions.append(newAction)
          selectedActionID = newAction.id
        } label: {
          Image(systemName: "plus")
        }
        .buttonStyle(.borderless)

        Button {
          if let id = selectedActionID {
            actions.removeAll(where: { $0.id == id })
            selectedActionID = nil
          }
        } label: {
          Image(systemName: "minus")
        }
        .buttonStyle(.borderless)
        .disabled(selectedActionID == nil)

        Spacer()

        Text("ActionsDescription", tableName: "ActionsSettings")
          .font(.caption)
          .foregroundStyle(.secondary)
          .lineLimit(2)
          .frame(maxWidth: 300)
      }
      .padding(8)

      Divider()

      // Editor for selected action
      if let selectedID = selectedActionID,
         let index = actions.firstIndex(where: { $0.id == selectedID }) {
        ScrollView {
          ActionEditorView(action: $actions[index])
            .padding()
        }
        .frame(maxHeight: 300)
      } else {
        Text("Select an action to edit")
          .foregroundStyle(.secondary)
          .frame(maxWidth: .infinity, minHeight: 100)
      }
    }
    .frame(maxWidth: 500, minHeight: 400)
  }
}

#Preview {
  ActionsSettingsPane()
    .environment(\.locale, .init(identifier: "en"))
}
