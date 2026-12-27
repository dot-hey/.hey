---
title: Preparing the context
description: Describing your project to your agent, so that every future session starts with that knowledge.
order: 3
---

# Preparing the context

After setup, the next step is to describe your project. Tell your agent *"hey"*. It first completes any remaining steps of the setup, and then prepares the context with you, using the `hey-core-context` skill:

1. If your project already contains code, the agent reads key files, such as the README and the CI configuration, and prepares a first draft. You can then correct the draft instead of starting from an empty page.
2. It invites you to talk about your project: its purpose and audience, the technology, your company, your way of working, and your rules. You can write as much or as little as you like, or paste existing documents.
3. It saves the information in the corresponding files, such as `PRODUCT.md`, `TECHSTACK.md`, and `RULES.md`. Anything the agent deduced is marked *(inferred)* until you confirm it.

Every new session then includes this context. You can give your agent more information at any time, and it updates the corresponding file.

Next: [build your first feature](your-first-feature.md).
