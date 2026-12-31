public enum Command: Equatable, Sendable {
  case prompt(String)
  case abort
}

public enum Event: Equatable, Sendable {
  case text(String)
  case providerError(String)
  case rejected(String)
  case settled(aborted: Bool)
  case disconnected(String)
}

public struct Turn: Identifiable, Sendable {
  public enum Outcome: Equatable, Sendable {
    case active, complete, stopped
    case failed(String)
  }
  public let id: Int
  public let prompt: String
  public fileprivate(set) var reply = ""
  public fileprivate(set) var outcome = Outcome.active
}

public struct Conversation: Sendable {
  public enum Phase: Equatable, Sendable {
    case ready, running, stopping
    case disconnected(String)
  }
  public private(set) var turns: [Turn] = []
  public private(set) var phase = Phase.ready

  public init() {}

  private var pendingError: String?

  public mutating func send(_ text: String) -> Command? {
    guard phase == .ready, text.contains(where: { !$0.isWhitespace }) else { return nil }
    phase = .running
    turns.append(Turn(id: turns.count, prompt: text))
    return .prompt(text)
  }

  public mutating func stop() -> Command? {
    guard phase == .running else { return nil }
    phase = .stopping
    return .abort
  }

  public mutating func receive(_ event: Event) {
    if case .disconnected(let message) = event {
      phase = .disconnected(message)
      return
    }
    guard phase == .running || phase == .stopping else { return }
    let last = turns.count - 1
    switch event {
    case .text(let text):
      pendingError = nil
      turns[last].reply += text
    case .providerError(let reason):
      // Pi can retry a failed request before the run settles.
      pendingError = reason
    case .rejected(let reason):
      finish(.failed(reason))
    case .settled(let aborted):
      finish(aborted ? .stopped : pendingError.map(Turn.Outcome.failed) ?? .complete)
    case .disconnected:
      break
    }
  }

  private mutating func finish(_ outcome: Turn.Outcome) {
    turns[turns.count - 1].outcome = outcome
    phase = .ready
    pendingError = nil
  }
}
