// A task Claude leaves in the background: an entry as it starts, and one as
// it ends (f015).
import { expect, test } from 'claude-code/testing'
import { session, start } from '../session.ts'
import { NATIVE, drawn, textsOf } from '../f010--claude-mod-turns/turns.ts'
import { ICONS } from '../../hooks/lib/theme.js'
import { MODEL_TEXT, bash, entry, stepsIn, titles } from './steps.ts'

const LAUNCHED = { output: { stdout: '', stderr: '', interrupted: false, backgroundTaskId: 'b1' } }
const AGENT = { description: 'Audit the docs', prompt: 'x', subagent_type: 'Explore' }
const MODES = ['verbose', 'focused', 'quiet']
const SUMMARY = 'What Claude Code says of it'

const ended = (task: Record<string, unknown> | undefined, extra: Record<string, unknown> = {}) => ({ text: SUMMARY, origin: { kind: 'task-notification' }, isExpanded: false, ...(task ? { task } : {}), ...extra })

// A session in <mode> where a command was left in the background as call c1.
async function launched($, on, mode = 'verbose', input: Record<string, unknown> = { command: './slow.sh', description: MODEL_TEXT }) {
  session(on, { tool: () => ({ result: LAUNCHED.output }) })
  await start($)
  await $.command.run({ command: 'hey-mode', args: mode })
  await $.turn.start({ turnId: 't' })
  await $.tool.call({ tool: 'Bash', run_in_background: true, tool_use_id: 'c1', ...input })
}

const endRow = async ($, task, extra = {}) => textsOf(await drawn($, 'UserMessage', ended(task, extra)))

// Golden

test('a command left in the background is an entry of its own, by its description', () => {
  const [step, ...rest] = stepsIn('focused', bash('./slow.sh', LAUNCHED))
  expect(rest).toEqual([])
  expect(step.view).toBe('background')
  expect(step.target).toBe(MODEL_TEXT)
  expect(step.outcome).toBe(null)
})

for (const status of ['async_launched', 'remote_launched']) {
  test('a subagent ' + status + ' is an entry by its description', () => {
    const [step] = stepsIn('focused', entry('Agent', AGENT, { output: { status } }))
    expect([step.view, step.target]).toEqual(['background', AGENT.description])
  })
}

test("work dotHey knows is named by dotHey's title", () => {
  const [known] = titles('focused', bash('npm test'))
  expect(stepsIn('focused', bash('npm test', LAUNCHED))[0].target).toBe(known)
})

for (const [status, glyph] of Object.entries({ completed: ICONS.success, failed: ICONS.error, killed: ICONS.background })) {
  test('a task that ended as ' + status + ' has an entry with its mark, its name and its time', async ($, on) => {
    await launched($, on)
    const texts = await endRow($, { id: 'b1', status, toolUseId: 'c1', durationMs: 252000 })
    expect(texts[0]).toBe(glyph)
    expect(texts).toContain(MODEL_TEXT)
    expect(texts).toContain('4 min 12 s')
  })
}

for (const mode of MODES) {
  test("a task's end shows in " + mode, async ($, on) => {
    await launched($, on, mode)
    expect(await endRow($, { status: 'completed', toolUseId: 'c1' })).toContain(MODEL_TEXT)
  })
}

// Edge

test('the command shows only in verbose, and the start not in quiet', () => {
  const call = bash('./slow.sh', LAUNCHED)
  expect(stepsIn('verbose', call)[0].details).toEqual(['./slow.sh'])
  expect(stepsIn('focused', call)[0].details).toEqual([])
  expect(stepsIn('quiet', call)).toEqual([])
})

test('two tasks alike are two entries', () => {
  expect(stepsIn('focused', bash('./slow.sh', LAUNCHED, 'a'), bash('./slow.sh', LAUNCHED, 'b'))).toHaveLength(2)
})

test('a task with no description is named by its command', () => {
  expect(stepsIn('focused', entry('Bash', { command: './slow.sh' }, LAUNCHED))[0].target).toBe('./slow.sh')
})

test('a call that asked for the background and failed is no entry of it', () => {
  expect(stepsIn('verbose', entry('Bash', { command: './slow.sh', run_in_background: true }, { isErrored: true, text: 'no' })).every((step) => step.view !== 'background')).toBe(true)
})

test("a failure says what Claude Code says of it, and a success doesn't", async ($, on) => {
  await launched($, on)
  expect(await endRow($, { status: 'failed', toolUseId: 'c1' })).toContain(SUMMARY)
  expect(await endRow($, { status: 'completed', toolUseId: 'c1' })).not.toContain(SUMMARY)
})

test("a task from before a resume is told in Claude Code's words", async ($, on) => {
  session(on)
  await start($)
  const texts = await endRow($, { status: 'completed', toolUseId: 'gone' })
  expect(texts[0]).toBe(ICONS.success)
  expect(texts).toContain(SUMMARY)
})

test("what isn't a task's end, the full view and off are left as they come", async ($, on) => {
  await launched($, on)
  const task = { status: 'completed', toolUseId: 'c1' }
  expect(await endRow($, undefined)).toEqual([NATIVE])
  expect(await endRow($, { toolUseId: 'c1' })).toEqual([NATIVE])
  expect(await endRow($, { ...task, status: 'toString' })).toEqual([NATIVE])
  expect(await endRow($, task, { isExpanded: true })).toEqual([NATIVE])
  await $.command.run({ command: 'hey-mode', args: 'off' })
  expect(await endRow($, task)).toEqual([NATIVE])
})

// Adversarial

test('a description that tries to draw is plain text on one line', () => {
  const [step] = stepsIn('focused', entry('Bash', { command: 'x', description: 'a\u001b[31m\nb' }, LAUNCHED))
  expect(step.target).toBe('a b')
})
