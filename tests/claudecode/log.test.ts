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

// A leaner log (f009)

// The body of a request of <count> messages, the cache's mark on the last one,
// which Claude Code moves with every request.
const body = (count: number, name = 'm') => JSON.stringify({ model: 'claude-test', system: 'S'.repeat(500), messages: Array.from({ length: count }, (_, index) => ({ role: 'user', content: [{ type: 'text', text: name + index + 'x'.repeat(2000), ...(index === count - 1 ? { cache_control: { type: 'ephemeral' } } : {}) }] })) })
// The lines stored for requests with <bodies>.
const requested = (bodies: unknown[]) => {
  const log = createLog()
  log.set(true)
  for (const one of bodies) log.begin('http.fetch', { url: 'https://api.test', init: { method: 'POST', body: one } }, null)
  const lines: string[] = []
  while (log.size()) lines.push(...log.take())
  return lines.map((line) => JSON.parse(line))
}
// Each body of <lines>, put together again from what it keeps of the one it
// continues.
const rebuilt = (lines) => {
  const bodies = new Map<number, string>()
  for (const { call, input } of lines) {
    const { body: kept } = input.init
    const before = bodies.get(kept.continues) ?? ''
    bodies.set(call, typeof kept === 'string' ? kept : before.slice(0, kept.start) + kept.text + before.slice(before.length - kept.end))
  }
  return [...bodies.values()]
}

test('what is typed and not sent is never stored; the message sent is', async ($, on) => {
  const stored: string[] = []
  session(on, { stored, status: () => ON })
  on('prompt.edit', ($, e) => ({ text: e.text + e.inputText, cursor: 0 }))
  on('prompt.change', ($, e) => ({ text: e.text }))
  await start($)
  await $.prompt.edit({ text: 'DRA', cursor: 3, start: 3, end: 3, inputText: 'FT', origin: { kind: 'composer' } })
  await $.prompt.change({ text: 'DRAFT', cursor: 5, origin: { kind: 'composer' } })
  await $.prompt.autocomplete({ text: 'DRAFT', cursor: 5, token: 'DRAFT', start: 0 })
  await $.prompt.submit({ text: 'whole message', wait: false })
  const lines = await linesOf($, stored)
  expect(JSON.stringify(lines)).not.toContain('DRA')
  expect(lines.some((line) => line.event === 'prompt.submit' && line.input.text === 'whole message')).toBe(true)
})

test('a request stores only what is new, and each goes back together whole', () => {
  const bodies = [10, 11, 12].map((count) => body(count))
  const lines = requested(bodies)
  expect(rebuilt(lines)).toEqual(bodies)
  for (const line of lines.slice(1)) expect(JSON.stringify(line).length).toBeLessThan(bodies[0].length / 2)
})

test('a compacted conversation is stored whole, and the next request follows it', () => {
  const bodies = [body(10), body(2, 'c'), body(3, 'c')]
  const lines = requested(bodies)
  expect(lines.map((line) => typeof line.input.init.body)).toEqual(['string', 'string', 'object'])
  expect(lines[2].input.init.body.continues).toBe(lines[1].call)
  expect(rebuilt(lines)).toEqual(bodies)
})

test("a subagent's requests between the main ones break neither's", () => {
  const bodies = [body(8), body(2, 's'), body(9), body(3, 's'), body(10)]
  const lines = requested(bodies)
  expect(rebuilt(lines)).toEqual(bodies)
  expect(lines.slice(2).map((line) => line.input.init.body.continues)).toEqual([lines[0].call, lines[1].call, lines[2].call])
})

test('a body that is no text, or none, is stored as it came', () => {
  expect(requested([undefined, { a: 1 }, '']).map((line) => line.input.init.body)).toEqual([undefined, { a: 1 }, ''])
})

test('a request is stored whole after lines were lost, as the one it continues may be among them', () => {
  const log = createLog()
  log.set(true)
  for (let count = 0; count < 20000; count += 1) log.begin('a', {}, null)
  log.begin('http.fetch', { init: { body: body(3) } }, null)
  while (log.size()) log.take()
  log.begin('http.fetch', { init: { body: body(4) } }, null)
  expect(JSON.parse(log.take().at(-1)!).input.init.body).toBe(body(4))
})

test('each request says the feature and the stage it was for, and what it spent', async ($, on) => {
  const stored: string[] = []
  session(on, { stored, status: () => ON })
  on('turn.step', async function* ($, e) {
    yield { kind: 'text', index: 0, text: 'a' }
    return { turnId: e.turnId, index: e.index, answer: 'a', toolUses: [], stopReason: 'end_turn', usage: { input_tokens: 10, output_tokens: 2, cache_read_input_tokens: 30, cache_creation_input_tokens: 4, model: 'm' } }
  })
  await start($)
  await $.tool.call({ tool: 'Bash', command: 'bash hey events:emit hey.work.stage.started stage=coding' })
  for await (const _ of $.turn.step({ turnId: 't', index: 0, model: 'm', messageCount: 1 })) continue
  expect((await linesOf($, stored)).filter((line) => line.event === 'hey.metrics.usage')).toMatchObject([{ result: { feature: 'f006', stage: 'coding', tokens: { read: 30, written: 4, new: 10, output: 2 } } }])
})
