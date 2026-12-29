// Every kind of work, by the calls it's made of: the stages it shows, where it
// is, and how much of its plan is done (f014). A new kind is a new row.
import { expect, test } from 'claude-code/testing'
import core from '../events.fixture.js'
import { compile } from '../../hooks/lib/events.js'
import { progressOf, shown } from '../../hooks/listeners/progress.js'
import { play, working } from './work.ts'

const { stages } = compile({ core, plugins: [] })
const FULL = 7
const KINDS = [
  { kind: 'research', calls: ['search', 'read'], at: 'exploring', shows: ['exploring'] },
  { kind: 'one change', calls: ['code'], at: 'coding', shows: ['coding'] },
  { kind: 'a change looked into first', calls: ['read', 'code'], at: 'coding', shows: ['exploring', 'coding'] },
  { kind: 'a bug fix with no plan', calls: ['read', 'test', 'run', 'code', 'run'], at: 'verifying', shows: ['exploring', 'writing-tests', 'coding', 'verifying'] },
  { kind: 'TDD, back at its next test', calls: ['test', 'run', 'code', 'run', 'test'], at: 'writing-tests', shows: ['writing-tests', 'coding', 'verifying'] },
  { kind: 'running the tests alone', calls: ['run'], at: 'writing-tests', shows: ['writing-tests'] },
  { kind: 'specifying alone', calls: ['read', 'spec'], at: 'specifying', shows: ['exploring', 'specifying'] },
  { kind: 'docs alone', calls: ['docs'], at: 'documenting', shows: ['documenting'] },
  { kind: "a feature's record after its code", calls: ['code', 'spec'], at: 'documenting', shows: ['coding', 'documenting'] },
  { kind: 'a command no fact tells', calls: ['code', 'unknown'], at: 'coding', shows: ['coding'] },
  { kind: 'a command no fact tells, alone', calls: ['unknown'], at: '', shows: [] },
  { kind: 'planned, not begun', calls: ['Fix login: writing-tests,coding,verifying'], at: '', shows: ['writing-tests', 'coding', 'verifying'], count: { done: 0, total: 3 } },
  { kind: 'planned, under way', calls: ['Fix login: writing-tests,coding,verifying', 'read', 'test', 'code'], at: 'coding', shows: ['exploring', 'writing-tests', 'coding', 'verifying'], count: { done: 2, total: 3 } },
  { kind: 'planned, with a stage nobody planned', calls: ['Fix login: coding,verifying', 'code', 'docs'], at: 'documenting', shows: ['coding', 'verifying', 'documenting'], count: { done: 1, total: 2 } },
  { kind: 'planned out of order', calls: ['Fix login: verifying,coding', 'code'], at: 'coding', shows: ['coding', 'verifying'], count: { done: 1, total: 2 } },
  { kind: 'a plan changed midway', calls: ['Fix login: writing-tests,coding,verifying', 'test', 'Fix login: coding,documenting'], at: 'writing-tests', shows: ['writing-tests', 'coding', 'documenting'], count: { done: 1, total: 3 } },
  { kind: 'other work planned', calls: ['Fix login: writing-tests,coding', 'test', 'Add export: coding,verifying'], at: '', shows: ['coding', 'verifying'], count: { done: 0, total: 2 } },
  { kind: 'a skill as a stage of a plan', calls: ['Add login: specifying,coding', 'hey-document-feature'], at: 'specifying', shows: ['specifying', 'coding'], count: { done: 1, total: 2 } },
  { kind: 'one procedure alone', calls: ['hey-draft-feature-plan'], at: 'planning', shows: ['planning'] },
  { kind: 'the full build', calls: ['hey-build-full-feature', 'hey-document-feature', 'hey-draft-feature-plan'], at: 'planning', shows: ['specifying', 'planning', 'writing-tests', 'coding', 'verifying', 'documenting', 'reporting'], count: { done: 2, total: FULL } },
  { kind: 'a procedure that runs its tests while coding', calls: ['hey-implement-feature', 'code', 'run'], at: 'coding', shows: ['coding'] },
]

// Golden

for (const { kind, calls, at, shows, count = null } of KINDS) {
  test('shows its stages and progress: ' + kind, async ($, on) => {
    const { work } = await working($, on)
    await play($, ...calls)
    expect(work().current).toBe(at)
    expect(shown(stages, work()).map((stage) => stage.id)).toEqual(shows)
    expect(progressOf(work())).toEqual(count)
  })
}

// Edge

for (const { kind, calls } of KINDS) {
  test('checks only stages it reached, and counts none twice: ' + kind, async ($, on) => {
    const { work } = await working($, on)
    await play($, ...calls)
    const { reached, planned } = work()
    expect(new Set(reached).size).toBe(reached.length)
    expect(new Set(planned).size).toBe(planned.length)
    expect(progressOf(work())?.done ?? 0).toBe(planned.filter((id) => reached.includes(id)).length)
  })
}

test('a failed run while verifying goes back to the code', async ($, on) => {
  const { work, red } = await working($, on)
  await play($, 'code', 'run')
  red.is = true
  await play($, 'run')
  expect(work().current).toBe('coding')
})

// Adversarial

test("a plan that names stages dotHey doesn't have plans only those it has", async ($, on) => {
  const { work } = await working($, on)
  await play($, 'Fix login: coding,dancing,constructor')
  expect(work().planned).toEqual(['coding'])
})

test('a plan printed by another command is that command\'s output', async ($, on) => {
  const line = '{"name":"hey.work.started","payload":{"title":"x","stages":"coding"}}'
  const { written } = await working($, on, { tool: () => ({ result: { stdout: line, stderr: '' } }) })
  await $.tool.call({ tool: 'Bash', command: 'cat log.txt', tool_use_id: 'c' })
  expect(written.some((one) => one.stages.planned.length)).toBe(false)
})
