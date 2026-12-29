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

Each feature goes through these stages, and each stage produces a result that you can review:

| Stage | Skill | Result |
|---|---|---|
| 1. Specify | `hey-document-feature` | A feature file, `.hey/Features/fNNN--slug.md`, with the specification in Given/When/Then format |
| 2. Plan | `hey-draft-feature-plan` | The implementation plan, in the same file: the steps, the list of scenarios to build, and the definition of done |
| 3. Test | `hey-write-feature-tests` | Tests for a scenario, which fail because the code doesn't exist yet |
| 4. Build | `hey-implement-feature` | The code that makes those tests pass |
| 5. Verify | `hey-implement-feature` | A review of the change, the linter, and the full test suite, all on the final code |
| 6. Document | `hey-implement-feature` | The feature file, the related decisions, and your project's docs, updated to match the code |

The order matters. The specification defines the tests, and the tests confirm when the feature is complete.

To go through all stages in one request, use `hey-build-full-feature`. It alternates between Test and Build, one scenario at a time, and closes with a report. It runs through to the end without stopping between stages, unless you ask it to check in with you at each one.

### Progress in the feature file

While a feature is being built, its plan lists each scenario as `todo`, `red` (its tests fail), or `green` (its tests pass), and records the result of each check. If the work is interrupted, the agent continues from that list, even in a new session. When the feature is complete, the agent removes the plan and includes the results in its report.

### Small changes

A bug fix or a small adjustment to an existing feature doesn't need a specification or a plan. The agent starts with a failing test, fixes the code, and then verifies and documents the change in the same way.

### Other work

Many requests aren't a new feature: a bug fix, a set of tests, or a change across several files. For work of more than one stage, the agent chooses the stages that it needs and announces them, so that you can follow its [progress](../concepts/guarantees.md). Each stage comes with the same guidance as in the feature workflow. A question or a single change needs no plan.

### What the workflow can't guarantee

Agents follow the workflow as instructions, and dotHey doesn't enforce the order of the stages. The specification, the tests, and the review also depend on the agent's judgment, so review the specification and the final result yourself.

## How agents decide

Agents work on their own as much as they can. They make every technical and design choice that your project's context already answers, from its purpose and rules to its standards, decisions, and code, and they list the assumptions they made in their report so that you can correct them. They only ask you about what is yours to decide: product direction, a scope wider than your request, an irreversible or destructive change, the items in your Ask First list, sources that disagree, and a reason that only you can give. When they need you, they ask once, with all their questions together and their recommendation first. When they build a feature, they ask before the code is written.
