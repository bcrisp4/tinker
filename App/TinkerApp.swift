import Conversation
import SwiftUI

@main
struct TinkerApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

  var body: some Scene {
    Window("Tinker", id: "main") {
      Browser(library: delegate.library)
        .frame(minWidth: 980, minHeight: 600)
        .background { WindowAccessibility() }
    }
    .defaultSize(width: 1120, height: 730)
    .commands {
      CommandGroup(replacing: .newItem) {
        Button("New Session") {
          delegate.library.new(delegate.library.selected?.workspace.project ?? "")
        }
        .keyboardShortcut("n").disabled(delegate.library.creating || delegate.library.managing)
      }
    }
    Settings { DefaultsView(library: delegate.library) }
  }
}

@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate {
  let library = Library()
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    if library.sessionsInUse {
      let alert = NSAlert()
      alert.messageText = "Stop running work and quit?"
      alert.informativeText =
        "Direct commands may continue outside Tinker. Check your worktrees before resuming."
      alert.addButton(withTitle: "Keep Working")
      alert.addButton(withTitle: "Stop and Quit")
      if alert.runModal() != .alertSecondButtonReturn { return .terminateCancel }
    }
    for session in library.sessions { session.close() }
    return .terminateNow
  }
}

private struct DefaultsView: View {
  let library: Library
  @State private var settings = Preferences()
  @State private var error: String?
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    Form {
      Text("Defaults for new worktrees").font(.headline)
      WorktreeSettings(settings: $settings)
      if let error { Text(error).foregroundStyle(.red) }
      Button("Save") {
        do {
          try library.saveDefaults(settings)
          dismiss()
        } catch { self.error = error.localizedDescription }
      }.keyboardShortcut(.defaultAction)
    }.frame(width: 440).padding(24).onAppear { settings = library.defaults }
  }
}

private struct Browser: View {
  @Bindable var library: Library
  @State private var managing: Session?
  @State private var renaming: Session?
  @State private var showSidebar = true
  @State private var showChanges = true

  var body: some View {
    if let error = library.fatalError {
      ContentUnavailableView(
        "Cannot load sessions", systemImage: "externaldrive.badge.exclamationmark",
        description: Text(error))
    } else {
      HStack(spacing: 0) {
        if showSidebar {
          sidebar.frame(width: 206).background(.bar)
            .accessibilityElement(children: .contain).accessibilityLabel("Projects and sessions")
          Divider()
        }
        if let session = library.selected {
          GeometryReader { size in
            HStack(spacing: 0) {
              Chat(
                session: session, library: library, showChanges: $showChanges,
                manage: { managing = session }, rename: { renaming = session }
              )
              .frame(maxWidth: .infinity)
              if showChanges && session.workspace.base != nil && !session.record.removed {
                Divider()
                Review(session: session).frame(width: min(520, size.size.width * 0.42))
              }
            }
          }.id(session.id)
        } else {
          Welcome(library: library)
        }
      }
      .toolbar {
        ToolbarItem(placement: .navigation) {
          Button("Toggle Sidebar", systemImage: "sidebar.left") { showSidebar.toggle() }
            .keyboardShortcut("s", modifiers: [.control, .command])
        }
      }
      .disabled(library.managing)
      .sheet(item: $renaming) { session in RenameSession(session: session) }
      .sheet(item: $managing) { session in
        Manage(library: library, session: session)
      }
    }
  }

