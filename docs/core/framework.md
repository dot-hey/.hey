---
title: Framework
description: The shared code in .core/framework/, with the purpose of each script and important notes for contributors.
order: 6
---

# Framework

`src/.core/framework/` contains the code shared by all other parts of dotHey: the system, the modules, the guarantees, and plugins. It provides general-purpose functionality and is independent of dotHey's own concepts, such as features, decisions, and harnesses.

- **Scope:** code belongs in the framework when it would be equally useful in an unrelated command-line tool. Code that depends on a dotHey concept belongs in the part responsible for that concept.
- **Compatibility:** most of the framework is available to plugins as part of [the public API](../extending/public-api.md). Changes to existing functions can break plugins maintained outside this repository.

## Console

`framework/console/` is the interface through which users, agents, and scripts interact with dotHey's commands.

| Script | Purpose |
|---|---|
| `output.sh` | Prints messages, help pages, and errors in the appropriate format for the environment |
| `args.sh` | Validates command arguments and reports usage errors |
| `prompt.sh` | Prompts the user for confirmations, choices, text, and secrets |
| `terminal.sh` | Opens files for viewing or editing |
| `render.awk` | Applies text styles to the output |
| `highlight.awk` | Identifies the commands, paths, and values to highlight in the output |
| `optional.awk` | Identifies the optional options in help pages |

- **Environments:** all output must be suitable for a terminal, for agents and CI, and for `--json`.
- **Printing:** all messages must be printed through `output.sh`, which also protects secrets from exposure. Direct use of `echo` bypasses this protection.
- **Prompts:** agents and CI cannot answer prompts. Every prompt requires an equivalent command flag.
- **Secrets:** secrets must be requested through `prompt.sh` and never passed as command arguments, because arguments are visible to other processes.

Usage and wording guidelines are in [Output conventions](../extending/output-conventions.md).

## UI

`framework/ui/` contains the interactive and visual components for the terminal.

| Script | Purpose |
|---|---|
| `theme.sh` | Defines the icons, colors, sizes, and labels of the entire interface |
| `screen.sh` | Provides the display functionality shared by all components |
| `banner.sh`, `box.sh`, `rule.sh` | Display titles, framed content, and separators |
| `message.sh`, `list.sh` | Display messages and lists |
| `select.sh`, `checkbox.sh`, `confirm.sh` | Request a single choice, multiple choices, or a confirmation |
| `progress.sh`, `steps.sh`, `spinner.sh` | Display the progress of an operation |

- **Visual changes:** the appearance of the interface is defined only in `theme.sh`. The Claude Code mod has its own copy of these styles, which must be updated to match.
- **Plain output:** every component requires a plain text equivalent for agents, CI, and limited terminals.
- **Preview:** `bash hey tui:view` displays all components.

Examples of each component are in [UI components](../extending/ui-components.md).

## Helpers

`framework/helpers/` contains general-purpose functions without user interaction.

| Script | Purpose |
|---|---|
| `date.sh` | Formats dates in the project's time zone |
| `emoji.sh` | Provides random emojis and decorative separators |
| `frontmatter.sh` | Reads and updates the frontmatter of Markdown files |
| `fs.sh` | Provides safe operations on files, paths, links, and temporary files |
| `json.sh` | Reads and modifies JSON |
| `kv.sh` | Reads and modifies `.env` files |
| `net.sh` | Performs secure downloads and requests |
| `record.sh` | Manages the numbering and lookup of records |
| `secrets.sh` | Identifies and masks secrets in text |
| `template.sh` | Reads and completes Markdown templates |
| `text.sh` | Formats and measures text |

- **Reuse:** new code must use these helpers instead of separate implementations. This applies especially to file operations, JSON, and network requests, which include security and compatibility measures.
- **Temporary files:** temporary files must be created only with `fs.sh`.
- **JSON:** `jq` is not a requirement of dotHey and may be unavailable. All JSON operations must use `json.sh`.
- **Secrets:** changes to `secrets.sh` affect the protection of all output and require tests.

## Integrations

`framework/integrations/` contains the connections to external services. GitHub is currently the only integration.

| Script | Purpose |
|---|---|
| `github/service.sh` | Provides all GitHub operations available to the rest of dotHey |
| `github/internal/` | Contains the access methods for GitHub |

- **Public interface:** only `service.sh` is available to other code. The contents of `internal/` are private to the integration.
- **Consistency:** all access methods must provide the same operations with the same results.
- **Privacy:** an integration must send only the data required by the user's request.

## Tests

The framework is covered by the unit tests of each helper (such as `fs` and `json`), `output`, `ui`, and `github`. The `architecture` file verifies its independence from the rest of dotHey.

```sh
bash tests/core/run.sh tests/core/unit/json.test.sh
```
