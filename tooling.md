# Engineering tools for the first release

[MVP](MVP.md) · [Verification workflow](verification.md)

## Use from the first change

| Job | Recommendation | What to enforce |
|---|---|---|
| Reproducible setup | mise, just, [XcodeGen](https://github.com/yonaskolb/XcodeGen), SwiftPM | Pin tools, Pi and the Xcode build. Commit the project spec, shared test plans and applicable lockfiles. Generate the project in each worktree. Use locked resolution in CI. |
| Type checking | Swift 6 language mode in every target | Complete concurrency checking and warnings as errors for our code. Build the app and tests. Compile Release too. |
| Formatting | Xcode's [swift-format](https://github.com/swiftlang/swift-format) | One formatter. Check app, packages, tests and manifests with `xcrun swift-format lint --strict`. Exclude generated code and dependencies. |
| Linting | [SwiftLint](https://github.com/realm/SwiftLint), Semgrep, ShellCheck | Start with selected correctness rules such as discarded observers, unhandled throwing tasks and force casts. Use local Semgrep rules for forbidden dependencies in the core. Give each custom rule a failing and passing example. |
| Logic and adapters | [Swift Testing](https://github.com/swiftlang/swift-testing) | Parameterised decisions, deterministic event sequences, fake clock, real disposable Git repos and Pi RPC. Compile package targets with explicit dependency import checks. |
| Native behaviour | [XCTest and XCUITest](https://developer.apple.com/documentation/xcode/testing), [accessibility audits](https://developer.apple.com/documentation/accessibility/performing-accessibility-audits-for-your-app) | Critical journeys in the built app. Check keyboard and focus, window screenshots, light and dark appearances and narrow widths. Include a manual VoiceOver pass before release. |
| Evidence | xcodebuild, [xcresulttool](https://developer.apple.com/documentation/xcode-release-notes/xcode-16_3-release-notes), xccov | Save each run separately. Inspect failures and attachments. Use coverage to find risky omissions. A percentage cannot prove the assertions are meaningful. |
| Supply chain | [Gitleaks](https://github.com/gitleaks/gitleaks), [Trivy](https://trivy.dev/docs/latest/coverage/language/swift/), Dependabot | Check staged changes and PR history for secrets. Scan resolved Swift dependencies on change and nightly. Verify that the scanner found the expected packages. Track the Pi runtime separately. |
| CI | GitHub Actions, actionlint, zizmor | Pin actions to full SHAs. Use minimal permissions, no persisted checkout credentials and no personal runner for untrusted PRs. See [GitHub's security guidance](https://docs.github.com/en/actions/reference/security/secure-use). |

## Tools worth adding

The following CLIs were absent from PATH, Homebrew's installed formulae and mise's installed tool list on 31 December 2026. No tools were installed.

1. **Gitleaks** before recording any fixtures. Redact output. Use synthetic data even when a scan passes.
2. **SwiftLint** with the first Swift target. Use `only_rules` for checks that complement the compiler and formatter.
3. **Trivy** with the first external dependency or container image. Verify the pinned release and run it without giving it registry credentials for local scans.

Later candidates are [Periphery](https://github.com/peripheryapp/periphery) for dead code and [Peekaboo](https://github.com/openclaw/Peekaboo) for exploratory Mac automation if the available computer controls prove insufficient. Both are absent. Desktop automation has substantial privacy implications. Keep it outside the app and CI.

The installed [Xcode MCP bridge](https://developer.apple.com/documentation/xcode/giving-external-agents-access-to-xcode) is worth trying for agent-driven debugging and previews. Authorisation is separate. Keep the command-line workflow usable without MCP. [MobileBuildMCP](https://github.com/getsentry/MobileBuildMCP) is another option, currently absent. Avoid maintaining two build interfaces until a concrete gap appears.

## Add depth as specific risks appear

| Trigger | Technique |
|---|---|
| First lifecycle or permission rules | Use [PropertyBased](https://github.com/x-sheep/swift-property-based) for generated event sequences, shrinking and replayable seeds. Keep a minimal regression example for each real bug. |
| First permission boundary | Mutate a critical guard in a disposable copy. Remove a revocation check or swap an approval target. Require the relevant test to fail for that reason. Keep this targeted. |
| First untrusted decoder | Seed with valid and malformed messages. Check chunk boundaries, truncation, nesting limits and unknown versions. Trial [PropertyTestingKit](https://github.com/doordash-oss/PropertyTestingKit) for coverage-guided fuzzing. Assert malformed input never grants access or starts a tool. |
| First concurrent process adapter | Run [Thread Sanitizer and Address Sanitizer](https://developer.apple.com/documentation/xcode/diagnosing-memory-thread-and-crash-issues-early) in separate test plans. Exercise cancellation, crashes and stale replies. |
| First streaming transcript | Use Instruments, signposts and [XCTest metrics](https://developer.apple.com/documentation/xctest/xctossignpostmetric) for launch, first rendered output, Stop latency and memory under a large transcript. Establish baselines in Release on known hardware. Keep model latency separate. |
| First stable visual components | Trial [SnapshotTesting](https://github.com/pointfreeco/swift-snapshot-testing) on a pinned OS with fixed fonts, locale and data. Review image diffs. Never automatically accept new baselines. |
| Pi upgrade or storage migration | Replay the same sessions through both versions and compare user-visible outcomes. Check migration on copies of real-format, synthetic histories. |

The Swift test libraries above are candidate package dependencies. Check compatibility and maintenance before adopting any of them.

## Machine and CI notes

- The local Mac has Xcode 27.3 (27C47), Swift 6.4.4, Pi 1.12.0 and XcodeGen 2.49.1 on the normal command path. mise also holds XcodeGen 2.46.0. Pin one version. actionlint 1.7.12 and zizmor 1.32.0 worked when explicitly selected through mise.
- GitHub's [xcode-27 runner inventory](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md) lists 27C47. Select it explicitly and check the actual build at startup. Prove the native UI job on that runner before requiring it. Use a separate trusted Mac for provider checks the hosted runner cannot perform.
- [CodeQL's support matrix](https://codeql.github.com/docs/codeql-overview/supported-languages-and-frameworks/) lists Swift through 6.3. Defer a required Swift CodeQL job until the chosen version supports our compiler and demonstrably extracts the application targets.
- `xcodebuild -checkFirstLaunchStatus` returned 69. Xcode reported an older CoreSimulator and a CoreDevice symbol mismatch. Native Mac tests worked. Complete [Xcode component setup](https://developer.apple.com/documentation/xcode/downloading-and-installing-additional-xcode-components) before relying on a clean machine baseline.
