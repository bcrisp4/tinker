import Conversation
import SwiftUI
import UniformTypeIdentifiers

struct Chat: View {
  @Bindable var session: Session
  let library: Library
  @Binding var showChanges: Bool
  let manage: () -> Void
  let rename: () -> Void
  @Environment(\.displayScale) private var displayScale
  @State private var actions = false
  @State private var error: String?

  var folder: URL { URL(fileURLWithPath: session.workspace.path) }

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 6) {
        VStack(alignment: .leading, spacing: 3) {
          Button(action: rename) {
            HStack(spacing: 5) {
              Text(verbatim: session.record.name).font(.headline).lineLimit(1)
              Image(systemName: "pencil").font(.caption)
            }
          }.buttonStyle(HoverButton(compact: true))
            .help("Rename session").accessibilityIdentifier("editTitle")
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
          OfflineDemoLabel()
        }
        if session.workspace.base != nil && !session.record.removed {
          Button("Show changes", systemImage: "sidebar.right") { showChanges.toggle() }
            .labelStyle(.iconOnly).help("Toggle changes")
        }
        Button("Session actions", systemImage: "ellipsis.circle") { actions = true }
          .labelStyle(.iconOnly).accessibilityIdentifier("sessionMenu").help("Session actions")
          .popover(isPresented: $actions) {
            VStack(alignment: .leading, spacing: 4) {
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
            }.buttonStyle(HoverButton(row: true)).frame(width: 230, alignment: .leading).padding(12)
          }
        Button("Close session", systemImage: "xmark") {
          session.close()
          library.new(session.workspace.project)
        }
        .labelStyle(.iconOnly).help("Close session").disabled(session.busy).accessibilityIdentifier(
          "closeSession")
      }
      .buttonStyle(HoverButton())
      .padding(.horizontal, 12).padding(.vertical, 8)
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
        Spacer(minLength: 0)
      } else {
        transcript
      }
      if let error { Text(error).foregroundStyle(.red) }
      controls.padding(20).frame(maxWidth: 840)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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
        Button(session.record.setup != nil ? "Retry setup" : "Try again") { session.prepare() }
      }
    } else {
      if case .disconnected(let message) = session.conversation.phase {
        Label(message, systemImage: "exclamationmark.triangle").textSelection(.enabled)
      } else {
        Composer(
          draft: $session.draft, phase: session.conversation.phase, send: session.send,
          stop: session.stop
        )
        .disabled(session.preparing)
      }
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
                .fontWeight(.medium)
                .foregroundStyle(.white)
                .accessibilityLabel("You").accessibilityValue(turn.prompt)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(Color(white: 0.22), in: RoundedRectangle(cornerRadius: 10))
                .frame(maxWidth: .infinity, alignment: .trailing)
              if !turn.reply.isEmpty {
                Text(verbatim: turn.reply).lineSpacing(3).accessibilityLabel("Pi")
                  .accessibilityValue(turn.reply).accessibilityIdentifier(
                    "reply-\(turn.id)")
              }
              switch turn.outcome {
              case .active:
                if session.conversation.phase == .running || session.conversation.phase == .stopping
                {
                  HStack {
                    ProgressView().controlSize(.small).accessibilityLabel("Pi is busy")
                    Text(session.conversation.phase == .stopping ? "Stopping..." : "Working...")
                  }
                }
              case .stopped:
                Text("Stopped")
              case .failed(let reason):
                Text(verbatim: reason).foregroundStyle(.red)
              case .complete:
                if turn.reply.isEmpty {
                  Text("Completed without a text reply.")
                }
              }
            }
          }
          Color.clear.frame(height: 1).id("end")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Conversation")
        // Thin strokes lose contrast when text is rasterised at one pixel per point.
        .font(.system(size: 16, weight: displayScale < 2 ? .bold : .regular))
        .foregroundStyle(Color(nsColor: .textColor))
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

}
