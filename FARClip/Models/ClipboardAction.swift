import Defaults
import Foundation

enum ActionType: String, Codable, CaseIterable, Identifiable {
  case replacement
  case script

  var id: String { rawValue }

  var description: String {
    switch self {
    case .replacement:
      return NSLocalizedString("Replacement", tableName: "ActionsSettings", comment: "")
    case .script:
      return NSLocalizedString("Script", tableName: "ActionsSettings", comment: "")
    }
  }
}

struct ClipboardAction: Codable, Identifiable, Defaults.Serializable {
  var id: UUID
  var name: String
  var pattern: String
  var enabled: Bool
  var type: ActionType
  var replacement: String?
  var scriptPath: String?
  var interpreter: String?
  var matchRichText: Bool
  var notify: Bool

  init(
    id: UUID = UUID(),
    name: String = "",
    pattern: String = "",
    enabled: Bool = true,
    type: ActionType = .replacement,
    replacement: String? = nil,
    scriptPath: String? = nil,
    interpreter: String? = nil,
    matchRichText: Bool = false,
    notify: Bool = false
  ) {
    self.id = id
    self.name = name
    self.pattern = pattern
    self.enabled = enabled
    self.type = type
    self.replacement = replacement
    self.scriptPath = scriptPath
    self.interpreter = interpreter
    self.matchRichText = matchRichText
    self.notify = notify
  }
}
