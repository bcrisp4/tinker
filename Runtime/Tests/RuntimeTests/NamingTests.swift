import Conversation
import Testing

@Test func punctuationOnlyMessagesStillProduceUsableGitNames() {
  let slug = Workspace.slug("???")
  #expect(!slug.isEmpty)
  #expect(!slug.hasPrefix("-"))
}

@Test func generatedNamesFitInASingleGitPathComponent() {
  let slug = Workspace.slug(String(repeating: "𠮷", count: 100))
  #expect(!slug.isEmpty)
  #expect((slug + "-12345678").utf8.count <= 255)
}

@Test func firstMessageBecomesReadableTitleAndDistinctBranch() {
  let title = SessionNaming.title(
    "  Could you please fix   the LOGIN dialog?\nHere's the error log.")
  #expect(title == "Fix the LOGIN dialog")
  let branch = SessionNaming.branch(
    title: title, prefix: "work/",
    existing: ["work/fix-the-login-dialog", "work/fix-the-login-dialog-2"])
  #expect(branch == "work/fix-the-login-dialog-3")
}

@Test func regenerationFollowsTheMostRecentTopicAndCanOfferAnAlternative() {
  var conversation = Conversation()
  _ = conversation.send("Improve keyboard navigation")
  let alternative = SessionNaming.suggestion(
    for: conversation, current: "Improve keyboard navigation")
  #expect(!alternative.isEmpty && alternative != "Improve keyboard navigation")
  conversation.receive(.settled(aborted: false))
  _ = conversation.send("Now update the release notes.")
  #expect(
    SessionNaming.suggestion(for: conversation, current: alternative) == "Update the release notes")
}

@Test func generatedTitleOmitsLinksAndAssignmentValues() {
  let name = SessionNaming.title("Check https://example.org/?q=sensitive with TOKEN=hunter2")
  #expect(!name.contains("sensitive"))
  #expect(!name.contains("hunter2"))
}
