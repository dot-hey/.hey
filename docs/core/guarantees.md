---
title: Guarantees
description: The enforcement code in .core/guarantees/, with the purpose of each script and important notes for contributors.
order: 3
---

# Guarantees

`src/.core/guarantees/` contains the behavior that dotHey enforces through scripts instead of instructions. Guarantees produce the same result with every model, because they do not depend on the model following instructions.

Their effect on a project is described in [Guarantees, under Concepts](../concepts/guarantees.md). This page describes their structure.

## Scripts

| Script | Purpose |
|---|---|
| `dispatch.sh` | The single entry point for all guarantees |
| `session.sh` | Provides agents with the context for the session: the status, the rules, the user's preferences, and an index of the context files |
| `flags.sh` | Converts the reply flags in a message, such as `--short`, into instructions for the agent |
| `replies.sh` | Detects content that the reply format excludes and informs the agent |
| `codes.sh` | Provides the meaning of dotHey's status and refusal codes |

## Guards

`guarantees/guards/` contains the guards, which refuse unsafe tool calls by an agent. Each guard is a separate script.

| Script | Purpose |
|---|---|
| `core-integrity.sh` | Protects dotHey's core, its entries in the harness's settings, and the configuration of the guards |
| `git-dir.sh` | Protects the contents of the `.git/` directory |
| `remote-exec.sh` | Prevents the direct execution of remote scripts |
| `http.sh` | Prevents unencrypted requests |

- **Settings:** users can disable every guard except `core-integrity.sh`.
- **Limitations:** guards reduce risk, but they are not a sandbox. Documentation and messages must not present them as complete protection.

## Contributing to the guarantees

- **Scope:** a guarantee is appropriate for behavior that dotHey requires and a script can verify. Project-specific rules belong in the project's rule files.
- **Harness independence:** guarantees must not reference a specific harness. The translation between a harness and the guarantees belongs in [the harness's folder](harnesses.md).
- **Failure behavior:** a guard that cannot evaluate a tool call must refuse it. The other guarantees must never block the user's work.
- **Refusals:** every refusal requires a code with its meaning and the next step. The codes are defined in the `hey-codes` skill.
- **Context size:** harnesses limit the size of the context they accept. Additions to the session context must be essential and brief.
- **Fallback:** guarantees do not run when a harness has no hooks or has them disabled. `DOTHEY.md` must therefore contain equivalent instructions.
