// A run of the full test suite says so, apart from any other test run: by
// its runner run with nothing to narrow it, or by a flag events.json declares.
import { expect, test } from 'claude-code/testing'
import core from './events.fixture.js'
import { compile, derive, reactionTo } from '../hooks/lib/events.js'

const compiled = compile({ core, plugins: [] })
const FULL = 'Testing full suite'
const PLAIN = 'Testing'
// The title of the row a shell <command>'s test run draws, before it and after it.
const titleOf = (command: string, on = 'tool') => {
  const run = derive(compiled, on, { tool: 'Bash', input: { command }, result: {}, output: '' }).find((event) => event.name.startsWith('hey.tests.run.'))
  return run ? reactionTo(compiled, run).row?.title : undefined
}

// Golden

test('a runner run with nothing to narrow it is the full suite', () => {
  expect(titleOf('pytest')).toBe(FULL)
})

test('a run with a flag declared for the full suite is the full suite', () => {
  expect(titleOf('bash tests/core/run.sh --run-full-test-suite')).toBe(FULL)
})

test('a run narrowed to a file is a plain test run', () => {
  expect(titleOf('bash tests/core/run.sh tests/core/unit/fs.test.sh')).toBe(PLAIN)
})

test('a run narrowed by a filter is a plain test run', () => {
  expect(titleOf('npx vitest -t "parses dates"')).toBe(PLAIN)
})

test('the outcome of a full suite run says it was the full suite too', () => {
  expect(titleOf('pytest', 'result')).toBe(FULL)
})

// Edge

test("a full suite's output sent to a file is still the full suite", () => {
  expect(titleOf('bash tests/core/run.sh --run-full-test-suite > /tmp/full.log 2>&1')).toBe(FULL)
})

test("a bare runner's output sent to a file is still the full suite", () => {
  expect(titleOf('npm test > out.log')).toBe(FULL)
})

test('a full suite run after a cd is the full suite', () => {
  expect(titleOf('cd api && pytest')).toBe(FULL)
})

test('a run piped into another command keeps its own scope', () => {
  expect(titleOf('pytest tests/unit | tail -5')).toBe(PLAIN)
})

// Adversarial

test("the flag's name inside another argument doesn't make a full suite", () => {
  expect(titleOf('pytest -k run-full-test-suite')).toBe(PLAIN)
})

test("the flag in a quoted value doesn't make a full suite", () => {
  expect(titleOf('pytest -k "--run-full-test-suite"')).toBe(PLAIN)
})
