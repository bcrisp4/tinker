# Tinker

| Before changing | Read | Reason |
|---|---|---|
| Scope or user journeys | [Direction](docs/DIRECTION.md), [MVP](docs/MVP.md) | Future features have different acceptance criteria. |
| State, I/O or access | [Architecture](docs/architecture.md), [Security](docs/security-model.md) | Keep decisions pure and Direct access explicit. |
| Interface layout, copy or controls | [Mac interface](docs/interface.md) | Keep actions and access risks easy to recognise. |
| UI, tests or tools | [Development](docs/tooling.md), [Verification](docs/verification.md) | The window can look correct while Pi is still working. |

| After changing | Run | Reason |
|---|---|---|
| Runtime | `just test` | Exercise decisions and the wire format without the desktop. |
| Chat text or colours | `just test-contrast` | A Retina display can hide contrast failures at 1x. |
| App, Pi or fixtures | `just test-ui` | Check the built window and external receipts together. |
| Swift, scripts or CI | `just check` | Enforce module boundaries, lint and compiler checks. |
| Before committing | [verify skill](.agents/skills/verify/SKILL.md) | Require fresh end-to-end evidence and disclose gaps. |

Edit project.yml because XcodeGen replaces the generated project. Use `just run demo` for exploration because Direct mode can change the user's files.
