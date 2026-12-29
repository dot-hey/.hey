---
title: Your first feature
description: From an idea to tested, working code, step by step.
order: 4
---

# Your first feature

In this walkthrough, you'll take a feature from an idea to tested code. Before you start, make sure dotHey is [installed](installation.md) and your project's [context is ready](preparing-the-context.md).

## 1. Describe the feature

Tell your agent what you want, in your own words:

> Users should be able to reset a forgotten password by email.

The agent offers to document it as a feature, and writes the specification in `.hey/Features/f001--auth-password-reset.md`. The specification covers the expected behavior, the edge cases, and possible misuse, in Given/When/Then format. If something is unclear, the agent asks a few questions and suggests an answer for each one.

## 2. Review the specification

Read the specification and correct anything that isn't right. The tests are based on it, so this is the best moment to make changes.

## 3. Build the feature

Say *"build it"*. The agent works through to the end, unless you ask it to check in with you at each stage. It follows these steps:

1. It adds the implementation plan to the feature's file.
2. For each scenario, it writes the tests, runs them to confirm that they fail for the right reason, and writes the code that makes them pass.
3. It reviews the whole change, and runs the linter and the full test suite.
4. It updates the feature's file, any related decisions, and your project's docs.

The agent stops only when it needs your decision, such as adding a dependency, changing the data model, or changing the specification.

## 4. Review the result

When the work is complete, the agent sends you a short report with the result, anything that needs your attention, and the next step, if there is one.

Next: learn more about [the workflow](../work/workflow.md).
