// What Claude Code measures, on the panel and the results card (f009).
import { expect, test } from 'claude-code/testing'
import { STATUS, USAGE, emit, session, site, start } from './session.ts'

const PANE = { title: 'dotHey · status', isFocused: false, bodyColumns: 40, placement: 'dock', scroll: { offset: 0, bodyRows: 20 }, view: {} }
const REPORT = '✅ Built it · Ready for review\n- Tests: 3 passed'
const MINUTE = 60000
const HOUR = 60 * MINUTE

const costing = (usd: number) => ({ ...USAGE, cost: { usd } })
const usageOf = (input: number, output: number) => ({ input_tokens: input, output_tokens: output, cache_read_input_tokens: 0, cache_creation_input_tokens: 0, model: 'claude-test' })
const has = async ($, component, props, id, text) => {
  const drawn = await $.ui.mount(site(component, props, id))
  const isShown = (await drawn.find({ type: 'Text', text })) !== undefined
  await drawn.unmount()
  return isShown
}
const onPanel = ($, text) => has($, 'Pane', PANE, 'dothey-status', text)
const onCard = ($, text, id = 'm1') => has($, 'AssistantMessage', { text: REPORT, isFirstOfReply: true }, id, text)
const complete = ($, durationMs = 1000, more = {}) => $.turn.complete({ turnId: 't', answer: REPORT, durationMs, isAborted: false, usage: null, ...more })
// A whole request to the model, read to its end.
const request = async ($, more = {}) => {
  for await (const _ of $.turn.step({ turnId: 't', index: 0, model: 'claude-test', messageCount: 1, ...more })) continue
}
const answering = (on, usage) => on('turn.step', async function* ($, e) {
  yield { kind: 'text', index: 0, text: 'a' }
  return { turnId: e.turnId, index: e.index, answer: 'a', toolUses: [], stopReason: 'end_turn', usage }
})
const edited = (file: string, added: number, removed: number) => ({ filePath: file, structuredPatch: [{ oldStart: 1, oldLines: removed, newStart: 1, newLines: added, lines: [' same', ...Array(added).fill('+new'), ...Array(removed).fill('-old')] }] })

// Golden

test('the panel shows the cost, the context and the limits, as they change', async ($, on) => {
  const clock = session(on)
  await start($)
  const resetsAt = new Date(clock.now() + 2 * HOUR + 10 * MINUTE).toISOString()
  await $.session.measure({ context: { window: 200000, tokens: 22000, percent: 11 }, cost: { usd: 1.1 }, rateLimits: [{ kind: 'five_hour', percentUsed: 23.5, resetsAt }, { kind: 'seven_day', percentUsed: 7 }], changed: ['cost', 'context', 'rateLimits'] })
  for (const text of [/1\.10 USD/, /11%/, /23\.5%.*2 h 10 min/, /^7%/]) expect(await onPanel($, text)).toBe(true)
  await $.session.measure({ context: { window: 200000, tokens: 44000, percent: 22 }, cost: { usd: 2.25 }, rateLimits: [], changed: ['cost', 'context', 'rateLimits'] })
  for (const text of [/2\.25 USD/, /22%/]) expect(await onPanel($, text)).toBe(true)
  expect(await onPanel($, /23\.5%/)).toBe(false)
})

test('the card says what its turn cost, not the session, and how long it took', async ($, on) => {
  let usd = 5
  session(on, { usage: () => costing(usd) })
  await start($)
  await $.turn.start({ turnId: 't' })
  await onCard($, 'Tests')
  usd = 5.73
  await complete($, 112000)
  expect(await onCard($, 'Cost')).toBe(true)
  expect(await onCard($, '0.73 USD · 1 min 52 s')).toBe(true)
})

test('the numbers of a card stay its own as the conversation goes on', async ($, on) => {
  let usd = 0
  session(on, { usage: () => costing(usd) })
  await start($)
  for (const [id, cost] of [['m1', 0.1], ['m2', 0.5]] as const) {
    await $.turn.start({ turnId: 't' })
    await onCard($, 'Tests', id)
    usd = cost
    await complete($)
  }
  expect(await onCard($, /0\.10 USD/, 'm1')).toBe(true)
  expect(await onCard($, /0\.40 USD/, 'm2')).toBe(true)
})

test('the card says what changed, through the file tools and the shell, and names the files in verbose', async ($, on) => {
  session(on, { tool: (e) => ({ result: e.tool === 'Edit' ? edited('/work/a.js', 3, 1) : { stdout: '', bashEditDiff: { files: [], moreFiles: 0, changedFiles: ['/work/b.js'], changedLines: [{ added: 10, removed: 4 }] } } }) })
  await start($)
  await $.turn.start({ turnId: 't' })
  await onCard($, 'Tests')
  await $.tool.call({ tool: 'Edit', file_path: '/work/a.js', old_string: 'a', new_string: 'b', tool_use_id: 'e' })
  await $.tool.call({ tool: 'Bash', command: 'sed -i s/a/b/ b.js', tool_use_id: 'b' })
  await complete($)
  expect(await onCard($, /2 files · \+13 −5/)).toBe(true)
  expect(await onCard($, /b\.js/)).toBe(false)
  await $.command.run({ command: 'hey-mode', args: 'verbose' })
  for (const file of [/a\.js/, /b\.js/]) expect(await onCard($, file)).toBe(true)
})

