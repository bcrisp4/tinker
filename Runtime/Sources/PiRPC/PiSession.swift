import Conversation
import Foundation

public final class PiSession {
  public let events: AsyncStream<Event>
  private let process = Process()
  private let writer = DispatchQueue(label: "io.thecrisp.pi.input")
  private let input: FileHandle
  private let sink: AsyncStream<Event>.Continuation

  public init(
    executable: URL, project: URL, environment: [String: String], history: History,
    arguments: [String] = []
  ) throws {
    let stdin = Pipe()
    let stdout = Pipe()
    input = stdin.fileHandleForWriting
    (events, sink) = AsyncStream.makeStream()
    process.executableURL = executable
    process.currentDirectoryURL = project
    process.environment = environment
    process.standardInput = stdin
    process.standardOutput = stdout
    process.standardError = FileHandle.nullDevice
    process.arguments =
      [
        "--mode", "rpc", "--no-approve", "--no-extensions", "--no-mcp",
        "--no-skills", "--no-prompt-templates", "--no-context-files",
      ] + (try history.arguments(for: project)) + arguments
    // Report a broken pipe to the user even when Pi exits during a write.
    guard fcntl(input.fileDescriptor, F_SETNOSIGPIPE, 1) != -1 else {
      throw CocoaError(.fileWriteUnknown)
    }
    try process.run()

    DispatchQueue.global(qos: .userInitiated).async {
      [sink, output = stdout.fileHandleForReading] in
      var reader = Records()
      defer { sink.finish() }
      do {
        // Foundation read(upToCount:) can wait for the entire buffer while Pi is waiting for input.
        var buffer = [UInt8](repeating: 0, count: 65536)
        while true {
          let count = Darwin.read(output.fileDescriptor, &buffer, buffer.count)
          if count < 0 && errno == EINTR { continue }
          if count <= 0 { break }
          for event in try reader.feed(Data(buffer.prefix(count))) {
            sink.yield(event)
          }
        }
        sink.yield(
          .disconnected(
            "Pi closed the connection. Check your Pi installation and start a new session."))
      } catch {
        sink.yield(.disconnected("Could not read Pi's response. Check your Pi version."))
      }
    }
  }

  public func send(_ command: Command) {
    writer.async { [input, sink] in
      var record = ["id": UUID().uuidString]
      switch command {
      case .prompt(let message):
        record["type"] = "prompt"
        record["message"] = message
      case .abort:
        record["type"] = "abort"
      }
      do {
        var data = try JSONEncoder().encode(record)
        data.append(10)
        try input.write(contentsOf: data)
      } catch {
        sink.yield(.disconnected("The connection to Pi was lost. Start a new session."))
        sink.finish()
      }
    }
  }

  public func close() {
    if process.isRunning { process.terminate() }
    writer.async { [input] in try? input.close() }
    sink.finish()
  }

  deinit { close() }
}
