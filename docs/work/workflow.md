---
title: The workflow
description: How agents start a session, and how a feature progresses from an idea to tested code.
order: 1
---

# The workflow

## Starting a session

At the start of a session, agents receive your project's rules, an index of its context, and the list of available tools. In Claude Code, this is [automatic](../concepts/guarantees.md#session-context). In other harnesses, say *"hey"*, and the agent completes it with the `hey-core-onboarding` skill.

In both cases, the agent's first reply confirms what it understood about your project and asks what to work on. If your first message is already a request, the agent confirms in one line and starts.

If your project's context isn't ready yet, the agent offers to [prepare it with you](../getting-started/preparing-the-context.md).

## Building a feature

Each feature goes through four stages, and each stage produces a result that you can review:

| Stage | Skill | Result |
|---|---|---|
| 1. Specify | `hey-document-feature` | A feature file, `.hey/Features/fNNN--slug.md`, with the specification in Given/When/Then format |
| 2. Plan | `hey-draft-feature-plan` | The implementation plan, in the same file |
| 3. Test | `hey-write-feature-tests` | Tests based on the specification, which fail because the code doesn't exist yet |
| 4. Build | `hey-implement-feature` | The code, written one test at a time until all tests pass |

The order matters. The specification defines the tests, and the tests confirm when the feature is complete.

To go through all stages in one request, use `hey-build-full-feature`. It continues from the current stage of the feature.
