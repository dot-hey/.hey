---
title: Architecture
description: The structure of dotHey's core, the responsibility of each part, and the rules that keep the parts independent.
order: 1
---

# Architecture

`src/.core/` contains dotHey's own code and instructions. It is installed in projects as `.hey/.core/` and replaced on every upgrade. All other files in `src/` are templates that belong to the project after installation.

```text
.core/
├── system/              # commands, linking, plugins, upgrades, and migrations
├── guarantees/          # behavior enforced independently of the model
├── harnesses/           # support for each harness
├── modules/             # dotHey's features, as commands and skills
├── framework/           # general-purpose code shared by all parts
├── DOTHEY.md
├── SESSION.md
├── REPLIES.md
├── events.json
└── hey.defaults.json
```

## Parts

| Part | Responsibility |
|---|---|
| [System](system.md) | Provides the runtime: the `hey` command, configuration, linking, plugins, and upgrades |
| [Guarantees](guarantees.md) | Enforces the behavior that must not depend on the model following instructions |
| [Harnesses](harnesses.md) | Adapts dotHey to each supported harness |
| [Modules](modules.md) | Provides the features available to users and agents |
| [Framework](framework.md) | Provides the general-purpose code shared by the other parts |

## Root files

| File | Purpose |
|---|---|
| `DOTHEY.md` | The complete instructions for agents, and the source of the key instructions included in every session |
| `SESSION.md` | The template of the context that agents receive at the start of a session |
| `REPLIES.md` | The voice and format of agent replies |
| `events.json` | The declarations of dotHey's [events](events.md) |
| `hey.defaults.json` | The default value of every setting |

- **Single source:** each instruction is written in one file only. Other files reference it.

## Dependency rules

- **Framework:** available to every part. It must not depend on any other part.
- **System and modules:** each part uses its own code, the framework, the guarantees, and the harnesses. Functionality from another part is accessed by running its command with `hey::call`.
- **Guarantees:** available to the entire core. They must not contain code specific to a harness.
- **Harnesses:** available to the entire core, but not to plugins. All code specific to a harness belongs here.
- **Plugins:** limited to [the public API](../extending/public-api.md).

The `architecture` test file verifies these boundaries:

```sh
bash tests/core/run.sh tests/core/static/architecture.test.sh
```

## Compatibility

All scripts must run on Bash 3.2 or later with standard Unix tools, including the macOS versions. New external dependencies are not accepted without prior discussion.
