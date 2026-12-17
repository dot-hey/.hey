---
title: Security model
description: How dotHey protects a project, and the decisions that depend on the user.
order: 10
---

# Security model

dotHey includes several protections for the projects that use it:

- **Verified actions:** dotHey checks its own actions against a set of policies. They cover the destinations of links, the content of plugins, access to settings and secrets, and the changes that require confirmation. Plugins can't change these policies while a command runs.
- **Safe installation:** dotHey never runs the code of a plugin while adding it. It doesn't install plugins that contain symbolic links, paths outside their own folder, or stubs for `.git/`.
- **Confirmation by a person:** adding, updating, and removing plugins, linking files, and running migrations require confirmation at a terminal. Agents and scripts can't approve these changes. The exceptions are listed in [Agent mode](../concepts/agent-mode.md#changes-that-require-your-approval).
- **Protected secrets:** dotHey reads secrets only from `.env`, hides them in its messages, and stops a release that contains text resembling a secret.

> [!CAUTION]
> These protections apply to dotHey's own actions, not to the code of a plugin. A plugin runs with the same permissions as the user, so users should add only plugins from authors they trust.
