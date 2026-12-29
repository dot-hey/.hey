---
name: hey-implement-feature
description: Implements a feature against its failing tests, one scenario at a time, following the Implementation Plan and the project's existing code style, then verifies the whole change and updates the records it affects. Use whenever tests are red and the code needs writing, a plan is ready to build, or the user says anything like "make the tests pass", "now implement it", "go build this", or "turn it green".
license: MIT
metadata:
  internal: true
  author: dotHey
---

# Implement

## Goal
Turn the feature's failing tests green, one scenario at a time, writing code that matches how this project already writes code; then prove the whole change and leave its records true.

## Before Start
Output exactly: 💻💻💻 BEGIN IMPLEMENTING

Then run `bash hey events:emit hey.work.stage.started stage=coding`, so dotHey's interfaces show the stage.

## Build

1. **Load the target.** Read the feature doc's `Implementation Plan` (steps, `Scenarios` list, out of scope), `Specification`, and `Constraining Rules`, plus the failing test files, unless they're in your context. Follow `RULES.md` and `STANDARDS.md`; a `Constraining Rules` entry is a decision already made, not a suggestion. A small change has no plan: its failing test is the target. An older plan may have no `Scenarios` list: take its failing tests in the order of its steps.

2. **Confirm red.** Take the first line of the list that is `red`, and run its tests alone, unless you just did. If something fails for a setup reason rather than missing behavior, fix that first: you can't drive off a broken signal. A line still `todo` has no tests yet: write them with `hey-write-feature-tests` first.

3. **Make it green:**
   - Read the file you're about to change, or its closest neighbors, before writing. Match their structure, naming, error handling, and helpers. Reuse an existing component or helper over writing a new one: check first.
   - Write the smallest code that makes the tests pass honestly. Not a stub keyed to the assertion, not the next lines' worth of code.
   - Run the line's tests. Red → fix the code.
   - Once green, simplify what you just wrote, and run them again if you changed it.

4. **Record it.** Set the line to `green` and tick it, then take the next one. Inside `hey-build-full-feature`, that is the next line's tests first.

5. **Check for collateral damage** once every line is green. Run the feature's full test set and the tests of every other area the changed code touches, in one run filtered by file or case. Leave the full suite for Verify.

Throughout:
- **Never weaken a test to make it pass** (`TESTING.md` → Integrity). If a test is wrong, fix it in the open and name it in the report. If it's correct but the code can't be made to pass it, tell the user.
- **Fix a plan that is wrong.** If a step can't work as written but the Specification still holds, revise that step in the plan, build it, and name the change in the report. Stop and ask only when the fix would change the Specification or the scope: shipping that would be something the user never asked for.
- **Ask First on discovery.** A new dependency, Critical Path, data model change, or billing logic that the user hasn't approved in the doc's `Feature-Specific Decisions` goes to them before you write it.
- **Run the tooling; don't do its job by hand.** Formatting, linting, and code generation are scripted: hand-editing style wastes turns and diverges from the project's config. Use the formatter, generators, and schema workflow `STANDARDS.md` and `TECHSTACK.md` name, and activate other skills when their domain applies.
- **Tell dotHey's interfaces what a run of several tests came to,** in a call of its own beside your next one: `bash hey events:emit hey.tests.run.passed passed=<n> failed=0`, or `hey.tests.run.failed passed=<n> failed=<n> text="<what failed, in a few words>"`. Only the numbers the run printed, never a guess; with none, skip it.

## Verify

Run `bash hey events:emit hey.work.stage.started stage=verifying`, and again each time a fix took you back to the code. Go in this order, which leaves the slowest check for the final code:

1. **Review the change with fresh eyes.** For a feature, or any change on a Critical Path, give it to a subagent when your harness has them and lets you start one: whoever wrote the code shares its blind spots. Give it the user's request, the feature doc's path, the files changed, and the rules' paths, and not your reasoning. Ask it for what breaks the Specification, a scenario missed or misread, a test that proves nothing or was weakened, a security hole, and code the change doesn't need. It reports, with the input or the lines that show each problem, and edits nothing. Otherwise, review the full diff yourself against the same list, and say so in the report.

2. **Settle each finding.** Check that it's real first, as a reviewer can be wrong. A bug gets a failing test before its fix, and a line in the `Scenarios` list when there's a plan. Review again only what the fixes changed.

3. **Account for the older tests.** List each test that existed before this work and changed, from the diff, with the reason. One that now checks less than it did, with no change of behavior that calls for it, is weakened: restore it and fix the code.

4. **Run the formatter, the linter, and the static checks** the project names.

5. **Run the full suite, last.** Its result holds only for the code it ran on. If it fails, fix the cause, rerun what failed, then run it once more.

Then tick these items in the plan's Definition of Done, each with its result. A small change has none: keep the results for the report.

## Document

Run `bash hey events:emit hey.work.stage.started stage=documenting`. Do this once, now that the code is final, rather than after each test:

1. **File Map:** fill it per the template, and update the `Used by` of the features whose code this one uses. Find usages with a plugin's references command when one is installed (`bash hey` lists them).
2. **The rest of the feature doc:** `Specification` when a bug showed a case it lacked, `Technicalities`, and `Related Features`, both ways.
3. **Decisions:** record a new cross-cutting one with `hey-document-decision`, change one's status with `bash hey decisions:update`, and run `bash hey decisions:check` so every link still resolves.
4. **Data model:** `DATAMODEL.md` and `SCHEMA.md`, if it changed.
5. **The project's docs** that describe what changed.
6. **Clean up the plan** once every item of its DoD is ticked: move the choices that still constrain the code to `Feature-Specific Decisions`, then set the `Implementation Plan` section to `None`. With an item left open, keep the plan and name the item in the report.

Code changed in this stage makes Verify's results stale: go back to it.

## Report
Per the reply format in `.hey/.core/REPLIES.md`: the results Verify recorded, with ⚠️ for anything not checked and for older tests you changed. Inside `hey-build-full-feature`, leave it to its report instead.

## Scope
Build what the plan covers, nothing past it. Refactors, cleanups, and improvements you notice along the way get mentioned in the report, not committed silently — unplanned changes are the ones nobody reviews.

## Finishing
Output exactly: ✅✅✅ DONE IMPLEMENTING

Then, unless this skill is a stage of larger work (`hey-build-full-feature`, or a plan you made with `bash hey work:start`), run `bash hey events:emit hey.work.finished title="<the outcome, in a few words>" state="<its state, such as Ready for review>"`, in a call of its own, so dotHey's interfaces close the work with its results card. That work closes it once, at its end.

