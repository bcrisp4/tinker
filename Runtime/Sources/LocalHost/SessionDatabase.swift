import Conversation
import Foundation
import SQLite3

public struct HostError: LocalizedError {
  public let errorDescription: String?
  public init(_ description: String) { errorDescription = description }
}

public final class SessionDatabase: SessionStore {
  private let db: OpaquePointer

  public init(directory: URL) throws {
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700])
    var handle: OpaquePointer?
    guard sqlite3_open(directory.appending(path: "sessions.sqlite").path, &handle) == SQLITE_OK,
      let handle
    else {
      sqlite3_close(handle)
      throw HostError("Cannot open Tinker's session database.")
    }
    db = handle
    try execute("CREATE TABLE IF NOT EXISTS sessions (id TEXT PRIMARY KEY, data BLOB NOT NULL)")
    try execute("CREATE TABLE IF NOT EXISTS preferences (id TEXT PRIMARY KEY, data BLOB NOT NULL)")
  }

  deinit { sqlite3_close(db) }

  public func sessions() throws -> [SessionRecord] {
    try read("SELECT data FROM sessions ORDER BY rowid DESC")
  }

  public func save(_ record: SessionRecord) throws {
    try execute(
      "INSERT INTO sessions VALUES (?,?) ON CONFLICT(id) DO UPDATE SET data=excluded.data",
      key: record.id, value: JSONEncoder().encode(record))
  }

  public func delete(_ id: String) throws {
    try execute("DELETE FROM sessions WHERE id=?", key: id)
  }

  public func preferences(for project: String) throws -> Preferences? {
    try read("SELECT data FROM preferences WHERE id=?", key: project).first
  }

  public func save(_ settings: Preferences, for project: String) throws {
    try execute(
      "INSERT OR REPLACE INTO preferences VALUES (?,?)", key: project,
      value: JSONEncoder().encode(settings))
  }

  private var failure: HostError {
    HostError("Session database: " + String(cString: sqlite3_errmsg(db)))
  }

  private func execute(
    _ sql: String, key: String? = nil, value: Data? = nil,
    row: ((Data) throws -> Void)? = nil
  ) throws {
    var statement: OpaquePointer?
    guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { throw failure }
    defer { sqlite3_finalize(statement) }
    let copy = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    if let key, sqlite3_bind_text(statement, 1, key, -1, copy) != SQLITE_OK { throw failure }
    if let value {
      let status = value.withUnsafeBytes {
        sqlite3_bind_blob(statement, 2, $0.baseAddress, Int32($0.count), copy)
      }
      guard status == SQLITE_OK else { throw failure }
    }
    var status = sqlite3_step(statement)
    while status == SQLITE_ROW {
      let data = Data(
        bytes: sqlite3_column_blob(statement, 0), count: Int(sqlite3_column_bytes(statement, 0)))
      try row?(data)
      status = sqlite3_step(statement)
    }
    guard status == SQLITE_DONE else { throw failure }
  }

  private func read<T: Decodable>(_ sql: String, key: String? = nil) throws -> [T] {
    var results: [T] = []
    try execute(sql, key: key) { results.append(try JSONDecoder().decode(T.self, from: $0)) }
    return results
  }
}
