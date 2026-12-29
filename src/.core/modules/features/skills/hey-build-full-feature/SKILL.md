---
name: hey-build-full-feature
description: Takes a feature from idea to working, verified, documented code end-to-end by chaining hey-document-feature → hey-draft-feature-plan → hey-write-feature-tests ⇄ hey-implement-feature, entering at whatever stage the work is actually at. Use whenever the user wants a feature built rather than one isolated step — "build X", "add X and ship it", "take this all the way", "pick up f007 and finish it" — when they describe something to build without naming a stage, or when they want a built feature fixed or changed. Runs the chain; the sub-skills do the work.
license: MIT
metadata:
  internal: true
  author: dotHey
---

# Build Feature

## Goal
Carry one feature from the request to verified, documented code, entering where the work actually stands and involving the user only for what is theirs.

## Before Start
Output exactly: 🚀🚀🚀 BEGIN BUILDING FEATURE

## The stages

| Stage | Skill | Leaves in the feature doc | Done when |
|---|---|---|---|
| Specify | `hey-document-feature` | `Specification` | every scenario can be tested, and no question is open |
| Plan | `hey-draft-feature-plan` | `Steps`, `Scenarios`, `DoD` | every scenario has a line, and every step names real files |
| Test ⇄ Build | `hey-write-feature-tests` ⇄ `hey-implement-feature` | each line `red`, then `green` | every line is `green` |
| Verify | `hey-implement-feature` → Verify | the review, test, and linter results | all of them pass on the final code |
| Document | `hey-implement-feature` → Document | File Map, relations, decisions | the DoD is done and the plan removed |
| Report | this skill | nothing | the user has the result |

The feature doc is the handoff: each stage starts from what the last one wrote there. It also holds the state, so keep it current: work cut short by a compaction or a new session goes on from it.

## Process

1. **Size the work,** and say which size in one line:
   - **Feature:** new behavior, or a change to the data model. It goes through every stage.
   - **Small change:** a bug, or an adjustment to a built feature that adds no behavior. Skip Specify and Plan, whose cost would exceed the change: write a test that fails because of it, make it pass, then Verify and Document. A refactor starts from the existing tests passing instead.

   When it could be either, treat it as a feature.

2. **Find the entry point** of a feature. Run `bash hey frontmatter:show .hey/Features/`, read the matching doc, and take the first that applies:
   - no matching doc → Specify
   - built (File Map filled, no plan) → Specify, to update the doc with the change
   - no plan, or a plan without its `Scenarios` list → Plan
   - a line that isn't `green` → Test ⇄ Build, at that line; run its tests first, since the doc may lag behind the code
   - every line `green` → Verify

   Say the entry point and why. Never skip an incomplete stage to reach code faster: the next one needs what it leaves.

3. **Run each stage by invoking its skill,** and follow it. Don't redo its work inline or reread what's already in your context. Run inside this chain, a stage skips its own confirm and stop steps, as each skill says.

4. **Test and build one line at a time.** Invoke `hey-write-feature-tests` to turn the first line `red`, then `hey-implement-feature` to turn it `green`. Go on with the next lines by following both skills from your context; invoke one again only when it's no longer there.

5. **Move on only with proof.** A stage is done when its "Done when" holds, shown by a command you ran and recorded in the doc. Never tick an item from memory. An item you couldn't check stays unticked, and the report names it.

6. **Ask once, in Specify.** Before leaving it, look ahead to what building will need, and batch every question that is the user's (`DOTHEY.md` → Autonomy). From then on, work through to the end: never ask about a technical detail or a choice the project's standards and purpose already settle. Confirm at stage boundaries only when the user asked for checkpoints.

7. **Stop later only when:**
   - an Ask First item (`RULES.md`) comes up that the user hasn't approved in the doc's `Feature-Specific Decisions`;
   - the Specification or the scope has to change, since what ships would no longer be what the user asked for;
   - a stage can't produce what the next one needs.

   Batch what you ask, and go on with whatever doesn't depend on the answer. Everything else is yours: a plan wrong within the Specification gets fixed in the plan, and a wrong test gets fixed in the open, never weakened (`TESTING.md`). Name both in the report.

8. **Report** per the reply format in `.hey/.core/REPLIES.md`: ✅ the feature doc's path and the results Verify recorded, then the assumptions you made. Use ⚠️ for anything not checked, and for older tests you changed.

## Scope
One feature per run. If the request covers several, document them separately and build first the one the others depend on, saying which — a chain carrying two features loses the thread of which test drives which code. Work the user wants tracked for later rather than built now goes to `hey-create-task`.

## Finishing
Output exactly: ✅✅✅ DONE BUILDING FEATURE

Then run `bash hey events:emit hey.work.finished title="<the outcome, in a few words>" state="<its state, such as Ready for review>"`, in a call of its own, so dotHey's interfaces close the work with its results card.
