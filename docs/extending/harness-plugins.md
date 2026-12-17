---
title: Harness plugins
description: Extending the support for a specific harness.
order: 12
---

# Harness plugins

dotHey already provides its instructions, skills, and agents to the harnesses it supports. A harness plugin adds features that only one harness offers, such as settings, hooks, commands, or MCP servers, along with the information that agents need about them.

- **Instructions:** add them to one of dotHey's context files or to `AGENTS.md`, not to the harness's own instructions file. Setup makes sure that every selected harness reads `AGENTS.md`.
- **Skills and agents:** to link dotHey's skills and agents, use `@dotheySkills` and `@dotheyAgents` as origins in [`plugin.json`](plugin-json.md).
- **Events:** to display additional information in dotHey's interfaces, declare your own events in an `events.json` file in the `dothey/` folder. See [Events](../core/events.md#events-from-plugins).
- **Scope:** include only content that is specific to the harness. Many projects use several harnesses, and their agents would otherwise receive irrelevant instructions.

To get started, see [Creating a plugin](creating.md).
