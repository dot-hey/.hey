---
title: What a plugin is
description: What a plugin can include, and how it becomes part of a project.
order: 1
---

# What a plugin is

A plugin adds new capabilities to dotHey, such as support for your favorite framework or your team's own conventions. It's a GitHub repository, `<owner>/<name>`, with a `dothey/` folder. dotHey installs only that folder, so you can use the rest of the repository as you like.

A plugin can include:

- **Commands**, which users run as `bash hey <owner>:<command>`
- **Skills and agents**, which are linked to the user's harnesses
- **Context**, which is added to dotHey's files, such as `STANDARDS.md` and `TECHSTACK.md`
- **Stubs**, which are added to files in the user's project
- **Code** shared by its commands

Users decide which links and additions apply to their project. When they add a plugin, dotHey saves them as suggestions, and the user accepts them with `bash hey plugins:link`.

Some plugins support a specific [harness](harness-plugins.md) or [tech stack](stack-plugins.md). They work in the same way as any other plugin.
