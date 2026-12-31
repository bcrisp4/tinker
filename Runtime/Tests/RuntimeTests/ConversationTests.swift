import Conversation
import Testing

@Test func stopRequiresConfirmation() {
  var chat = Conversation()
  #expect(chat.send("First") == .prompt("First"))
  chat.receive(.text("Part"))
  chat.receive(.text("ial"))
  #expect(chat.stop() == .abort)
  #expect(chat.stop() == nil)
  #expect(chat.send("Too soon") == nil)
  #expect(chat.turns.first?.reply == "Partial")
  chat.receive(.settled(aborted: true))
  chat.receive(.text("stale"))
  #expect(chat.turns.first?.outcome == .stopped)
  #expect(chat.turns.first?.reply == "Partial")
  #expect(chat.send("Second") == .prompt("Second"))
  chat.receive(.text("OK"))
  chat.receive(.settled(aborted: false))
  #expect(chat.turns.map(\.reply) == ["Partial", "OK"])
  #expect(chat.phase == .ready)
}

@Test func completionRacingStopDoesNotClaimCancellation() {
  var chat = Conversation()
  _ = chat.send("First")
  _ = chat.stop()
  chat.receive(.settled(aborted: false))
  #expect(chat.turns.first?.outcome == .complete)
}

@Test func disconnectRequiresFreshSession() {
  var chat = Conversation()
  _ = chat.send("First")
  chat.receive(.disconnected("Pi quit"))
  chat.receive(.settled(aborted: false))
  #expect(chat.phase == .disconnected("Pi quit"))
  #expect(chat.send("Second") == nil)
}

@Test func providerFailureAndRejectionAllowAnotherPrompt() {
  var chat = Conversation()
  _ = chat.send("First")
  chat.receive(.providerError("Quota exceeded"))
  #expect(chat.send("Too soon") == nil)
  chat.receive(.settled(aborted: false))
  #expect(chat.turns.first?.outcome == .failed("Quota exceeded"))
  #expect(chat.send("Second") == .prompt("Second"))
  chat.receive(.rejected("Not signed in"))
  #expect(chat.turns.last?.outcome == .failed("Not signed in"))
  #expect(chat.phase == .ready)
}

@Test func lostRunIsNeverPresentedAsStillActive() {
  var chat = Conversation()
  _ = chat.send("Change the file once")
  chat.receive(.text("Starting"))
  chat.receive(.disconnected("Connection lost"))
  #expect(chat.turns.first?.outcome == .failed("Connection lost"))
  #expect(chat.turns.first?.reply == "Starting")
}
