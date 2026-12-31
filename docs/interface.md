# Designing Tinker's Mac interface

Before adding a control or a line of copy, name the decision it helps someone make. If removing it changes nothing they can understand or do, leave it out.

| Question | Apply it in Tinker |
|---|---|
| Where am I? | Keep the project, workspace and branch close to the action they affect. Put long paths in Session actions and show the full destination when someone is choosing where to work. |
| What can I do? | Use a verb and its object, such as "Copy Path". Give the main action space. Drop greetings, slogans, repeated instructions, technical claims and decorative headings. |
| What changed? | Mark the busy session. Show progress only while work is in flight. An empty diff says "No changes". It makes no claim about a successful run. |
| What could go wrong? | Keep Direct access, setup commands, dirty checkout warnings, errors and destructive consequences visible at the decision point. Explain how to recover. |

## Native controls

- Start with system text styles, semantic colours and the user's accent. Use alignment, spacing and dividers to group related content. Reserve monospace for code, commands and literal output.
- Use SF Symbols for recognisable actions or state. Give icon buttons a label for VoiceOver, a tooltip, visible hover and keyboard focus, and a hit area that includes the padding. Keep emoji out of app controls.
- Add a border, tint or animation only when it conveys something specific, such as focus, selection or a running operation. Keep the same information available without colour or motion.

## Review the window

1. Inspect the [verification captures](verification.md) of the affected states, including empty and busy views. Check what draws the eye first.
2. Try the task with the keyboard and pointer. Check long names, narrow panes and both appearances when changing layout or contrast.
3. Verify the outcome independently. A tidy Changes pane can still mislabel an untracked file. Test the underlying behaviour and review the rendered result separately.
