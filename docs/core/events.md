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
| `rules` | The activity of an agent that corresponds to each event |
| `listeners` | The response of the interfaces to each event |
| `stages` | The stages of the work, in order |
| `steps` | The labels of the current step, displayed during an operation |

The command `bash hey events:rules` displays the complete declarations, including those of the installed plugins.

## Naming

Event names follow the format `hey.<domain>.<entity>.<verb>`, such as `hey.tests.run.failed`.

- **Facts:** a name describes something that has already happened, with the verb in the past tense.
- **Precision:** the name alone must identify the fact, without reference to the data of the event.
- **Independence:** an event must not depend on its listeners. Decisions about the response belong to the listener.

## Events from plugins

A plugin can declare its own events, rules, listeners, and steps in an `events.json` file in its `dothey/` folder, with the same format.

- **Precedence:** the declarations of a plugin are added to dotHey's and cannot replace them.
- **Errors:** an invalid file is ignored, with a warning.

## Contributing to the events

- **Declaration:** every event must be declared in `events.json`, including those announced by skills with `bash hey events:emit`.
- **Compatibility:** plugins can depend on existing events. Renaming or removing an event can break them.
- **Tests:** the tests of the Claude Code mod use a copy of `events.json`, which must be updated with every change.
