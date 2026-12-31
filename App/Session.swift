import Conversation
import Foundation
import PiRPC

@MainActor @Observable
final class Session {
  var path = "" { didSet { error = nil } }
  var draft = ""
  private(set) var error: String?
  private(set) var project: URL?
  private(set) var conversation = Conversation()
  private var connection: PiSession?
  private var reader: Task<Void, Never>?
  private let environment = ProcessInfo.processInfo.environment

  var demoHome: String? {
    #if DEBUG
      environment["TINKER_DEMO_HOME"]
    #else
      nil
    #endif
  }

  func start() {
    guard project == nil else { return }
    let expanded = (path as NSString).expandingTildeInPath
    var directory: ObjCBool = false
    guard expanded.hasPrefix("/"),
      FileManager.default.fileExists(atPath: expanded, isDirectory: &directory),
      directory.boolValue
    else {
      error = "Choose an existing folder."
      return
    }
    let folder = URL(fileURLWithPath: expanded, isDirectory: true).resolvingSymlinksInPath()
    let executable = environment["TINKER_PI_EXECUTABLE"] ?? "/opt/homebrew/bin/pi"
    var child = environment
    child["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + (environment["PATH"] ?? "/usr/bin:/bin")
    var extra: [String] = []
    do {
      #if DEBUG
        if let home = demoHome {
          let homeURL = URL(fileURLWithPath: home, isDirectory: true)
          let allowed = homeURL.deletingLastPathComponent().appending(path: "Demo Project")
          guard folder.path == allowed.resolvingSymlinksInPath().path else {
            error = "Use the temporary demo folder."
            return
          }
          try FileManager.default.createDirectory(at: homeURL, withIntermediateDirectories: true)
          child = ["HOME": home, "PI_CODING_AGENT_DIR": home + "/agent", "PATH": "/usr/bin:/bin"]
          let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent()
            .appending(path: "Fixtures/demo.ts")
          extra = ["--offline", "--no-builtin-tools", "-e", fixture.path, "--model", "demo/fake"]
        }
      #endif
      let pi = try PiSession(
        executable: URL(fileURLWithPath: executable), project: folder, environment: child,
        arguments: extra)
      connection = pi
      project = folder
      error = nil
      reader = Task { [weak self, events = pi.events] in
        for await event in events {
          guard !Task.isCancelled, let self else { return }
          conversation.receive(event)
          if case .disconnected = event {
            connection = nil
            break
          }
        }
      }
    } catch {
      self.error =
        "Could not start Pi at \(executable). Check the executable and folder permissions."
    }
  }

  func send() {
    guard let command = conversation.send(draft) else { return }
    draft = ""
    connection?.send(command)
  }

  func stop() {
    if let command = conversation.stop() { connection?.send(command) }
  }

  func end() {
    reader?.cancel()
    connection = nil
    reader = nil
    project = nil
    draft = ""
    conversation = Conversation()
  }
}
