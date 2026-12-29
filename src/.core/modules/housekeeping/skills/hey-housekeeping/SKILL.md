---
name: hey-housekeeping
description: Autonomously audits and realigns a project so concept, dotHey docs, decisions, tests, and code agree — fixes drift, dead code and dead docs, tests that cannot fail, stale File Maps, and violated or missing decisions, involving the user only for decisions that are genuinely theirs. Use when the user asks for a cleanup, an alignment pass, a health check, "make sure docs and code match", "is anything stale or dead", "check the test suite", "clean up the features/decisions", or after a large rework.
license: MIT
metadata:
  internal: true
  author: dotHey
---

# Housekeeping

## Goal
Concept, Context docs, Decisions, Feature docs, tests, and code say the same thing, with nothing dead, duplicated, or unverifiable left — with as little of the user's time as possible.

## Before Start
Output exactly: 🧹🧹🧹 BEGIN HOUSEKEEPING

## Autonomy
Do the work. Decide and fix everything you can settle from the sources of truth, the rules, and the existing patterns, as `DOTHEY.md` → Autonomy says.

For housekeeping, involve the user only when:
- the fix hits an Ask First item (see RULES.md);
- concept and code disagree and neither side is clearly the stale one;
- the fix is destructive or irreversible.

Then interview once, batched:
- Each option is a complete resolution path, not a single edit. For a drifting feature, that means the code change, the spec and its BDD cases, the tests, the File Map, the decisions, and the wording.
- Put the recommended option first, and say why in one line.
- Keep working on everything else while waiting; never stop the whole pass for one question.

## Rules
- Never skip, delete, or weaken a test to go green. Removing a duplicate is fine; removing coverage is not.
- Throwaway scripts live in the scratchpad, never in the project.
- Write for the reader: lists over tables, minimum words, no history.

## Process

### 1. Sources of truth
Use the product doc, accepted decisions, and features. Ask only if drafts or ideas could change the outcome.

### 2. Audit
Survey the records first (`bash hey frontmatter:show --all` on `.hey/`, `.hey/Features/`, `.hey/Decisions/`, so the files marked `ignore: true` are audited too) and run `bash hey decisions:check` for broken links between decisions. Then read Context docs, Decisions, and Features in full, and the code module by module. Look for:
- **Code vs concept:** behaviour that differs from a spec or decision.
- **Dead code:**
  - unreachable branches (guards the constructor, type system, or defaults already rule out);
  - test-only production code;
  - enum cases or statuses nothing transitions to;
  - unused dependencies.
- **Duplication:** constants restating config defaults, copied patterns or formats, repeated methods across classes.
- **Stale docs:**
  - old paths and module names;
  - historical plan steps;
  - "out of scope" lists contradicting what was built;
  - lifecycle lists missing states;
  - docs contradicting each other.
- **Decisions:** each one holds, is violated, or describes something never built.

Confirm code is "dead" with a plugin's references command when one is installed (`bash hey` lists them), re-checking with its loosest search before removing anything.

### 3. Fix the code
- Every behaviour change is test-first: a failing test, then the fix.
- Keep a branch the compiler or static analysis requires, with a comment saying why.
- After each batch, run the tests covering it, static analysis, and the formatter; the full suite runs once, in Verify.

### 4. Fix the tests
- **Profile** the suite: anything slow usually means a real sleep or a real wait.
- **Find tests that cannot fail:**
  - a fake implementing the very behaviour under test;
  - data-driven cases whose inputs never reach the code under test (a lazily built value passed on unevaluated);
  - assertions with slack (`<=`, `not empty`) where an exact value is known.
- **Drop duplicates;** merge near-identical tests into datasets.
- **Add missing edges:** failure handlers, cleanup of child records, inputs with no declaration, crash and redelivery paths.
- **Mutation-check every new or fixed test:** break the code it guards, see it fail, restore, see it pass. Back up files before mutating.

### 5. Fix the Feature specs
Ensure each section fits its respective template.

**Specification:**
- One `Given`, `When`, and `Then` per scenario; extra conditions or outcomes on `And` lines, overrides on `But`.
- Alternatives in one scenario only when they share the outcome; otherwise split.
- Check both directions: every scenario has a test, and every test has a scenario.

**File Map** in three lists:
- **Owns:** directories the feature introduced, code and tests. Single files only when their directory is shared.
- **Touches:** `file@method` in other features' code that this feature changed.
- **Used by:** `file@method` outside Owns that use its code. Generate it from real references (imports and direct uses, mapped to the enclosing function), then drop hits that only import, inject, or mention it in documentation. One line per file: `file@a, @b`.
- Verify every listed path and method exists.

Add decision backlinks to the features each decision affects: `bash hey decisions:impact <NNN>` shows which already cite it, `--term` which should.

### 6. Reconcile decisions
- **Holds:** leave it.
- **Too strict for reality:** reword its prose, then refresh its timestamp with `bash hey decisions:update <NNN> <its current status>`.
- **Never built:** `bash hey decisions:update <NNN> --status draft`.
- **Replaced by another:** `bash hey decisions:update <NNN> --status superseded --by <newer NNN>`.
- **Missing:** record cross-cutting rules settled during the cleanup with `hey-document-decision`, then backlink them from the features.
- **Unrun gates:** a test matrix or a test against real infrastructure a decision requires is either run or turned into a test.

### 7. Verify
Full suite, static analysis, and formatter check all pass.

## Report
Per the reply format in `.hey/.core/REPLIES.md`:
- `✅ <area>: <what was fixed>` — one line per area.
- `⚠️ Critical Path: <what changed>` — every Critical Path change, always listed.
- `🌀 <item>: <why it needs the user>` — only items still open; offer to track them with `hey-create-task`.
- Nothing to fix: `✅ All aligned.`

## Finishing
Output exactly: ✅✅✅ DONE HOUSEKEEPING

Then run `bash hey events:emit hey.work.finished title="<the outcome, in a few words>" state="<its state, such as Ready for review>"`, in a call of its own, so dotHey's interfaces close the work with its results card.
