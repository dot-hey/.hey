---
title: Setup and harnesses
description: Configuring dotHey for the harnesses in your project, and the changes that setup makes.
order: 2
---

# Setup and harnesses

The `bash hey setup` command makes dotHey available to the harnesses in your project. It supports Amp, Antigravity, Claude Code, Codex, Cursor, Factory Droid, GitHub Copilot, Grok Build, Junie, Kiro, OpenCode, Pi, Zed, and `.agents/`.

The installer starts setup automatically. Without a terminal, it links only `AGENTS.md`, and you can run setup later.

```sh
curl -fsSL https://raw.githubusercontent.com/dot-hey/.hey/main/install.sh | bash      # install, then set up
curl … | bash -s -- --harness claude,cursor --type parallel --yes                           # install and set up
bash hey setup                                       # ask, and apply the answers
bash hey setup --harness claude --type centralize --preview
bash hey adopt --scan --json                         # what the project already contains
```

| Flag | Meaning |
|---|---|
| `--harness <a,b>` | The harnesses to link. Without it, setup asks |
| `--type parallel\|centralize` | The treatment of [existing skills and agents](#existing-skills-and-agents) |
| `--dir <path>` | The location of dotHey ([Relocating](../maintenance/relocating.md)) |
| `--preview`, `-y` | Show the plan only, or apply without asking. `-y` requires a terminal or an agent |

## Steps

1. **Detection:** setup identifies the harnesses in the project and their existing instructions, skills, agents, and rules.
2. **Questions:** it asks only the questions relevant to your project, such as the harnesses to link.
3. **Setting up:** it applies your answers right away, and lists each step as it completes.

Press Esc, `q`, or Ctrl-C during the questions to cancel without changes. To see all changes before you apply them, run `bash hey setup --preview`.

To change your selection, run setup again. dotHey removes its links from the harnesses that you deselect. If setup is interrupted, run it again to complete it.

Some steps require your agent, such as preparing the project's context. Your agent completes them in its next session.

## Changes to your project

Setup never replaces your existing instruction files or settings. It adds the following to each selected harness:

- **Instructions:** a link to `AGENTS.md`, or a reference to it in the harness's own instructions file. Claude Code reads `AGENTS.md` itself, so a `CLAUDE.md` gets the reference only where the project already has one; dotHey never makes one, nor any harness's own instructions file, even when a link or an append names it. With both files, `AGENTS.md` gets dotHey and `CLAUDE.md` the reference to it.
- **Skills and agents:** links to dotHey's skills and agents, where the harness supports them.
- **Hooks, output style, and interface:** for Claude Code only. See [Guarantees](../concepts/guarantees.md#changes-to-your-settings).

You can review and change the links at any time, as described in [Linking](../configuration/linking.md).

> [!TIP]
> Some harnesses also read the files of other harnesses. For example, Cursor reads `.claude/agents/`. If you select both, dotHey's skills, agents, or instructions can appear twice, without any negative effect. To prevent it, select only the harnesses that you use.

## Existing skills and agents

- **In parallel** (`--type parallel`, the default): your files remain in their current location, next to dotHey's.
- **Centralize** (`--type centralize`): your files move to `.hey/Skills/` and `.hey/Agents/`, and are linked to every selected harness. From then on, edit them in `.hey/`. Files that conflict with others remain in their current location.

## Agents in several harnesses

dotHey stores agents in a single format, Markdown with `name` and `description` in the frontmatter, and provides them to each harness in the format it requires.

The `tools` and `model` fields are specific to each harness and are not converted. Omit them from agents intended for more than one harness.

The support for each harness is described in [The core](../core/harnesses.md).

## Typing `hey` instead of `bash hey`

`bash hey alias:add` adds the `hey` alias to the shells that you select, after your confirmation. It supports bash, zsh, fish, ksh, and tcsh. Run it again after moving dotHey. `bash hey alias:remove` removes the alias.
