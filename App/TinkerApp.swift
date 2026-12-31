import SwiftUI

@main
struct TinkerApp: App {
  @State private var session = Session()

  var body: some Scene {
    Window("Tinker", id: "main") {
      Group {
        if let project = session.project {
          Chat(session: session, project: project)
        } else {
          Welcome(session: session)
        }
      }
      .frame(minWidth: 520, minHeight: 440)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(.background)
      .onDisappear { session.end() }
      .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification))
      { _ in
        session.end()
      }
      .background { WindowAccessibility() }
    }
    .defaultSize(width: 820, height: 620)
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

struct Welcome: View {
  @Bindable var session: Session

  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      Image(systemName: "folder.badge.gearshape")
        .font(.system(size: 40, weight: .light))
        .foregroundStyle(.tint)
        .accessibilityHidden(true)
      Text("Start a conversation").font(.largeTitle.weight(.semibold))
      VStack(alignment: .leading, spacing: 6) {
        Text("Project folder").font(.headline)
        HStack {
          TextField("Project folder", text: $session.path, prompt: Text("~/src/project"))
            .accessibilityIdentifier("project")
            .accessibilityLabel("Project folder")
          Button("Choose...") { browse() }.keyboardShortcut("o")
        }.controlSize(.large)
      }
      if session.demoHome != nil {
        Label("Offline demo", systemImage: "flask").font(.headline)
        Text(
          "Send a message, press Stop while Pi waits, then send a second message to see it echoed.")
      } else {
        Label("Direct access", systemImage: "exclamationmark.triangle").font(.headline)
        Text(
          "Only open trusted projects. Pi can run commands, change files outside this folder and use the network with your account's permissions. This chat lasts until you close it."
        )
      }
      if let error = session.error {
        Text(error).foregroundStyle(.red).textSelection(.enabled)
      }
      Button(session.demoHome == nil ? "Start direct session" : "Start demo") { session.start() }
        .accessibilityIdentifier("start")
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(session.path.isEmpty)
    }
    .fixedSize(horizontal: false, vertical: true)
    .frame(maxWidth: 410, alignment: .leading)
    .onAppear {
      if let home = session.demoHome, ProcessInfo.processInfo.environment["TINKER_PREFILL"] == "1" {
        session.path =
          URL(fileURLWithPath: home).deletingLastPathComponent().appending(path: "Demo Project")
          .path
      }
    }
  }

  private func browse() {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.prompt = "Choose"
    if panel.runModal() == .OK, let folder = panel.url { session.path = folder.path }
  }
}
