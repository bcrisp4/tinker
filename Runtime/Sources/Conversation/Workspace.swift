public struct Repository: Sendable {
  public let path: String
  public let branches: [String]
  public let preferred: String
  public let worktrees: [String]
  public let dirty: Bool

  public init(path: String, branches: [String], preferred: String, worktrees: [String], dirty: Bool)
  {
    self.path = path
    self.branches = branches
    self.preferred = preferred
    self.worktrees = worktrees
    self.dirty = dirty
  }
}

public struct Workspace: Codable, Sendable {
  public let project: String
  public let path: String
  public let gitDirectory: String?
  public let branch: String?
  public let base: String?
  public let owned: Bool
  public let identity: String?

  public init(
    project: String, path: String, gitDirectory: String? = nil, branch: String? = nil,
    base: String? = nil, owned: Bool = false, identity: String? = nil
  ) {
    self.project = project
    self.path = path
    self.gitDirectory = gitDirectory
    self.branch = branch
    self.base = base
    self.owned = owned
    self.identity = identity
  }

  public static func slug(_ name: String) -> String {
    let words = name.lowercased().split { !$0.isLetter && !$0.isNumber }
    var result = ""
    for character in words.joined(separator: "-").prefix(64) {
      guard result.utf8.count + character.utf8.count <= 160 else { break }
      result.append(character)
    }
    if result.last == "-" { result.removeLast() }
    return result.isEmpty ? "chat" : result
  }

  public func removalBlocker(busy: Bool, shared: Bool, dirty: Bool) -> String? {
    if !owned { return "Only worktrees created by Tinker can be removed." }
    if busy || shared { return "Another session or running task uses this worktree." }
    if dirty { return "Keep the worktree. It contains changes, untracked or ignored files." }
    return nil
  }
}

public struct Preferences: Codable, Sendable {
  public var root = ""
  public var prefix = "tinker/"
  public var setup = ""
  public init() {}
}

public struct SessionRecord: Identifiable, Codable, Sendable {
  public let id: String
  public var name: String
  public let workspace: Workspace
  public var conversation = Conversation()
  public var archived = false
  public var removed = false
  public var setup: String?
  public var setupLog = ""

  public init(id: String, name: String, workspace: Workspace, setup: String? = nil) {
    self.id = id
    self.name = name
    self.workspace = workspace
    self.setup = setup
  }

  public mutating func recover() {
    conversation.recover()
  }
}

public enum Comparison: String, CaseIterable, Sendable {
  case session = "Session"
  case working = "Working"
}

public struct Change: Identifiable, Sendable {
  public enum Kind: String, Sendable {
    case added = "A"
    case modified = "M"
    case deleted = "D"
    case renamed = "R"
    case untracked = "?"
    case conflict = "U"
    case type = "T"
  }
  public let path: String
  public let previous: String?
  public let kind: Kind
  public enum Layer: String, Sendable {
    case net = ""
    case staged = "Staged"
    case unstaged = "Unstaged"
  }
  public let layer: Layer
  public var id: String { layer.rawValue + kind.rawValue + path }
  public init(path: String, previous: String? = nil, kind: Kind, layer: Layer = .net) {
    self.layer = layer
    self.path = path
    self.previous = previous
    self.kind = kind
  }
}

public protocol WorkspaceService: Sendable {
  func inspect(_ path: String) async throws -> Repository?
  func attach(project: String, path: String) async throws -> Workspace
  func create(project: String, base: String, branch: String, destination: String) async throws
    -> Workspace
  func validate(_ workspace: Workspace) async throws
  func changes(_ workspace: Workspace, comparing: Comparison) async throws -> [Change]
  func diff(_ workspace: Workspace, file: Change) async throws -> String
  func remove(_ workspace: Workspace, deleteBranch: Bool) async throws
}

public protocol SessionStore {
  func sessions() throws -> [SessionRecord]
  func save(_ record: SessionRecord) throws
  func delete(_ id: String) throws
  func preferences(for project: String) throws -> Preferences?
  func save(_ settings: Preferences, for project: String) throws
}
