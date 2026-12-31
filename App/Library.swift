import Conversation
import Foundation
import LocalHost

@MainActor @Observable
final class Library {
  let launch = Launch()
  let git: any WorkspaceService = Git()
  private var store: (any SessionStore)?
  var sessions: [Session] = []
  var selected: Session?
  var path = ""
  var draft = ""
  var repository: Repository?
  var choice = ""
  var base = ""
  var branch = ""
  var preferences = Preferences()
  var defaults = Preferences()
  var error: String?
  var fatalError: String?
  var creating = false
  var inspecting = false
  var managing = false
  var showArchived = false
  private(set) var project = ""

  var sessionsInUse: Bool { creating || managing || sessions.contains { $0.busy } }
  var newTree: Bool { repository != nil && choice.isEmpty }
  var projects: [String] { Set(sessions.map { $0.workspace.project }).sorted() }
  var title: String { SessionNaming.title(draft) }
  var proposedBranch: String {
    SessionNaming.branch(
      title: title, prefix: preferences.prefix, existing: repository?.branches ?? [])
  }

  init() {
    do {
      let db = try SessionDatabase(directory: launch.home)
      store = db
      defaults.root = launch.home.appending(path: "worktrees").path
      if let saved = try db.preferences(for: "*") { defaults = saved }
      for var item in try db.sessions() {
        guard UUID(uuidString: item.id) != nil else {
          throw HostError("Invalid session identifier in database.")
        }
        item.recover()
        sessions.append(Session(item, git: git, store: db, launch: launch))
      }
      selected = sessions.first { !$0.record.archived }
      if let home = launch.demoHome, launch.environment["TINKER_PREFILL"] == "1" {
        path =
          URL(fileURLWithPath: home).deletingLastPathComponent().appending(path: "Demo Project")
          .path
      }
    } catch { fatalError = error.localizedDescription }
  }

  func inspect() async {
    let raw = path
    error = nil
    project = ""
    repository = nil
    choice = ""
    branch = ""
    base = ""
    preferences = defaults
    inspecting = false
    guard !raw.isEmpty else { return }
    let expanded = (raw as NSString).expandingTildeInPath
    var directory: ObjCBool = false
    guard expanded.hasPrefix("/"),
      FileManager.default.fileExists(atPath: expanded, isDirectory: &directory), directory.boolValue
    else {
      error = "Choose an existing folder."
      return
    }
    let folder = URL(fileURLWithPath: expanded, isDirectory: true).resolvingSymlinksInPath().path
    if let home = launch.demoHome,
      folder
        != URL(fileURLWithPath: home).deletingLastPathComponent().appending(path: "Demo Project")
        .resolvingSymlinksInPath().path
    {
      error = "Use the temporary demo folder."
      return
    }
    inspecting = true
    defer { if raw == path { inspecting = false } }
    do {
      let repo = try await git.inspect(folder)
      guard raw == path, !Task.isCancelled else { return }
      project = folder
      repository = repo
      base = repo?.preferred ?? ""
      if base.isEmpty { choice = folder }
      preferences = try store?.preferences(for: project) ?? defaults
    } catch { if raw == path { self.error = error.localizedDescription } }
  }

  func create() {
    guard !creating, !inspecting, let store, draft.contains(where: { !$0.isWhitespace }) else {
      return
    }
    guard !project.isEmpty,
      project
        == URL(fileURLWithPath: (path as NSString).expandingTildeInPath).resolvingSymlinksInPath()
        .path
    else {
      if error == nil { error = "Choose an existing folder." }
      return
    }
    let id = UUID().uuidString.lowercased()
    let prompt = draft
    let title = self.title
    let branch = branch.isEmpty ? proposedBranch : branch
    let setup = newTree && !preferences.setup.isEmpty ? preferences.setup : nil
    creating = true
    error = nil
    Task {
      defer { creating = false }
      do {
        let workspace: Workspace
        if newTree {
          let path = try launch.destination(
            project: project, name: title, id: id, root: preferences.root)
          workspace = try await git.create(
            project: project, base: base, branch: branch, destination: path)
        } else {
          workspace = try await git.attach(project: project, path: choice)
        }
        let record = SessionRecord(id: id, name: title, workspace: workspace, setup: setup)
        do { try store.save(record) } catch {
          throw HostError(
            "Could not save session. Files retained at \(workspace.path). \(error.localizedDescription)"
          )
        }
        let session = Session(record, git: git, store: store, launch: launch)
        sessions.insert(session, at: 0)
        selected = session
        showArchived = false
        draft = ""
        session.draft = prompt
        session.prepare(submit: true)
        let saved = try store.preferences(for: project)
        if newTree,
          preferences.root != defaults.root || preferences.prefix != defaults.prefix
            || !preferences.setup.isEmpty || saved != nil
        {
          try store.save(preferences, for: project)
        }
      } catch { self.error = error.localizedDescription }
    }
  }

  func saveDefaults(_ settings: Preferences) throws {
    try store?.save(settings, for: "*")
    defaults = settings
    if try store?.preferences(for: project) == nil {
      preferences = defaults
    }
  }

  func new(_ project: String = "") {
    selected = nil
    draft = ""
    choose(project)
  }

  func choose(_ project: String) {
    if path == project, !self.project.isEmpty { return }
    self.project = ""
    path = project
    error = nil
  }

  func restore(_ session: Session) throws {
    try session.archive(false)
    selected = session
    showArchived = false
  }

  func finish(_ session: Session, delete: Bool, remove: Bool, branch: Bool) async throws {
    guard !session.busy, !managing, let store else {
      throw HostError("Stop the running task first.")
    }
    managing = true
    defer { managing = false }
    let workspace = session.workspace
    if remove {
      let shared = sessions.contains {
        $0.id != session.id && $0.workspace.path == workspace.path && !$0.record.removed
      }
      if let reason = workspace.removalBlocker(busy: session.busy, shared: shared, dirty: false) {
        throw HostError(reason)
      }
    }
    session.close()
    if remove { try await git.remove(workspace, deleteBranch: branch) }
    if delete {
      let history = launch.history(session.record).directory
      if FileManager.default.fileExists(atPath: history.path) {
        try FileManager.default.removeItem(at: history)
      }
      try store.delete(session.id)
      sessions.removeAll { $0.id == session.id }
    } else {
      try session.archive(true, removed: remove)
    }
    new(workspace.project)
  }
}
