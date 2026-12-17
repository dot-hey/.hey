---
title: Agent mode
description: How the hey command adapts to AI agents, and which changes require your approval.
order: 4
---

# Agent mode

The `hey` command adapts its behavior when an AI agent runs it. The output is plain text without colors or animations, and the command never prompts for input. If an operation requires a person, the command asks the agent to pass it on to you.

Agent mode is active when the `AI_AGENT` variable is set or `CLAUDECODE` is `1`, and you can enable it for any command with `--agent`. For scripts, `--no-input` has the same effect, and it's enabled automatically in CI.

## Changes that require your approval

Some commands make changes that you'll want to review first, such as linking files, managing plugins, running migrations, and deleting tasks. These commands always require confirmation from a person at a terminal. The `-y` option skips the question, but it still requires a terminal, so an agent can't approve a change on your behalf.

Agents can use `--preview` to show you the changes in advance.

There are two exceptions:

- `bash hey upgrade` doesn't require confirmation, so you can automate it.
- `bash hey setup --yes` also works for agents, so you can ask your agent to set up dotHey for you.