test("a feature's stages add up their time, cost and tokens", async ($, on) => {
  let usd = 0
  const clock = session(on, { usage: () => costing(usd) })
  answering(on, usageOf(1000, 200))
  await start($)
  await $.turn.start({ turnId: 't' })
  for (const stage of ['planning', 'coding']) {
    await emit($, 'hey.work.stage.started stage=' + stage)
    await clock.advance(2 * MINUTE)
    usd += 0.5
    await request($)
  }
  await complete($)
  expect(await onPanel($, /2 min · 0\.50 USD · 1,200 tokens/)).toBe(true)
  expect(await onPanel($, /4 min · 1\.00 USD · 2,400 tokens/)).toBe(true)
})

test('the prompt cache is told to expire 5 minutes before, with what it would cost, and a toast', async ($, on) => {
  const toasts: string[] = []
  const clock = session(on, { toasts })
  await start($)
  await $.session.measure({ ...USAGE, promptCache: { isWarm: true, ttl: '1h', expiresAt: clock.now() + HOUR, recacheTokens: 108882 }, changed: ['promptCache'] })
  await clock.advance(54 * MINUTE)
  expect(await onPanel($, /108,882/)).toBe(false)
  expect(toasts).toEqual([])
  await clock.advance(2 * MINUTE)
  expect(await onPanel($, /108,882/)).toBe(true)
  expect(toasts).toHaveLength(1)
})

// Edge

test('what is not measured is left out, never shown as zero', async ($, on) => {
  session(on)
  await start($)
  await $.session.measure({ context: { window: 200000 }, rateLimits: [], changed: ['context'] })
  for (const text of [/USD/, /%/, /limit/i]) expect(await onPanel($, text)).toBe(false)
  await $.turn.start({ turnId: 't' })
  await onCard($, 'Tests')
  await complete($, 2000)
  expect(await onCard($, /USD/)).toBe(false)
  expect(await onCard($, '2 s')).toBe(true)
})

test('a file changed twice counts once, with the lines of both', async ($, on) => {
  session(on, { tool: () => ({ result: edited('/work/a.js', 2, 1) }) })
  await start($)
  await $.turn.start({ turnId: 't' })
  await onCard($, 'Tests')
  for (const id of ['1', '2']) await $.tool.call({ tool: 'Edit', file_path: '/work/a.js', old_string: 'a', new_string: 'b', tool_use_id: id })
  await complete($)
  expect(await onCard($, /1 file · \+4 −2/)).toBe(true)
})

test('lines that were not counted are not told', async ($, on) => {
  session(on, { tool: () => ({ result: { stdout: '', bashEditDiff: { files: [], moreFiles: 0, changedFiles: ['/work/a.bin'], changedLines: [null] } } }) })
  await start($)
  await $.turn.start({ turnId: 't' })
  await onCard($, 'Tests')
  await $.tool.call({ tool: 'Bash', command: 'x', tool_use_id: 'x' })
  await complete($)
  expect(await onCard($, '1 file')).toBe(true)
})

test('a turn that changed nothing has no row for it, whatever the one before changed', async ($, on) => {
  let result: unknown = edited('/work/a.js', 1, 0)
  session(on, { tool: () => ({ result }) })
  await start($)
  for (const id of ['m1', 'm2']) {
    await $.turn.start({ turnId: id })
    await onCard($, 'Tests', id)
    await $.tool.call({ tool: 'Edit', file_path: '/work/a.js', old_string: 'a', new_string: 'b', tool_use_id: id })
    await complete($)
    result = 'ok'
  }
  expect(await onCard($, 'Changes', 'm1')).toBe(true)
  expect(await onCard($, 'Time', 'm2')).toBe(true)
  expect(await onCard($, 'Changes', 'm2')).toBe(false)
})

test('the numbers show in default and verbose, not in focus', async ($, on) => {
  session(on, { usage: () => costing(1) })
  await start($)
  await $.turn.start({ turnId: 't' })
  await onCard($, 'Tests')
  await complete($)
  const shown: boolean[] = []
  for (const mode of ['focus', 'default', 'verbose']) {
    await $.command.run({ command: 'hey-mode', args: mode })
    shown.push(await onCard($, 'Cost'))
  }
  expect(shown).toEqual([false, true, true])
})

