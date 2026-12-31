---
name: verify
description: Verify changes to Tinker for macOS before reporting success or committing. Use for runtime, UI, fixture, build and CI changes, or when asked for end-to-end evidence.
---

1. Read [the evidence guide](../../../docs/verification.md). State what a user should observe and one way the UI could falsely suggest success. Pick an independent observation for that risk.
2. Run the narrowest relevant check first. For changed behaviour, demonstrate a failing case before the fix. Use an isolated project with synthetic data. Never start a live Direct session to run this skill.
3. Run `just verify` from this checkout after the last edit. The UI tests take the active desktop. Respect its exit code. If the Mac is unavailable, run `just check` and label the UI unverified.
4. Inspect the fresh XML and UI summary in the run directories printed by the commands. Confirm the intended cases ran with no skips. Inspect the relevant window PNGs using `windows/manifest.json`. Keep raw bundles private because failures can include the desktop.
5. For behaviour outside those tests, exercise it in the built app with `just run demo` or add a focused scenario. For CI edits, distinguish local validation from a hosted run. Report observations, counts, skipped checks with reasons, and unverified gaps.
