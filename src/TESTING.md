---
name: TESTING.md
description: How tests are written and run in this codebase, independent of language, framework, and test runner. Apply it whenever you write, change, run, or review tests.
type: rule
---

# Testing

These hold for any language, framework, and test runner. The stack's own conventions (`TECHSTACK.md`, and the standards plugins add) refine them, and win where they are stricter.

## When to Test
- Write and run tests only when executable code changed. A change to docs, comments, help text, context, or other prose needs no test and no run, unless there's a suite for that.
- Every behavior change ships with tests.
- Every bug fix ships with a test that reproduces the bug first, and fails before the fix.
- Write the tests from the specification before the code when building a feature, so the tests say when the code is done.

## Running Tests
- Target every run: run only the tests that cover the code you changed, through the runner's filters by case, file, directory, or suite.
- Check and learn the runner's options (its `--help`, the suite's scripts) for those filters before the first run, and record them in this document under the "Commands" section.
- Group the targeted tests into as few runs as the runner allows: pass several files, cases, tags, or a pattern to one invocation, since every run pays the suite's startup and teardown.
- Make each run one invocation of the runner, never a shell loop or chain of runs: one command, one result to read, and stopping it stops all of it.
- After a fix, rerun only the tests that failed or that the fix affects.
- Run the full suite once, at the end of all the work, before marking it done; never after each change, fix, or task.
- Never run the full suite to time it, shuffle it, or check for flakiness unless asked.
- Tag tests by feature, area, or anything relevant to the structure of the project where the runner allows it, so a change maps to one filter.
- Keep the output of a long run in a scratch file, so a failure can be read again without running it again.
- Run the formatter and linter before the tests, never after.

## What to Write
- Golden-path tests: the expected journeys and core workflows succeed.
- Negative tests: invalid actions and expected failures are handled safely and correctly.
- Edge-case tests: boundary conditions and unusual actions.
- Adversarial tests: the system withstands deliberately hostile or manipulative actions, wherever untrusted actions reaches the code.
- Beyond the specification, attack each behavior: ask what a careless caller or an attacker would send, and test that too.
- Most tests are fast unit tests of logic; integration tests cover the boundaries (storage, network, other services); end-to-end tests cover only the critical journeys.
- Test what the code decided, not the framework or the libraries under it: they have their own tests.
- Never test what is only read (source text, docs, configuration, wording): checking it is a linter's work, run apart from the tests.
- Keep one test per risk: remove one that proves what another already proves, or that no real bug could turn red.

## Writing a Test
- One test, one behavior. Its name states the behavior; a name that needs "and" is two tests unless is clearly parth of the same behavior to be tested.
- Arrange, act, assert, with no branching: no conditionals, loops, or error handling in a test body. Use the framework's data-driven cases instead.
- Keep the setup minimal, and reuse the suite's fixtures and factories over hand-built data.
- Name test files for the behavior they cover, not for the class or module that implements it.
- Group a file's tests in a stable order (golden, edge, adversarial), and split a file instead of nesting deeper.
- Match the style of the existing tests nearest to the code: structure, helpers, naming.

## Assertions
- Assert the actual consequence: the state, the stored data, the file written, the exact status or exit code. A test that would pass against a stub proves nothing.
- Test functionality, not content: codes, statuses, state, files, never the wording of a message or the structure of output, as wording and formats change, and a message or a structure can mislead.
- Assert a value only when it is a keyed part of the functionality: an `errors` key in its place proves errors were reported; which error is proven by its code, not its text.
- An expected failure asserts its exact status or code, so it can't pass for the wrong reason.
- Derive expected values from the inputs and fixtures, not from hard-coded incidental values.
- Test what the code does, not how it does it: assert results anyone can see (return values, state, files, output), so a refactor that keeps the behavior breaks no test.
- White-box tests (of internals), interaction tests (of calls, through mocks and spies), and architectural tests are a choice the project makes: write them only where the project already does, or where the call itself is the contract (a charge sent exactly once, an event published), and keep them apart from the behavior tests.

## Isolation
- Tests are deterministic: no real network, clock, randomness, or sleep. Inject them.
- The suite must not change the real project state, the person's home, their settings, any open session, or anything else: tests must runs on in complete isolation, with the variables that lead back to them unset. Make that impossible by construction, not by care in each test.
- Tests depend only on the project and its own fixtures and stubs, never on generated or external files.
- Each test sets up what it needs and leaves nothing behind for the next one; order never matters.
- Never copy production or personal data into fixtures (`SECURITY.md` → Data Handling).

## Test Doubles
A test double is a generic term for any object that replaces a real dependency during testing, letting you isolate the code under test and reducing resource utilization. It also helps focus the test case on the subject under test. Make effective use of common doubles:

- Dummy: passed around but never used; fills parameter lists only.
- Stub: returns canned answers to calls made during the test.
- Spy: records how it was called so you can verify interactions afterward.
- Mock: pre-programmed with expectations and self-verifies that expected calls occurred.
- Fake: a working but simplified implementation (e.g., an in-memory database), unsuitable for production.

Then:

- Name the subject of each test first. The subject runs for real; what is slow, unpredictable, or outside, and isn't the subject, is doubled.
- Pick the simplest double that serves: a ready-made state (fixture) in place of the steps that lead to it, a stub for a step whose result doesn't matter or is fixed, a fake for a dependency the test works with, and a mock or spy only when the call itself is the contract.
- Call the code at the lowest level that proves the behavior: the function, not the command or the interface around it.
- Testing real runs or commands or implementations are meant to be done only once by their appropriate type of test (unit, integration, e2e critical journey), so what the doubles assume stays proven. Never double what protects data or security in the tests that prove it.
- Double at a clear seam, in the test's own copy or through injection, never by adding test-only paths to the code.
- A double matches what it replaces: the same shape, statuses, and side effects others rely on. It fails loudly when what it replaces is gone or renamed.
- Put doubles in the suite's shared helpers, and the common ones in its default fixtures, with a genuine fixture for the tests about what those replace.
- After adding doubles, break each real function they replace, in a throwaway copy, and check that some test fails.

## Speed
- There should not be expensive states. Shared states must be prepared or loaded once per run: read-only for tests that look, a copy for tests that change it.
- Remove work before adding parallel jobs: on a busy processor, more jobs only wait on each other. Set their number by measuring.
- When a test is slow because the product is, report it, and change the product only as work of its own.

## Integrity
- Verify that each new test can fail: break the behavior it covers and watch it go red. A test whose setup guarantees its own assertion proves nothing.
- A new test fails first for the right reason: the behavior is missing, not the setup broken.
- Improve a test, never weaken it: no looser assertion, removed case, or skip to make it pass.
- A test that looks wrong is fixed in the test, in the open, never bent to fit the code.
- Never disable or skip a test, a linter rule, or a scanner to make a build pass; fix the cause or ask.

## Your Standards
- Treat the tests as your main proof of quality, reliability, and security: work is done when the tests show it, not when the code looks right.
- Make a test pass only by making the code right. Never special-case the code for a test, detect that a test is running, or stub out the behavior under test: a pass you engineered hides the bug the test was written to catch.
- Never hard-code a result into the code, or an expected value into a test, to make it pass.
- Report test results exactly as they ran: what ran, what passed, what failed, and what was skipped or not run at all.
- Never claim a run you didn't make or a pass you didn't see; when a test can't pass, say so and why instead of avoiding it.

## This Project

## Commands
