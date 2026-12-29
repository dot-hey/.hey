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
| A tool finishes | Changes to dotHey's core, its hooks, or the guards' settings are [put back](#what-is-put-back) |

## Session context

At the start of every session, and again after a compaction, a resume, or a clear, agents receive dotHey's instructions in full (`.hey/.core/DOTHEY.md`), then the paths of what to read, in order: your product description, the other context files, your rules, your preferences, and the status of dotHey. Only paths are sent: no content of your files reaches the agent this way.

The instructions tell agents to read those files now, finish any setup step they can do on their own, onboard, and confirm that they're ready before they work on your request. Subagents receive a shorter text: the paths of your rules and preferences, to read before their task.

To define a context file as a rule, add `type: rule` to its frontmatter. Rules load in full from your harness's own rules folder, such as `.claude/rules/`, where `bash hey link` places them. `RULES.md`, `SECURITY.md`, `STANDARDS.md`, `TESTING.md`, and `USER.md` are rules by default; `USER.md` still ranks below the others. Where a harness has no rules folder, or runs no hooks, `AGENTS.md` tells its agents to read the instructions and the rules.

## Guards

| Protection | Refuses | Setting |
|---|---|---|
| dotHey's core | Direct changes to `.hey/.core/`, to dotHey's entries in the harness's settings, and to the guards themselves | Always enabled |
| Git directory | Commands and file tools that are given a path in `.git/` | `guards.gitDir` |
| Remote scripts | Running what the same command downloads or decodes, such as `curl … \| sh`, also through a file or another program | `guards.remoteExec` |
| Unencrypted requests | Fetches, and commands that connect, such as `curl` or `git clone`, that are given an `http://` address. For `curl` and `wget`, also an address without `https://` | `guards.http` |

Only you can change these [settings](../configuration/settings.md).

Guards decide on what a command does, and read it as the shell does, including variables, substitutions, folder changes, and scripts inside it. They refuse a command only when it's certain that it does something forbidden:

- Text that only mentions something, such as a commit message or a search, is never refused.
- What is only known when the command runs, such as an address in a variable or a folder from `mktemp`, goes ahead. So does a command that dotHey can't read.

Commands can run programs, and a command doesn't show what a program does. For this reason, the protections differ:

- **dotHey's core, its hooks, and the guards' settings** are also checked after every command, so changes made by a program are put back.
- **The Git directory, remote scripts, and unencrypted requests** are checked only in the command itself. A program can still read `.git/`, or connect to an `http://` address, without being detected.

Guards are not a sandbox: a program that runs with your account can also change what dotHey keeps. To limit what programs can do, use your harness's sandbox or a container.

### What is put back

While a command runs, dotHey keeps a copy of its core and of the protected settings in `~/.cache/dothey/guard/`, or in `$XDG_CACHE_HOME/dothey/guard/`. When the command changes them, dotHey restores the copy, informs you and the agent, and saves the changed files in the `changed/` folder next to the copy. Other changes to the same settings files are preserved.

The following changes are never put back:

- Changes that you make while no command is running. A change that you make during a command can be put back with it.
- Changes made by dotHey's own commands, such as `bash hey upgrade`.
- Changes from a Git commit that already existed or that comes from a remote, such as when switching branches.

If the copy can't be created, or is deleted during a session, dotHey refuses the commands that it can't check.

## Reply format

For Claude Code, dotHey provides its reply format as an output style named `dotHey`. When you first choose Claude Code, setup selects this style, unless your project already uses another one. To change it, run `/output-style`. dotHey respects your selection, and doesn't apply or check its own format while another style is active.

The reply that ends a turn of work is a report: its outcome and state, one line per technical result, and the actions that require your attention. Answers to questions have no special format.

## Claude Code interface

dotHey extends the Claude Code interface to display the work as short steps, with the result of each one. What a turn displays depends on what Claude does in it, as Claude Code reports it, never on what a reply says:

| Turn | Displays |
|---|---|
| Chat: no tool call | Claude Code's own messages: yours in a frame, and Claude's answer on a background of its own |
| Task: tool calls | The calls as steps, the current step in place of Claude Code's spinner, Claude's text before the calls dimmed (all of it in `verbose`, only the first in `focused`), and, when enabled, a line under the answer with the turn's changes, tests, time and cost |
| Process: a dotHey workflow, such as building a feature, or work that the agent [planned](../work/workflow.md#other-work) from dotHey's stages | The task's steps, with the stages in the status panel and the line above the prompt. A process can last several turns, and closes with a results card when it's finished |

Progress shows only the stages that the work reached or planned, whatever the kind of work, and counts them only when they're planned. The stages move with what the agent does: the files it changes and the tests it runs.

Each step names an action and its object in dotHey's own words, never in the model's. A command that dotHey doesn't recognize shows by its category, such as "Exploring" or "Installing dependencies". The mark of each line tells what it is:

| Mark | Line |
|---|---|
| ⏺ | A step: plain while it runs, green once done, red when it failed |
| • | The command behind it |
| └ | What the step read, found, or changed |
| ✓ or ✗ | Its result, all in green or in red |
| `[Linear]` | The integration that a step calls, on a soft background |
| ? | A question to you, in yellow |
| ◌ | A background task that started, or that was stopped |

A command or subagent that Claude leaves in the background has an entry of its own when it starts, and another when it ends: "Background task done", "failed" or "stopped", with its name and how long it took. Its name is dotHey's title for the work, or Claude's description when dotHey doesn't recognize it.

While Claude works, one line under the steps turns, with the name of the current step once it's known.

The results card shows the outcome and state that the skill gives, and what the process did: the files changed, the state of the tests after the last change to the code, the records created, and the commands that failed or were refused. With two results or more the card is a table; with fewer, a small box. In the terminal the card is a row of its own in the transcript; in Desktop and VS Code it is displayed under the last reply.

The status panel has three tabs:

| Tab | Displays |
|---|---|
| Task | The work's title and its stages with the time and cost of each, the current step, the files changed and the last test run; once the work is done, what it came to |
| Project | The project's name, in bold, and its description, as setup wrote them in hey.json; then the project's instructions, context and work as paths in alphabetical order, kept up to date as the files change: first Context, the instructions (`AGENTS.md`, the harness files dotHey's links write such as `CLAUDE.md`, `USER.md`, and the files marked `type: rule`) with the other files at the top of `.hey/`; then the active Decisions, Features with their stage, Notes, Reports, Tasks still in play, and the open Xrays with their 🛎️ count; last, the Agents and Skills dotHey links |
| dotHey | dotHey's version, with a ↺ button that checks for updates, and a newer version when one is out; tips from `.core/TIPS.md`, starting at a different one each session; while something is missing, what it is in words and the step that ends it, right under the version; the context window (the instruction files Claude Code confirms it sent to the model, grouped by how they were loaded: session start, imports with the file that imported them, memory, on demand); the plugins installed; and usage (the session's cost and spend per hour, the context and each plan limit with what to do past 80%, when they run out at this pace, the cost of each stage, the share of input read from the cache, and the model) |

A file nobody marked is context; only `type: rule` makes one an instruction. A group with nothing in it isn't shown.

The panel opens with every session until dotHey is ready. After that, it opens when a piece of work starts, on Task; a tab picked or the panel closed during the work stays so until the next one. Notices, such as instructions that didn't load, show on every tab; what works is no notice.

| Command | Result |
|---|---|
| `/hey <command>` | Runs a `bash hey` command without using the model |
| `/hey-status` | Shows or hides the status panel. `ctrl+x s` does the same, at the prompt or in the panel; the [`keybindings`](../configuration/settings.md) setting changes the keys |
| `/hey-mode <mode>` | Selects how much of the work is displayed. Without a mode, it displays the current one |

| Mode | Displays |
|---|---|
| `quiet` | Your messages, the current step, the end of background tasks, and Claude's answers |
| `focused` | The steps, with the results that matter, and the questions |
| `verbose` | Everything dotHey knows about each step, such as commands and files read, and Claude's text between the calls. Every session starts in this mode, and a mode chosen lasts the session, also when the extension reloads |
| `off` | Claude Code's own interface, without dotHey's output |

The results card shows in every mode but `off`.

Notices, the line above the prompt and the line under the answer are disabled by default; in VS Code, the line above the prompt is displayed above the prompt box. To enable them, use the `ui.toasts`, `ui.promptLine` and `ui.answerLine` [settings](../configuration/settings.md).

dotHey binds its keys itself, from the `keybindings` setting in `hey.json`, with nothing written to `~/.claude/keybindings.json`. A chord bound there keeps its own action.

The extension requires Claude Code 2.1.287 or later; the results card's row in the transcript, 2.1.314 or later. Where an organization's managed settings apply, Claude Code passes over some of the extension's events, and the status panel says which notices aren't available.

## Activity log

dotHey can record everything that Claude Code reports, as the source of future metrics: your messages, every tool call with its input and result, commands, skills, MCP calls, subagents, and the complete transcripts, which include Claude's thinking as far as Claude Code stores it.

> **Warning:** the log is not filtered. It contains any password, token, or personal information that appears in a session, as plain text. Only text that you type and don't send is left out.

The log is disabled by default. To enable it, set `metrics.log` to `true` in the [settings](../configuration/settings.md), and then run `bash hey link`. To disable it, set it to `false` and run the same command. The existing log is kept until you delete it.

The log is stored in `.hey/.core/metrics/`, or in the folder that you set in `metrics.path`:

| File | Content |
|---|---|
| `claude/<session>/events.jsonl` | One event per line: its time, harness, and name, and its complete input |
| `claude/<session>/engine.jsonl` | Everything else that Claude Code reports to dotHey's extension, such as requests to the model, Claude's thinking, and what is displayed. Available only while mods are enabled |
| `claude/<session>/transcripts/` | Copies of Claude Code's transcripts, updated at the end of every turn |

Only your user account can read the log, and Git ignores it. dotHey doesn't send it anywhere, and doesn't limit its size.

To see the numbers of a session, such as its cost, its tools, and the work on each feature, run the following command:

```sh
bash hey metrics:show
```

## Changes to your settings

For Claude Code, setup adds dotHey's hooks and output style to `.claude/settings.json`, and preserves the existing content of the file. The hooks are removed when you deselect Claude Code in [setup](../getting-started/setup.md).

dotHey adds no rule that allows a command to run without asking you: Claude Code asks before each of dotHey's commands until you allow it. When you add or update a plugin, dotHey adds an ask rule for each of the plugin's commands, so they always ask, and removes the rules when the commands are gone. Your own rules are preserved. `bash hey migrate` removes the allow rules that earlier releases added.

## Without hooks

Hooks are unavailable in cloud sessions, in harnesses other than Claude Code, and when you or your organization disable them. In these cases, agents follow dotHey's complete instructions instead, and the result depends on the model.

The structure of the guarantees is described in [The core](../core/guarantees.md).
