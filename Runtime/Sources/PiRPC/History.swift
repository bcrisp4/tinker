import Foundation

public struct History: Sendable {
  public let directory: URL
  public let id: String
  public let resume: Bool

  public init(directory: URL, id: String, resume: Bool) {
    self.directory = directory
    self.id = id
    self.resume = resume
  }

  struct Unavailable: LocalizedError {
    var errorDescription: String? {
      "Pi history missing or mismatched. Restore the original history or start a new session."
    }
  }

  // Pi's --session-id silently starts over when the history is missing. Resume by exact file.
  func arguments(for project: URL) throws -> [String] {
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let files = try FileManager.default.contentsOfDirectory(
      at: directory, includingPropertiesForKeys: nil
    )
    .filter { $0.pathExtension == "jsonl" }
    let args = ["--session-dir", directory.path]
    if !resume && files.isEmpty { return args + ["--session-id", id] }
    guard files.count == 1, let file = files.first else { throw Unavailable() }
    let handle = try FileHandle(forReadingFrom: file)
    defer { try? handle.close() }
    guard let data = try handle.read(upToCount: 65536), let end = data.firstIndex(of: 10),
      let header = try JSONSerialization.jsonObject(with: data.prefix(upTo: end)) as? [String: Any],
      header["type"] as? String == "session", header["id"] as? String == id,
      let cwd = header["cwd"] as? String,
      URL(fileURLWithPath: cwd).resolvingSymlinksInPath().path
        == project.resolvingSymlinksInPath().path,
      !resume || data.count > end + 1
    else { throw Unavailable() }
    return args + ["--session", file.path]
  }
}
