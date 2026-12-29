---
name: hey-write-feature-tests
description: Derives and writes meaningful tests from a feature's Specification and Implementation Plan, before any implementation exists, so the tests drive the build (TDD). Use whenever a plan is approved and work is about to start, or the user says anything like "write the tests", "let's do this TDD", "add coverage for X", or asks to implement a planned feature — the tests come first, so reach for this even when they sound ready to write the code itself. Writes and runs tests only; never implements the feature.
license: MIT
metadata:
  internal: true
  author: dotHey
---

# Write Tests

## Goal
Turn a feature's scenarios into tests that fail for the right reason, so implementation has a concrete target.

## This skill writes tests; it does not implement the code
You write test files, and their state in the plan's `Scenarios` list; nothing else. The tests are supposed to fail when you're done — that's the deliverable, not a problem to fix. Making them pass is the next, separate step.

## Before Start
Output exactly: 🧪🧪🧪 BEGIN WRITING TESTS

Then run `bash hey events:emit hey.work.stage.started stage=writing-tests`, so dotHey's interfaces show the stage.

## How much to write
- **Inside `hey-build-full-feature`:** one line of the plan's `Scenarios` at a time, the first that isn't `green`. Its code is written before the next line's tests, so a wrong assumption costs one line and not all of them.
- **On its own:** every line of the list that isn't `green`.
- **A small change, with no plan:** the one test that fails because of the bug or the missing adjustment. A refactor has none: check that the existing tests cover the code it touches, and write the ones missing, which pass from the start (step 6).

## Process

1. **Read the feature doc,** unless it's in your context. `Specification` gives the `Golden`, `Edge`, and `Adversarial` scenarios: port them, don't re-derive them. `Implementation Plan` gives the steps, the file paths, the `Scenarios` list, and what's out of scope. `Constraining Rules` gives anything the tests must respect.

2. **Read one or two existing test files** covering code nearest to what you're testing — from the File Map, or the matching directory in the suite. Match what you find: base test class, test-function style, fixtures or factories, helpers, data-driven style, naming, assertion order and grouping. Conventions are discovered, never invented. When a plugin installed its own write-tests skill, follow it too for the framework's specifics.

3. **Write the tests of the line,** one per behavior, as `TESTING.md` says: its Writing a Test, Assertions, and Isolation sections are the bar. A plan step with no scenario behind it is a gap: say so rather than inventing a scenario to cover it.

4. **Then attack it.** The Specification lists the cases the product implies; it does not list the ones the implementation invites. Ask what a careless caller or a misbehaving dependency would do to this behavior (Edge, for reliability) and what a hostile caller would (Adversarial, for security), and write a test for each answer that would actually break something:
   - **Input:** empty, blank, absent, wrong type, far too long, zero, negative, duplicate.
   - **Security:** untrusted text reaching a shell, a query, a file path, a log, or a flag position. Anything that widens permissions by omission.
   - **Boundaries:** the first and last item, the page boundary, the moment on the watermark, an empty collection.
   - **Dependencies:** an error, a timeout, a success carrying a failure flag, a malformed or partial payload, a missing key.
   - **Money and side effects:** anything that spends, writes, or sends when it should not have.

   These are yours to invent. Name the ones you add and why in the report.

5. **Run them and read the failures.** Run only these tests, through the runner's case, file, or directory filters (check its options), never the whole suite. Each must fail because the behavior is missing, not because of a typo or a setup error: a test that errors before reaching its assertion proves nothing. Fix the test until it fails for the intended reason.

6. **Prove a test that passes at once.** Code written for an earlier line may already cover it. Break the behavior it covers, see it fail, and restore the code. If it can't be made to fail, it proves nothing: fix it.

7. **Record it.** Set the line's test file and its state in the `Scenarios` list: `red`, or `green` and ticked when step 6 proved it. Skip this when there's no plan.

8. **Report** per the reply format in `.hey/.core/REPLIES.md`: the Edge and Adversarial tests you invented beyond the Specification, and any scenario you could not test and why. Inside `hey-build-full-feature`, go straight on to the line's code instead, and leave this to its report.

## Structure
`TESTING.md` and the project's own test layout (`STANDARDS.md`, the existing suite) are the authority. Where they set none, the shape is:

- One directory per feature, named for it: `fNNN--<slug>/`, in the suite's feature-test location; where the project tags tests by feature instead, tag them with its id.
- Files named for a **product behaviour**, never a class — "caching notes", not "sync command". Technical angles go with the unit tests.
- Each file groups its tests, in order: `Golden`, `Edge`, `Adversarial`. No prefixes on test names, no deeper nesting — split into another file instead.
- A file with no `Edge` group, or no `Adversarial` group where untrusted input reaches the code, is unfinished.

## Scope
Test what the plan covers. Anything the plan lists as out of scope gets no test. If a scenario genuinely can't carry an automated test, name the manual check that replaces it in its line, instead of writing a hollow test to fill the slot.

## Finishing
Output exactly: ✅✅✅ DONE WRITING TESTS

Then, unless this skill is a stage of larger work (`hey-build-full-feature`, or a plan you made with `bash hey work:start`), run `bash hey events:emit hey.work.finished title="<the outcome, in a few words>" state="<its state, such as Ready for review>"`, in a call of its own, so dotHey's interfaces close the work with its results card. That work closes it once, at its end.

Then stop, unless `hey-build-full-feature` runs this skill: it goes on to the line's code; a plan of yours goes on to its next stage. On its own, the tests stay red by design: write no implementation code to turn them green.
