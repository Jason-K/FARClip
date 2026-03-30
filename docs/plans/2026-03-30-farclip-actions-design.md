# FARClip: Clipboard Actions System Design

Date: 2026-03-30

## Overview

Fork FlowClip into a new project called FARClip. Add a clipboard actions system that automatically matches clipboard content against user-defined PCRE triggers and either applies inline replacements or calls external scripts to transform the content. Remove the Sparkle auto-update dependency.

## 1. Data Model

```swift
enum ActionType: String, Codable {
  case replacement
  case script
}

struct ClipboardAction: Codable, Defaults.Serializable {
  var id: UUID
  var name: String              // User-visible label, e.g. "Strip tracking params"
  var pattern: String           // PCRE pattern
  var enabled: Bool             // Toggle without deleting
  var type: ActionType          // .replacement or .script
  var replacement: String?      // For .replacement: $1, $2 capture groups
  var scriptPath: String?       // For .script: absolute path to script
  var interpreter: String?      // e.g. "/bin/bash", "/usr/bin/python3", "uv run --python ~/Scripts/.venv/bin/python"
  var matchRichText: Bool       // Also match against HTML/RTF content
  var notify: Bool              // Show macOS notification when action fires
}
```

Stored via `Defaults.Key<[ClipboardAction]>`. Actions evaluate in order; first match wins.

## 2. Execution Pipeline

Integration point: `checkForChangesInPasteboard()` in `Clipboard.swift`, after ignore filters pass but before `HistoryItem` creation.

```
Clipboard change detected
  -> Passes ignore filters (existing logic)
  -> Extract string content (plain text, or HTML/RTF as plain text if matchRichText)
  -> No string content? Skip actions, proceed normally
  -> Iterate through enabled ClipboardActions in order
    -> Match PCRE pattern against string
    -> No match? Try next action
    -> Match found?
      -> .replacement: Apply NSRegularExpression replacement with capture groups
      -> .script: Launch Process with interpreter (or shebang), pipe content via stdin, read stdout
      -> On success: Write transformed text back to clipboard, return early
      -> On failure: Log error, skip this action, try next
  -> No actions matched? Proceed normally
```

Key behaviors:

- **Thread safety**: Script execution runs on a background DispatchQueue. Clipboard write-back returns to main actor.
- **Timeout**: 5-second limit on script execution. Hung scripts are killed and treated as non-match.
- **Loop prevention**: After transforming, `changeCount` is updated so the next poll sees it as already processed. No re-evaluation of the transformed text.
- **Rich text**: When `matchRichText` is true, plain text is extracted from HTML/RTF for matching. Transforms produce plain text only (formatting is lost).
- **Notifications**: When `notify` is true, `Notifier.notify(body: "<actionName> applied", sound: .knock)` fires on successful transform.
- **Silent replacement**: Transformed content replaces clipboard silently. Original never enters history.

## 3. Settings UI

New "Actions" settings pane between Ignore and Advanced.

**Toolbar**: Lightning bolt icon (`NSImage.bolt`), title "Actions"

**Layout** (single-tab pane):

1. **Action list** - List showing all defined actions. Each row:
   - Enable/disable toggle
   - Action name
   - Pattern (truncated, monospaced)
   - Type badge ("Replacement" or "Script")
   - Delete button

2. **Add button** - "+" below list, appends new action

3. **Detail editor** - Inline editor for selected action:
   - Name (text field)
   - Pattern (monospaced text field)
   - Type picker (Replacement / Script)
   - Replacement: replacement string field (monospaced, capture group hints)
   - Script: path field (with file picker), interpreter field (placeholder: "Leave empty to use shebang")
   - Match Rich Text toggle
   - Notify toggle
   - Enabled toggle

4. **Drag-to-reorder** - `.onMove` modifier. Order matters since first match wins.

## 4. Fork & Rename

1. Copy `~/JJK_Apps/FlowClip/` to `~/JJK_Apps/FARClip/`
2. Rename `Maccy.xcodeproj` to `FARClip.xcodeproj`
3. Rename source directory `Maccy/` to `FARClip/`
4. Update all references:
   - Bundle identifier: `com.gityeop.FlowClip` -> `com.jason.FARClip`
   - Display name / product name: `FlowClip` -> `FARClip`
   - `Info.plist` entries
   - `project.pbxproj` paths and product names
   - `.fromMaccy` pasteboard type -> `.fromFARClip`
   - Localization strings referencing "FlowClip" or "Maccy"
5. Fresh git repo (not copying `.git`)
6. Initial commit

## 5. Sparkle Removal

1. Remove Sparkle from SPM dependencies
2. Delete `SoftwareUpdater.swift`
3. Remove Sparkle imports from `AppDelegate.swift`
4. Remove `SUFeedURL` and Sparkle-related `Info.plist` keys
5. Remove `appcast.xml` if present
6. Remove "Check for Updates" menu items