test("a subagent's requests count in the stage, and its end gives the card nothing", async ($, on) => {
  let usd = 0
  session(on, { usage: () => costing(usd) })
  answering(on, usageOf(500, 0))
  await start($)
  await $.turn.start({ turnId: 't' })
  await emit($, 'hey.work.stage.started stage=coding')
  await onCard($, 'Tests')
  usd = 0.2
  await request($, { agentId: 'sub' })
  await complete($, 1, { agentId: 'sub' })
  expect(await onCard($, 'Cost')).toBe(false)
  expect(await onPanel($, /0\.20 USD · 500 tokens/)).toBe(true)
})

test('work outside any stage counts for the session, and for no feature', async ($, on) => {
  let usd = 0
  session(on, { usage: () => costing(usd) })
  answering(on, usageOf(1000, 0))
  await start($)
  await $.turn.start({ turnId: 't' })
  usd = 3
  await request($)
  await emit($, 'hey.work.stage.started stage=coding')
  usd = 3.25
  await request($)
  await complete($)
  expect(await onPanel($, /0\.25 USD · 1,000 tokens/)).toBe(true)
  expect(await onPanel($, /3\.25 USD/)).toBe(true)
})

test("the next feature's numbers start over", async ($, on) => {
  let usd = 0
  session(on, { usage: () => costing(usd) })
  answering(on, usageOf(1000, 0))
  await start($)
  await $.turn.start({ turnId: 't' })
  for (const [stage, cost] of [['coding', 1], ['specifying', 1.5]] as const) {
    await emit($, 'hey.work.stage.started stage=' + stage)
    usd = cost
    await request($)
  }
  expect(await onPanel($, /0\.50 USD · 1,000 tokens/)).toBe(true)
  expect(await onPanel($, /2,000 tokens/)).toBe(false)
})

test("what a resumed session had cost isn't this turn's", async ($, on) => {
  session(on, { usage: () => costing(40) })
  await start($)
  await $.turn.start({ turnId: 't' })
  await onCard($, 'Tests')
  await complete($)
  expect(await onCard($, 'Cost')).toBe(true)
  expect(await onCard($, /40/)).toBe(false)
})

test('the cache warning goes with the next message', async ($, on) => {
  const clock = session(on)
  await start($)
  await $.session.measure({ ...USAGE, promptCache: { isWarm: true, ttl: '1h', expiresAt: clock.now() + HOUR, recacheTokens: 9000 }, changed: ['promptCache'] })
  await clock.advance(56 * MINUTE)
  expect(await onPanel($, /9,000/)).toBe(true)
  await $.prompt.submit({ text: 'hi', wait: false })
  expect(await onPanel($, /9,000/)).toBe(false)
})

test('the cache warning goes once the cache expired', async ($, on) => {
  const clock = session(on)
  await start($)
  await $.session.measure({ ...USAGE, promptCache: { isWarm: true, ttl: '1h', expiresAt: clock.now() + HOUR, recacheTokens: 9000 }, changed: ['promptCache'] })
  await clock.advance(56 * MINUTE)
  expect(await onPanel($, /9,000/)).toBe(true)
  await clock.advance(5 * MINUTE)
  expect(await onPanel($, /9,000/)).toBe(false)
})

test('a cache that only lasts 5 minutes is told a minute before', async ($, on) => {
  const toasts: string[] = []
  const clock = session(on, { toasts })
  await start($)
  await $.session.measure({ ...USAGE, promptCache: { isWarm: true, ttl: '5m', expiresAt: clock.now() + 5 * MINUTE, recacheTokens: 9000 }, changed: ['promptCache'] })
  await clock.advance(3 * MINUTE)
  expect(toasts).toEqual([])
  await clock.advance(1.5 * MINUTE)
  expect(toasts).toHaveLength(1)
})

test('the cache warning waits for Claude to stop, and gives no toast when they are off', async ($, on) => {
  const toasts: string[] = []
  let measured: Record<string, unknown> = USAGE
  const clock = session(on, { toasts, usage: () => measured, status: () => ({ ...STATUS, ui: { toasts: false, promptLine: true } }) })
  await start($)
  await $.turn.start({ turnId: 't' })
  measured = { ...USAGE, promptCache: { isWarm: true, ttl: '1h', expiresAt: clock.now() + 10 * MINUTE, recacheTokens: 9000 } }
  await $.session.measure({ ...measured, changed: ['promptCache'] })
  await clock.advance(6 * MINUTE)
  expect(await onPanel($, /9,000/)).toBe(false)
  await complete($)
  await clock.settle()
  expect(await onPanel($, /9,000/)).toBe(true)
  expect(toasts).toEqual([])
})

test("measures that can't be read leave the turn as it is", async ($, on) => {
  session(on, { usage: () => { throw new Error('no ledger') } })
  await start($)
  await $.turn.start({ turnId: 't' })
  await onCard($, 'Tests')
  await complete($, 2000)
  expect(await onCard($, '2 s')).toBe(true)
})