  var sidebar: some View {
    VStack(spacing: 0) {
      Button {
        library.new(library.selected?.workspace.project ?? "")
      } label: {
        Label("New session", systemImage: "square.and.pencil").frame(
          maxWidth: .infinity, alignment: .leading)
      }.accessibilityIdentifier("newSession").buttonStyle(HoverButton(row: true, emphasised: true))
        .padding(12)
      ScrollView {
        VStack(alignment: .leading, spacing: 6) {
          ForEach(library.projects, id: \.self) { project in
            let sessions = library.sessions.filter {
              $0.workspace.project == project && $0.record.archived == library.showArchived
            }
            if !sessions.isEmpty {
              let title = URL(fileURLWithPath: project).lastPathComponent
              Button {
                library.new(project)
              } label: {
                HStack {
                  Text(title).font(.headline).lineLimit(1).truncationMode(.middle)
                  Spacer()
                  Image(systemName: "plus")
                }.foregroundStyle(Color.primary.opacity(0.85))
              }
              .buttonStyle(HoverButton(row: true)).accessibilityIdentifier("newInProject-" + title)
              .accessibilityLabel("New session in \(title)").help(project)
              ForEach(sessions) { session in
                Button {
                  library.selected = session
                } label: {
                  Label(
                    session.record.name,
                    systemImage: session.busy
                      ? "ellipsis.circle" : session.record.archived ? "archivebox" : "bubble.left"
                  )
                  .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(HoverButton(row: true, selected: library.selected?.id == session.id))
                .contextMenu { Button("Rename session...") { renaming = session } }
                .accessibilityLabel(session.record.name)
                .accessibilityIdentifier("session-" + session.record.name).help(
                  session.workspace.path)
              }
            }
          }
        }.padding(.horizontal, 12).accessibilityElement(children: .contain).accessibilityLabel(
          "Sessions")
      }
      Divider()
      Button {
        library.showArchived.toggle()
      } label: {
        Label(
          library.showArchived ? "Active sessions" : "Archived sessions",
          systemImage: library.showArchived ? "bubble.left" : "archivebox"
        )
        .frame(maxWidth: .infinity, alignment: .leading)
      }.buttonStyle(HoverButton(row: true)).padding(10)
    }.disabled(library.creating)
  }
}

private struct Manage: View {
  let library: Library
  let session: Session
  @Environment(\.dismiss) var dismiss
  @State private var remove = false
  @State private var branch = false
  @State private var error: String?
  @State private var confirm = false

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text(session.record.name).font(.title2.bold())
      Text(session.workspace.path).textSelection(.enabled)
      if session.workspace.owned && !session.record.removed {
        Toggle("Remove this clean worktree", isOn: $remove)
        Toggle("Also delete the merged branch", isOn: $branch).disabled(!remove)
      } else if !session.record.removed {
        Text("This checkout will stay on disk.")
      }
      if let error { Text(error).foregroundStyle(.red).textSelection(.enabled) }
      HStack {
        Button("Delete chat...", role: .destructive) { confirm = true }
        Spacer()
        Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
        if !session.record.archived {
          Button("Archive") { finish(false) }.buttonStyle(.borderedProminent)
        }
      }
    }.padding(24).frame(width: 460).disabled(library.managing)
      .confirmationDialog(
        "Permanently delete the transcript and Pi history?", isPresented: $confirm
      ) {
        Button("Delete chat", role: .destructive) { finish(true) }
      }
  }

  private func finish(_ delete: Bool) {
    Task {
      do {
        try await library.finish(session, delete: delete, remove: remove, branch: remove && branch)
        dismiss()
      } catch { self.error = error.localizedDescription }
    }
  }
}

// The window can become main before SwiftUI subscribes to window notifications.
private struct WindowAccessibility: NSViewRepresentable {
  func makeNSView(context: Context) -> NSView { LabelView() }
  func updateNSView(_ view: NSView, context: Context) {}

  private final class LabelView: NSView {
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      guard let window else { return }
      window.setAccessibilityLabel("Tinker")
      window.setAccessibilityHelp("Choose a project and chat with Pi")
      window.contentView?.setAccessibilityLabel("Project and conversation")
      window.standardWindowButton(.closeButton)?.setAccessibilityLabel("Close")
      window.standardWindowButton(.miniaturizeButton)?.setAccessibilityLabel("Minimise")
      window.standardWindowButton(.zoomButton)?.setAccessibilityLabel("Zoom")
    }
  }
}
