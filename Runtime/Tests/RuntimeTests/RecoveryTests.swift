import Conversation
import Foundation
import LocalHost
import Testing

@Test func restartKeepsWorkspaceAndTranscriptWithoutReplayingInterruptedWork() throws {
  let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: folder) }
  let workspace = Workspace(
    project: "/repo", path: "/work", gitDirectory: "/repo/.git/worktrees/one", branch: "one",
    base: "abc", owned: true)
  var session = SessionRecord(id: "test", name: "One", workspace: workspace)
  var prefs = Preferences()
  prefs.setup = "make"
  do {
    let store = try SessionDatabase(directory: folder)
    try store.save(prefs, for: "/repo")
    try store.save(session)
    _ = session.conversation.send("Once")
    session.conversation.receive(.text("Part"))
    try store.save(session)
  }
  let reopened = try SessionDatabase(directory: folder)
  var restored = try #require(try reopened.sessions().first)
  restored.recover()
  #expect(restored.workspace.base == "abc")
  #expect(restored.workspace.path == "/work")
  #expect(restored.conversation.turns.map(\.reply) == ["Part"])
  guard case .failed = restored.conversation.turns.last?.outcome else {
    Issue.record("Interrupted work should be marked failed")
    return
  }
  #expect(restored.conversation.send("Next") == .prompt("Next"))
  #expect(try reopened.preferences(for: "/repo")?.setup == "make")
  #expect(try reopened.preferences(for: "/elsewhere") == nil)
  try reopened.delete(restored.id)
  #expect(try reopened.sessions().isEmpty)
}
