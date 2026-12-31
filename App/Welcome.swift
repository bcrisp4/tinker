import Conversation
import SwiftUI

struct Welcome: View {
  @Bindable var library: Library
  @State private var expanded = false
  private var demo: Bool { library.launch.demoHome != nil }

  var body: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          Label("New session", systemImage: "square.and.pencil").font(.largeTitle.weight(.semibold))
          VStack(alignment: .leading, spacing: 6) {
            Text("Project folder").font(.headline)
            HStack {
              TextField("Project folder", text: $library.path, prompt: Text("~/src/project"))
                .accessibilityIdentifier("project")
              Button("Choose...") { browse() }.keyboardShortcut("o")
            }.controlSize(.large)
          }
          if let repo = library.repository {
            options(repo)
          }
        }
        .frame(maxWidth: 480, alignment: .leading).padding(32).frame(maxWidth: .infinity)
      }
      VStack(alignment: .leading, spacing: 12) {
        Divider()
        Label(
          demo ? "Offline demo" : "Direct access",
          systemImage: demo ? "flask" : "exclamationmark.triangle"
        ).font(.headline)
        Text(
          demo
            ? "This temporary project uses a scripted provider."
            : "Only open trusted projects. Pi and setup commands can change files outside this folder and use the network with your account's permissions. Chat is saved locally."
        )
        .fixedSize(horizontal: false, vertical: true)
        if let error = library.error {
          Text(verbatim: error).foregroundStyle(.red).textSelection(.enabled)
        }
        HStack {
          Button(demo ? "Start demo" : "Start direct session") { library.create() }
            .accessibilityIdentifier("start").buttonStyle(.borderedProminent).controlSize(.large)
            .disabled(library.path.isEmpty || library.inspecting)
          if library.creating || library.inspecting { ProgressView().controlSize(.small) }
        }

      }.frame(maxWidth: 480, alignment: .leading).padding(.horizontal, 32).padding(.bottom, 24)
        .frame(maxWidth: .infinity)
    }
    .disabled(library.creating)
    .task(id: library.path) { await library.inspect() }
  }

  @ViewBuilder private func options(_ repo: Repository) -> some View {
    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
      GridRow {
        Text("Session")
        TextField("Session name", text: $library.name, prompt: Text(library.title))
          .accessibilityIdentifier("sessionName")
      }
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
          TextField("New branch", text: $library.branch, prompt: Text(library.proposedBranch))
            .accessibilityIdentifier("branch")
        }
      }
    }
    if library.newTree {
      if repo.dirty {
        Label("Uncommitted changes stay in the original checkout.", systemImage: "info.circle")
      }
      Button("Project settings", systemImage: expanded ? "chevron.down" : "chevron.right") {
        expanded.toggle()
      }
      .buttonStyle(.plain).accessibilityValue(expanded ? "Expanded" : "Collapsed")
      if expanded {
        VStack(alignment: .leading, spacing: 10) {
          WorktreeSettings(settings: $library.preferences)
          TextField(
            "Setup command", text: $library.preferences.setup,
            prompt: Text("Optional setup command")
          )
          .accessibilityIdentifier("setup")
          Text("Saved for this project. Runs in each new worktree using zsh before Pi starts.")
            .font(.callout)
        }.padding(.top, 6)
      }
      if !expanded && !library.preferences.setup.isEmpty {
        Text("Run setup: \(library.preferences.setup)").font(.system(.callout, design: .monospaced))
          .textSelection(.enabled)
      }
    } else {
      Text("Pi will work directly in \(library.choice). Other sessions here share the same files.")
        .textSelection(.enabled)
    }
  }

  private func browse() {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.prompt = "Choose"
    if panel.runModal() == .OK, let folder = panel.url { library.path = folder.path }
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
