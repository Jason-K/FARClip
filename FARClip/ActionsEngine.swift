import AppKit
import Defaults
import Foundation

class ActionsEngine {
  static let shared = ActionsEngine()

  private let queue = DispatchQueue(label: "com.jason.FARClip.actions", qos: .userInitiated)
  private let scriptTimeout: TimeInterval = 5.0

  /// Evaluate all enabled actions against the given text.
  /// Returns the transformed text if a match was found, or nil if no action matched.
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
