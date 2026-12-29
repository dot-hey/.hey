---
title: bash hey setup:*
description: Every setup command, with its usage, options, and examples.
order: 2
---

# bash hey setup:*

## `setup`

Set dotHey up for the project's harnesses.

```text
Finds the harnesses the project uses and what they already hold, then links
dotHey where the chosen ones read it: AGENTS.md (or an import into their own
instructions file), and dotHey's skills and agents. In parallel, the
project's own skills and agents stay where they are; centralized, they move
into .hey/Skills/ and .hey/Agents/ and are linked back.
At a terminal, it applies your answers right away; --preview shows the plan
first. With no one at a terminal and no --yes, it only shows the plan. Run it
again to change the choice: harnesses no longer chosen are unlinked.

Usage:
  bash hey setup [--harness <a,b>] [--type parallel|centralize] [--dir <path>]
                 [--preview] [-y, --yes]

Options:
  --harness <a,b>       Optional. The harnesses to link: agents amp antigravity
                        claude codex copilot cursor factory grok junie kiro
                        opencode pi zed Without it, a terminal asks, the
                        detected ones checked.
  --type <name>         Optional. parallel (the default): the project's skills
                        and agents stay where they are. centralize: they move
                        into dotHey and are linked back.
  --dir <path>          Optional. Where dotHey lives afterwards: .hey (now) or
                        .agents/.hey; see bash hey relocate.
  --preview             Optional. Show the plan, and stop. Also --dry-run.
  -y, --yes             Optional. Apply without asking: at a terminal, for an AI
                        agent, or when dotHey itself runs it.
  -h, --help            Show this help.

Examples:
  bash hey setup
  bash hey setup --harness claude,cursor --type parallel --yes
  bash hey setup --harness claude --type centralize --preview
```

## `setup:done`

Mark what setup left for the agent as finished.

```text
Marks items of what bash hey setup left for the agent (state.setup.pending, also
in bash hey adopt --scan --json) as finished, so they aren't raised again,
even after another setup.

Usage:
  bash hey setup:done <item>...

Arguments:
  <item>       context, split:<path>, unsure:<path>, or verify.

Options:
  -h, --help   Show this help.

Examples:
  bash hey setup:done context
  bash hey setup:done unsure:IDEAS.md split:CLAUDE.md
```

## `setup:tests`

Record the commands that run the project's tests.

```text
Records the commands that run this project's tests (tests.commands in
.hey/hey.json), in place of those recorded before, so
dotHey's interfaces know a test run when they see one. Without a command, it
shows those recorded. The common test runners are known without it.

Usage:
  bash hey setup:tests [<command>...] [--json]

Arguments:
  <command>    What runs the tests, as it's typed, in quotes: only the part
               that's the same each time, without files or filters.

Options:
  --json       Optional. Print {"commands": [...]}.
  -h, --help   Show this help.

Examples:
  bash hey setup:tests "./check.sh" "docker compose exec app bin/verify"
  bash hey setup:tests
```
