---
title: Linking
description: Making dotHey's files available to your harnesses, and configuring the links.
order: 3
---

# Linking

Each harness reads its instructions, skills, and agents from specific locations in your project. `bash hey link` creates links from those locations to dotHey's files, so you maintain a single copy of each one.

```sh
bash hey link                # shows the changes, then applies them
bash hey link -v             # names every file, with those that don't change
bash hey link --overwrite    # replaces existing files, after creating a backup
```

Existing folders are never replaced, even with `--overwrite`.

Run the command again whenever you add, rename, or remove a skill, an agent, or a context file. It always shows you the changes and asks for confirmation first. Without a terminal, it only shows them.

The preview names the harnesses you chose, then lists only what will change:

```
Linking dotHey to Claude Code:

  + .claude/rules/ (5)
  + .hey/USER.md
  ~ .claude/settings.json
  - .claude/rules/OLD.md
```

| Mark | Meaning |
|---|---|
| `+` | Added. Several links in the same folder show as the folder and their number |
| `~` | Edited, or linked again after dotHey's file moved |
| `!` | Replaced, only with `--overwrite` |
| `-` | Removed |

## The links

The `links` setting in `.hey/hey.json` defines all links:

```json
{
  "@hey:AGENTS.md": ["AGENTS.md"],
  "@dotheySkills": [".claude/skills/"],
  "append": { "@hey:STANDARDS.md": ["docs/STANDARDS.md"] },
  "skip": { "@hey:RULES.md": ["old/rules.md"] },
  "acme/tools": {
    "@plugin:acme.tools:skills/*": [".agents/skills/"],
    "append": { "@plugin:acme.tools:context/STANDARDS.md": ["@hey:STANDARDS.md"] },
    "skip": {}
  },
  "inactive": {
    "acme/lint": { "@plugin:acme.lint:skills/*": [".agents/skills/"], "append": {} }
  }
}
```

| Entry | Purpose |
|---|---|
| `"<origin>": [destinations]` | Creates a link to the origin in each destination |
| `"append"` | Adds the content of the origin to each destination file |
| `"skip"` | Excludes links and appended content, including those of plugins and harnesses. It takes precedence over all other entries, and dotHey never changes it |
| `"<owner>/<name>"` | Contains the active links of a plugin, in the same format |
| `"inactive"` | Contains the links that a plugin suggests. They aren't applied until you accept them with `bash hey plugins:link` |

## Origins

An origin is the file or folder that you want to link:

| Origin | Content |
|---|---|
| `@hey:<path>` | A file or folder in `.hey/` |
| `@module:<name>:<path>` | A file or folder in one of dotHey's modules |
| `@plugin:<owner>.<name>:<path>` | A file or folder in a plugin |
| `@dotheySkills`, `@dotheyAgents` | All of dotHey's skills or agents. While the [Claude Code mod](../core/harnesses.md#the-claude-code-mod) is loaded, it carries dotHey's skills, so they aren't linked in `.claude/skills/` |
| `@dotheyRules` | Every context file marked `type: rule`, in the format of the harness's rules folder. Not needed for your harnesses: `bash hey link` links the rules into the rules folder of each harness setup chose, on every run |
| `@pluginsSkills`, `@pluginsAgents` | All skills or agents from your plugins |

## Destinations

A destination is a path in your project. It can't be inside `.hey/` or `.git/`, and it can't be your `.env` file. Appended content can also go into dotHey's context files, such as `@hey:STANDARDS.md`.

The end of a path determines what it refers to: `<path>` is a file or folder, `<path>/` is a folder, and `<path>/*` is each item inside the folder. In the two `deny` settings, `<start>*` also matches all paths that begin with `<start>`.

## Appended content

dotHey adds appended content between markers with the name of its owner, such as `<!-- acme/tools -->`. Each owner has its own section, so the content of one plugin never affects another. JSON files can't contain markers, so dotHey only creates them when they don't exist.

## Removing a link

When you remove an entry, the next `bash hey link` removes its links and appended content. In the folders that your harnesses and your other links use, it also removes any link into `.hey/` that has no entry, including those created manually. Your own files and links to other locations are never changed. If a link remains, delete it or add it to `"skip"`.

## Conflicts

If two entries have the same destination, your own links take precedence over those of a plugin. Between two entries of the same type, the first one applies. dotHey tells you which entry it didn't apply.

> [!NOTE]
> dotHey changes only the necessary entries in `hey.json` and preserves the rest of the file. If the file isn't valid JSON, dotHey doesn't modify it. If it contains the same key twice, `bash hey link` offers to combine the entries.
