import Conversation
import Foundation

struct Records {
  private var pending = Data()
  private enum Invalid: Error { case record }

  mutating func feed(_ data: Data) throws -> [Event] {
    var events: [Event] = []
    // Pi frames records with byte LF. Unicode line separators are valid message content.
    for part in data.split(separator: 10, omittingEmptySubsequences: false).enumerated() {
      if part.offset > 0 && !pending.isEmpty {
        if let event = try decode(pending) { events.append(event) }
        pending.removeAll(keepingCapacity: true)
      }
      pending.append(part.element)
    }
    return events
  }

  private func decode(_ data: Data) throws -> Event? {
    typealias Object = [String: Any]
    guard let record = try JSONSerialization.jsonObject(with: data) as? Object,
      let type = record["type"] as? String
    else { throw Invalid.record }
    switch type {
    case "response":
      guard let success = record["success"] as? Bool else { throw Invalid.record }
      let command = record["command"] as? String
      if !success {
        let reason = record["error"] as? String ?? "Pi rejected the request."
        return command == "prompt" ? .rejected(reason) : .disconnected(reason)
      }
      if command == "prompt", (record["data"] as? Object)?["disposition"] as? String == "handled" {
        return .settled(aborted: false)
      }
    case "message_update":
      if let event = record["assistantMessageEvent"] as? Object,
        event["type"] as? String == "text_delta", let text = event["delta"] as? String
      {
        return .text(text)
      }
    case "message_end":
      if let message = record["message"] as? Object, message["role"] as? String == "assistant",
        message["stopReason"] as? String == "error"
      {
        return .providerError(message["errorMessage"] as? String ?? "Provider error.")
      }
    case "agent_settled":
      guard let aborted = record["aborted"] as? Bool else { throw Invalid.record }
      return .settled(aborted: aborted)
    default:
      break
    }
    return nil
  }
}
