# Tinker

Tinker is a native macOS app for working with coding agents. Run several Pi sessions side by side, review their changes and resume after quitting. Each new Git session gets its own worktree by default.

## Try it

Use an Apple Silicon Mac with Xcode 27.3 (27C47) and [mise](https://mise.jdx.dev/). Review [mise.toml](mise.toml) before trusting it.

```sh
mise trust
mise install
mise exec -- just run demo
```

Send `Wait for me` and press Stop when Pi starts waiting. Send a second message. Pi echoes it. This two-message demo uses real Pi, a scripted provider and a temporary folder. No sign-in needed.

**Direct mode is unsandboxed.** Use `just run` only with a trusted folder and a configured Pi account. Pi can run commands with your permissions, access files outside the project and send data to your provider. Model use may incur charges.

## Work on a project

1. Run `just run`. Select the root of a trusted checkout. Type a message and press Return to start a Direct session. Adjust the worktree settings below the message first if needed.
2. Review the diff in Changes. Session shows the net changes since the starting commit. Working shows staged, unstaged and untracked files.
3. Use the session menu to open the worktree in an editor or terminal. Ask Pi to commit, push or open a PR when ready. These actions use your local tools and credentials.
4. Close the session to keep it in the sidebar. Archive it to hide it. Worktrees and branches stay on disk unless you explicitly select cleanup.

See [Worktrees and saved sessions](docs/sessions.md) for configuration, recovery and cleanup.

## Develop

Run `just verify` on an available desktop. Run `just check` while using the Mac yourself. Prefix commands with `mise exec --` if mise is inactive in your shell.

Use [`just verify-live`](docs/verification.md#live-model-check) to opt in to two unsandboxed Pi sessions in a throwaway Git repo. It runs separately from normal verification and CI.

[Developer guide](docs/tooling.md) · [Verification](docs/verification.md) · [Direction](docs/DIRECTION.md) · [Roadmap](docs/MVP.md) · [Trust boundaries](docs/security-model.md)
