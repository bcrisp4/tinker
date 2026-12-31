import Conversation
import SwiftUI

struct HoverButton: ButtonStyle {
  var row = false
  var compact = false
  var selected = false
  var emphasised = false
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .padding(.horizontal, compact ? 2 : 8)
      .frame(
        minWidth: 32, maxWidth: row ? .infinity : nil, minHeight: compact ? 26 : 32,
        alignment: row ? .leading : .center
      )
      .modifier(
        ControlHighlight(
          selected: selected, emphasised: emphasised, pressed: configuration.isPressed))
  }
}

private struct ControlHighlight: ViewModifier {
  let selected: Bool
  let emphasised: Bool
  let pressed: Bool
  @Environment(\.isEnabled) private var enabled
  @State private var hovering = false

  func body(content: Content) -> some View {
    content
      .background {
        RoundedRectangle(cornerRadius: 8).fill(
          selected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(emphasised ? 0.07 : 0))
        RoundedRectangle(cornerRadius: 8).fill(
          Color.primary.opacity(pressed ? 0.18 : (hovering && enabled) ? 0.11 : 0))
      }
      .contentShape(Rectangle())
      .background { HoverRegion(active: $hovering).accessibilityHidden(true) }
      .opacity(enabled ? 1 : 0.5)
  }
}

// The button label's SwiftUI hover handlers can miss mouse entry on macOS.
private struct HoverRegion: NSViewRepresentable {
  @Binding var active: Bool

  func makeNSView(context: Context) -> Region { Region() }

  func updateNSView(_ view: Region, context: Context) { view.active = $active }

  final class Region: NSView {
    var active: Binding<Bool>?

    override init(frame frameRect: NSRect) {
      super.init(frame: frameRect)
      addTrackingArea(
        NSTrackingArea(
          rect: .zero, options: [.inVisibleRect, .activeInKeyWindow, .mouseEnteredAndExited],
          owner: self, userInfo: nil))
    }
    required init?(coder: NSCoder) { nil }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func mouseEntered(with event: NSEvent) { active?.wrappedValue = true }
    override func mouseExited(with event: NSEvent) { active?.wrappedValue = false }
  }
}

struct OfflineDemoLabel: View {
  var body: some View {
    Text("Offline demo")
      .font(.title3.weight(.semibold))
      .foregroundStyle(Color(nsColor: .textColor))
      .fixedSize()
  }
}

struct Composer: View {
  @Binding var draft: String
  var phase: Conversation.Phase = .ready
  var direct = false
  let send: () -> Void
  var stop: () -> Void = {}
  @FocusState private var composing: Bool

  var body: some View {
    HStack(alignment: .bottom, spacing: 10) {
      TextEditor(text: $draft)
        .scrollContentBackground(.hidden)
        .font(.system(size: 15))
        .frame(height: draft.contains("\n") || draft.count > 56 ? 90 : 26)
        .padding(.vertical, 3)
        .accessibilityIdentifier("prompt")
        .accessibilityLabel("Message Pi")
        .focused($composing)
        .overlay(alignment: .topLeading) {
          if draft.isEmpty {
            Text("Message Pi").font(.system(size: 15)).foregroundStyle(Color.primary.opacity(0.8))
              .padding(.leading, 5).padding(.top, 3).allowsHitTesting(false).accessibilityHidden(
                true)
          }
        }
        .onKeyPress(keys: [.return]) { press in
          if press.modifiers.contains(.shift) { return .ignored }
          if phase == .ready { send() }
          return .handled
        }
      if phase == .ready {
        Button(action: send) {
          if direct {
            Label("Send Direct", systemImage: "arrow.up.circle.fill").fixedSize()
          } else {
            Label("Send", systemImage: "arrow.up.circle.fill").labelStyle(.iconOnly).font(.title)
          }
        }.buttonStyle(HoverButton()).foregroundStyle(.tint).help("Send (Return)")
          .accessibilityIdentifier("send")
          .disabled(draft.allSatisfy(\.isWhitespace))
      } else {
        Button("Stop", systemImage: "stop.fill", action: stop).controlSize(.large)
          .accessibilityIdentifier("stop").keyboardShortcut(.cancelAction).disabled(
            phase == .stopping)
      }
    }
    .accessibilityElement(children: .contain).accessibilityLabel("Message composer")
    .padding(.leading, 14).padding(.trailing, 8).padding(.vertical, 9)
    .background(.background, in: RoundedRectangle(cornerRadius: 16))
    .overlay(
      RoundedRectangle(cornerRadius: 16).stroke(composing ? Color.accentColor : Color.secondary)
    )
    .onAppear { composing = true }
    .onChange(of: phase) { if phase == .ready { composing = true } }
  }
}

struct SessionRow: View {
  let session: Session
  let library: Library
  @Binding var renaming: String?
  @State private var title = ""
  @State private var error: String?
  @FocusState private var editing: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      if renaming == session.id {
        TextField("Session name", text: $title)
          .accessibilityIdentifier("renameField")
          .textFieldStyle(.roundedBorder).frame(height: 32).padding(.horizontal, 3)
          .focused($editing)
          .onAppear {
            title = session.record.name
            // The field must be attached to the window before it can become first responder.
            DispatchQueue.main.async { editing = true }
          }
          .onSubmit { save(title) }
          .onExitCommand { renaming = nil }
          .onChange(of: editing) {
            if !editing && renaming == session.id { save(title) }
          }
          .onDisappear {
            if renaming == session.id { renaming = nil }
          }
      } else {
        let selected = library.selected?.id == session.id
        let working = session.busy && !selected
        Button {
          library.selected = session
        } label: {
          Text(verbatim: session.record.name).lineLimit(1)
            .padding(.leading, 8).padding(.trailing, working ? 22 : 0)
        }
        .buttonStyle(HoverButton(row: true, selected: selected))
        // A ProgressView inside the label changes the row's accessibility role to an indicator.
        .overlay(alignment: .trailing) {
          if working {
            ProgressView().controlSize(.small).padding(.trailing, 8)
              .allowsHitTesting(false).accessibilityHidden(true)
          }
        }
        .contextMenu {
          Button("Rename", systemImage: "pencil") { renaming = session.id }
          Button("Regenerate Name", systemImage: "arrow.triangle.2.circlepath") {
            save(SessionNaming.suggestion(for: session.conversation, current: session.record.name))
          }.disabled(session.conversation.turns.isEmpty)
        }
        .accessibilityLabel(session.record.name)
        .accessibilityValue(session.busy ? "Working" : "")
        .accessibilityIdentifier("session-" + session.record.name).help(session.workspace.path)
      }
      if let error { Text(error).font(.callout).foregroundStyle(.red) }
    }
  }

  private func save(_ name: String) {
    do {
      try session.rename(name)
      error = nil
      if renaming == session.id { renaming = nil }
    } catch {
      self.error = error.localizedDescription
    }
  }
}
