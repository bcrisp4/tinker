import Conversation
import Foundation

public actor Git: WorkspaceService {
  public init() {}

  public func inspect(_ path: String) throws -> Repository? {
    try checkFolder(path)
    guard try run(path, ["rev-parse", "--is-inside-work-tree"], allow: [128]) == "true" else {
      if FileManager.default.fileExists(atPath: path + "/.git") {
        throw HostError("Cannot read this Git repository.")
      }
      return nil
    }
    let root = try run(path, ["rev-parse", "--show-toplevel"])
    guard canonical(root) == path else { throw HostError("Choose the repository root: \(root)") }
    let refs = try run(
      path, ["for-each-ref", "--format=%(refname:short)%09%(symref)", "refs/heads", "refs/remotes"])
    let branches = refs.split(separator: "\n").filter { $0.hasSuffix("\t") }.map {
      String($0.dropLast())
    }
    let remote = try run(
      path, ["symbolic-ref", "-q", "--short", "refs/remotes/origin/HEAD"], allow: [1])
    let current = try branch(path)
    let preferred = [remote, "main", "master", current].compactMap { $0 }.first {
      branches.contains($0)
    }
    return Repository(
      path: path, branches: branches, preferred: preferred ?? branches.first ?? "",
      worktrees: try worktrees(path), dirty: try dirty(path, ignored: false))
  }

  public func attach(project: String, path: String) throws -> Workspace {
    try checkFolder(path)
    guard let repo = try inspect(project) else {
      guard project == path else { throw HostError("This project has no linked worktrees.") }
      return try Workspace(project: project, path: path, identity: identity(path))
    }
    guard repo.worktrees.contains(path) else {
      throw HostError("This worktree is no longer registered.")
    }
    return try snapshot(project, path, owned: false)
  }

  public func create(project: String, base: String, branch: String, destination: String) throws
    -> Workspace
  {
    guard let repo = try inspect(project), repo.branches.contains(base) else {
      throw HostError("Select an existing Git branch.")
    }
    guard !branch.hasPrefix("-"), !branch.isEmpty, !branch.contains("\0"),
      try run(project, ["check-ref-format", "--branch", branch]) == branch
    else {
      throw HostError("Choose a valid branch name.")
    }
    let commit = try run(
      project, ["rev-parse", "--verify", "--end-of-options", base + "^{commit}"])
    let url = URL(fileURLWithPath: destination, isDirectory: true)
    guard destination.hasPrefix("/"), !FileManager.default.fileExists(atPath: destination) else {
      throw HostError("Choose a new worktree path.")
    }
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let path = url.deletingLastPathComponent().resolvingSymlinksInPath().appending(
      path: url.lastPathComponent
    ).path
    guard !path.hasPrefix(project + "/") else {
      throw HostError("Choose a worktree folder outside this repository.")
    }
    try run(project, ["worktree", "add", "--no-track", "-b", branch, "--", path, commit])
    return try snapshot(project, path, owned: true, base: commit)
  }

  public func validate(_ workspace: Workspace) throws {
    let path = workspace.path
    try checkFolder(path)
    guard try identity(path) == workspace.identity else {
      throw HostError("Workspace replaced. Start a new session for this folder.")
    }
    guard let directory = workspace.gitDirectory else { return }
    guard try canonical(run(path, ["rev-parse", "--show-toplevel"])) == path,
      try run(path, ["rev-parse", "--absolute-git-dir"]) == directory,
      try branch(path) == workspace.branch
    else {
      throw HostError(
        "Workspace changed. Restore \(workspace.branch ?? "detached HEAD") at \(path) and try again."
      )
    }
  }

  public func remove(_ workspace: Workspace, deleteBranch: Bool) throws {
    try validate(workspace)
    if let message = workspace.removalBlocker(
      busy: false, shared: false, dirty: try dirty(workspace.path, ignored: true))
    {
      throw HostError(message)
    }
    guard let name = workspace.branch,
      try worktrees(workspace.project).dropFirst().contains(workspace.path)
    else { throw HostError("Cannot remove this worktree.") }
    if deleteBranch {
      guard
        try run(
          workspace.project, ["branch", "--merged", "HEAD", "--format=%(refname)", "--list", name])
          == "refs/heads/" + name
      else {
        throw HostError(
          "The branch has commits missing from the project checkout. Keep the branch.")
      }
    }
    try run(workspace.project, ["worktree", "remove", "--", workspace.path])
    if deleteBranch {
      do { try run(workspace.project, ["branch", "-d", "--", name]) } catch {
        throw HostError("Worktree removed. Git kept the branch: \(error.localizedDescription)")
      }
    }
  }

  private func identity(_ path: String) throws -> String {
    let attributes = try FileManager.default.attributesOfItem(atPath: path)
    guard let device = attributes[.systemNumber] as? NSNumber,
      let inode = attributes[.systemFileNumber] as? NSNumber
    else {
      throw HostError("Cannot verify the workspace identity.")
    }
    return "\(device):\(inode)"
  }

  private func canonical(_ path: String) -> String {
    URL(fileURLWithPath: path).resolvingSymlinksInPath().path
  }

  private func checkFolder(_ path: String) throws {
    var directory: ObjCBool = false
    guard path.hasPrefix("/"),
      FileManager.default.fileExists(atPath: path, isDirectory: &directory), directory.boolValue,
      URL(fileURLWithPath: path).resolvingSymlinksInPath().path == path
    else { throw HostError("Folder moved or missing. Restore it at \(path) and try again.") }
  }

  private func snapshot(_ project: String, _ path: String, owned: Bool, base: String? = nil) throws
    -> Workspace
  {
    let head = try run(path, ["rev-parse", "--verify", "--quiet", "HEAD"], allow: [1])
    return Workspace(
      project: project, path: path,
      gitDirectory: try run(path, ["rev-parse", "--absolute-git-dir"]),
      branch: try branch(path), base: base ?? (head.isEmpty ? nil : head), owned: owned,
      identity: try identity(path))
  }

  private func branch(_ path: String) throws -> String? {
    let ref = try run(path, ["symbolic-ref", "-q", "--short", "HEAD"], allow: [1])
    return ref.isEmpty ? nil : ref
  }

  private func worktrees(_ path: String) throws -> [String] {
    try run(path, ["worktree", "list", "--porcelain", "-z"]).split(separator: "\0")
      .filter { $0.hasPrefix("worktree ") }.map { canonical(String($0.dropFirst(9))) }
  }

  private func dirty(_ path: String, ignored: Bool) throws -> Bool {
    try !run(
      path,
      ["status", "--porcelain", "--untracked-files=normal", "--ignore-submodules=none"]
        + (ignored ? ["--ignored"] : [])
    ).isEmpty
  }

  @discardableResult
  func run(_ path: String, _ args: [String], allow: Set<Int32> = [], limit: Int = 16_777_216) throws
    -> String
  {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/git")
    task.arguments = ["--literal-pathspecs", "-C", path] + args
    var env = ProcessInfo.processInfo.environment.filter { !$0.key.hasPrefix("GIT_") }
    env["GIT_TERMINAL_PROMPT"] = "0"
    env["GIT_OPTIONAL_LOCKS"] = "0"
    task.environment = env
    task.standardInput = FileHandle.nullDevice
    let output = Pipe()
    task.standardOutput = output
    // Never mix diagnostics with NUL-delimited filenames or block on a full stderr pipe.
    guard let errors = tmpfile() else { throw HostError("Cannot capture Git diagnostics.") }
    defer { fclose(errors) }
    let log = FileHandle(fileDescriptor: fileno(errors), closeOnDealloc: false)
    task.standardError = log
    try task.run()
    var data = Data()
    while data.count <= limit,
      let block = try output.fileHandleForReading.read(upToCount: limit + 1 - data.count),
      !block.isEmpty
    { data.append(block) }
    if data.count > limit {
      task.terminate()
      throw HostError("Git output exceeds the preview limit. Open the worktree in your editor.")
    }
    task.waitUntilExit()
    guard task.terminationStatus == 0 || allow.contains(task.terminationStatus) else {
      try log.seek(toOffset: 0)
      let message = String(decoding: try log.read(upToCount: 4096) ?? Data(), as: UTF8.self)
      throw HostError(
        message.isEmpty ? "Git exited with status \(task.terminationStatus)." : message)
    }
    guard var value = String(data: data, encoding: .utf8) else {
      throw HostError("Git returned non-UTF-8 data.")
    }
    if value.last == "\n" { value.removeLast() }
    return value
  }
}
