import Conversation
import CryptoKit
import Foundation
import LocalHost
import PiRPC

struct Launch {
  let environment = ProcessInfo.processInfo.environment

  var demoHome: String? {
    #if DEBUG
      environment["TINKER_DEMO_HOME"]
    #else
      nil
    #endif
  }

  var home: URL {
    if let path = environment["TINKER_HOME"] ?? demoHome { return URL(fileURLWithPath: path) }
    return FileManager.default.homeDirectoryForCurrentUser.appending(path: ".tinker")
  }

  func history(_ record: SessionRecord) -> History {
    History(
      directory: home.appending(path: "history").appending(path: record.id), id: record.id,
      resume: !record.conversation.turns.isEmpty)
  }

  func destination(project: String, name: String, id: String, root: String) throws -> String {
    let parent = (root as NSString).expandingTildeInPath
    guard parent.hasPrefix("/") else { throw HostError("Choose an absolute worktree folder.") }
    let key = SHA256.hash(data: Data(project.utf8)).prefix(5).map { String(format: "%02x", $0) }
      .joined()
    let directory = URL(fileURLWithPath: project).lastPathComponent + "-" + key
    return URL(fileURLWithPath: parent).appending(path: directory)
      .appending(path: Workspace.slug(name) + "-" + id.prefix(8)).path
  }

  var childEnvironment: [String: String] {
    var child = environment.filter { !$0.key.hasPrefix("GIT_") }
    child["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + (environment["PATH"] ?? "/usr/bin:/bin")
    if let home = demoHome {
      return ["HOME": home, "PI_CODING_AGENT_DIR": home + "/agent", "PATH": "/usr/bin:/bin"]
    }
    return child
  }

  func open(_ record: SessionRecord) throws -> PiSession {
    let executable = environment["TINKER_PI_EXECUTABLE"] ?? "/opt/homebrew/bin/pi"
    var extra: [String] = []
    #if DEBUG
      if let home = demoHome {
        let homeURL = URL(fileURLWithPath: home)
        let allowed = homeURL.deletingLastPathComponent().appending(path: "Demo Project")
        guard record.workspace.project == allowed.resolvingSymlinksInPath().path else {
          throw HostError("Use the temporary demo folder.")
        }
        try FileManager.default.createDirectory(at: homeURL, withIntermediateDirectories: true)
        let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
          .deletingLastPathComponent().appending(path: "Fixtures/demo.ts")
        extra = ["--offline", "--no-builtin-tools", "-e", fixture.path, "--model", "demo/fake"]
      }
    #endif
    return try PiSession(
      executable: URL(fileURLWithPath: executable),
      project: URL(fileURLWithPath: record.workspace.path),
      environment: childEnvironment, history: history(record), arguments: extra)
  }
}
