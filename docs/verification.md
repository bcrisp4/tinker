# How we know a change works

[First usable version](MVP.md) · [Tool choices](tooling.md)

**A claim needs an observation that would be different if the claim were false.** Before coding, write down the user's expected outcome and the most convincing way the app could appear to deliver it while being wrong.

## What counts as evidence

| Claim | Misleading success | Check outside the implementation |
|---|---|---|
| Stop cancels work | The spinner disappears while the tool continues. | Start a controlled long-running tool. Observe it start. Press Stop, verify termination independently, release the fixture and check that no late write occurs. Send a new prompt. |
| Edits stay in the session | The diff view hides changes elsewhere. | Use two clean worktrees on different branches. Edit the same file differently. Compare file contents and Git status from outside the app, including the original checkout. |
| A panel survives restart | The view still holds the value in memory. | Quit the owning process, relaunch with the same test data, inspect the panel and confirm no action ran twice. |
| Only selected text reaches the model | The UI shows a short excerpt but sends the whole log. | Put distinct markers inside and outside the selection. Inspect the request received by the scripted provider. Require the first marker and reject the second. |
| A revoked permission stops requests | The UI hides a result that was still fetched. | Confirm one permitted request reaches a recording service. Revoke, trigger another refresh and wait for its terminal outcome. The service must receive no second request. |
| The session is sandboxed | The policy engine says deny. | Run the real agent and its children under the real provider. Test permitted and denied file, network and credential access with synthetic canaries and host-side observations. |

## A repeatable development loop

1. **Specify.** Turn the request into a short example with an initial state, user action, visible outcome and independent evidence. Resolve material ambiguities before encoding them as tests.
2. **Reproduce.** Run the smallest meaningful check against the old behaviour. Confirm the failure is caused by the mismatch. A build failure or missing fixture doesn't count.
3. **Implement.** Use Swift Testing for pure decisions. Drive time, IDs, provider events and faults as inputs. Keep the production state machines and adapters on the path being tested.
4. **Exercise.** Launch the built app. Use the actual controls. Inspect the relevant external effect and the rendered result. Review the failure path too. Use synthetic data in a clean, reproducible workspace.
5. **Challenge.** For a critical guarantee, deliberately break the behaviour in a disposable copy. If verification stays green, improve the check. Restore the change and rerun after the last edit.
6. **Report.** Tie each claim to what ran, what happened and the evidence. List skipped checks by count and reason. Label any remaining gap unverified.

## Current checks

For contrast failures, run `just test-contrast` first. It drives the same stop and continue journey with the full native accessibility audit in a separate light-mode app rendered at low resolution. This catches thin text a Retina display can hide. The temporary Info.plist affects only the test build. The Mac keeps its display settings.

`just verify` includes this check and the full suite in the usual display configuration. On failure, look for the affected text in the `Accessibility audit` output and inspect the element capture locally. Keep screenshots private.

