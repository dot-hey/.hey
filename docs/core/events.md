---
title: Events
description: The events through which dotHey's interfaces and plugins follow the work of an agent.
order: 7
---

# Events

dotHey announces significant facts, such as the start of a stage, a failed test run, or a new decision, as events. Interfaces and plugins respond to these events, which keeps the display of the work separate from the work itself.

The file `.core/events.json` declares all events and documents its own format. It is the reference for names, data, and behavior.

| Section | Purpose |
|---|---|
| `events` | The available events and the data included in each one |
| `runners` | The commands that run tests, the commands that run other commands, the names of test scripts, and the arguments that run the full suite (`fullSuite`) |
| `rules` | The activity of an agent that corresponds to each event |
| `listeners` | The response of the interfaces to each event |
| `stages` | The stages of the work, in order. A stage with a `guide`, which tells the agent what to do in it, can be part of a plan |
| `calls` | The step of a call that no event covers, by its tool and, for a shell command, by what it does |
| `steps` | What each group of `bash hey` commands does, in words |
| `verbs`, `services` | The words for the actions of an integration, and the names of services |

The command `bash hey events:rules` displays the complete declarations, including those of the installed plugins. With `--json`, it also returns the spinner of the interfaces, defined once in `.core/framework/ui/theme.sh`.

## Naming

Event names follow the format `hey.<domain>.<entity>.<verb>`, such as `hey.tests.run.failed`.

- **Facts:** a name describes something that has already happened, with the verb in the past tense.
- **Precision:** the name alone must identify the fact, without reference to the data of the event.
- **Independence:** an event must not depend on its listeners. Decisions about the response belong to the listener.

## Shell commands

Rules for shell commands apply to each command of a call separately. For example, `cat .hey/RULES.md && npm test` corresponds to two events. Text in quotes, heredocs, and comments is not a command.

- **Start of the command:** a rule receives the command without the words that lead to it, such as `sudo` or `CI=1`. Anchor its pattern with `^`.
- **Output:** the output of a call is available to a rule only when the call contains a single command. In other cases, a rule can read its own values with an `output` pattern.
- **Changed files:** the files that a shell command changed correspond to the same events as files that were written directly.

## Steps

A listener's `row` declares the step that an event displays. Its fields are documented in `events.json`.

- **Title:** an action and its object, such as "Checking decisions". It stays the same while the call runs and after it.
- **Words:** they come from the declaration and from facts such as paths, identifiers, and results. Never display the description that the model wrote for a call. The only exception is the entry of a background task, which uses it as the name of work that dotHey doesn't recognize.
- **Lines under the title:** what was found or produced (`item`, `change`, `outcome`) is displayed from the mode `focused` on; the command (`detail`) and the material read (`source`), only in `verbose`.

## Test runs

A command is a test run when it matches the project's own commands (`tests.commands`) or the `runners` list. It's a run of the full suite, shown as "Testing full suite", when nothing narrows it (no argument but where its output goes) or when it has an argument listed under `fullSuite`, such as `--run-full-test-suite`. The displayed result has two sources:

- **Exit status:** determines whether the tests passed or failed, but only when the status certainly belongs to the tests. For example, the status of `npm test | tail` belongs to `tail`.
- **The agent:** reports the number of passed and failed tests with `bash hey events:emit hey.tests.run.passed` or `hey.tests.run.failed`. The [skills](../work/skills.md) include the instruction.

dotHey doesn't extract results from the output, because every test runner has its own format. When neither source provides a result, none is displayed.

## Processes and the results card

- **Process:** a listener with `"process": true` makes the work a process, such as the skills of the feature workflow and `hey.work.stage.started`. A plugin declares its own workflows the same way.
- **Plan:** for work that no skill covers, the agent chooses its stages with `bash hey work:start "<title>" --stages <stage>,<stage>`, which announces `hey.work.started`. A listener with `plan` opens the work with its title and the stages to come. The same title changes the plan, and another title starts other work.
- **Results card:** `hey.work.finished`, whose listener has `"card": "results"`, closes a process or a plan with its card. Its payload fields `title`, `state`, `headsUp`, and `action` appear on the card as plain text.
- **Emitted events:** an event from `bash hey events:emit` is read from the envelope that the command printed (`"payloadFrom": "envelope"`), and only for the event that the command itself names. When no envelope comes back (its output silenced, or lost among other commands' output), the event is read from the command's own arguments, unless the command alone failed or names an event that isn't declared. Text that only looks like an envelope is not an event.
- **Stages from facts:** in a plan, and in work without one, the agent's activity moves the stages: reading, changed files, and test runs. The `outside` field of a listener's `stage` declares each move.
- **Inferred stages in a process:** once the work has started, a changed test file moves it to writing tests, and changed code moves it to coding, so the display follows test-driven development back and forth. A test run doesn't change the stage, except that a failed run during verification returns it to coding. From verification on, a changed record, context file, or docs page moves it to updating docs.
- **Without emits:** the feature chain's skills move the work to their stage when they're called, and the closing banner of the skill that opened a process finishes it, as `hey.work.finished` would.

## Events from plugins

A plugin can declare its own events, rules, listeners, and steps in an `events.json` file in its `src/` folder, with the same format.

- **Test runners:** to recognize additional test runners, list them in `runners`. To recognize the commands of a single project, use the `tests.commands` [setting](../configuration/settings.md) instead.
- **Precedence:** the declarations of a plugin are added to dotHey's and cannot replace them.
- **Errors:** an invalid file is ignored, with a warning.

## Contributing to the events

- **Declaration:** every event must be declared in `events.json`, including those announced by skills with `bash hey events:emit`.
- **Compatibility:** plugins can depend on existing events. Renaming or removing an event can break them.
- **Tests:** the tests of the Claude Code mod use a copy of `events.json`, which must be updated with every change.
