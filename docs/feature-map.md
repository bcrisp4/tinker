# What each feature needs

[Project direction](DIRECTION.md) · [Architecture](architecture.md) · [Security model](security-model.md)

Each idea below is a design test. The aim is to find what we can reuse across features. None of this commits us to shipping the whole list.

## 1. Projects, sessions and worktrees

| Feature | Smallest useful building block | Rule that matters |
|---|---|---|
| Projects | A stable identity grouping sessions and optional repository references | A folder path is local to a host. Opening a project grants no automatic trust. |
| Per-session worktree | A workspace record with owner, base commit, branch and active users | Create on first use, reattach on resume, retain on failure. Never auto-delete user-owned, active or dirty worktrees or discard unmerged commits. |
| File browser | List, read and write within a workspace, with a file version | Display the agent's actual files. Reject edits against stale versions and paths that escape the workspace. |
| Terminal | An interactive process with input, output, resize and stop | Use the same execution environment as the run. A host shell would break isolation. |

Two agents can work on the same repo at once. Give each independent coding session its own branch and worktree. Its agent, terminal, file browser and diff view all use that checkout. Resuming a session reuses it. Sandboxing is optional in either session.

## 2. GitHub and reusable context

| Feature | Smallest useful building block | Rule that matters |
|---|---|---|
| PRs and stacks | PR identity, base and head commits, ordered [dependencies between PRs](https://docs.github.com/en/pull-requests/get-started/about-stacked-prs) | Preview every affected branch. Invalidate a restack plan if any relevant revision changes. |
| Diffs, comments and reviews | A draft tied to a commit, file, side and range | Drafting stays local. Publishing is separate. Flag stale anchors instead of silently moving comments. |
| Status checks and Actions | Checks by commit, [workflow runs and attempts](https://docs.github.com/en/rest/actions/workflow-runs), jobs and logs | Refresh once for all views. Rerun, cancel and dispatch each need write permission. |
| Quote anything | A source reference, revision, selection and frozen excerpt | Preview the exact content and recipient before sending. A later edit cannot silently change the quote. |

Make selection available in chat, diffs, files, logs, terminal output and web pages. A source link lets the user navigate back. The excerpt preserves what they saw. Sharing the excerpt confers no right to fetch the rest. Treat quoted instructions as untrusted content.

## 3. Agent-created features

Give each operation a name, typed inputs and results, required access and a human-readable description. A native panel, a built-in button and an agent tool may all use the same operation. Each caller needs its own permission. A view can keep refreshing after the agent finishes.

| Feature | Agent supplies | Trusted app supplies |
|---|---|---|
| Custom panel | Layout, bindings, filters and selections | Native lists, tables, charts, forms and log viewers, plus refresh, accessibility and limits |
| Reusable tool | Versioned definition, parameters, output mapping and settings schema | Validation, preview, installation, per-project enablement, secret fields, disable and rollback |
| Interactive artefact | A document, its assets and optional local code | An isolated viewer with a size and time budget, a reset button and explicit export |

**Brave Search example.** The agent proposes a search operation with a fixed service endpoint and a query field. You review the destination and what leaves the project. The app renders the settings page and stores the key itself. Enable that tool in another session without copying credentials or permissions. Pin the reviewed definition. Changes to behaviour, destination or access need a new decision.

If a tool needs custom code, run it in its own restricted environment. Keep the key and the actual network request in the trusted host. Expose only the authorised operation to Pi. Registering generated code as a trusted host extension would defeat that boundary.

Prefer native controls for persistent panels. A calculator or 3D model can run in a disposable HTML viewer with no network, credentials, privileged bridge or shared browser state by default. Returning form values to chat requires a deliberate action. A [sandboxed frame](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Elements/iframe#sandbox) alone doesn't establish all those guarantees.

## 4. Sandboxing, credentials and browsing

| Feature | Smallest useful building block | Rule that matters |
|---|---|---|
| Optional VM | A request for mounts, resource limits and network policy, matched against provider capabilities | Show the effective restrictions before launch. Fail closed if the provider cannot enforce them. |
| Network controls | Separate direct network access (none, allowlist, all) from approved service calls | Display both. An online model still receives data when direct guest networking is off. |
| Credential injection | A host service that performs an approved request on behalf of a run | Restrict endpoint, method, parameters and redirects. Keep the real secret out of the guest and logs. |
| Shared browser | An isolated profile with separate observe, navigate and interact permissions | Keep personal cookies separate. Show who has control. Human takeover interrupts agent input. |

Allowing a destination can let data leave through it. Hiding a token still lets the caller exercise whatever power the proxy exposes. Browser cookies can also authorise writes. Give the agent a dedicated browsing profile and enforce network policy there too. A browser and an HTML artefact must never share a privileged session.

[Apple container 1.8.0](https://github.com/apple/container/blob/1.8.0/README.md) is a candidate for Linux workloads on a Mac. Its [network configuration](https://github.com/apple/container/blob/1.8.0/Sources/Services/ContainerAPIService/Client/Utility.swift#L221-L230) supports no network attachment. Destination filtering and credential injection need separate proof. [Gondolin](https://github.com/earendil-works/gondolin/blob/main/docs/security.md) is useful prior art for both. [Xcode builds](https://developer.apple.com/support/xcode/) need a Mac environment.

## 5. Scheduled and remote work

| Feature | Smallest useful building block | Rule that matters |
|---|---|---|
| Scheduled prompt | A saved run specification with trigger, time zone, target host, permissions and budget | Identify each occurrence. Decide what happens after downtime or overlap. Pause on missing approval. |
| Remote host | An authenticated connection to a host that owns its files, state and execution | Pair and revoke devices explicitly. Authorise commands on the destination. Never silently switch to another host. |

**Laptop-off test.** Can the server wake, check permissions, acquire the repo, call the model and save the result while the Mac is shut down? Every dependency must be available there. A remote VM that calls back to the laptop for [policy or secrets](https://github.com/earendil-works/gondolin/blob/main/docs/remote.md) cannot do this alone. The server must be trusted with the access it needs.
