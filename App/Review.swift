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
        Text(
          comparison == .session ? "Since \(session.workspace.base?.prefix(8) ?? "")" : "Since HEAD"
        ).font(.callout).foregroundStyle(.secondary)
        Spacer()
        Button("Refresh", systemImage: "arrow.clockwise") { refresh += 1 }
          .labelStyle(.iconOnly).buttonStyle(HoverButton()).help("Refresh changes")
      }.padding(.leading, 16).padding(.trailing, 8).padding(.top, 8)
      Picker("Compare", selection: $comparison) {
        ForEach(Comparison.allCases, id: \.self) { Text($0.rawValue) }
      }.pickerStyle(.segmented).labelsHidden().padding(.horizontal, 12).padding(.bottom, 12)
      Divider()
      if loading {
        Spacer()
        ProgressView("Reading changes").controlSize(.small)
        Spacer()
      } else if let error {
        Text(error).textSelection(.enabled).padding()
        Spacer()
      } else if files.isEmpty {
        Text("No changes").foregroundStyle(.secondary)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        VStack(spacing: 0) {
          List(files, selection: $selected) { file in
            HStack {
              Text(verbatim: (file.previous.map { $0 + " → " } ?? "") + file.path).lineLimit(1)
                .truncationMode(.middle)
              Spacer(minLength: 0)
              Text(file.kind.title).font(.callout).foregroundStyle(Color.primary.opacity(0.8))
                .fixedSize()
              if file.layer != .net {
                Text(file.layer.rawValue).font(.callout).fixedSize()
              }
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
      if line.hasPrefix("@@") { part.backgroundColor = Color.accentColor.opacity(0.12) }
      result += part
    }
    return result
  }
}

extension Change.Kind {
  fileprivate var title: String {
    switch self {
    case .added: "Added"
    case .modified: "Modified"
    case .deleted: "Deleted"
    case .renamed: "Renamed"
    case .untracked: "Untracked"
    case .conflict: "Conflict"
    case .type: "Type changed"
    }
  }
}
