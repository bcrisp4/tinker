import Conversation
import SwiftUI
import UniformTypeIdentifiers

struct Chat: View {
  @Bindable var session: Session
  let library: Library
  @Binding var showChanges: Bool
  let manage: () -> Void
  @FocusState private var composing: Bool
  @State private var actions = false
  @State private var error: String?

  private let secondaryText = Color.primary.opacity(0.8)
  var folder: URL { URL(fileURLWithPath: session.workspace.path) }

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 12) {
        VStack(alignment: .leading, spacing: 3) {
          Text(session.record.name).font(.headline).lineLimit(1)
          Label(
            session.workspace.branch ?? folder.lastPathComponent,
            systemImage: session.workspace.gitDirectory == nil ? "folder" : "arrow.triangle.branch"
          )
          .lineLimit(1).truncationMode(.middle).help(folder.path)
        }
        Spacer()
        if session.demoHome == nil {
          Label("Direct", systemImage: "exclamationmark.triangle")
            .help("Pi can run commands with your account's permissions.")
        } else {
          Label("Offline demo", systemImage: "flask").fixedSize()
        }
        if session.workspace.base != nil && !session.record.removed {
          Button("Show changes", systemImage: "sidebar.right") { showChanges.toggle() }
            .labelStyle(.iconOnly).help("Toggle changes")
        }
        Button("Session actions", systemImage: "ellipsis.circle") { actions = true }
          .labelStyle(.iconOnly).accessibilityIdentifier("sessionMenu").help("Session actions")
          .popover(isPresented: $actions) {
            VStack(alignment: .leading, spacing: 12) {
              if !session.record.removed {
                Text(folder.path).lineLimit(3).truncationMode(.middle).font(.callout).textSelection(
                  .enabled)
                Divider()
                Button("Open in Editor...", systemImage: "pencil") {
                  actions = false
                  editor()
                }
                Button("Show in Finder", systemImage: "folder") {
                  actions = false
                  NSWorkspace.shared.open(folder)
                }
                Button("Open in Terminal", systemImage: "terminal") {
                  actions = false
                  open(URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app"))
                }
                Button("Copy Path", systemImage: "doc.on.doc") {
                  actions = false
                  copy(folder.path)
                }
                if let branch = session.workspace.branch {
                  Button("Copy Branch", systemImage: "arrow.triangle.branch") {
                    actions = false
                    copy(branch)
                  }
                }
                Divider()
              }
              Button("Manage Session...", systemImage: "archivebox") {
                actions = false
                manage()
              }
              .disabled(session.busy).accessibilityIdentifier("manage")
            }.buttonStyle(.plain).frame(width: 230, alignment: .leading).padding(16)
          }
        Button("Close") {
          session.close()
          library.new(session.workspace.project)
        }
        .disabled(session.busy).accessibilityIdentifier("closeSession")
      }
      .padding(.horizontal, 16).padding(.vertical, 12)
      Divider()
      if !session.record.setupLog.isEmpty {
        DisclosureGroup("Setup output") {
          ScrollView {
            Text(verbatim: session.record.setupLog).font(.system(.callout, design: .monospaced))
              .textSelection(.enabled)
          }
          .frame(maxHeight: 120)
        }.padding(.horizontal, 16).padding(.top, 12)
      }
      if session.conversation.turns.isEmpty {
        ContentUnavailableView(
          "Ask Pi", systemImage: "text.bubble",
          description: Text(session.workspace.path))
      } else {
        transcript
      }
      if let error { Text(error).foregroundStyle(.red) }
      controls.padding(20).frame(maxWidth: 840)
    }
    .onAppear { composing = true }
    .onChange(of: session.conversation.phase) { _, phase in if phase == .ready { composing = true }
    }
    .onChange(of: session.preparing) { if !session.preparing { composing = true } }
  }

  @ViewBuilder private var controls: some View {
    if session.record.archived {
      if session.record.removed {
        Text("Archived. Worktree removed.")
      } else {
        Button("Restore session") {
          do { try library.restore(session) } catch { self.error = error.localizedDescription }
        }
      }
    } else if session.preparing && session.record.setup != nil {
      HStack {
        ProgressView().controlSize(.small)
        Text("Setting up worktree...")
        Button("Stop") { session.stop() }
      }
    } else if session.error != nil || session.record.setup != nil {
      VStack {
        Text(session.error ?? "Setup incomplete. Review before retrying.").textSelection(.enabled)
        if let command = session.record.setup { Text(verbatim: command).monospaced() }
        Button(session.record.setup != nil ? "Retry setup" : "Try again") { session.start() }
      }
    } else {
      composer.disabled(session.preparing)
    }
  }

  private func copy(_ text: String) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
  }

  private func editor() {
    let panel = NSOpenPanel()
    panel.directoryURL = URL(fileURLWithPath: "/Applications")
    panel.allowedContentTypes = [.applicationBundle]
    panel.prompt = "Open in Editor"
    if panel.runModal() == .OK, let url = panel.url { open(url) }
  }

  private func open(_ application: URL) {
    Task {
      do {
        _ = try await NSWorkspace.shared.open(
          [folder], withApplicationAt: application, configuration: .init())
      } catch { self.error = error.localizedDescription }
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
              if !turn.reply.isEmpty {
                Text(verbatim: turn.reply).lineSpacing(3).accessibilityIdentifier(
                  "reply-\(turn.id)")
              }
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
      .onAppear { proxy.scrollTo("end", anchor: .bottom) }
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
