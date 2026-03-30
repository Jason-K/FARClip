# FARClip Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Fork FlowClip into FARClip, add PCRE-based clipboard actions with inline replacements and external script execution, and remove Sparkle.

**Architecture:** Plug an actions pipeline into `Clipboard.checkForChangesInPasteboard()` — after ignore filters pass but before history storage. First matching action transforms content silently. Actions stored in UserDefaults via Defaults framework. New "Actions" settings pane added between Ignore and Advanced.

**Tech Stack:** Swift, SwiftUI, Defaults, Settings framework, NSRegularExpression, Process (Foundation)

---

## Progress Tracker

| Task | Description | Status | Commit |
|------|-------------|--------|--------|
| 1 | Fork FlowClip to FARClip directory | Done | `5a0f03d` |
| 2 | Rename source directory and Xcode project | Done | `1d91822` |
| 3 | Update bundle identifiers and app names | Done | `526e370` |
| 4 | Rename internal Maccy references | Done | `2a41678` |
| 5 | Remove Sparkle dependency | Done | `53ad38e` |
| 6 | Add ClipboardAction data model and Defaults key | Done | `c88da8c` |
| 7 | Create ActionsSettingsPane views | Done | `3148bd4` |
| 8 | Implement Actions execution engine | Pending | — |
| 9 | Add new files to Xcode project and verify build | Pending | — |

**Next batch:** Tasks 8–9 (Actions engine, build verification).

---

## Session Notes (Batch 2)

**Completed in this session:** Tasks 5, 6, 7 (commits `53ad38e`..`a8d9756`)

**What was done:**
- **Task 5:** Deleted `SoftwareUpdater.swift`, removed `import Sparkle` and `#if DEBUG` SPUUpdater block from `AppDelegate.swift`, removed `@State updater` and Check for Updates UI from `GeneralSettingsPane.swift`, cleaned all Sparkle entries from `project.pbxproj` (PBXBuildFile, PBXFileReference, PBXGroup, PBXSourcesBuildPhase, XCRemoteSwiftPackageReference, XCSwiftPackageProductDependency), removed Sparkle pin from `Package.resolved`. Verified zero remaining Sparkle references.
- **Task 6:** Created `FARClip/Models/ClipboardAction.swift` with `ActionType` enum (`replacement`, `script`) and `ClipboardAction` struct (conforms to `Codable`, `Identifiable`, `Defaults.Serializable`). Added `clipboardActions` Defaults key to `Defaults.Keys+Names.swift`.
- **Task 7:** Created `FARClip/Settings/ActionsSettingsPane.swift` (list + editor UI), `FARClip/Settings/ActionsSettingsPane/ActionEditorView.swift` (form fields for name, pattern, type, replacement/script, toggles), `FARClip/Settings/en.lproj/ActionsSettings.strings` (localization). Registered `.actions` pane identifier in `Settings.PaneIdentifier+Panes.swift`. Added Actions pane between Ignore and Advanced in `AppState.swift openPreferences()`. Added all 4 files to `project.pbxproj` with proper PBXBuildFile, PBXFileReference, PBXGroup, PBXSourcesBuildPhase, PBXResourcesBuildPhase, and PBXVariantGroup entries.

