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
| `calls.sh` | Determines what a tool call does: the programs it runs, the files it reads and writes, and where it connects. `calls/read.awk` reads the shell command |
| `protection.sh` | Keeps a copy of the core and of the protected settings during a call, and restores it |
| `documents.sh` | Defines the protected parts of the settings files, and restores only those parts |
| `watch.sh` | Starts and ends the protection around each call, and reports what was restored |
| `codes.sh` | Provides the meaning of dotHey's status and refusal codes |

## Guards

`guarantees/guards/` contains the guards, which refuse unsafe tool calls by an agent. Each guard is a separate script.

| Script | Purpose |
|---|---|
| `core-integrity.sh` | Protects dotHey's core, its entries in the harness's settings, and the configuration of the guards |
| `git-dir.sh` | Protects the contents of the `.git/` directory |
| `remote-exec.sh` | Prevents a call from running what it downloads or decodes |
| `http.sh` | Prevents unencrypted requests |

- **Settings:** users can disable every guard except `core-integrity.sh`.
- **Decisions:** a guard decides on the records from `calls.sh`, never on the text of a command. To support a new way of writing the same action, extend the reader, not a guard.
- **Programs:** a command doesn't show what a program does. Resources that must stay unchanged are therefore verified after the call by `protection.sh`, which runs from its own copy so that it works when the core is damaged.
- **dotHey's own changes:** a command that changes the core or the harness's settings declares `WRITES_CORE=true`. Otherwise, its changes are put back when an agent runs it.
- **Limitations:** guards reduce risk, but they are not a sandbox. Documentation and messages must not present them as complete protection.

## Contributing to the guarantees

- **Scope:** a guarantee is appropriate for behavior that dotHey requires and a script can verify. Project-specific rules belong in the project's rule files.
- **Harness independence:** guarantees must not reference a specific harness. The translation between a harness and the guarantees belongs in [the harness's folder](harnesses.md).
- **Failure behavior:** a guard that cannot evaluate a tool call must refuse it. The other guarantees must never block the user's work.
- **Refusals:** every refusal requires a code with its meaning and the next step. The codes are defined in the `hey-core-codes` skill.
- **Context size:** harnesses limit the size of the context they accept. Additions to the session context must be essential and brief.
- **Fallback:** guarantees do not run when a harness has no hooks or has them disabled. `DOTHEY.md` must therefore contain equivalent instructions.
