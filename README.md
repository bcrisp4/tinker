# Tinker

Tinker is a native macOS app for working with coding agents. The first version supports one local Pi conversation at a time. Pick a project, send a prompt, watch the reply arrive and stop a run. Closing the window ends the session. Project changes remain on disk.

## Try it

Use an Apple Silicon Mac with Xcode 27.3 (27C47) and [mise](https://mise.jdx.dev/). Review [mise.toml](mise.toml) before trusting it.

```sh
mise trust
mise install
mise exec -- just run demo
```

Click Start demo, send any message and press Stop when Pi starts waiting. Send a second message. Pi echoes it. This two-message demo uses real Pi, a scripted provider and a temporary folder. No sign-in needed.

**Direct mode is unsandboxed.** Use `just run` only with a trusted folder and a configured Pi account. Pi can run commands with your permissions, access files outside the project and send data to your provider. Model use may incur charges.

## Develop

Run `just verify` on an available desktop. Run `just check` while using the Mac yourself. Prefix commands with `mise exec --` if mise is inactive in your shell.

Use [`just verify-live`](docs/verification.md#live-model-check) to opt in to a real, unsandboxed Pi edit in a throwaway Git repo. It runs separately from normal verification and CI.

[Developer guide](docs/tooling.md) · [Verification](docs/verification.md) · [Direction](docs/DIRECTION.md) · [Roadmap](docs/MVP.md) · [Trust boundaries](docs/security-model.md)
