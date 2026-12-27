---
name: TESTING.md
description: How tests are written and run in this codebase, independent of language, framework, and test runner. Apply it whenever you write, change, run, or review tests.
type: rule
---

# Testing

These hold for any language, framework, and test runner. The stack's own conventions (`TECHSTACK.md`, and the standards plugins add) refine them, and win where they are stricter.

## When to Test
- Write and run tests only when executable code changed. A change to docs, comments, help text, context, or other prose needs no test and no run.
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
- Tests are deterministic: no real network, clock, randomness, or sleep. Inject them, and mock only what crosses a boundary.
- Tests depend only on the project and its own fixtures and stubs, never on generated or external files.
- Each test sets up what it needs and leaves nothing behind for the next one; order never matters.
- Never copy production or personal data into fixtures (`SECURITY.md` → Data Handling).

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

## Commands
