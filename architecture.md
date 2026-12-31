# How the app fits together

[Project direction](DIRECTION.md) · [Feature map](feature-map.md)

Start with a Mac app containing a host that can run without a window. Give the host a small interface for submitting commands, reading current state and following changes. Local calls are enough initially. A remote connection can implement that same interface later.

## Six concepts worth keeping separate

| Concept | Question it answers |
|---|---|
| Project | Which sessions, repositories and preferences belong together? |
| Session | Which conversation are we continuing? |
| Run | Which attempt to do work can we start, interrupt or inspect? |
| Host | Which trusted machine owns this run, its records and its permissions? |
| Workspace | Where does this session keep its files and unfinished changes between runs? |
| Execution environment | Where do processes run, and which files, services and network destinations can they reach? |

One session can have many runs. A run binds to one host and a specific workspace, if needed. A project can exist without Git. A schedule starts an ordinary run with a recorded trigger. Moving work to a different host requires an explicit handover.

Choose the workspace independently of how the agent runs. A local process starts in the session's worktree. A sandbox mounts that same worktree as its working directory. Restarting the agent keeps the session's edits.

## Sans-IO inside, adapters at the edges

The UI, an agent tool and a timer can all request the same operation. The host identifies the caller. A message cannot declare itself to be a human approval.

```text
   User command       Agent request       Timer fired
         |                  |                  |
         +------------------+------------------+
                            v
              Host authenticates the input
                            |
                            v
        Pure decision (state + input → new state + effects)
                            |                         ^
                            v                         |
              Host saves pending work           Result or failure
                            |                         |
                            v                         |
              Check permission, run adapter ──────────+
```

An effect describes work to do, such as fetching a log. The core never calls a service, reads a clock, allocates a random ID or waits. Supply time, IDs, observed revisions and failures as inputs. Keep separate state machines for run lifecycle, workspace ownership and approvals. Add others when a workflow needs them.

| Boundary | Core decides | Adapter does |
|---|---|---|
| Agent | Start, steer, cancel, settle | Translate Pi RPC and report process exit |
| Workspace | Choose revision, attach, retain or release | Inspect Git, manage worktrees and expose files |
| Execution | Require a set of protections or refuse to start | Provision the environment, enforce limits, stop processes |
| Integrations | Check caller, target, input, grants and approval | Fetch GitHub data, inject credentials, submit a specific change |
| Persistence and time | Decide what must survive, what is due and what can be retried | Store state, wake timers and deliver results |

The core owns the types on both sides of each port. A GitHub review deserves a typed operation. Passing through a shell command or a raw HTTP request would give away too much authority. Keep Pi events, GitHub payloads and SwiftUI types inside their adapters.

### When a review goes stale

1. You approve a review on PR 42 at commit A. The host records the exact draft, repository, account and revision.
2. The GitHub adapter observes commit B. The core marks the draft stale and requests a new decision. It emits no submission.
3. After you confirm the updated draft, bind the review to the [explicit commit](https://docs.github.com/en/rest/pulls/reviews). Checking just before submission cannot prevent a concurrent push. Require a server-side condition for operations that must only affect the current head.
4. If GitHub might have accepted the review before a disconnect, record the outcome as unknown. Check GitHub before retrying. Ask if the outcome is still ambiguous.

## What survives a disconnect

The host tracks runs, approvals, workspaces and action receipts. Pi can own its native conversation history. Store the association and the exact excerpts the user chose to retain. Stream bulky terminal output and logs separately, with bounded buffers. A log flood must never delay Stop.

Save consequential intent and pending work together before dispatch. Use a stable request ID to recognise duplicates. On reconnect, read a snapshot and resume updates from its position. Replaying history never performs work. Keep cancellation available even when an adapter hangs. A lost connection is not a confirmed stop.

Start with one local store. No distributed queue, universal plugin framework or full event sourcing is required.

## Where trust ends

The [security model](security-model.md) defines two independent boundaries. The session mode governs Pi and its shell. Executable app extensions always run separately with their own restrictions. A [Pi extension](https://github.com/earendil-works/pi/blob/v1.12.0/packages/coding-agent/docs/extensions.md) runs inside Pi and shares its access. Use a trusted adapter to expose approved operations to Pi. Never load a generated app tool as an in-process Pi extension.

**In a sandbox**, assume the entire agent process, its extensions, its shell and the repository are untrusted. Keep host policy, secrets, approval UI and other sessions outside. Enforce limits at the OS or VM boundary and again on every host operation. A fake adapter can demonstrate the decision to deny access. Only a real environment can show that access was blocked.

**In direct mode**, commands can use the launching account's authority, including credentials already on disk. App permissions only govern app-mediated operations. Warn before launch, label the session persistently and exclude this mode from unattended runs by default. Never use it as a fallback. See [Pi's security model](https://github.com/earendil-works/pi/blob/v1.12.0/packages/coding-agent/docs/security.md).

**For every protected operation**, apply [least privilege](https://genai.owasp.org/llmrisk/llm062025-excessive-agency/). Host policy, project grants and the caller's permissions must all allow it. Agents also inherit the run's limits. Check again at dispatch. Bind approval to the exact action, data, target and revision. Record who did what without logging secrets.

Revoke future access at the owning host. Stop the environment if an existing mount or open connection cannot be withdrawn. Show a remote revocation as pending until confirmed. It cannot unsend data or undo a completed push.

## What to test

1. **Pure rules.** Generate sequences of cancellation, late replies, duplicate requests, permission changes and restarts. Check that no revoked action starts, no stale approval changes target and no dirty workspace is discarded.
2. **Fake I/O.** Drive real workflows with a controlled clock, scripted GitHub responses and a failing store. Losing a reply after a successful write must never cause a blind second write.
3. **Real boundaries.** Run the same contracts against concrete providers. Verify mounts, network restrictions, credentials, browser isolation and process shutdown independently. Refuse unsupported combinations.

## First proof

Use one local host, Pi and a read-only GitHub connection. Create a panel of failed jobs by asking the agent. Quote three log lines into a message. Disconnect and reopen. Revoke access and confirm refresh stops. A second panel showing the slowest jobs should need no app change.

For parallel work, have two sessions edit the same file differently. Resume each session and check that it sees its own edits and the main checkout is unchanged.

Test sandbox containment separately. Verify that the guest cannot reach files outside its allowed workspace, host credentials or disallowed network destinations.
