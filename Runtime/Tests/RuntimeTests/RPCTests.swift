import Conversation
import Foundation
import Testing

@testable import PiRPC

@Test func protocolUsesOnlyLFAsDelimiter() throws {
  var reader = Records()
  let delta =
    #"{"type":"message_update","assistantMessageEvent":{"type":"text_delta","delta":"a"#
    + "\u{2028}π" + #""}}"#
  let input = Data((delta + "\n" + #"{"type":"agent_settled","aborted":true}"# + "\n").utf8)
  var events: [Event] = []
  for byte in input {
    events += try reader.feed(Data([byte]))
  }
  #expect(events == [.text("a\u{2028}π"), .settled(aborted: true)])
}

@Test func acknowledgementsDoNotEndWork() throws {
  var reader = Records()
  let records = """
    {"type":"response","command":"prompt","success":true,"data":{"disposition":"started"}}
    {"type":"message_update","assistantMessageEvent":{"type":"thinking_delta","delta":"private"}}
    {"type":"agent_end"}
    {"type":"response","command":"abort","success":true}
    {"type":"message_end","message":{"role":"assistant","stopReason":"error","errorMessage":"Quota"}}
    {"type":"agent_settled","aborted":false}
    {"type":"response","command":"prompt","success":false,"error":"Offline"}

    """
  #expect(
    try reader.feed(Data(records.utf8)) == [
      .providerError("Quota"), .settled(aborted: false), .rejected("Offline"),
    ])
}

@Test func malformedRecordFailsClosed() {
  var reader = Records()
  #expect(throws: (any Error).self) { try reader.feed(Data("{bad}\n".utf8)) }
}

@Test func resumeRequiresTheOriginalHistoryAndWorkingFolder() throws {
  let project = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: project) }
  let history = History(directory: project.appending(path: "history"), id: "one", resume: true)
  #expect(throws: History.Unavailable.self) { try history.arguments(for: project) }
  let file = history.directory.appending(path: "arbitrary.jsonl")
  for (id, cwd) in [("other", project.path), ("one", "/elsewhere")] {
    let header = try JSONEncoder().encode(["id": id, "cwd": cwd, "type": "session"])
    try (header + Data("\n{}\n".utf8)).write(to: file)
    #expect(throws: History.Unavailable.self) { try history.arguments(for: project) }
  }
}
