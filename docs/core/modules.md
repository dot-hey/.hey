---
title: Modules
description: The features in .core/modules/, with the purpose of each module and important notes for contributors.
order: 5
---

# Modules

`src/.core/modules/` contains dotHey's features. Each module is a folder dedicated to one area, such as tasks or decisions, and provides commands for users and agents, skills for agents, or both.

## Structure of a module

A module contains only the items it requires:

| Item | Purpose |
|---|---|
| `commands/` | The commands of the module. Each file provides one command |
| `skills/` | The skills of the module, with the templates they use |
| `service.sh` | The logic of the module |
| `console.sh` | The output and prompts shared by the module's commands |

- **Separation of concerns:** commands interact with the user, and services perform the work. Services do not print messages or prompt for input.
- **Commands and skills:** a command performs an operation with a predictable result. A skill guides an agent through work that requires judgment, and uses commands for the operations.

## Onboarding

`modules/onboarding/` provides agents with the knowledge required to work in a project.

| Skill | Purpose |
|---|---|
| `hey-core-onboarding` | Introduces an agent to the project |
| `hey-core-tools` | Directs agents to dotHey's commands |
| `hey-core-codes` | Defines dotHey's status and refusal codes |
| `hey-learn` | Records the user's corrections and preferences for future sessions |

Its commands support agents and interfaces, and are not listed in the general help:

| Command | Purpose |
|---|---|
| `context:show` | Displays a section of dotHey's instructions |
| `context:list` | Lists the project's instructions, context and work, as dotHey sorts them, for the status panel |
| `codes:explain` | Displays the meaning of a code |
| `status:show` | Displays the status of dotHey and of the current feature |
| `events:emit` | Announces an event to dotHey's interfaces |
| `work:start` | Plans a piece of work from dotHey's stages, and gives the guide of each one |
| `events:rules` | Displays the declared events |

## Ready

`modules/ready/` provides the `hey-core-context` skill, which guides the agent and the user through the preparation of the project's context files.

## Setup

`modules/setup/` configures dotHey for the project and its harnesses.

| Script | Purpose |
|---|---|
| `service.sh` | Detects the project's harnesses and prepares their configuration |
| `console.sh` | Presents the questions, the plan, and the results of the setup |
| `alias.sh` | Manages the optional `hey` shell alias |

- **Skill:** `hey-core-setup` completes the steps of the setup that require an agent.
- **Links:** this module determines the links that each harness requires. [Link](system.md#link) creates them.
- **Commands:** [`setup`](../reference/setup.md), [`alias`](../reference/alias.md), and [`adopt` and `relocate`](../reference/hey.md).

## Features

`modules/features/` manages feature documents and the workflow from an idea to tested code. These skills cover the stages of the workflow:

| Skill | Purpose |
|---|---|
| `hey-document-feature` | Documents the specification of a feature |
| `hey-draft-feature-plan` | Prepares the implementation plan |
| `hey-write-feature-tests` | Writes the tests based on the specification, one scenario at a time |
| `hey-implement-feature` | Implements the feature based on the tests, then verifies and documents the change |
| `hey-build-full-feature` | Coordinates all stages |

The skills pass the work to each other through the `Implementation Plan` section of the feature file, whose parts are defined in `feature-template.md`.

- **Progress:** dotHey's interfaces display the current stage based on the events announced by these skills. The stage's `guide` in `events.json` leads the agent to its skill when the stage is part of a plan. A new or modified stage requires the corresponding events.
- **Commands:** [`features`](../reference/features.md).

## Decisions

`modules/decisions/` manages decision records, including their status, their relationships, and their impact on features.

- **Skill:** `hey-document-decision` documents a decision made by the user.
- **Commands:** [`decisions`](../reference/decisions.md).

## Tasks

`modules/tasks/` manages the project's tasks in the storage service selected by the project.

| Script | Purpose |
|---|---|
| `service.sh` | Provides the functionality common to all storage services |
| `console.sh` | Provides the output and prompts shared by the task commands |
| `drivers/file.sh` | Stores tasks as Markdown files in the project |
| `drivers/github.sh` | Stores tasks as GitHub issues |
| `drivers/*-setup.sh` | Configures the corresponding storage service |

- **Consistency:** commands must behave identically with every storage service. A new driver must support all operations of the existing drivers.
- **Skill:** `hey-create-task` documents a task based on the user's description.
- **Commands:** [`tasks`](../reference/tasks.md).

## Notes

`modules/notes/` creates numbered notes. Commands: [`notes`](../reference/notes.md).

## Xrays

`modules/xrays/` creates xrays, which are documents for extensive discussions between the user and an agent.

- **Skill:** `hey-xray` conducts the discussion within the document.
- **Commands:** [`xrays`](../reference/xrays.md).

## Frontmatter

`modules/frontmatter/` displays the frontmatter of dotHey's documents, which allows agents to identify the relevant files without reading them in full. Commands: [`frontmatter`](../reference/frontmatter.md).

## Housekeeping

`modules/housekeeping/` provides the `hey-housekeeping` skill, which identifies and corrects inconsistencies between the documentation, the decisions, the tests, and the code.

## Release

`modules/release/` publishes releases of a project to a separate repository. dotHey uses it for its own releases. The module is disabled by default and is enabled with a [feature flag](../configuration/feature-flags.md).

- **Sensitive operations:** this module handles signing keys and access tokens. Tokens must never appear in messages, logs, or command arguments.
- **Commands:** [`release`](../reference/release.md).

## Metrics

`modules/metrics/` stores the [activity log](../concepts/guarantees.md#activity-log): everything a harness reports, unfiltered, as the source of dotHey's metrics.

- **Harness data:** the recorded events, and the location of the session and the transcripts in their input, are declared under `hooks.record` in the harness's `harness.json`.
- **Commands:** `metrics:record` stores one event, and the harness's hooks run it. `metrics:append` stores the events that dotHey's mod receives. They are not listed in the general help. [`metrics:show`](../reference/metrics.md) presents the numbers of a stored session.
- **Requests to the model:** each one repeats the whole conversation, so `engine.jsonl` stores only what is new. A `body` with the fields `continues`, `start`, `end`, and `text` consists of the first `start` characters of the body of call `continues`, followed by `text`, and then its last `end` characters.
- **Reading the log:** `report.sh` treats the log as untrusted data. A value that the log doesn't contain is reported as missing, never as zero.

## TUI

`modules/tui/` provides the `tui:view` command, which displays all [UI components](framework.md#ui) for review during development. It is not listed in the general help.

## Adding a module

1. Confirm that the functionality is relevant to every project. Functionality specific to a technology, a harness, or an organization belongs in a [plugin](../extending/plugins.md).
2. Create the module's folder with the required items, based on an existing module.
3. Register the module in `system/paths.sh`.
4. Document the feature, add the tests, and regenerate the command reference with `bash tools/reference.sh`.
