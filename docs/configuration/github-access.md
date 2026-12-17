---
title: GitHub access
description: How dotHey connects to GitHub for plugins and tasks.
order: 5
---

# GitHub access

dotHey connects to GitHub to download plugins and to manage tasks that you keep as issues. You don't need to configure anything for public plugins. For private repositories and tasks, use one of these options:

1. **The GitHub CLI:** if you've signed in with `gh`, dotHey uses your account.
2. **A token:** add `HEY_GH_TOKEN` to your project's `.env` file. dotHey then uses the token instead of your `gh` account, in this project only. This option also works without the GitHub CLI.

The account or token needs read access to private repositories. For tasks, it also needs permission to manage issues and labels.

If the connection fails, dotHey lists each attempt with the reason and a solution. [Releases](../maintenance/releases.md) use separate tokens.
