import Conversation
import SwiftUI

struct Chat: View {
  @Bindable var session: Session
  let project: URL
  @FocusState private var composing: Bool

  // The system secondary label falls below the contrast threshold on a white transcript.
  private let secondaryText = Color.primary.opacity(0.8)

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 12) {
        Label(project.lastPathComponent, systemImage: "folder")
          .font(.headline).lineLimit(1).help(project.path)
        Spacer()
        if session.demoHome == nil {
          Label("Direct", systemImage: "exclamationmark.triangle")
            .help("Pi can run commands with your account's permissions.")
        } else {
          Label("Offline demo", systemImage: "flask")
        }
        Button("End session") { session.end() }
      }
      .padding(.horizontal, 20).padding(.vertical, 12)
      Divider()
      if session.conversation.turns.isEmpty {
        ContentUnavailableView(
          "Ask Pi", systemImage: "text.bubble",
          description: Text(
            session.demoHome == nil
              ? "Start with a question about this project." : "Send a message, then press Stop."))
      } else {
        transcript
      }
      composer.padding(20).frame(maxWidth: 840)
    }
    .onAppear { composing = true }
    .onChange(of: session.conversation.phase) { _, phase in
      if phase == .ready { composing = true }
    }
  }

  private var transcript: some View {
    ScrollViewReader { proxy in
      ScrollView {
        VStack(alignment: .leading, spacing: 26) {
          ForEach(session.conversation.turns) { turn in
            VStack(alignment: .leading, spacing: 12) {
              Text(verbatim: turn.prompt)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 16))
                .frame(maxWidth: .infinity, alignment: .trailing)
              Text("Pi").font(.headline).foregroundStyle(secondaryText)
              if !turn.reply.isEmpty { Text(verbatim: turn.reply).lineSpacing(3) }
              switch turn.outcome {
              case .active:
                if session.conversation.phase == .running || session.conversation.phase == .stopping
                {
                  HStack {
                    ProgressView().controlSize(.small).accessibilityLabel("Pi is busy")
                    Text(session.conversation.phase == .stopping ? "Stopping..." : "Working...")
                  }.foregroundStyle(secondaryText)
                }
              case .stopped:
                Text("Stopped").foregroundStyle(secondaryText)
              case .failed(let reason):
                Text(verbatim: reason).foregroundStyle(.red)
              case .complete:
                if turn.reply.isEmpty {
                  Text("Completed without a text reply.").foregroundStyle(secondaryText)
                }
              }
            }
          }
          Color.clear.frame(height: 1).id("end")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Conversation")
        .font(.system(size: 15))
        .textSelection(.enabled)
        .padding(24)
        .frame(maxWidth: 840)
        .frame(maxWidth: .infinity)
      }
      .onChange(of: session.conversation.turns.last?.reply) {
        proxy.scrollTo("end", anchor: .bottom)
      }
    }
  }

  @ViewBuilder private var composer: some View {
    if case .disconnected(let message) = session.conversation.phase {
      Label(message, systemImage: "exclamationmark.triangle").textSelection(.enabled)
    } else {
      HStack(spacing: 12) {
        TextEditor(text: $session.draft)
          .scrollContentBackground(.hidden)
          .frame(height: session.draft.contains("\n") ? 88 : 24)
          .accessibilityIdentifier("prompt")
          .accessibilityLabel("Message Pi")
          .focused($composing)
          .font(.system(size: 15))
          .overlay(alignment: .leading) {
            if session.draft.isEmpty {
              Text("Message Pi").font(.system(size: 15)).foregroundStyle(secondaryText)
                .padding(.leading, 5).allowsHitTesting(false).accessibilityHidden(true)
            }
          }
          .onKeyPress(keys: [.return]) { press in
            if press.modifiers.contains(.shift) { return .ignored }
            session.send()
            return .handled
          }
        if session.conversation.phase == .ready {
          Button("Send", systemImage: "arrow.up.circle.fill") { session.send() }
            .labelStyle(.iconOnly).buttonStyle(.plain).font(.title)
            .foregroundStyle(.tint)
            .accessibilityIdentifier("send")
            .disabled(session.draft.allSatisfy(\.isWhitespace))
        } else {
          Button("Stop", systemImage: "stop.fill") { session.stop() }
            .accessibilityIdentifier("stop")
            .keyboardShortcut(.cancelAction)
            .disabled(session.conversation.phase == .stopping)
        }
      }
      .accessibilityElement(children: .contain)
      .accessibilityLabel("Message composer")
      .padding(.leading, 16).padding(.trailing, 10)
      .padding(.vertical, 12)
      .background(.background, in: RoundedRectangle(cornerRadius: 16))
      .overlay(
        RoundedRectangle(cornerRadius: 16).stroke(composing ? Color.accentColor : Color.secondary))
    }
  }
}
