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