**Key decisions made during implementation:**
- `showCustomHelp` state was preserved in GeneralSettingsPane (it's used for the custom queue separator popover, unrelated to Sparkle)
- Actions pane uses `NSImage.bolt!` as toolbar icon
- `ClipboardAction` uses `Defaults.Serializable` conformance for automatic UserDefaults persistence
- pbxproj IDs for new files: `AA000001..AA00000A` prefix

**Known issues / notes for next session:**
- SourceKit reports "No such module 'Defaults'" diagnostics — these are artifacts that will resolve when Xcode resolves SPM packages on first build
- Task 8 (ActionsEngine) references `Notifier.notify(body:sound:)` — verify this API exists in the codebase
- Task 8 references `process.waitUntilExitWithTimeout()` — this is a custom extension defined in the plan's code, not a system API
- Task 9 requires opening in Xcode to verify build; new files are already registered in pbxproj but may need adjustment if build fails

---

---

## Task 1: Fork FlowClip to FARClip directory

**Files:**
- Copy: `/Users/jason/JJK_Apps/FlowClip/` → `/Users/jason/JJK_Apps/FARClip/`

**Step 1: Copy the project**

```bash
cp -R ~/JJK_Apps/FlowClip ~/JJK_Apps/FARClip
cd ~/JJK_Apps/FARClip
```

**Step 2: Remove the old git history**

```bash
rm -rf .git
git init
```

**Step 3: Commit**

```bash
git add -A
git commit -m "chore: fork FlowClip to FARClip"
```

---

## Task 2: Rename source directory and Xcode project

**Files:**
- Move: `Maccy/` → `FARClip/`
- Move: `Maccy.xcodeproj/` → `FARClip.xcodeproj/`
- Move: `MaccyTests/` → `FARClipTests/`
- Move: `MaccyUITests/` → `FARClipUITests/`

**Step 1: Rename directories**

```bash
cd ~/JJK_Apps/FARClip
mv Maccy FARClip
mv Maccy.xcodeproj FARClip.xcodeproj
mv MaccyTests FARClipTests
mv MaccyUITests FARClipUITests
```

**Step 2: Update Xcode project file paths**

In `FARClip.xcodeproj/project.pbxproj`, replace all occurrences:
- `Maccy/` → `FARClip/` (source file paths)
- `MaccyTests/` → `FARClipTests/`
- `MaccyUITests/` → `FARClipUITests/`
- Product name references where they appear as build settings

Use careful search-and-replace. The project.pbxproj is a plist-like file where paths reference source files.

**Step 3: Commit**

```bash
git add -A
git commit -m "chore: rename Maccy directories to FARClip"
```

---

## Task 3: Update bundle identifiers and app names

**Files:**
- Modify: `FARClip/Info.plist`
- Modify: `FARClip.xcodeproj/project.pbxproj`
- Modify: `FARClipTests/Info.plist`
- Modify: `FARClipUITests/Info.plist`

**Step 1: Update Info.plist**

In `FARClip/Info.plist`:
- Change `CFBundleShortVersionString` to `0.1.0`
- Change `CFBundleVersion` to `1`
- Change `NSHumanReadableCopyright` to `Copyright © Jason`
- Remove `SUEnableDownloaderService`, `SUEnableInstallerLauncherService`, `SUFeedURL` keys entirely (Sparkle removal)

**Step 2: Update project.pbxproj bundle identifiers**

In `FARClip.xcodeproj/project.pbxproj`, replace:
- `com.gityeop.FlowClip` → `com.jason.FARClip` (PRODUCT_BUNDLE_IDENTIFIER)
- `org.p0deje.Maccy` → `com.jason.FARClip` (where used as identifier)

**Step 3: Update test Info.plist files**

In `FARClipTests/Info.plist` and `FARClipUITests/Info.plist`:
- Update bundle identifier references to match new scheme

**Step 4: Commit**

```bash
git add -A
git commit -m "chore: update bundle IDs and app name to FARClip"
```

---

## Task 4: Rename internal Maccy references

**Files:**
- Modify: `FARClip/Extensions/NSPasteboard.PasteboardType+Types.swift:19`
- Modify: `FARClip/Clipboard.swift:70,104`
- Modify: `FARClip/Models/HistoryItem.swift:58,204`
- Modify: `FARClip/Observables/History.swift:161`
- Modify: `FARClip/AppDelegate.swift:234,310,422`

**Step 1: Rename pasteboard type**

In `FARClip/Extensions/NSPasteboard.PasteboardType+Types.swift:19`:
```swift
// Before:
static let fromMaccy = NSPasteboard.PasteboardType(rawValue: "org.p0deje.Maccy")
// After:
static let fromFARClip = NSPasteboard.PasteboardType(rawValue: "com.jason.FARClip")
```

**Step 2: Update all references to `fromMaccy` → `fromFARClip`**

In all files that reference `fromMaccy`:
- `Clipboard.swift`: `.fromMaccy` → `.fromFARClip`, `fromMaccy:` parameter → `fromFARClip:`
- `HistoryItem.swift`: `.fromMaccy` → `.fromFARClip`, `var fromMaccy` → `var fromFARClip`
- `History.swift`: `.fromMaccy` → `.fromFARClip`
- `AppDelegate.swift`: `fromMaccy:` → `fromFARClip:`, `.fromMaccy` → `.fromFARClip`

**Step 3: Update comments referencing "Maccy"**

In `AppDelegate.swift`, update comments that say "Maccy" to "FARClip":
- `// Ignore items already in Maccy` → `// Ignore items already in FARClip`

In `Clipboard.swift`, update comments:
- `// Marks that copy was made from Maccy.` → `// Marks that copy was made from FARClip.`

**Step 4: Update FloatingPanel identifier**

In `AppDelegate.swift:374`:
```swift
identifier: Bundle.main.bundleIdentifier ?? "org.p0deje.Maccy",
```
→
```swift
identifier: Bundle.main.bundleIdentifier ?? "com.jason.FARClip",
```

And `AppDelegate.swift:389`:
```swift
identifier: (Bundle.main.bundleIdentifier ?? "org.p0deje.Maccy") + ".queue",
```
→
```swift
identifier: (Bundle.main.bundleIdentifier ?? "com.jason.FARClip") + ".queue",
```

**Step 5: Commit**

```bash
git add -A
git commit -m "chore: rename internal Maccy references to FARClip"
```

---

## Task 5: Remove Sparkle dependency

**Files:**
- Delete: `FARClip/SoftwareUpdater.swift`
- Modify: `FARClip/AppDelegate.swift:3,293-301`
- Modify: `FARClip/Settings/GeneralSettingsPane.swift:22-25`
- Modify: `FARClip.xcodeproj/project.pbxproj`
- Modify: `FARClip/Info.plist` (already done in Task 3, but verify)

**Step 1: Delete SoftwareUpdater**

```bash
rm FARClip/SoftwareUpdater.swift
```

**Step 2: Remove Sparkle import and usage from AppDelegate**

In `FARClip/AppDelegate.swift`:
- Remove `import Sparkle` (line 3)
- Remove the `#if DEBUG` Sparkle block (lines 294-302):
```swift
// DELETE THIS ENTIRE BLOCK:
#if DEBUG
if CommandLine.arguments.contains("enable-testing") {
  SPUUpdater(hostBundle: Bundle.main,
             applicationBundle: Bundle.main,
             userDriver: SPUStandardUserDriver(hostBundle: Bundle.main, delegate: nil),
             delegate: nil)
  .automaticallyChecksForUpdates = false
}
#endif
```

**Step 3: Remove Sparkle from GeneralSettingsPane**

In `FARClip/Settings/GeneralSettingsPane.swift`:
- Remove the `@State private var showCustomHelp` related to updates (lines 22-25 area — search for `updater` or `SoftwareUpdater` references)
- Remove any "Check for Updates" UI elements

**Step 4: Remove Sparkle from SPM**

In `FARClip.xcodeproj/project.pbxproj`, find and remove the Sparkle package reference:
- Remove the `XCRemoteSwiftPackageReference` for Sparkle (URL: `https://github.com/sparkle-project/Sparkle`)
- Remove the `XCSwiftPackageProductDependency` for Sparkle
- Remove from `packageProductDependencies` array

Also delete or update `FARClip/FARClip.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved` — remove the Sparkle entry.

**Step 5: Verify no remaining Sparkle references**

```bash
cd ~/JJK_Apps/FARClip
grep -r "Sparkle\|SPUUpdater\|SPUStandard\|SoftwareUpdater\|checkForUpdates\|SUFeedURL" --include="*.swift" --include="*.plist" --include="*.pbxproj" .
```

Expected: No results.

**Step 6: Commit**

```bash
git add -A
git commit -m "chore: remove Sparkle auto-update dependency"
```

---

## Task 6: Add ClipboardAction data model and Defaults key

**Files:**
- Create: `FARClip/Models/ClipboardAction.swift`
- Modify: `FARClip/Extensions/Defaults.Keys+Names.swift:203`

**Step 1: Create ClipboardAction model**

Create `FARClip/Models/ClipboardAction.swift`:

```swift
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
```

**Step 2: Add Defaults key**

In `FARClip/Extensions/Defaults.Keys+Names.swift`, add at the end of the `Keys` extension (after line 202):

```swift
static let clipboardActions = Key<[ClipboardAction]>("clipboardActions", default: [])
```

**Step 3: Commit**

```bash
git add -A
git commit -m "feat: add ClipboardAction data model and Defaults key"
```

---

## Task 7: Create ActionsSettingsPane views

**Files:**
- Create: `FARClip/Settings/ActionsSettingsPane.swift`
- Create: `FARClip/Settings/ActionsSettingsPane/ActionEditorView.swift`
- Create: `FARClip/Settings/en.lproj/ActionsSettings.strings`
- Modify: `FARClip/Extensions/Settings.PaneIdentifier+Panes.swift`
- Modify: `FARClip/Observables/AppState.swift:152-200`

**Step 1: Add localization strings**

Create `FARClip/Settings/en.lproj/ActionsSettings.strings`:

```
"Title" = "Actions";
"Replacement" = "Replacement";
"Script" = "Script";
"NameField" = "Name";
"PatternField" = "Pattern";
"ReplacementField" = "Replacement";
"ScriptPathField" = "Script Path";
"InterpreterField" = "Interpreter";
"InterpreterPlaceholder" = "Leave empty to use shebang";
"MatchRichText" = "Match rich text (HTML/RTF)";
"NotifyWhenApplied" = "Notify when applied";
"Enabled" = "Enabled";
"AddAction" = "Add Action";
"DeleteAction" = "Delete";
"ActionsDescription" = "Define actions that automatically transform clipboard content when it matches a PCRE pattern. Actions are evaluated in order; first match wins.";
"ReplacementHint" = "Use $1, $2... for capture groups";
"ChooseScript" = "Choose Script";
"NoActions" = "No actions defined. Click + to add one.";
```

**Step 2: Create ActionEditorView**

Create `FARClip/Settings/ActionsSettingsPane/ActionEditorView.swift`:

```swift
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
```

**Step 3: Create ActionsSettingsPane**

Create `FARClip/Settings/ActionsSettingsPane.swift`:

```swift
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
```

**Step 4: Register the pane identifier**

In `FARClip/Extensions/Settings.PaneIdentifier+Panes.swift`, add:
```swift
static let actions = Self("actions")
```

**Step 5: Add pane to settings window**

In `FARClip/Observables/AppState.swift`, in the `openPreferences()` method, add a new `Settings.Pane` between the `ignore` pane and the `advanced` pane:

```swift
Settings.Pane(
  identifier: Settings.PaneIdentifier.actions,
  title: NSLocalizedString("Title", tableName: "ActionsSettings", comment: ""),
  toolbarIcon: NSImage.bolt!
) {
  ActionsSettingsPane()
},
```

Insert this after the ignore pane definition (after line ~192) and before the advanced pane definition (line ~193).

**Step 6: Add the new files to the Xcode project**

This must be done manually in Xcode or by editing `project.pbxproj` to add file references for:
- `FARClip/Settings/ActionsSettingsPane.swift`
- `FARClip/Settings/ActionsSettingsPane/ActionEditorView.swift`
- `FARClip/Models/ClipboardAction.swift`
- `FARClip/Settings/en.lproj/ActionsSettings.strings`

**Step 7: Commit**

```bash
git add -A
git commit -m "feat: add Actions settings pane with editor UI"
```

---

## Task 8: Implement the Actions execution engine

**Files:**
- Create: `FARClip/ActionsEngine.swift`
- Modify: `FARClip/Clipboard.swift:152-227`

**Step 1: Create ActionsEngine**

Create `FARClip/ActionsEngine.swift`:

```swift
import AppKit
import Defaults
import Foundation

class ActionsEngine {
  static let shared = ActionsEngine()

  private let queue = DispatchQueue(label: "com.jason.FARClip.actions", qos: .userInitiated)
  private let scriptTimeout: TimeInterval = 5.0

  enum ActionResult {
    case transformed(String)
    case noMatch
    case error(String)
  }

  /// Evaluate all enabled actions against the given text.
  /// Returns the transformed text if a match was found, or nil if no action matched.
  /// Runs script actions on a background queue.
  func evaluate(text: String, richText: String?) -> String? {
    let actions = Defaults[.clipboardActions].filter(\.enabled)

    for action in actions {
      let matchText: String
      if action.matchRichText, let richText {
        matchText = text + "\n" + richText
      } else {
        matchText = text
      }

      guard !matchText.isEmpty else { continue }

      do {
        let regex = try NSRegularExpression(pattern: action.pattern)
        let range = NSRange(matchText.startIndex..., in: matchText)

        guard regex.firstMatch(in: matchText, range: range) != nil else {
          continue
        }

        // Match found — apply transformation
        let result: String
        switch action.type {
        case .replacement:
          guard let replacement = action.replacement else { continue }
          result = regex.stringByReplacingMatches(
            in: matchText,
            options: [],
            range: range,
            withTemplate: replacement
          )

        case .script:
          guard let scriptPath = action.scriptPath else { continue }
          let scriptResult = runScript(
            at: scriptPath,
            interpreter: action.interpreter,
            input: matchText
          )
          switch scriptResult {
          case .success(let output):
            result = output
          case .failure(let error):
            NSLog("FARClip: Action '\(action.name)' script failed: \(error)")
            continue // Skip this action, try next
          }
        }

        // Notify if configured
        if action.notify {
          Notifier.notify(body: "\(action.name) applied", sound: .knock)
        }

        return result
      } catch {
        NSLog("FARClip: Action '\(action.name)' has invalid regex: \(error)")
        continue
      }
    }

    return nil
  }

  private enum ScriptResult {
    case success(String)
    case failure(String)
  }

  private func runScript(at path: String, interpreter: String?, input: String) -> ScriptResult {
    let fileManager = FileManager.default
    guard fileManager.fileExists(atPath: path) else {
      return .failure("Script not found: \(path)")
    }

    let process = Process()
    let pipe = Pipe()
    let errorPipe = Pipe()

    if let interpreter, !interpreter.isEmpty {
      // Parse interpreter into command + arguments
      let parts = interpreter.split(separator: " ").map(String.init)
      process.executableURL = URL(fileURLWithPath: parts[0])
      process.arguments = parts.dropFirst().map(String.init) + [path]
    } else {
      process.executableURL = URL(fileURLWithPath: path)
    }

    process.standardInput = pipe
    process.standardOutput = Pipe()
    process.standardError = errorPipe

    // Write input
    guard let inputData = input.data(using: .utf8) else {
      return .failure("Failed to encode input as UTF-8")
    }

    // Use a dispatch semaphore for timeout
    let semaphore = DispatchSemaphore(value: 0)
    var result: ScriptResult = .failure("Unknown error")

    queue.async {
      do {
        try process.run()

        // Write input to stdin
        if let writeHandle = pipe.fileHandleForWriting as? FileHandle {
          try writeHandle.write(contentsOf: inputData)
          try writeHandle.close()
        }

        // Wait with timeout
        let timeoutResult = process.waitUntilExitWithTimeout(self.scriptTimeout)

        if timeoutResult.timedOut {
          process.terminate()
          result = .failure("Script timed out after \(Int(self.scriptTimeout))s")
        } else if timeoutResult.terminationStatus == 0 {
          let outputData = (process.standardOutput as? Pipe)?.fileHandleForReading.readDataToEndOfFile()
          let output = String(data: outputData ?? Data(), encoding: .utf8) ?? ""
          result = .success(output)
        } else {
          let errorData = (process.standardError as? Pipe)?.fileHandleForReading.readDataToEndOfFile()
          let errorMsg = String(data: errorData ?? Data(), encoding: .utf8) ?? "Unknown error"
          result = .failure("Exit code \(timeoutResult.terminationStatus): \(errorMsg)")
        }
      } catch {
        result = .failure("Failed to run script: \(error)")
      }
      semaphore.signal()
    }

    _ = semaphore.wait(timeout: .now() + scriptTimeout + 1)
    return result
  }
}

// Extension for Process timeout support
private extension Process {
  struct TimeoutResult {
    let timedOut: Bool
    let terminationStatus: Int32
  }

  func waitUntilExitWithTimeout(_ timeout: TimeInterval) -> TimeoutResult {
    let deadline = Date().addingTimeInterval(timeout)
    while isRunning && Date() < deadline {
      RunLoop.current.run(until: Date().addingTimeInterval(0.1))
    }
    return TimeoutResult(
      timedOut: isRunning,
      terminationStatus: terminationStatus
    )
  }
}
```

**Step 2: Integrate into Clipboard.swift**

In `FARClip/Clipboard.swift`, modify `checkForChangesInPasteboard()`. After the content extraction loop (after line 210 `types.forEach { ... }`) and before `guard !contents.isEmpty` (line 212), insert the actions evaluation:

Find this section (lines 211-217):
```swift
    })

    guard !contents.isEmpty else {
      return
    }

    let historyItem = HistoryItem(contents: contents)
```

Insert actions evaluation between `})` and `guard !contents.isEmpty`:

```swift
    })

    // --- Actions Engine: evaluate PCRE actions ---
    let textContent = contents.first(where: { NSPasteboard.PasteboardType($0.type) == .string })
    if let textData = textContent?.value,
       let text = String(data: textData, encoding: .utf8),
       !text.isEmpty {
      // Extract rich text for matching if available
      var richText: String? = nil
      if let htmlData = contents.first(where: { NSPasteboard.PasteboardType($0.type) == .html })?.value,
         let attrStr = NSAttributedString(html: htmlData, documentAttributes: nil),
         !attrStr.string.isEmpty {
        richText = attrStr.string
      } else if let rtfData = contents.first(where: { NSPasteboard.PasteboardType($0.type) == .rtf })?.value,
                let attrStr = NSAttributedString(rtf: rtfData, documentAttributes: nil),
                !attrStr.string.isEmpty {
        richText = attrStr.string
      }

      if let transformed = ActionsEngine.shared.evaluate(text: text, richText: richText) {
        // Action matched — replace clipboard content silently
        pasteboard.clearContents()
        pasteboard.setString(transformed, forType: .string)
        pasteboard.setString("", forType: .fromFARClip)
        changeCount = pasteboard.changeCount
        return // Don't add to history
      }
    }
    // --- End Actions Engine ---

    guard !contents.isEmpty else {
      return
    }

    let historyItem = HistoryItem(contents: contents)
```

**Step 3: Commit**

```bash
git add -A
git commit -m "feat: implement Actions engine with PCRE matching and script execution"
```

---

## Task 9: Build and verify

**Step 1: Open in Xcode**

```bash
cd ~/JJK_Apps/FARClip
open FARClip.xcodeproj
```

**Step 2: Add new files to the project in Xcode**

In Xcode's Project Navigator:
1. Right-click the `FARClip` group → Add Files to "FARClip"
2. Add `FARClip/Models/ClipboardAction.swift`
3. Add `FARClip/ActionsEngine.swift`
4. Add `FARClip/Settings/ActionsSettingsPane.swift`
5. Add the `ActionsSettingsPane` folder
6. Add `FARClip/Settings/en.lproj/ActionsSettings.strings`

**Step 3: Build (Cmd+B)**

Fix any compilation errors. Common issues:
- Missing imports
- File references not found
- Type mismatches

**Step 4: Run and verify**

1. Open Settings → verify "Actions" tab appears between "Ignore" and "Advanced"
2. Add a test action: Pattern `hello`, Replacement `world`, type Replacement
3. Copy "hello test" to clipboard
4. Verify it's silently transformed to "world test"
5. Verify "hello test" does NOT appear in history

**Step 5: Commit any build fixes**

```bash
git add -A
git commit -m "fix: build fixes after FARClip fork and actions implementation"
```

---

## Task 10: Final cleanup

**Step 1: Remove unused localization files**

The localization .strings files for other languages still reference Maccy. For personal use, consider keeping only `en.lproj/`. Or leave them — they'll fall back to English keys.

**Step 2: Verify clean build**

```bash
cd ~/JJK_Apps/FARClip
xcodebuild -project FARClip.xcodeproj -scheme FARClip clean build
```

**Step 3: Remove appcast.xml if present**

```bash
ls ~/JJK_Apps/FARClip/appcast.xml && rm ~/JJK_Apps/FARClip/appcast.xml
```

**Step 4: Final commit**

```bash
git add -A
git commit -m "chore: final cleanup for FARClip fork"
```
