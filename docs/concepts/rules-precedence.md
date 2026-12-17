---
title: Rules precedence
description: Which rules apply when your organization, your project, and your preferences differ.
order: 2
---

# Rules precedence

Your agents can receive instructions from three sources. When they differ, we recommend this order of precedence, from highest to lowest:

1. **Organization policies** are defined by your organization and provided through your system. Ideally, you can't edit them.
2. **Project rules** are the rules in dotHey's files. Your team agrees on them and commits them with the project.
3. **Your preferences** are your personal choices, in `.hey/USER.md`. Ideally, you don't commit this file.

dotHey isn't a harness, so it can't enforce this order. Instead, it instructs agents to tell you about any conflict, and never to resolve one silently.
