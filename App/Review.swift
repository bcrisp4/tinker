import Conversation
import SwiftUI

struct Review: View {
  let session: Session
  @State private var comparison = Comparison.session
  @State private var files: [Change] = []
  @State private var selected: String?
  @State private var error: String?
  @State private var patch = ""
  @State private var refresh = 0
  @State private var generation = 0
  @State private var loading = true

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Text("Changes").font(.headline)
        Spacer()
        Button("Refresh", systemImage: "arrow.clockwise") { refresh += 1 }
          .labelStyle(.iconOnly).buttonStyle(HoverButton()).help("Refresh changes")
      }.padding(.horizontal, 16).padding(.top, 14)
      Picker("Compare", selection: $comparison) {
        ForEach(Comparison.allCases, id: \.self) { Text($0.rawValue) }
      }.pickerStyle(.segmented).labelsHidden().padding(12)
      Text(
        comparison == .session ? "Since \(session.workspace.base?.prefix(8) ?? "")" : "Since HEAD"
      )
      .font(.callout).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16)
      .padding(.bottom, 10)
      Divider()
      if loading {
        Spacer()
        ProgressView("Reading changes").controlSize(.small)
        Spacer()
      } else if let error {
        Text(error).textSelection(.enabled).padding()
        Spacer()
      } else if files.isEmpty {
        ContentUnavailableView("No changes", systemImage: "checkmark.circle").frame(
          maxWidth: .infinity, maxHeight: .infinity)
      } else {
        VStack(spacing: 0) {
          List(files, selection: $selected) { file in
            HStack {
              Text(file.kind.rawValue).monospaced().bold().frame(width: 18)
              Text(verbatim: (file.previous.map { $0 + " → " } ?? "") + file.path).lineLimit(1)
                .truncationMode(.middle)
              Spacer()
              if file.layer != .net { Text(file.layer.rawValue).font(.caption) }
            }.tag(file.id).help(file.path)
          }.listStyle(.plain).frame(height: min(170, CGFloat(files.count) * 30 + 20))
          Divider()
          ScrollView([.vertical, .horizontal]) {
            Text(colouredPatch).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
              .accessibilityIdentifier("patch").padding(12)
          }.frame(minHeight: 175)
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .task(id: "\(comparison.rawValue):\(session.revision):\(refresh)") {
      error = nil
      loading = true
      defer { if !Task.isCancelled { loading = false } }
      do {
        let result = try await session.git.changes(session.workspace, comparing: comparison)
        guard !Task.isCancelled else { return }
        files = result
        generation += 1
        if !files.contains(where: { $0.id == selected }) { selected = files.first?.id }
      } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
    }
    .task(id: "\(generation):\(selected ?? "")") {
      patch = ""
      guard let file = files.first(where: { $0.id == selected }) else { return }
      do {
        let text = try await session.git.diff(session.workspace, file: file)
        if !Task.isCancelled { patch = text }
      } catch { if !Task.isCancelled { patch = error.localizedDescription } }
    }
  }

  private var colouredPatch: AttributedString {
    if patch.utf8.count > 64000 { return AttributedString(patch) }
    var result = AttributedString()
    for line in patch.split(separator: "\n", omittingEmptySubsequences: false) {
      var part = AttributedString(String(line) + "\n")
      if line.hasPrefix("+") { part.backgroundColor = Color.green.opacity(0.18) }
      if line.hasPrefix("-") { part.backgroundColor = Color.red.opacity(0.15) }
      if line.hasPrefix("@@") { part.backgroundColor = Color.blue.opacity(0.12) }
      result += part
    }
    return result
  }
}
