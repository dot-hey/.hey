import { expect, test } from 'claude-code/testing'
import { createLog, encode } from '../hooks/lib/log.js'
import { STATUS, session, site, start, toolUse } from './session.ts'

const ON = { ...STATUS, metrics: { log: true } }
const read = (stored: string[]) => stored.flatMap((text) => text.trim().split('\n')).map((line) => JSON.parse(line))
// Ends the session, which waits for the last lines, and gives every line.
const linesOf = async ($, stored: string[]) => {
  await $.session.end({ reason: 'exit' })
  return read(stored)
}

// Golden

test('every event is stored as it starts and as it ends, whole', async ($, on) => {
  const stored: string[] = []
  session(on, { stored, status: () => ON, tool: () => ({ result: { stdout: 'a' } }) })
  await start($)
  await $.tool.call({ tool: 'Bash', command: 'ls', tool_use_id: 'one' })
  const calls = (await linesOf($, stored)).filter((line) => line.event === 'tool.call')
  expect(calls).toHaveLength(2)
  expect(calls[0]).toMatchObject({ harness: 'claude', phase: 'started', input: { tool: 'Bash', command: 'ls', tool_use_id: 'one' } })
  expect(calls[1]).toMatchObject({ call: calls[0].call, phase: 'ended', result: { result: { stdout: 'a' } } })
})

test('an event no one named is stored too, and so is what came before the setting was read', async ($, on) => {
  const stored: string[] = []
  session(on, { stored, status: () => ON })
  await start($)
  await $.turn.start({ turnId: 't' })
  const events = new Set((await linesOf($, stored)).map((line) => line.event))
  for (const event of ['session.start', 'turn.start', 'session.end']) expect(events.has(event)).toBe(true)
})

test('a drawing is stored with what the mod made of it, once while it stays the same', async ($, on) => {
  const stored: string[] = []
  session(on, { stored, status: () => ON })
  await start($)
  for (const file of ['a', 'a', 'b']) {
    const row = await $.ui.mount(site('ToolUse', toolUse('Read', { file_path: '/work/' + file })))
    await row.unmount()
  }
  const drawn = (await linesOf($, stored)).filter((line) => line.event === 'ui.render' && line.input.component === 'ToolUse')
  expect(drawn.map((line) => line.input.props.input.file_path)).toEqual(['/work/a', '/work/b'])
  expect(JSON.stringify(drawn[0].result)).toContain('Exploring')
})

// Edge

test('nothing is stored while the log is off', async ($, on) => {
  const stored: string[] = []
  session(on, { stored })
  await start($)
  await $.tool.call({ tool: 'Bash', command: 'ls' })
  expect(await linesOf($, stored)).toEqual([])
})

test('storing a line makes no line of its own', async ($, on) => {
  const stored: string[] = []
  session(on, { stored, status: () => ON })
  await start($)
  await $.tool.call({ tool: 'Bash', command: 'ls' })
  expect((await linesOf($, stored)).filter((line) => JSON.stringify(line.input ?? '').includes('metrics:append'))).toEqual([])
})

test("an event's answer and its failure go on as they were", async ($, on) => {
  const stored: string[] = []
  session(on, { stored, status: () => ON, tool: () => ({ deny: 'no' }) })
  await start($)
  expect(await $.tool.call({ tool: 'Bash', command: 'ls' })).toMatchObject({ deny: 'no' })
})

test('a reply that streams goes through piece by piece, and is stored with its thinking', async ($, on) => {
  const stored: string[] = []
  session(on, { stored, status: () => ON })
  on('turn.step', async function* ($, e) {
    yield { kind: 'thinking', index: 0, text: 'a' }
    yield { kind: 'text', index: 1, text: 'b' }
    return { turnId: e.turnId, index: e.index, answer: 'b', toolUses: [], usage: null }
  })
  await start($)
  const pieces: string[] = []
  for await (const piece of $.turn.step({ turnId: 't', index: 0, model: 'claude-test' })) pieces.push(piece.text)
  expect(pieces).toEqual(['a', 'b'])
  expect((await linesOf($, stored)).filter((line) => line.event === 'turn.step')).toMatchObject([
    { phase: 'started', input: { model: 'claude-test' } },
    { phase: 'ended', pieces: [{ kind: 'thinking', text: 'a' }, { kind: 'text', text: 'b' }], result: { answer: 'b' } },
  ])
})

test('lines that are not stored are given back, in order', () => {
  const log = createLog()
  log.set(true)
  for (const name of ['a', 'b']) log.begin(name, {}, null)
  const batch = log.take()
  log.begin('c', {}, null)
  log.giveBack(batch)
  expect(log.take().map((line) => JSON.parse(line).event)).toEqual(['a', 'b', 'c'])
})

test('what JSON has no form for never breaks a line', () => {
  const loop: Record<string, unknown> = {}
  loop.self = loop
  for (const value of [loop, undefined, () => 1, 10n]) expect(() => JSON.parse(encode(value))).not.toThrow()
})