1. Run `just verify` from the checkout. It launches the built app. The direct-access test exercises invalid paths, the Send Direct warning and button and unexpected process exit with a harmless executable. The conversation test types a temporary project path, submits using Return, observes streamed text while Pi is still busy and presses Stop.
2. Check the separate receipts. A real Pi tool writes the submitted text into `started` in the selected directory and blocks until its cancellation signal fires. Only that signal permits `cancelled`. The test reads both files, checks the partial reply is retained and requires a second, unique message to come back through the same provider. The test deletes its temporary project on exit.
3. The worktree test checks the draft has no Pi history or worktree. It keeps Alpha busy while Beta edits the same file. It checks both versions and the pre-existing local draft independently. After relaunch, the provider reads the first prompt from each conversation. The test checks inline rename, cancellation, persistence after relaunch and regenerating a different session's name without switching chats. It also checks dirty removal refusal, archive and restore. A separate test fails setup, supplies the missing prerequisite, retries, checks the empty chat and review headers stay at the top, and removes the clean worktree.
4. Review the printed run directories. The Swift report is XML. UI output includes a build log, a private result bundle, summaries and selected window images. A green run requires all four named UI journeys, zero skips and the expected captures. The completed conversation gets a native accessibility audit. Use the [interface review](interface.md#review-the-window) to check the window captures, including the project chooser, draft and diff.

This proves cooperative cancellation in this tool. A Direct command can leave children running or complete external actions before Stop. The demo cannot prove provider authentication or model quality. Live checks require a separate decision about credentials, data exposure and cost.

## Live model check

Run `just verify-live` explicitly on an available Mac desktop with a working Pi account and default model. This uses the Release app and your normal Pi configuration. **Direct mode is unsandboxed.** The test sends four synthetic prompts and file contents to your provider. It can cost money. The temporary Git repo protects against accidental edits to your checkout but cannot contain the agent.

1. The command creates a Git repo with two checklist items and a random file reference. XCUITest starts Alpha and Beta in separate worktrees. Each prompt requests a different edit and supplies a distinct word for Pi to remember. The app must show the correct addition in the diff and the file reference in Pi's reply.
2. Quit and relaunch through XCUITest. Both diffs and replies must return. Each follow-up asks Pi to recall its own word without tools. Each turn has a 180 second deadline. Request removal of a dirty worktree, verify refusal, archive it without removal and restore it.
3. Outside the app, inspect Git's worktree registrations, branch names, commits, file bytes and status including ignored files. Require an untouched original, only the expected edit in each worktree and two saved Pi histories, each with exactly two user messages and no tool call during recall.
4. The runner removes the disposable project, worktrees, database and histories on exit. Inspect the printed `.artifacts/live.*/` directory for both diffs, window captures and test results. Keep them private.

The live test has a separate Xcode scheme and test bundle. The default scheme, `just verify` and GitHub Actions use only offline tests. The live command refuses to run when `CI` or `GITHUB_ACTIONS` is set to a non-empty value.

## While away from the Mac

XCUITest uses the Mac's foreground desktop. Leave an active, awake, logged-in and unlocked session on a physically secure Mac. Keep other input and UI jobs off that desktop. Prefer an isolated runner for longer absences. Do not disable the screen lock or grant broad accessibility permissions to the app. Approve Apple's Enable UI Automation prompt in person if it appears. The Mac may request authorisation again later. No separate desktop-control plugin is required for these tests. Git signing and interactive provider logins may still need the user.

## Keep the tests honest

- Use a real Pi subprocess with [Pi's scripted provider](https://github.com/earendil-works/pi/blob/v1.12.0/packages/ai/src/providers/faux.ts) for repeatable tool calls, streaming, failures and cancellation. The [Pi protocol](https://github.com/earendil-works/pi/blob/v1.12.0/packages/coding-agent/docs/rpc.md) distinguishes acceptance from completion. Test transport faults separately using malformed or interrupted streams.
- Give controls stable accessibility identifiers. Check labels, focus, keyboard navigation and rendered output. Wait for observable states with deadlines. Use a controllable pause to exercise races. No sleeps or retries to turn failures green.
- Keep time, process handles and app storage unique per run. Serialise UI tests sharing a desktop. Never share personal Pi sessions, Git credentials or browser profiles. Keep test-only providers out of release builds.
- When investigating a failure, record the commit, local changes, tool versions, scenario and pass/fail/skip counts. Check required test identifiers actually ran. Reject stale results, empty selections, missing reports, unexpected skips and crashes. Preserve the test command's exit status through any log formatter.
- Keep raw logs, recordings and `.xcresult` bundles private. Export only the necessary reviewed evidence. Xcode failure attachments can capture the whole desktop.

## Reading the evidence

For Swift Testing targets, run `swift test --disable-xctest --xunit-output results.xml` in the package directory. Keep XCTest targets in the Xcode test plan. On Swift 6.4.4 the XML counted one parameterised function with two inputs as one test. Record the exercised cases separately when they matter.

For UI tests, pass a unique `-resultBundlePath` to xcodebuild. After checking its exit status, inspect the bundle. The following commands use `$bundle` for that path.

```sh
xcrun xcresulttool get test-results summary --path "$bundle"
xcrun xcresulttool get test-results tests --path "$bundle"
xcrun xcresulttool export attachments --path "$bundle" --filter 'ReviewedWindow*' --output-path "$evidence"
```

Use `ReviewedWindow` as the name prefix for deliberately attached window captures. Inspect them before sharing. A filename cannot guarantee the image is safe.

## Merge and release

Run the same offline checks on a fresh Mac runner. Protect required checks and review changes to tests, permissions, workflows and baselines alongside production code. Keep signing credentials and live services out of pull request jobs. Run hardware-dependent checks on a trusted Mac for changes to those boundaries.

For release candidates, repeat the core workflow in the packaged app under a clean profile. Check signing, entitlements, first launch, permissions, state migration and recovery. An offline scripted run proves the integration under that script. A successful live trial proves that particular task with that provider. Neither establishes general model reliability.
