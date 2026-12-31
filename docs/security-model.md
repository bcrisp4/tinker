# Security model

[Project direction](DIRECTION.md) · [Architecture](architecture.md) · [Feature map](feature-map.md)

**Session isolation is optional. Isolation for executable extensions installed through the app is mandatory.** If the app cannot isolate one, it can show the source but must refuse to run it.

Assume an agent can be misled and generated code can be hostile. Trust the host, OS, isolation provider and app to enforce their rules. These are design targets. The current app supports Direct sessions only and has no app extension runtime.

## What the session label means

| Question | Direct | Sandboxed |
|---|---|---|
| What can the agent reach? | Anything available to its OS process. The selected folder is a starting location. | Only exposed files, devices and services. Writable mounts can still be damaged. |
| Can it get credentials? | It may find credentials or use signed-in tools available to the account. | Keep app credentials outside. Secrets in mounted files or supplied environment variables are exposed. |
| Can we restrict networking? | Only for requests through the app. | Enforce the selected policy outside the guest. Show host services separately. |
| Can we require approval for a push? | Through our Git integration, yes. Through an independently authenticated shell, no. | Yes, if every route to push requires the approved operation, including browser and network routes. |
| What does Stop do? | Cancel managed work. Other processes or scheduled work may survive. | Terminate the guest and revoke its access to host services. Neither mode can undo a request already accepted elsewhere. |

Reserve **Sandboxed** for the entire agent, including Pi, extensions, subprocesses and session terminals. [Pi's isolation guide](https://github.com/earendil-works/pi/blob/v1.12.0/packages/coding-agent/docs/containerization.md) explains why isolating selected tools gives weaker guarantees. If protection fails, stop and report it. Never switch to direct mode automatically.

**Direct mode requires trusting the agent.** A [Pi extension](https://github.com/earendil-works/pi/blob/v1.12.0/packages/coding-agent/docs/extensions.md) runs inside Pi. The app can refuse to install an unsafe tool, but a direct agent could run the same code through its shell.

**Sandboxed does not mean offline.** Show direct networking (off, allowlist or unrestricted) alongside the model provider and approved services. For example, "Guest network off · Cloud model · Brave Search" still permits data to leave through two routes. With unrestricted networking, assume anything the guest can read can leave.

## Rules for app extensions in both modes

| Kind | Allowed | Hard limit |
|---|---|---|
| Native panel | Describe layout, filters and bindings to approved data. | No scripts, arbitrary URLs, privileged prompts or hidden actions on render. |
| Tool definition | Request a named operation with validated arguments. | The host fixes the destination, method, credential and permitted fields. No general authenticated HTTP or shell access. |
| Executable tool | Compute in a separate restricted environment with explicit inputs and bounded resources. | No inherited session filesystem, network, credentials or other tools. Give it only the operations it needs. |
| Interactive HTML | Run local code over supplied data in a disposable viewer. | No shared browser login, network, privileged bridge or silent export. The user chooses what to send back. |

Keep a visible app-owned frame around generated content. It can imitate a login form or lie about a button. Only a separate, trusted app surface can grant access or accept a credential for storage. Show the actual operation and target using host data. A click inside generated content is never sufficient approval for a consequential action. See [MCP Apps' host controls](https://modelcontextprotocol.io/extensions/apps/overview#security-model).

### Two examples

- **GitHub Actions.** A panel can display private logs without giving the agent the text. Attaching an excerpt and rerunning a job are separate decisions. If the agent already has independent access to those logs, display restrictions cannot keep them private.
- **Brave Search.** A tool can spend quota and transmit its query without seeing the API key. Keep the key in the host, constrain requests and redirects, limit usage and filter responses. Treat permission to search as permission to send data. [Credential injection has limits](https://github.com/earendil-works/gondolin/blob/main/docs/security.md).

## Keep access from spreading

1. **Install separately from granting access.** Preview with sample data. Pin the reviewed version and dependencies. Load only installed versions. A file appearing in a repo or transcript cannot install itself. Reuse definitions across projects with fresh grants.
2. **Check each use.** The host identifies the caller and [checks permission](https://genai.owasp.org/llmrisk/llm062025-excessive-agency/). A delegated tool gets only what both caller and tool may do. A pinned panel refreshing without an agent needs its own narrow read grant. Updates cannot silently inherit approval for changed behaviour.
3. **Treat outputs as untrusted.** A tool result, web page or log can suggest an action. It cannot approve it. Combining private reads with an allowed destination creates a path for disclosure.
4. **Protect future sessions.** A direct process may modify files the host trusts. Keep policy, installed versions and credentials outside its write access before promising protection against tampering. A checksum beside a writable file is insufficient if the agent can change both. A later VM cannot repair a compromised host.

## Before claiming these guarantees

Test the policy with fake I/O, then verify the boundaries on each real provider. A denied request must stay denied through a shell, browser, generated tool and host integration in sandboxed mode. Check that changing an installed tool invalidates its approval, revocation stops refresh and forged approval messages have no effect.

In direct mode, verify the narrower claim that the app rejects unauthorised requests through its own interfaces. Clearly disclose the shell's remaining access.
