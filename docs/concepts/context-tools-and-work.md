---
title: Context, tools, and work
description: The three layers of dotHey, and the files that agents read.
order: 1
---

# Context, tools, and work

Agents need three things to work well on your project, and dotHey provides each one as a layer:

- **Context** is the knowledge about your project: its product, rules, security policy, standards, tech stack, data model, design, and terminology. Each topic has its own Markdown file in `.hey/`.
- **Tools** help agents work faster and more reliably. They include the skills, the `hey` command, and the settings of your harness.
- **Work** contains the documents that guide and record the work: feature specifications, plans, decisions, tasks, notes, and xrays.

## The files that agents read

- **dotHey's instructions** explain to every agent what dotHey is and how to work with it. They're updated with every upgrade, so you don't need to maintain them. Agents receive them [automatically](guarantees.md#session-context) or through the `AGENTS.md` file in your project's root.
- **The rules** are `RULES.md`, `SECURITY.md`, `STANDARDS.md`, and `TESTING.md`. They contain sensible defaults that apply from the start, and you can change them to suit your project.
- **Your project's context** includes `PRODUCT.md`, `TECHSTACK.md`, `DATAMODEL.md`, and other files that describe your project. They're empty at first, and your agent completes them with you through the `hey-core-context` skill.

## Loading only the necessary files

Each context file has a `description` in its frontmatter that explains when to read it. Agents review these descriptions with `bash hey frontmatter:show .hey/`, and open only the files that the current task requires.

Agents skip any file with `ignore: true` in its frontmatter. Your project's context files include it until they're completed. You can also add it to any other file that you want agents to skip.
