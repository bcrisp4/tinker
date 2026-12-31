import Conversation
import Foundation
import LocalHost
import Testing

private struct Fixture {
  let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appending(
    path: UUID().uuidString)
  var project: String { root.appending(path: "My Repo").path }
  var other: String { root.appending(path: "Other").path }

  init() throws {
    try FileManager.default.createDirectory(atPath: project, withIntermediateDirectories: true)
    try run(project, "init", "-q", "-b", "main")
    try write("Seed\n")
    try run(project, "add", ".")
    try run(project, "commit", "-qm", "Seed")
  }

  func write(_ text: String, _ path: String? = nil, _ name: String = "one") throws {
    try text.write(toFile: (path ?? project) + "/" + name, atomically: true, encoding: .utf8)
  }

  func run(_ path: String, _ args: String...) throws {
    let git = Process()
    git.executableURL = URL(fileURLWithPath: "/usr/bin/git")
    git.environment = [
      "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1", "PATH": "/usr/bin:/bin",
    ]
    git.arguments =
      ["-C", path, "-c", "user.name=Tester", "-c", "user.email=test@example.invalid"] + args
    try git.run()
    git.waitUntilExit()
    try #require(git.terminationStatus == 0)
  }
}

@Test func worktreeReviewUsesPinnedBaseAndDoesNotTouchIndex() async throws {
  let f = try Fixture()
  defer { try? FileManager.default.removeItem(at: f.root) }
  let git = Git()
  try f.run(f.project, "checkout", "-qb", "topic")
  try f.run(f.project, "update-ref", "refs/remotes/origin/main", "HEAD")
  try f.run(f.project, "symbolic-ref", "refs/remotes/origin/HEAD", "refs/remotes/origin/main")
  try f.write("Private\n")
  let repo = try #require(try await git.inspect(f.project))
  #expect(repo.dirty)
  #expect(repo.preferred == "origin/main")
  let tree = try await git.create(
    project: f.project, base: repo.preferred, branch: "tinker/test", destination: f.other)
  #expect(try String(contentsOfFile: f.other + "/one", encoding: .utf8) == "Seed\n")
  try f.write("Committed\n", f.other)
  try f.run(f.other, "commit", "-qam", "Change")
  try f.write("Staged\n", f.other, "two")
  try f.run(f.other, "add", "two")
  try f.write("Working\n", f.other, "two")
  try f.write("New\n", f.other, "-file\twith\nlines")
  let session = try await git.changes(tree, comparing: .session)
  #expect(Set(session.map(\.path)) == ["one", "two", "-file\twith\nlines"])
  let working = try await git.changes(tree, comparing: .working)
  #expect(Set(working.map(\.path)) == ["two", "-file\twith\nlines"])
  for (path, addition) in [
    ("one", "+Committed"), ("two", "+Working"), ("-file\twith\nlines", "+New"),
  ] {
    let file = try #require(session.first { $0.path == path })
    #expect(try await git.diff(tree, file: file).contains(addition))
  }
  try f.run(f.other, "restore", "two")
  #expect(try String(contentsOfFile: f.other + "/two", encoding: .utf8) == "Staged\n")
  #expect(try String(contentsOfFile: f.project + "/one", encoding: .utf8) == "Private\n")
}

@Test func removalProtectsBorrowedDirtyIgnoredAndUnmergedWork() async throws {
  let f = try Fixture()
  defer { try? FileManager.default.removeItem(at: f.root) }
  let git = Git()
  let tree = try await git.create(
    project: f.project, base: "main", branch: "owned", destination: f.other)
  let borrowed = try await git.attach(project: f.project, path: f.other)
  await #expect(throws: HostError.self) { try await git.remove(borrowed, deleteBranch: false) }
  try f.write("secret\n", f.other, ".gitignore")
  try f.run(f.other, "add", ".gitignore")
  await #expect(throws: HostError.self) { try await git.remove(tree, deleteBranch: false) }
  try f.run(f.other, "commit", "-qm", "Unmerged")
  await #expect(throws: HostError.self) { try await git.remove(tree, deleteBranch: true) }
  try f.write("Only copy", f.other, "secret")
  await #expect(throws: HostError.self) { try await git.remove(tree, deleteBranch: false) }
  #expect(try String(contentsOfFile: f.other + "/secret", encoding: .utf8) == "Only copy")
  try FileManager.default.removeItem(atPath: f.other + "/secret")
  try await git.remove(tree, deleteBranch: false)
  #expect(!FileManager.default.fileExists(atPath: f.other))
  try f.run(f.project, "rev-parse", "--verify", "refs/heads/owned")
  await #expect(throws: HostError.self) { try await git.validate(tree) }
}

@Test func driftAndInvalidBranchCannotRedirectWork() async throws {
  let f = try Fixture()
  defer { try? FileManager.default.removeItem(at: f.root) }
  let git = Git()
  await #expect(throws: HostError.self) {
    try await git.create(project: f.project, base: "main", branch: "../oops", destination: f.other)
  }
  let tree = try await git.create(
    project: f.project, base: "main", branch: "owned", destination: f.other)
  try f.run(f.other, "switch", "-qc", "different")
  await #expect(throws: HostError.self) { try await git.validate(tree) }
  await #expect(throws: HostError.self) { try await git.remove(tree, deleteBranch: false) }
  try f.run(f.other, "switch", "-q", "owned")
  try await git.remove(tree, deleteBranch: true)
  #expect(try await git.inspect(f.project)?.branches == ["different", "main"])
}

@Test func replacedCheckoutDoesNotInheritRemovalRights() async throws {
  let f = try Fixture()
  defer { try? FileManager.default.removeItem(at: f.root) }
  let git = Git()
  let owned = try await git.create(
    project: f.project, base: "main", branch: "one", destination: f.other)
  try f.run(f.project, "worktree", "remove", f.other)
  try f.run(f.project, "worktree", "add", "-q", f.other, "one")
  await #expect(throws: HostError.self) { try await git.remove(owned, deleteBranch: false) }
  #expect(FileManager.default.fileExists(atPath: f.other + "/one"))
}

@Test func workingReviewDoesNotHideStagedChangesUndoneOnDisk() async throws {
  let f = try Fixture()
  defer { try? FileManager.default.removeItem(at: f.root) }
  let git = Git()
  let tree = try await git.attach(project: f.project, path: f.project)
  try f.write("Staged only\n")
  try f.run(f.project, "add", "one")
  try f.write("Seed\n")
  let files = try await git.changes(tree, comparing: .working)
  var patches: [String] = []
  for file in files { patches.append(try await git.diff(tree, file: file)) }
  #expect(patches.contains { $0.contains("+Staged only") })
  #expect(patches.contains { $0.contains("-Staged only") })
}

@Test func reviewKeepsRenameSourceAndDoesNotRenderBinaryBytes() async throws {
  let f = try Fixture()
  defer { try? FileManager.default.removeItem(at: f.root) }
  let git = Git()
  let tree = try await git.attach(project: f.project, path: f.project)
  try f.run(f.project, "mv", "one", "new name")
  try Data([0, 1, 2, 255]).write(to: URL(fileURLWithPath: f.project + "/blob"))
  let files = try await git.changes(tree, comparing: .session)
  let rename = try #require(files.first(where: { $0.path == "new name" }))
  #expect(rename.previous == "one")
  #expect(try await git.diff(tree, file: rename).contains("rename from one"))
  let binary = try #require(files.first(where: { $0.path == "blob" }))
  #expect(try await git.diff(tree, file: binary).contains("Binary files"))
}
