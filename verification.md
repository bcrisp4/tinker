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

An agent should be able to repeat this from a clean checkout. Keep a short `AGENTS.md` routing changes to the relevant design notes and commands. Add a repo `verify` skill to select the right scenario, inspect the result and report gaps. Put executable logic in the same scripts used by CI.

## Proposed commands

These are the interface to build with the first feature. They aren't installed yet.

| Command | Contract |
|---|---|
| `just doctor` | Report tool versions, selected Xcode, missing components, Pi compatibility and UI availability. Make no system changes. |
| `just check` | Format check, lint, compile with warnings as errors, pure tests and fast adapter checks. Aim for under 10 seconds warm. |
| `just run <scenario>` | Launch the real app with isolated data and a named scenario. Reproduce the same state a UI test uses. |
| `just verify` | Run the offline checks, real Pi contract, Git fixtures and native UI smoke test. Fail for missing required evidence. Aim for under two minutes warm. |
| `just verify-live` | Separately run the authorised provider on a disposable repo with a cost limit. Never substitute fixtures for this check. |

## Keep the tests honest

- Use a real Pi subprocess with [Pi's scripted provider](https://github.com/earendil-works/pi/blob/v1.12.0/packages/ai/src/providers/faux.ts) for repeatable tool calls, streaming, failures and cancellation. The [Pi protocol](https://github.com/earendil-works/pi/blob/v1.12.0/packages/coding-agent/docs/rpc.md) distinguishes acceptance from completion. Test transport faults separately using malformed or interrupted streams.
- Give controls stable accessibility identifiers. Check labels, focus, keyboard navigation and rendered output. Wait for observable states with deadlines. Use a controllable pause to exercise races. No sleeps or retries to turn failures green.
- Keep time, process handles and app storage unique per run. Serialise UI tests sharing a desktop. Never share personal Pi sessions, Git credentials or browser profiles. Keep test-only providers out of release builds.
- Record commit, dirty diff identity, tool versions, scenario, random seed, duration and pass/fail/skip counts. Check required test identifiers actually ran. Reject stale results, empty selections, missing reports, unexpected skips and crashes. Preserve the test command's exit status through any log formatter.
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
