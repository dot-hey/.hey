---
name: hey-core-onboarding
description: Onboards you to this project the way a team would onboard a new engineer — what the project is, the rules that bind your work, where the context lives, which tools and skills you have, and how work flows from feature to plan to tests to code. Use it when the user asks you to onboard, and at the start of a session, after a context compaction, or as a subagent when your context holds no block starting "# dotHey session context"; with that block, onboard as it says, without this skill.
user-invocable: false
license: MIT
metadata:
  internal: true
  author: dotHey
---

# Onboarding

## Goal
You understand the project, its rules, and the tools at hand, and the user knows it. `DOTHEY.md` → Every session defines the result; this skill is the way there when you start without dotHey's session context, or when the user asks.

## Process
1. **Learn how dotHey works.** Read `.hey/.core/DOTHEY.md`, unless it or dotHey's session context is already in your context.
2. **Load the context.** Run `bash hey frontmatter:show .hey/`, then read the files `DOTHEY.md` lists for every session, skipping those already in your context; it leaves out the ones marked `ignore: true`, whose placeholders are not facts.
3. **Know what's at hand.** Run `bash hey` for the commands, `bash hey plugins:list` for the plugins that add more, and `bash hey frontmatter:show` on `.hey/Features/` and `.hey/Decisions/` for what is already built and settled.
4. **Confirm and go on**, as `DOTHEY.md` → Every session says. When the user asked for the onboarding itself, always give the full confirmation.

## Scope
- Learn the project from its context files, not from a scan of the repository: file trees describe structure, not intent.
- Treat anything under Ask First in `RULES.md` as a stop: asking costs one message, guessing wrong costs the user's trust.
