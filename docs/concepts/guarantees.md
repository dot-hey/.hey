---
title: Guarantees
description: The behavior that dotHey enforces automatically, the settings that control it, and the alternative when it is unavailable.
order: 5
---

# Guarantees

Guarantees are the parts of dotHey that run automatically through your harness's hooks, independently of the model and its instructions. They are currently available for Claude Code. Other harnesses follow [equivalent instructions](#without-hooks).

## What dotHey guarantees

| Event | Result |
|---|---|
| A session starts, resumes, or is compacted | The agent receives the [session context](#session-context) |
| A subagent starts | The subagent receives the project's rules and context |
| An agent changes a file for the first time in a session | The agent is reminded of the project's rules |
| You send a message | Your [reply flags](../work/reply-flags.md) are applied |
| An agent finishes a reply | Unnecessary phrases are reported to the agent with your next message |
| An agent uses a tool | Unsafe operations are refused by the [guards](#guards) |

## Session context

At the start of every session, agents receive a summary with the status of dotHey, its main instructions, the location of your rules, your preferences, and an index of the other context files.

The summary also instructs agents to onboard before their first reply: they read your product description and rules, review the available commands, features, and decisions, and confirm that they are ready.

To define a context file as a rule, add `type: rule` to its frontmatter. Agents are instructed to read the rules when they onboard, and the other files when a task requires them. `RULES.md`, `SECURITY.md`, and `STANDARDS.md` are rules by default.

## Guards

| Protection | Refuses | Setting |
|---|---|---|
| dotHey's core | Direct changes to `.hey/.core/`, to dotHey's entries in the harness's settings, and to the guards themselves | Always enabled |
| Git directory | Access to the contents of `.git/` | `guards.gitDir` |
| Remote scripts | Direct execution of remote scripts, such as `curl … \| sh` | `guards.remoteExec` |
| Unencrypted requests | Requests to `http://` addresses | `guards.http` |

Only you can change these [settings](../configuration/settings.md). Guards reduce risk, but they are not a sandbox and cannot detect every unsafe command.

## Reply format

For Claude Code, dotHey provides its reply format as an output style named `dotHey`. When you first choose Claude Code, setup selects this style, unless your project already uses another one. To change it, run `/output-style`. dotHey respects your selection, and doesn't apply or check its own format while another style is active.

The reply that ends a turn of work is a report: its outcome and state, one line per technical result, and the actions that require your attention. Answers to questions have no special format.

## Claude Code interface

dotHey extends the Claude Code interface to display the work as short steps, with the result of each one. The current step replaces Claude Code's spinner, and finished work is displayed in a results card.

| Command | Result |
|---|---|
| `/hey <command>` | Runs a `bash hey` command without using the model |
| `/hey-status` | Shows or hides the status panel. While the line above the prompt is enabled, the `0` key in an empty prompt has the same effect |
| `/hey-mode <mode>` | Selects how much of the work is displayed. Without a mode, it displays the current one |

| Mode | Displays |
|---|---|
| `focus` | Only the key steps |
| `default` | The steps, with their key details. Every session starts in this mode |
| `verbose` | Everything dotHey knows about each step: commands, paths, arguments, and files |
| `off` | Claude Code's own interface, without dotHey's output |

Notices and the line above the prompt are disabled by default. To enable them, use the `ui.toasts` and `ui.promptLine` [settings](../configuration/settings.md).

To assign a custom shortcut to the status panel, add `"ctrl+x s": "command:hey-status"` to a `Chat` block in `~/.claude/keybindings.json`.

The extension requires Claude Code 2.1.287 or later.

## Activity log

dotHey can record everything that Claude Code reports, as the source of future metrics: your messages, every tool call with its input and result, commands, skills, MCP calls, subagents, and the complete transcripts, which include Claude's thinking as far as Claude Code stores it.

> **Warning:** the log is not filtered. It contains any password, token, or personal information that appears in a session, as plain text.

The log is disabled by default. To enable it, set `metrics.log` to `true` in the [settings](../configuration/settings.md), and then run `bash hey link`. To disable it, set it to `false` and run the same command. The existing log is kept until you delete it.

The log is stored in `.hey/.core/metrics/`, or in the folder that you set in `metrics.path`:

| File | Content |
|---|---|
| `claude/<session>/events.jsonl` | One event per line: its time, harness, and name, and its complete input |
| `claude/<session>/engine.jsonl` | Everything else that Claude Code reports to dotHey's extension, such as requests to the model, Claude's thinking, and what is displayed. Available only while mods are enabled |
| `claude/<session>/transcripts/` | Copies of Claude Code's transcripts, updated at the end of every turn |

Only your user account can read the log, and Git ignores it. dotHey doesn't send it anywhere, and doesn't limit its size.

## Changes to your settings

For Claude Code, setup adds dotHey's hooks and output style to `.claude/settings.json`, and preserves the existing content of the file. The hooks are removed when you deselect Claude Code in [setup](../getting-started/setup.md).

## Without hooks

Hooks are unavailable in cloud sessions, in harnesses other than Claude Code, and when you or your organization disable them. In these cases, agents follow dotHey's complete instructions instead, and the result depends on the model.

The structure of the guarantees is described in [The core](../core/guarantees.md).
