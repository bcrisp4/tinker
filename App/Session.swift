import Conversation
import Foundation
import LocalHost
import PiRPC

@MainActor @Observable
final class Session: Identifiable {
  nonisolated let id: String
  private(set) var record: SessionRecord
  var workspace: Workspace { record.workspace }
  var conversation: Conversation { record.conversation }
  var demoHome: String? { launch.demoHome }
  var draft = ""
  private(set) var error: String?
  private(set) var preparing = false
  private(set) var revision = 0
  var busy: Bool { preparing || conversation.busy }
  let git: any WorkspaceService
  private let store: any SessionStore
  private let launch: Launch
  private var connection: PiSession?
  private var reader: Task<Void, Never>?
  private var setupProcess: Process?

  init(_ record: SessionRecord, git: any WorkspaceService, store: any SessionStore, launch: Launch)
  {
    self.id = record.id
    self.record = record
    self.git = git
    self.store = store
    self.launch = launch
  }

  func prepare(submit: Bool = false) {
    guard !busy, !record.archived, !record.removed else { return }
    preparing = true
    error = nil
    Task {
      defer { preparing = false }
      do {
        try await git.validate(workspace)
        if let command = record.setup {
          try await setup(command)
          record.setup = nil
          try store.save(record)
          try await git.validate(workspace)
        }
        try connect()
        if submit { try dispatch() }
      } catch { self.error = error.localizedDescription }
      if !conversation.busy { revision += 1 }
    }
  }

  private func setup(_ command: String) async throws {
    let process = Process()
    let output = Pipe()
    process.executableURL = URL(fileURLWithPath: "/bin/zsh")
    process.arguments = ["-c", command]
    process.currentDirectoryURL = URL(fileURLWithPath: workspace.path)
    process.environment = launch.childEnvironment
    process.standardInput = FileHandle.nullDevice
    process.standardOutput = output
    process.standardError = output
    record.setupLog = ""
    try process.run()
    setupProcess = process
    defer { setupProcess = nil }
    let result = await Task.detached {
      var text = Data()
      let handle = output.fileHandleForReading
      while true {
        let chunk = handle.availableData
        if chunk.isEmpty { break }
        text.append(chunk)
        text = Data(text.suffix(65536))
      }
      process.waitUntilExit()
      return (String(decoding: text, as: UTF8.self), process.terminationStatus)
    }.value
    record.setupLog = result.0
    try store.save(record)
    guard result.1 == 0 else {
      throw HostError("Setup failed (exit \(result.1)). Review the output before retrying.")
    }
  }

  private func connect() throws {
    guard connection == nil else { return }
    record.recover()
    let pi = try launch.open(record)
    connection = pi
    reader = Task { [weak self, events = pi.events] in
      for await event in events {
        guard !Task.isCancelled, let self else { return }
        record.conversation.receive(event)
        if !conversation.busy {
          revision += 1
          do { try store.save(record) } catch { self.error = error.localizedDescription }
        }
        if case .disconnected = event {
          connection = nil
          break
        }
      }
    }
  }

  func send() {
    guard !busy, record.setup == nil, !record.archived, !record.removed, error == nil,
      draft.contains(where: { !$0.isWhitespace })
    else { return }
    prepare(submit: true)
  }

  private func dispatch() throws {
    var next = record
    guard let command = next.conversation.send(draft) else { return }
    // A crash between saving intent and dispatch must never cause an automatic retry.
    try store.save(next)
    record = next
    draft = ""
    connection?.send(command)
  }

  func rename(_ title: String) throws {
    let value = title.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty else { return }
    var next = record
    next.name = value
    try store.save(next)
    record = next
  }

  func stop() {
    if let command = record.conversation.stop() { connection?.send(command) }
    if let setupProcess, setupProcess.isRunning { setupProcess.terminate() }
  }

  func close() {
    reader?.cancel()
    reader = nil
    if busy { stop() }
    connection?.close()
    connection = nil
    if conversation.busy {
      record.recover()
      do { try store.save(record) } catch { self.error = error.localizedDescription }
    }
  }

  func archive(_ archived: Bool, removed: Bool = false) throws {
    var next = record
    next.archived = archived
    next.removed = next.removed || removed
    try store.save(next)
    record = next
  }
}
