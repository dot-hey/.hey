---
title: Using plugins
description: Adding, linking, updating, and removing plugins.
order: 6
---

# Using plugins

Plugins extend dotHey with additional commands, skills, and context. You can install them from any GitHub repository.

```sh
bash hey plugins:add acme/laravel                 # from github.com/acme/laravel
bash hey plugins:add acme/svelte@v1.0.0           # a specific branch, tag, or commit
bash hey plugins:add https://github.com/acme/svelte/tree/v1.0.0   # or its URL
bash hey plugins:link acme/laravel                # accepts its suggested links
bash hey link                                     # applies them
bash hey plugins:update acme/laravel              # or --all
bash hey plugins:remove acme/laravel
```

> [!WARNING]
> dotHey doesn't review plugins. A plugin can run any code on your computer and influence your agents, so add only plugins from authors you trust. Before adding or updating a plugin, dotHey shows you all its files and asks for your confirmation.

- **Adding a plugin** doesn't link any files. Its suggested links are saved as `"inactive"` in `.hey/hey.json`. To accept them, use `bash hey plugins:link <owner>/<name>`. To reverse it, use `plugins:unlink`.
- **Updating a plugin** replaces its files and preserves its active links. New links are saved as `"inactive"`. To accept them, use `plugins:link <owner>/<name> --overwrite`.
- **Removing a plugin** removes its links, its appended content, and its settings. dotHey then lists any remaining items for you to review, such as its secrets in `.env` and the records it created.
- **Running its commands** requires the name of the owner: `bash hey <owner>:<command>`. To omit the owner, add it to the `plugins.unprefixedCommandOwners` setting. A plugin can never replace one of dotHey's own commands.
- **Protected files** can't be changed by the links of a plugin. By default, they are `AGENTS.md`, `RULES.md`, `SECURITY.md`, `USER.md`, and `.claude/settings.json`. You can change the list in the `plugins.denyLinkDestination` setting.
