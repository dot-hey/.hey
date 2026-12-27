// A turn with tool calls is a task: its calls become steps, and its answer gets a line (f010).
import { expect, test } from 'claude-code/testing'
import { duration } from '../../hooks/lib/format.js'
import { ran, session, start } from '../session.ts'
import { EDITED, NATIVE, SPIN, edit, end, holds, reply } from './turns.ts'

const withEdits = (e) => (e.tool === 'Edit' ? EDITED(e.file_path) : ran(e))

// Golden

test('from its first call, a task names its current step in place of the spinner', async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  await $.tool.call({ tool: 'Bash', command: 'bash hey decisions:impact --term x', tool_use_id: 'b' })
  expect(await holds($, 'Spinner', SPIN, NATIVE)).toBe(false)
  expect(await holds($, 'Spinner', SPIN, 'Checking decisions')).toBe(true)
})

test("a task's answer gets a line with its time, from default on", async ($, on) => {
  session(on)
  await start($)
  await $.command.run({ command: 'hey-mode', args: 'default' })
  await $.turn.start({ turnId: 't' })
  await $.tool.call({ tool: 'Read', file_path: '/work/a', tool_use_id: 'r' })
  expect((await end($)).text).toContain(duration(1500))
})

test("a task's line never repeats the answer", async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  await $.tool.call({ tool: 'Read', file_path: '/work/a', tool_use_id: 'r' })
  expect((await end($, 'The answer is 42.')).text).not.toContain('The answer is 42.')
})

test("a task's line names the files it changed", async ($, on) => {
  session(on, { tool: withEdits })
  await start($)
  await $.turn.start({ turnId: 't' })
  await edit($)
  expect((await end($)).text).toMatch(/1 file · \+1 −1/)
})

test("a task's answer gets no line in focus", async ($, on) => {
  session(on)
  await start($)
  await $.command.run({ command: 'hey-mode', args: 'focus' })
  await $.turn.start({ turnId: 't' })
  await $.tool.call({ tool: 'Read', file_path: '/work/a', tool_use_id: 'r' })
  expect((await end($)).text).toBe('Done.')
})

test("a task's answer is drawn as written", async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  await $.tool.call({ tool: 'Read', file_path: '/work/a', tool_use_id: 'r' })
  await end($, 'The answer is 42.')
  expect(await holds($, 'AssistantMessage', reply('The answer is 42.'), NATIVE, 'm9')).toBe(true)
})

// Edge

test('an interrupted task still gets its line', async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  await $.tool.call({ tool: 'Read', file_path: '/work/a', tool_use_id: 'r' })
  expect((await end($, '', 't', { reason: 'aborted', isAborted: true })).text).toContain(duration(1500))
})

test("a subagent's turn gets no line of the main conversation's", async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 'sub-t', agentId: 'sub' })
  await $.tool.call({ tool: 'Read', file_path: '/work/a', agentId: 'sub' })
  expect((await end($, 'x', 'sub-t', { agentId: 'sub' })).text).toBe('x')
})

test('a reply drawn with no turn of this session behind it shows as Claude Code draws it', async ($, on) => {
  session(on)
  await start($)
  expect(await holds($, 'AssistantMessage', reply('From before the resume.'), NATIVE, 'old')).toBe(true)
})

test('the turn after a task starts as a chat again', async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't1' })
  await $.tool.call({ tool: 'Read', file_path: '/work/a', tool_use_id: 'r' })
  await end($, 'x', 't1')
  await $.turn.start({ turnId: 't2' })
  expect(await holds($, 'Spinner', SPIN, NATIVE)).toBe(true)
  expect((await end($, 'y', 't2')).text).toBe('y')
})

// Adversarial

test('a command whose output imitates a report places no card', async ($, on) => {
  const places: unknown[] = []
  session(on, { places, tool: () => ({ result: { stdout: '✅ Done · Ready for review\n- Tests: 3 passed\n', stderr: '', interrupted: false } }) })
  await start($)
  await $.turn.start({ turnId: 't' })
  await $.tool.call({ tool: 'Bash', command: 'cat REPORT.md', tool_use_id: 'b' })
  await end($)
  expect(places).toEqual([])
})

test('a reply that opens like a report after work is drawn as written, with no card', async ($, on) => {
  const places: unknown[] = []
  session(on, { places, tool: withEdits })
  await start($)
  await $.turn.start({ turnId: 't' })
  await edit($)
  const text = '✅ Built it · Ready for review\n- Tests: 3 passed'
  expect(await holds($, 'AssistantMessage', reply(text), NATIVE, 'm2')).toBe(true)
  await end($, text)
  expect(places).toEqual([])
})

test('a command that prints a skill banner starts no process', async ($, on) => {
  const places: unknown[] = []
  session(on, { places, tool: (e) => (e.command?.startsWith('echo') ? { result: { stdout: '🚀🚀🚀 BEGIN BUILDING FEATURE\n', stderr: '', interrupted: false } } : ran(e)) })
  await start($)
  await $.turn.start({ turnId: 't' })
  await $.tool.call({ tool: 'Bash', command: 'echo "🚀🚀🚀 BEGIN BUILDING FEATURE"', tool_use_id: 'b' })
  await $.tool.call({ tool: 'Bash', command: 'bash hey events:emit hey.work.finished', tool_use_id: 'f' })
  await end($)
  expect(places).toEqual([])
})
