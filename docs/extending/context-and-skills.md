---
title: Context, skills, agents, and stubs
description: Adding knowledge, skills, agents, and files to a user's project.
order: 5
---

# Context, skills, agents, and stubs

dotHey suggests links and additions to the user based on the folders in your plugin:

| Folder | Suggestion |
|---|---|
| `context/<Doc>.md` | Adds the content to `.hey/<Doc>.md`, and creates the file if it doesn't exist |
| `skills/<name>/` | Links the skill in `.agents/skills/` |
| `agents/<name>.md` | Links the agent in `.agents/agents/` |
| `stubs/<path>.stub` | Adds the content to `<path>` in the project |

- **Separate sections:** dotHey adds your content between markers with the name of your plugin. Your content never mixes with that of other plugins, and dotHey can remove it completely later.
- **Unique names:** give your skills and agents distinctive names. If two of them have the same name and location, dotHey links only the first one and tells the user.
