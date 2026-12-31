import Conversation
import Foundation

extension Git {
  private func arguments(_ workspace: Workspace, layer: Change.Layer) throws -> [String] {
    switch layer {
    case .net:
      guard let base = workspace.base else { throw HostError("Review requires a starting commit.") }
      return [base]
    case .staged: return ["--cached", "HEAD"]
    case .unstaged: return []
    }
  }

  public func changes(_ workspace: Workspace, comparing: Comparison) throws -> [Change] {
    try validate(workspace)
    let layers: [Change.Layer] = comparing == .session ? [.net] : [.staged, .unstaged]
    var files: [Change] = []
    for layer in layers {
      let args = ["diff", "--no-ext-diff", "--no-textconv", "--name-status", "-z", "-M"]
      let names = try run(workspace.path, args + arguments(workspace, layer: layer) + ["--"])
      files += parse(names, layer: layer)
    }
    let extra = try run(workspace.path, ["ls-files", "--others", "--exclude-standard", "-z"])
    for name in extra.split(separator: "\0") {
      files.append(Change(path: String(name), kind: .untracked))
    }
    return files
  }

  private func parse(_ names: String, layer: Change.Layer) -> [Change] {
    var fields = names.split(separator: "\0").makeIterator()
    var files: [Change] = []
    while let code = fields.next(), let path = fields.next() {
      let kind = Change.Kind(rawValue: String(code.prefix(1))) ?? .modified
      if kind == .renamed, let new = fields.next() {
        files.append(Change(path: String(new), previous: String(path), kind: kind, layer: layer))
      } else {
        files.append(Change(path: String(path), kind: kind, layer: layer))
      }
    }
    return files
  }

  public func diff(_ workspace: Workspace, file: Change) throws -> String {
    try validate(workspace)
    let args = ["diff", "--no-ext-diff", "--no-textconv", "--no-color", "--unified=3", "-M"]
    let limit = 512 * 1024
    if file.kind == .untracked {
      let attributes = try FileManager.default.attributesOfItem(
        atPath: workspace.path + "/" + file.path)
      guard let type = attributes[.type] as? FileAttributeType,
        type == .typeRegular || type == .typeSymbolicLink
      else {
        throw HostError("Preview unavailable for this file type.")
      }
      return try run(
        workspace.path, args + ["--no-index", "--", "/dev/null", file.path], allow: [1],
        limit: limit)
    }
    let paths = [file.previous, file.path].compactMap { $0 }
    return try run(
      workspace.path, args + arguments(workspace, layer: file.layer) + ["--"] + paths, limit: limit)
  }
}
