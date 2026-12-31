# Developer guide

[Start here](../README.md) · [Mac interface](interface.md) · [Evidence guide](verification.md)

## Setup

1. Select Xcode 27.3 (27C47) on an Apple Silicon Mac. Complete Xcode's first launch in person if prompted. The app targets macOS 14 or later. Other OS versions need separate verification.
2. Review and trust `mise.toml`, run `mise install`, then `mise exec -- just doctor`. The tool list includes Pi, XcodeGen, just, SwiftLint, ShellCheck, actionlint, zizmor, jq and Gitleaks. Xcode supplies Swift 6, swift-format and XCTest.
3. Use a dedicated Git worktree per change. Run setup there too. Each checkout generates its own Xcode project, SwiftPM build, DerivedData and evidence. The UI suites use a separate app bundle ID so launching a test leaves an open development session alone. Run one UI suite at a time on the desktop.

## Commands

| Command | What it does |
|---|---|
| `just` | List available recipes. |
| `just setup` / `just doctor` | Install pinned tools and check the environment, or check only. |
| `just generate` | Create Tinker.xcodeproj from project.yml. Change the spec to change the project. |
| `just build` / `just release` | Compile Debug or Release with warnings as errors and local ad hoc signing. |
| `just run demo` | Launch the scripted two-prompt scenario in a fresh temporary directory. |
| `just run` | Launch the project picker with Direct mode available. |
| `just format` / `just lint` | Apply Swift formatting or check formatting, Swift rules, imports, shell and workflows. |
| `just test` / `just sanitize` | Run Swift Testing, or run it separately with Address and Thread Sanitizers. |
| `just test-contrast` | Check the completed conversation at low resolution in light mode. Requires the active desktop. |
| `just test-ui` | Drive the native app using XCUITest. Takes over the active desktop. |
| `just check` | Run lint, runtime tests and a Debug build. |
| `just secrets` | Scan staged changes and reachable history with redaction. Stage new files first. |
| `just verify` | Run doctor, check, secret scans, Release build, low-resolution audit and full offline UI suite. |
| `just verify-live` | [Opt in to a real model edit](verification.md#live-model-check). Runs four Direct prompts on the active desktop. May incur charges. |

For a focused test run `mise exec -- scripts/test --filter stopRequiresConfirmation`. Use `just verify` before committing. Generated output lives under `.build/`, `Runtime/.build/` and `.artifacts/`. Xcode component warnings can affect other targets even when native Mac tests pass.

## Where changes belong

- `Runtime/Sources/Conversation` owns the state transitions. It imports no modules. The Swift frontend checks this during lint. A clean import list alone cannot prove purity.
- `Runtime/Sources/PiRPC` owns Pi's process and [RPC protocol](https://github.com/earendil-works/pi/blob/v1.12.0/packages/coding-agent/docs/rpc.md). Each session has at most one active prompt. An acknowledgement accepts a request. Wait for settlement before sending another.
- `Runtime/Sources/LocalHost` implements the workspace and session store ports with the system Git and SQLite. See [session storage](sessions.md).
- `App` owns folder selection, consent, the connection lifetime and presentation. The release build has no demo launch path. `just run` supplies the pinned executable. When launched independently the app defaults to /opt/homebrew/bin/pi.
- `UITests` and `LiveUITests` share the `UIFlows` helpers. Each suite drives the real window. `Fixtures/demo.ts` runs in Pi under a temporary home with no inherited credentials and built-in tools disabled. Offline mode disables startup network operations. It does not implement a network sandbox.

Direct sessions use local Pi authentication and default model settings. The client switches off project-local configuration, automatic extension discovery, MCP, skills, prompt templates and context file loading. Native Pi tools can still read files and run commands. There is no per-tool approval screen.

## CI

[GitHub Actions](../.github/workflows/ci.yml) runs the same `just verify` on pushes and pull requests. GitHub [lists the arm64 label](https://github.com/actions/runner-images) and [Xcode build](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md). Recheck both before tool upgrades. The workflow uses read-only checkout, no persisted Git credentials, pinned actions and no live provider. Keep raw desktop captures local. Confirm the hosted UI run before making it a required check.

Dependabot covers actions. Review mise and Pi pins separately. Add a resolved dependency scan when the first third-party Swift package appears. The current Swift targets depend only on local code and Apple frameworks.
