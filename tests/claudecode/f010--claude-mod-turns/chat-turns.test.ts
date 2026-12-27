// A turn with no tool call is a chat: the mod leaves it as Claude Code draws it (f010).
import { expect, test } from 'claude-code/testing'
import { session, start } from '../session.ts'
import { NATIVE, SPIN, end, holds, reply } from './turns.ts'

// Golden

test("a chat turn's reply is drawn as Claude Code draws it", async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  expect(await holds($, 'AssistantMessage', reply('The answer is 42.'), NATIVE, 'm1')).toBe(true)
})

test("a chat turn keeps Claude Code's own spinner", async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  expect(await holds($, 'Spinner', SPIN, NATIVE)).toBe(true)
})

test('a chat turn gets no line under its answer', async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  expect((await end($, 'The answer is 42.')).text).toBe('The answer is 42.')
})

// Edge

test('the text before the first tool call stays as written once a call follows it', async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  await holds($, 'AssistantMessage', reply('On it.'), NATIVE, 'm1')
  await $.tool.call({ tool: 'Read', file_path: '/work/a', tool_use_id: 'r' })
  expect(await holds($, 'AssistantMessage', reply('On it.'), NATIVE, 'm1')).toBe(true)
})

test("a subagent's tool calls leave the main turn a chat", async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  await $.tool.call({ tool: 'Read', file_path: '/work/a', agentId: 'sub' })
  expect(await holds($, 'Spinner', SPIN, NATIVE)).toBe(true)
})

test("a subagent's tool calls add no line under the main turn's answer", async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  await $.tool.call({ tool: 'Read', file_path: '/work/a', agentId: 'sub' })
  expect((await end($, 'The answer is 42.')).text).toBe('The answer is 42.')
})

// Adversarial

test('a chat reply that opens like a report is still drawn as written', async ($, on) => {
  const places: unknown[] = []
  session(on, { places })
  await start($)
  await $.turn.start({ turnId: 't' })
  const text = '✅ Built it · Ready for review\n- Tests: 3 passed'
  expect(await holds($, 'AssistantMessage', reply(text), NATIVE, 'm1')).toBe(true)
  await end($, text)
  expect(places).toEqual([])
})
