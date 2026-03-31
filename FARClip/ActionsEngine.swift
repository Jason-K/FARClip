import AppKit
import Defaults
import Foundation
import os

class ActionsEngine {
  static let shared = ActionsEngine()

  private let queue = DispatchQueue(label: "com.jason.FARClip.actions", qos: .userInitiated)
  private let scriptTimeout: TimeInterval = 5.0
  private let log = Logger(subsystem: "com.jason.FARClip", category: "ActionsEngine")

  /// Evaluate all enabled actions against the given text.
  /// Returns the transformed text if a match was found, or nil if no action matched.
  func evaluate(text: String, richText: String?) -> String? {
    let allActions = Defaults[.clipboardActions]
    let actions = allActions.filter(\.enabled)

    log.info("Evaluate called: text length=\(text.count), hasRichText=\(richText != nil), totalActions=\(allActions.count), enabledActions=\(actions.count)")

    guard !actions.isEmpty else {
      log.info("No enabled actions — skipping")
      return nil
    }

    for action in actions {
      let matchText: String
      if action.matchRichText, let richText {
        matchText = text + "\n" + richText
      } else {
        matchText = text
      }

      guard !matchText.isEmpty else {
        log.debug("Action '\(action.name)': matchText is empty — skipping")
        continue
      }

      do {
        let regex = try NSRegularExpression(pattern: action.pattern)
        let range = NSRange(matchText.startIndex..., in: matchText)

        guard let match = regex.firstMatch(in: matchText, range: range) else {
          log.debug("Action '\(action.name)': no match for pattern against text (\(matchText.prefix(80)))")
          continue
        }

        log.info("Action '\(action.name)': MATCHED at range \(match.range) — applying \(String(describing: action.type))")

        // Match found — apply transformation
        let result: String
        switch action.type {
        case .replacement:
          guard let replacement = action.replacement else {
            log.warning("Action '\(action.name)': replacement type but no replacement string — skipping")
            continue
          }
          result = regex.stringByReplacingMatches(
            in: matchText,
            options: [],
            range: range,
            withTemplate: replacement
          )
          log.info("Action '\(action.name)': replacement result (\(result.prefix(80)))")

        case .script:
          guard let scriptPath = action.scriptPath else {
            log.warning("Action '\(action.name)': script type but no script path — skipping")
            continue
          }
          log.info("Action '\(action.name)': running script at \(scriptPath), interpreter=\(action.interpreter ?? "shebang")")
          let scriptResult = runScript(
            at: scriptPath,
            interpreter: action.interpreter,
            input: matchText
          )
          switch scriptResult {
          case .success(let output):
            result = output
            log.info("Action '\(action.name)': script succeeded, output length=\(output.count)")
          case .failure(let error):
            log.error("Action '\(action.name)': script failed: \(error)")
            continue // Skip this action, try next
          }
        }

        // Notify if configured
        let mode = Defaults[.notificationMode]
        if action.notify, mode != .none {
          Notifier.notify(body: "\(action.name) applied", sound: .knock)
        }

        log.info("Action '\(action.name)': returning transformed result")
        return result
      } catch {
        log.error("Action '\(action.name)': invalid regex pattern '\(action.pattern)': \(error.localizedDescription)")
        continue
      }
    }

    log.info("No actions matched")
    return nil
  }

  private enum ScriptResult {
    case success(String)
    case failure(String)
  }

  /// Expand leading ~ in a path to the user's home directory.
  private static func expandingTilde(_ path: String) -> String {
    return NSString(string: path).expandingTildeInPath
  }

  private func runScript(at path: String, interpreter: String?, input: String) -> ScriptResult {
    let expandedPath = Self.expandingTilde(path)
    let fileManager = FileManager.default
    guard fileManager.fileExists(atPath: expandedPath) else {
      return .failure("Script not found: \(expandedPath)")
    }

    let process = Process()
    let pipe = Pipe()
    let errorPipe = Pipe()

    // GUI apps get a minimal PATH — inject common tool paths so scripts
    // can find homebrew, uv, etc.
    var environment = ProcessInfo.processInfo.environment
    let extraPaths = [
      "/opt/homebrew/bin",
      "/usr/local/bin",
      FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".local/bin").path
    ]
    let currentPath = environment["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
    environment["PATH"] = (extraPaths + [currentPath]).joined(separator: ":")
    process.environment = environment

    if let interpreter, !interpreter.isEmpty {
      // Parse interpreter into command + arguments, expanding ~ in each part
      let parts = interpreter.split(separator: " ").map { Self.expandingTilde(String($0)) }
      process.executableURL = URL(fileURLWithPath: parts[0])
      process.arguments = Array(parts.dropFirst()) + [expandedPath]
      log.debug("Script launch: executable=\(parts[0]), arguments=\(process.arguments ?? [])")
    } else {
      process.executableURL = URL(fileURLWithPath: expandedPath)
      log.debug("Script launch: direct execution of \(expandedPath)")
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
