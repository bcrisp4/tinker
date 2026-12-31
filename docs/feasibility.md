# A native Mac agent app with user-defined panels

31 December 2026

**Prototype one native inspector.** Reuse Pi for the agent loop. Give the agent a way to describe a view over approved data and let the Mac app render it. The deciding question is whether the second useful panel can be added conversationally without shipping new application code.

## What already exists

| Project | What to borrow |
| --- | --- |
| [Pi Roam](https://github.com/earendil-works/pi/blob/main/apps/roam/docs/pi-roam.md) | The closest match. Agents can create and apply plugins. The coding UI offers [side panes](https://github.com/earendil-works/pi/blob/main/apps/roam/docs/recipes.md#i-want-a-header-item-or-a-side-pane-in-a-session). Separate [HTML widgets](https://github.com/earendil-works/pi/blob/main/apps/roam/plugins/html-widgets/README.md) run in sandboxed frames and keep version history. Its [Mac app](https://github.com/earendil-works/pi/blob/main/apps/roam-mac/README.md) hosts the web UI in SwiftUI. Try this first if web content feels good enough. |
| [Claude Code mods](https://claude.com/resources/articles/claude-code-mods) | Anthropic explicitly describes a CI status pane. Copy the ask-to-customise interaction. Mods run with Claude Code's privileges, which makes them a poor default for unattended installation. |
| [PiCode](https://github.com/hieunc229/Pie) | An MIT-licensed SwiftUI client using Pi RPC. Assess it as a starting point for session handling, streaming and keyboard navigation before writing a transcript view. |
| [T3 Code's Pi adapter](https://github.com/pingdotgg/t3code/blob/a594e16db91fe8ba2f58bde59044c42d009e3546/packages/provider-pi/src/server/adapter.ts#L519) | It injects its own permission hook for supervised sessions. Budget for approval handling, interruption and session recovery even when reusing a harness. |
| [Vercel json-render for Swift](https://github.com/vercel-labs/json-render/blob/main/swift/JSONRender/README.md) | A working design for native components, data bindings and actions. Evaluate a small subset before designing a UI language. |

## Where to draw the boundary

Keep project and session navigation on the left, conversation and review in the centre, and one collapsible [Mac inspector](https://developer.apple.com/videos/play/wwdc2023/10161/) on the right. Panels share the inspector. The app owns focus, shortcuts, accessibility, credentials, approvals, stop and undo. Start with tool output and diffs. Defer a terminal until interactive shell use justifies it.

Give Pi one trusted tool, `propose_panel`. It returns a versioned description containing native components, named data sources and allowed interactions. The host validates it, previews it and lets the user pin it to the project. Only the host can grant access. Keep the previous working version and a way to start with panels disabled. Replaying a conversation must never reinstall a panel or repeat an action.

### GitHub Actions panel

1. The host offers read-only operations to list runs, list jobs and fetch a job's log. It binds them to the selected repository and holds the credential. [GitHub's job API](https://docs.github.com/en/rest/actions/workflow-jobs) supports fine-grained Actions read access and returns a short-lived redirect for log downloads.
2. The agent composes a run list, a failed-jobs filter and a text viewer. The host refreshes visible status and fetches logs on selection, even when the agent is idle. Start with completed logs. Live tailing needs separate verification.
3. Treat logs as untrusted text. Keep them out of model context unless the user shares a selection. Rerunning a job requires a separate write capability and a host-owned confirmation.

**A new view and a new integration have different costs.** If GitHub access is missing, the agent can draft an adapter for review. It cannot safely grant itself credentials. For genuinely novel interactions, explore [MCP Apps](https://modelcontextprotocol.io/extensions/apps/overview) in an isolated web view with explicit network and tool permissions.

## Risks that could change the decision

1. **Authority.** A separate Pi process gives crash isolation. [Pi and its extensions inherit the launching account's access](https://github.com/earendil-works/pi/blob/v1.12.0/packages/coding-agent/docs/security.md). A shell that can change the app's grants or read the same credentials defeats panel restrictions. Isolate the runtime from both before using untrusted projects. If built-in sandbox and approval policies matter more than Pi compatibility, evaluate [Codex app-server](https://developers.openai.com/blog/codex-as-a-platform) first.
2. **Scope.** Repeated requests for special components could turn the app into a UI framework. Test a second domain, such as a reading queue over an approved feed, with the same list, filter and detail controls. Track every change needed in Swift.
3. **Responsiveness.** Batch transcript updates, bound log buffers and pause hidden panels. Profile scrolling, typing and cancellation while a large log arrives. Check keyboard navigation and VoiceOver with the inspector open.

## Evidence and decision test

On this Mac, Pi 1.12.0 ran offline with a scripted provider and a temporary tool. Swift decoded one proposal from 29 [RPC event records](https://github.com/earendil-works/pi/blob/v1.12.0/packages/coding-agent/docs/json.md), rejected a substituted `shell.exec` source and rendered a SwiftUI list offscreen with fixture rows. Pi's [RPC UI](https://github.com/earendil-works/pi/blob/v1.12.0/packages/coding-agent/docs/rpc-extension-ui.md) cannot render arbitrary terminal components. The tool-result path needs no Pi fork.

The later GitHub panel trial should use a real model and read-only GitHub access. Ask for the Actions panel, then ask for a separate list of the slowest jobs on the current branch. Restart the app, revoke access and restore the previous layout. Continue if the second view needs no host edit, a revoked panel loses access immediately, and a broken panel leaves chat usable. Live data, model reliability, isolation and interactive performance remain unverified.
