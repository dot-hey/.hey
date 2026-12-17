---
title: plugin.json
description: The file that describes a plugin, with its requirements, settings, and suggested links.
order: 3
---

# plugin.json

Every plugin has a `plugin.json` file in its `dothey/` folder:

```json
{
  "requires": 3,
  "description": "Widgets for Acme projects.",
  "depends": ["jq", "framework.integrations.github"],
  "settings": { "apiUrl": "https://widgets.acme.test", "strict": false },
  "link": { "skills/acme-review": [".claude/skills/acme-review"] },
  "append": { "context/STANDARDS.md": ["@hey:STANDARDS.md"] }
}
```

| Key | Purpose |
|---|---|
| `description` | **Required.** A one-line description of the plugin |
| `requires` | The version of the plugin API that the plugin supports, currently `3`. dotHey doesn't install plugins made for a different version |
| `depends` | The programs or `framework.integrations.<name>` modules that the plugin needs. If one is missing, dotHey tells the user, but doesn't install it |
| `settings` | The settings of the plugin with their default values. The keys use camelCase, and the values can't contain `"@env:"` references |
| `link`, `append` | The suggested links and added content, as `{"<origin>": ["<destination>"]}` |

## Origins

- A path in the plugin, such as `skills/acme-review`
- One of dotHey's context files, as `@hey:<Doc>.md`
- All of dotHey's skills or agents, as `@dotheySkills` or `@dotheyAgents`, which are useful for harness plugins

## Destinations

- Links can go to any path in the project, except `.hey/`, `.git/`, and `.env`.
- Content can also be added to dotHey's context files, as `@hey:<Doc>.md`.
- Users can protect files from plugins with the `plugins.denyLinkDestination` setting. dotHey doesn't apply links to protected files, and tells the user.

> [!NOTE]
> You don't need to declare the content of `skills/`, `agents/`, `context/`, and `stubs/`, because dotHey suggests it automatically. If you declare an item from one of these folders, dotHey suggests only the declared items from that folder.
