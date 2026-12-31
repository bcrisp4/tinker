# Tinker project direction

Build a fast, native Mac app for working with agents. Start with coding. Let people describe a workflow once, then keep the resulting views and tools for future sessions.

**The agent can propose new functionality. Only the user can grant it new access through the app.**

For example, one operation to read failing GitHub jobs can power a built-in view, a custom panel and a scheduled report. Each gets its own access. None needs the power to restart a job.

## Decisions worth making now

| Decision | What it costs |
|---|---|
| Keep chat, review, permissions and stop controls native. Let agents compose panels and tools from approved operations. | Novel interactions need an isolated runtime or a new native component. |
| Let one host own each run. In a future persistent session, closing the window may leave work running. | The app must recover unfinished work after a disconnect. |
| Give parallel coding sessions their own Git branches and worktrees by default. Agents can edit and test the same project independently. | Each checkout needs setup and cleanup. Changes can still conflict at merge time. |
| Keep decisions in small, pure state machines. Put Pi, Git, GitHub and sandbox providers behind adapters. | Explicit messages and failure states take more design work. |
| Prefer sandboxed runs. Treat direct execution as an explicit trust decision. | Some builds need host tools. Direct mode gives up containment. |

## What safe means

Assume a file, log or web page can mislead the agent.

1. Check permission separately for displaying data, sending it to a model and acting on it.
2. Enforce limits outside the agent. Always isolate executable app extensions, even in direct sessions. Refuse to run them if isolation is unavailable.
3. Only trusted app controls can grant access or save credentials. Generated content may imitate those controls.
4. Let the user stop managed work, revoke app access and disable extensions. Completed external actions may be irreversible.

In direct mode these rules cover the app's own interfaces. A direct shell can use the account's existing permissions independently. See [what each mode guarantees](security-model.md).

## Boundaries

We won't build our own agent harness, replace the IDE or automatically trust generated code.

Start local, with one harness and one useful workflow. Remote hosting, schedules, interactive HTML and new providers are options to preserve. None is a launch requirement.

[How the features fit together](feature-map.md) · [Architecture and safety rules](architecture.md) · [Initial research](feasibility.md)

[First usable version](MVP.md) · [Verification workflow](verification.md) · [Tool choices](tooling.md)
