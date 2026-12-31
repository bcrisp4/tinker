import Conversation
import SwiftUI

struct Welcome: View {
  @Bindable var library: Library
  @State private var entry = ""
  @State private var options = false
  private var demo: Bool { library.launch.demoHome != nil }
  private var folder: URL { URL(fileURLWithPath: library.project) }

  var body: some View {
    Group {
      if library.project.isEmpty { chooser } else { draft }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .disabled(library.creating)
    .task(id: library.path) { await library.inspect() }
  }

  private var chooser: some View {
    VStack(alignment: .leading, spacing: 16) {
      Image(systemName: "folder.badge.plus").font(.largeTitle).foregroundStyle(.tint)
      Text("Choose a project").font(.largeTitle.weight(.semibold))
      Text("Open a trusted folder to start a chat.").foregroundStyle(.secondary)
      HStack {
        TextField(
          "Project folder", text: $entry, prompt: Text("Enter a folder path and press Return")
        )
        .accessibilityIdentifier("project").onSubmit { library.choose(entry) }
        Button("Choose folder...") { browse() }.keyboardShortcut("o")
      }.controlSize(.large)
      if library.inspecting { ProgressView().controlSize(.small) }
      if let error = library.error { Text(error).foregroundStyle(.red).textSelection(.enabled) }
      if !library.projects.isEmpty {
        Divider()
        Text("Projects").font(.headline)
        ScrollView {
          VStack(spacing: 4) {
            ForEach(library.projects, id: \.self) { path in
              Button {
                library.choose(path)
              } label: {
                HStack {
                  Image(systemName: "folder")
                  Text(URL(fileURLWithPath: path).lastPathComponent)
                  Spacer()
                  Text(verbatim: path).lineLimit(1).truncationMode(.middle).foregroundStyle(
                    .secondary)
                }
              }.buttonStyle(HoverButton(row: true))
            }
          }
        }.frame(maxHeight: 190)
      }
    }.frame(maxWidth: 460).padding(30)
  }

  private var draft: some View {
    VStack(spacing: 0) {
      HStack {
        Button {
          library.choose("")
        } label: {
          HStack {
            Label(folder.lastPathComponent, systemImage: "folder").lineLimit(1).font(.headline)
            Image(systemName: "chevron.down").font(.caption)
          }
        }.buttonStyle(HoverButton()).help("Change project\n" + library.project)
          .accessibilityIdentifier("changeProject")
        Spacer()
        Label(
          demo ? "Offline demo" : "Direct", systemImage: demo ? "flask" : "exclamationmark.triangle"
        )
      }.padding(.horizontal, 16).padding(.vertical, 10)
      Divider()
      Spacer()
      VStack(alignment: .leading, spacing: 14) {
        Text("What would you like to work on?").font(.title.weight(.semibold))
        Composer(draft: $library.draft, direct: !demo, send: library.create)
        if let repo = library.repository {
          HStack(spacing: 6) {
            Button {
              options = true
            } label: {
              HStack(spacing: 7) {
                Image(systemName: library.newTree ? "arrow.triangle.branch" : "folder")
                Text(
                  library.newTree
                    ? "New worktree"
                    : library.choice == repo.path ? "Current checkout" : "Existing worktree")
                Text(
                  library.newTree
                    ? library.base : URL(fileURLWithPath: library.choice).lastPathComponent
                )
                .foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                Image(systemName: "chevron.down").font(.caption)
              }
            }
            .buttonStyle(HoverButton(emphasised: true))
            .help("Worktree settings").accessibilityIdentifier("workspaceSettings")
            .popover(isPresented: $options) {
              WorkspaceOptions(library: library, repo: repo)
            }
            if library.newTree && !library.draft.isEmpty {
              Text(verbatim: library.branch.isEmpty ? library.proposedBranch : library.branch)
                .font(.callout.monospaced()).foregroundStyle(.secondary).lineLimit(1)
                .truncationMode(.middle)
            }
            Spacer()
          }
          if library.newTree && repo.dirty {
            Text("Uncommitted changes stay in the original checkout.").font(.callout)
          }
          if library.newTree && !library.preferences.setup.isEmpty {
            Text(verbatim: "Run setup: " + library.preferences.setup).font(.callout.monospaced())
              .textSelection(.enabled)
          }
          if !library.newTree {
            Text("Pi will work directly in \(library.choice).").textSelection(.enabled)
          }
        }
        if !demo {
          Text(
            "Sending starts a Direct session. Pi and setup commands can use your account, network and files outside this project. Chat is saved locally."
          )
          .font(.callout).foregroundStyle(Color.primary.opacity(0.8)).fixedSize(
            horizontal: false, vertical: true
          )
          .accessibilityIdentifier("directNotice")
        }
        if library.creating { ProgressView("Preparing workspace").controlSize(.small) }
        if let error = library.error { Text(error).foregroundStyle(.red).textSelection(.enabled) }
      }.frame(maxWidth: 660, alignment: .leading).padding(.horizontal, 32)
      Spacer()
    }
  }

  private func browse() {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.prompt = "Choose"
    if panel.runModal() == .OK, let folder = panel.url { library.choose(folder.path) }
  }
}

private struct WorkspaceOptions: View {
  @Bindable var library: Library
  let repo: Repository
  @Environment(\.dismiss) private var dismiss
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("Worktree settings").font(.headline)
      Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
        GridRow {
          Text("Workspace")
          Picker("Workspace", selection: $library.choice) {
            if !repo.branches.isEmpty { Text("New worktree").tag("") }
            Text("Current checkout").tag(repo.path)
            ForEach(repo.worktrees.filter { $0 != repo.path }, id: \.self) { path in
              Text(path).tag(path)
            }
          }.labelsHidden().accessibilityIdentifier("workspace")
        }
        if library.newTree {
          GridRow {
            Text("Start from")
            Picker("Start from", selection: $library.base) {
              ForEach(repo.branches, id: \.self) { Text($0).tag($0) }
            }.labelsHidden()
          }
          GridRow {
            Text("New branch")
            TextField(
              "New branch", text: $library.branch,
              prompt: Text(
                library.draft.isEmpty ? "From the first message" : library.proposedBranch)
            )
            .accessibilityIdentifier("branch")
          }
        }
      }
      if library.newTree {

        Divider()
        Text("Project settings").font(.headline)
        WorktreeSettings(settings: $library.preferences)
        LabeledContent("Setup command") {
          TextField("Optional", text: $library.preferences.setup).labelsHidden()
            .accessibilityIdentifier("setup")
        }
        Text(
          "Applied to new worktrees for this project. Setup runs in zsh before the first message."
        ).font(.callout)
      }
      HStack {
        Spacer()
        Button("Done") { dismiss() }.keyboardShortcut(.defaultAction).controlSize(.large)
      }
    }.frame(width: 410).padding(20)
  }
}

struct WorktreeSettings: View {
  @Binding var settings: Preferences
  var body: some View {
    LabeledContent("Worktree folder") {
      TextField("Worktree folder", text: $settings.root).labelsHidden()
    }
    LabeledContent("Branch prefix") {
      TextField("Branch prefix", text: $settings.prefix).labelsHidden()
    }
  }
}
