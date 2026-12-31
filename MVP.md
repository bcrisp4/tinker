# First usable version

**Ask Pi to make a small change in a disposable repo, review the diff and ask for a custom panel showing the files that changed.** Quit and reopen the app. The session, diff and panel should still be there.

This proves the two things the product depends on. We can use it for real coding work, and the agent can add something useful without rebuilding the app.

## Three small changes, each usable on its own

| Change | What we can try | Evidence required |
|---|---|---|
| 1. Native conversation | Pick a folder, send a prompt, see Pi stream a reply and stop it. | XCUITest drives the built app and real Pi with a scripted, offline provider. Observe partial output, cancel during a controlled pause and complete a second prompt. |
| 2. Real coding session | Give one session its own worktree. Edit a file, review the diff and resume after quitting. | Independently read both checkouts with Git. Confirm only the intended file changed, the original stayed clean and reopening did not repeat the edit. |
| 3. Agent-created panel | Ask for a changed-files inspector, then a second view filtered to tests. Pin, remove and restore it. | Both use the same native list and read-only data source. No rebuild. An unauthorised action gets rejected and chat keeps working. |

Try the first change with a real model as soon as it works offline. Keep a small, opt-in live check against a throwaway repo. Test the result on disk. Model wording can vary.

**Why start with Git?** It gives us real data and an independent way to check the result without GitHub credentials. Use the same approach for the [GitHub Actions panel](architecture.md#first-proof) next.

## Smallest useful foundation

- Use one XcodeGen project for the SwiftUI app and UI tests. Use one local Swift package for the pure core, adapters and their tests. Keep the host independent of the window. Start in one process.
- Use the installed Pi executable through RPC. Run deterministic checks with a fresh agent directory, synthetic data, explicitly loaded fixtures and no inherited credentials.
- For an early local trial, offer **Direct** only by explicit choice. Make the mode visible. A disposable repo protects the original work from accidental edits. It cannot contain a shell. Defer untrusted projects and unattended runs until real isolation passes the [security checks](security-model.md).
- Start with one native panel location. Defer executable extensions, HTML, a terminal, remote hosts and scheduling. The first panel needs no plugin runtime.

## Before the first feature

1. Initialise local Git, record the design baseline and use feature worktrees.
2. Pin the [toolchain](tooling.md). Generate the app project from source. Give each worktree independent builds, dependencies and app data.
3. Start the first change with a failing acceptance test. Make it the first [verification workflow](verification.md). Add the agent instructions alongside the commands they describe.

The first milestone includes its own working checks. No separate infrastructure milestone is needed.
