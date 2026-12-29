---
name: hey-draft-feature-plan
description: Drafts a sound, concrete implementation plan into a feature's Implementation Plan section, grounded in dotHey's Context docs instead of a fresh read of the codebase. Use whenever the user asks to plan, scope, sequence, or "figure out how to build" something, picks up a .hey/Features/fNNN doc to start work on it, or says anything like "how would we implement this", "what's the approach", or "let's build X" — reach for it even when they sound ready to jump straight into code. Plans only; never implements.
license: MIT
metadata:
  internal: true
  author: dotHey
---

# Draft a Plan

## Goal
Fill the `## Implementation Plan` section of `.hey/Features/fNNN--<slug>.md` with a plan concrete enough to build from without further discovery. This skill does not replace the way you plan work, it simply gives you a place to document it and a few tools to work with files and relations.

## This skill plans; it does not build
The feature doc is the only file you write. No source, migrations, tests, or other Context docs. On its own, stop once the section is filled and reported, even when the request sounded like "just build it": a build is `hey-build-full-feature`'s, which runs this skill as a stage and goes on to the tests.

## Before Start
Output exactly: 🗺️🗺️🗺️ BEGIN DRAFTING PLAN

Then run `bash hey events:emit hey.work.stage.started stage=planning`, so dotHey's interfaces show the stage.

## Process

1. **Find the feature doc.** Named or linked, read it in full. Otherwise, run `bash hey frontmatter:show .hey/Features/` and take the match that fits; ask only when two fit equally. With no match, run `hey-document-feature` first when the work is a feature; otherwise plan it as you normally do.

2. **Gather only what this feature touches.** Reuse what's already in your context window. Use `bash hey frontmatter:show .hey/` to read descriptions first, pull full bodies only where they matter; it leaves out the docs marked `ignore: true`, never filled in. For each decision in the doc's `Related Project Decisions`, run `bash hey decisions:citers <NNN>` before planning on it: a newer decision may have superseded or narrowed it.

3. **Discover files in this order. Stop as soon as you have what you need.**
   1. **The feature's own File Map** — `filepath@method`, `filepath:lines`.
   2. **Related Features' File Maps** — open only the docs named in `Related Features`. A file appearing there means that feature is affected; name it in the plan.
   3. **Sensible browsing** — only for what steps 1–2 left uncovered. A targeted search with a plugin's references command when one is installed (`bash hey` lists them), or reading a specific directory you have concrete reason to expect the file in. Never a project-wide sweep: RULES.md forbids scanning the whole project, and an untyped search is that scan in disguise.

   File Maps are tool-generated after implementation, so unimplemented features have none and older ones lag. Empty is not evidence of no impact — it means the check can't answer and the next level has to. If level 3 still can't answer, record it as an open question rather than widening the search.

4. **Fix a wrong feature doc.** If what you read contradicts or under-specifies the doc, never quietly plan around it. Within its scope, correct the doc's section and name the change in the report. When the fix moves the scope, it's the user's: ask, or re-run `hey-document-feature`.

5. **Resolve gaps yourself.** Settle each technical choice from the context, as `DOTHEY.md` → Autonomy says, and record it in the plan as a decision taken. Don't reopen what `hey-document-feature` already settled. Ask only what is the user's and couldn't be seen before planning, in one Interview Tool round, your recommendation first, and record what they approve in `Feature-Specific Decisions`.

6. **Draft the plan** to the bar below, then write it into the doc's `## Implementation Plan` section yourself, in the three parts `feature-template.md` (in `hey-document-feature`'s directory) gives it:
   - **Steps:** the plan itself.
   - **Scenarios:** one line per scenario of the Specification, all `todo`, in the order to build them, each with the test file it will live in. For a change to a built feature, list only the scenarios it adds or changes. The tests and the code go through this list line by line, so a scenario left out of it is never built.
   - **Definition of Done:** the template's checklist. Drop only an item this feature categorically can't touch; whether the rest apply is usually known only once the code exists.

   When redrafting a plan already under way, keep the state of each line and each tick that still holds. Leave every other section of the doc untouched, except for the fixes of step 4 and the approvals of step 5.

7. **Report.** Print the file's path and the decisions you took, one line each, rather than pasting the plan. Inside `hey-build-full-feature`, go straight on to its next stage instead.

## What makes a plan sound
Ordered, concrete steps:

- **Name real files** from step 3 — `src/auth/reset-controller` and the exact function, not "the controller." Couldn't determine a path? Open question, not a guess.
- **Each step independently verifiable.** When implementation can't go green, the failure must localize to one step. Three giant steps leave a stuck implementer nowhere to return to, and that's where improvising against an unapproved spec starts.
- **State important decisions, don't bury them** — approach chosen over which alternative, and why. That's the raw material for a decision the user may record with `hey-document-decision` once the plan is approved.
- **List affected features by name**, with what about them is affected.
- **State what's out of scope**, so implementation doesn't wander.
- **Open questions are their own items**, visible, not smoothed over: only what the user, or a check by hand, can settle. Anything the context answers is a decision, not a question.
- **No step may require a scan to execute.** "Find everywhere X is used" gets resolved now or recorded as an open question.

## Finishing
Output exactly: ✅✅✅ DONE DRAFTING PLAN

Then, unless this skill is a stage of larger work (`hey-build-full-feature`, or a plan you made with `bash hey work:start`), run `bash hey events:emit hey.work.finished title="<the outcome, in a few words>" state="<its state, such as Ready for review>"`, in a call of its own, so dotHey's interfaces close the work with its results card. That work closes it once, at its end.

Then stop, unless `hey-build-full-feature` runs this skill: it goes on to the tests; a plan of yours goes on to its next stage. On its own, this skill writes no tests and no implementation code, however obvious the next step looks.
