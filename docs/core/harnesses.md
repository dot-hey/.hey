---
title: Harnesses
description: The harness support in .core/harnesses/, with the purpose of each script and important notes for contributors.
order: 4
---

# Harnesses

`src/.core/harnesses/` contains the support for each harness, such as Claude Code, Codex, or Cursor. It is the only part of dotHey that contains code or data specific to a harness.

## Harness folders

Each supported harness has a folder with its own files:

| File | Purpose |
|---|---|
| `harness.json` | Describes the harness: how to detect it, the locations it reads, and the capabilities it supports |
| `harness.sh` | Provides the standard interface through which dotHey accesses the harness |

Some harnesses require additional files:

| File | Purpose |
|---|---|
| `claude/hooks.sh` | Connects Claude Code's hooks to dotHey's [guarantees](guarantees.md) |
| `claude/imports/` | The content that directs Claude Code to the project's `AGENTS.md` |
| `claude/plugin/` | The [Claude Code mod](#the-claude-code-mod) |
| `codex/agents-toml.sh` | Converts agents between dotHey's format and Codex's format |

## Shared scripts

| Script | Purpose |
|---|---|
| `harness.sh` | Provides the functionality common to all harnesses, based on the data in each `harness.json` |
| `transform.sh` | Produces the files for harnesses that require a format different from dotHey's |

## Capabilities

`harnesses/capabilities/` contains one script for each type of support that a harness can offer. A harness uses only the capabilities declared in its `harness.json`.

| Script | Purpose |
|---|---|
| `instructions.sh` | Makes dotHey's instructions available to the harness |
| `skills.sh` | Makes the skills available to the harness |
| `agents.sh` | Makes the agents available to the harness |
| `hooks.sh` | Registers dotHey's guarantees in the harness's settings |
| `permissions.sh` | Makes the plugins' commands ask before they run, in the harness's settings; allows nothing |
| `replies.sh` | Provides dotHey's reply format as an output style |
| `mod.sh` | Makes dotHey's extension of the harness's interface available |

Only Claude Code currently supports `hooks.sh`, `permissions.sh`, `replies.sh`, and `mod.sh`. The other harnesses rely on instructions for the equivalent behavior.

Every listed command of the core receives a permission rule. In the file of a command, `NEEDS_PERMISSION=true` excludes it, which is required for a command that acts outside the project. `FOR_AGENTS=true` includes a command that is hidden from the list.

## The Claude Code mod

`harnesses/claude/plugin/` contains the extension that displays dotHey's activity in the Claude Code interface.

| Path | Purpose |
|---|---|
| `hooks/register.js` | Connects the mod to Claude Code |
| `hooks/lib/` | The processing of events, the display modes, the steps and the report, the session's cost and changes, the suggestions for `/hey`, the interface components, and their visual style |
| `hooks/listeners/` | The response of the interface to each event |
| `skills/` | Links to dotHey's skills, which `bash hey link` writes. The feature flags apply |

- **Presentation only:** the mod displays information provided by dotHey's commands. All other logic belongs in the core.
- **Version dependency:** mods depend on the version of Claude Code and can be disabled by the user. No essential functionality may rely on the mod.
- **Skills:** dotHey's skills load through the mod (as `dothey:<name>`; the bare name works too) while it's loaded. The mod reports that it loaded when each session starts, and dotHey keeps that report in its cache, outside the project. When a session starts without the report, dotHey links its skills in `.claude/skills/` again, whatever turned the mod off: a setting, an organization's policy, or a load error. The `hey-core-*` skills are left out of the `/` menu.
- **Tests:** the mod has its own tests, separate from dotHey's test suite:

```sh
bash tests/claudecode/run.sh      # the mod's tests, from tests/claudecode/
claude plugin validate src/.core/harnesses/claude/plugin
```

The tests include the replay of a recorded session, which verifies that displayed content doesn't disappear, change its title, or stay blank. To create a recording from an [activity log](../concepts/guarantees.md#activity-log), run the following command, which requires Node.js:

```sh
node tools/recording.mjs <engine.jsonl> > tests/claudecode/<name>.fixture.js
```

Replies, outputs, identifiers, and the location of the project are replaced. The commands remain partly legible: read the complete recording before you commit it.

## Adding a harness

1. Confirm the locations and formats supported by the harness in its official documentation.
2. Create a folder with the two standard files, based on an existing harness with similar capabilities.
3. Declare only the capabilities that the official documentation confirms.
4. Add the harness to the tests and to the list of supported harnesses in the documentation.

- **Data before code:** most harnesses require only data. Additional scripts are appropriate only for requirements that `harness.json` cannot express.
- **Detection:** a harness must be detected only by files exclusive to it. Shared files, such as `AGENTS.md`, do not identify a harness.
- **User files:** the project's existing instructions and settings must be extended, never replaced.
