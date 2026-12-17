---
title: Stack plugins
description: Adding support for a language, a framework, or a platform.
order: 13
---

# Stack plugins

dotHey's default rules and skills apply to any tech stack. A stack plugin complements them with the knowledge and tools for a specific one:

- **Context:** add the conventions of the stack to dotHey's files. Use `context/STANDARDS.md` for its practices, `context/TECHSTACK.md` for its commands, such as build, test, and lint, and `context/NOMENCLATURE.md` for its naming rules.
- **Skills:** adapt dotHey's workflow to the stack. For example, a skill for a test framework can complement `hey-write-feature-tests`.
- **Commands:** automate tasks specific to the stack, such as exporting the database schema to `SCHEMA.md`.

Include only information that is specific to the stack, and avoid repeating dotHey's default rules. This keeps the context short for agents.

To get started, see [Creating a plugin](creating.md).
