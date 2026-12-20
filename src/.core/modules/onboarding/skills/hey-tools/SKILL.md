---
name: hey-tools
description: Does every dotHey operation through the bash hey command instead of by hand — records (features, decisions, notes, xrays), tasks, links, setup and scans of the project, plugins, frontmatter surveys. Use it whenever a task touches .hey/, its records, its links, or dotHey's settings, before grepping, globbing, or editing those files yourself, and whenever you need to know which command does something or how one is used.
license: MIT
metadata:
  internal: true
  author: dotHey
---

# dotHey's tools

Every dotHey operation has a `bash hey` command, and each command's help is its manual. Run them as an AI agent (`--agent`, automatic under `AI_AGENT` or `CLAUDECODE`): plain output, never a prompt.

1. **Find the command:** `bash hey --json` lists every one with what it does.
2. **Learn it:** `bash hey help <command> --json` gives its usage, arguments, options, and notes. Follow them: they say what it needs, what it changes, and what to tell the user.
3. **Run it,** with `--json` wherever the help offers it.

Prefer a command over doing its work by hand: it knows the paths, the exclusions, the numbering, and the rules. When one needs a person at a terminal, it says so with the exact command: hand that to the user rather than working around it.

## Events

dotHey's interfaces follow events: facts named `hey.<domain>.<entity>….<pastTenseVerb>`, declared in `.hey/.core/events.json` (`bash hey events:rules` lists them). Most come from the activity itself: `bash hey` commands, test runs, writes to dotHey's records, report replies. A fact only the work knows is emitted where it happens: `bash hey events:emit <name> [<key>=<value>...]`, such as `bash hey events:emit hey.work.stage.started stage=coding`. The skills that own a stage already do this.

They can't read what a test run printed, only whether it passed, and not always that. When a run's results matter to the user, tell them: `bash hey events:emit hey.tests.run.passed passed=<n> failed=0`, or `hey.tests.run.failed passed=<n> failed=<n> text="<what failed>"`, with the numbers the run printed, never a guess.
