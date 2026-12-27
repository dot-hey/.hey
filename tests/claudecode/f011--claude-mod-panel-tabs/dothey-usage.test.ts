// dotHey's usage: what the session spends, to decide by (f011).
import { expect, test } from 'claude-code/testing'
import { COMPOSE, USAGE, emit, session, start } from '../session.ts'
import { READY, answering, tabShows } from './panel.ts'

const MINUTE = 60000
const MODEL = 'claude-opus-test'
// A request whose input was read from the cache for 9 tokens in 10.
const CACHED = { input_tokens: 50, output_tokens: 10, cache_read_input_tokens: 900, cache_creation_input_tokens: 50, model: MODEL }
const HOUR = 60 * MINUTE
const measured = (clock, usd: number, percent: number, limit: number) => ({ ...USAGE, cost: { usd }, context: { window: 200000, tokens: percent * 2000, percent }, rateLimits: [{ kind: 'five_hour', percentUsed: limit, resetsAt: new Date(clock.now() + 3 * HOUR).toISOString() }], changed: ['cost', 'context', 'rateLimits'] })

// Golden

test('dotHey shows the cost, the context and the limits as bars with their percent', async ($, on) => {
  const clock = session(on, { status: () => READY, answers: answering() })
  await start($)
  await $.session.measure(measured(clock, 1.1, 11, 23))
  for (const text of [/1\.10 USD/, /11%/, /23%/, /━|█/]) expect(await tabShows($, 'dothey', text)).toBe(true)
})

test('dotHey shows the spend per hour and when the limit runs out at this pace', async ($, on) => {
  const clock = session(on, { status: () => READY, answers: answering() })
  await start($)
  await $.session.measure(measured(clock, 1, 10, 20))
  await clock.advance(30 * MINUTE)
  await $.session.measure(measured(clock, 2, 12, 40))
  expect(await tabShows($, 'dothey', /2\.00 USD\/h/)).toBe(true)
  expect(await tabShows($, 'dothey', /1 h 30 min/)).toBe(true)
})

test('dotHey shows the cost of each stage and the biggest one', async ($, on) => {
  const clock = session(on, { status: () => READY, answers: answering() })
  await start($)
  await $.session.measure(measured(clock, 1, 10, 10))
  await emit($, 'hey.work.stage.started stage=planning')
  await $.session.measure(measured(clock, 2.5, 10, 10))
  await emit($, 'hey.work.stage.started stage=coding')
  await $.session.measure(measured(clock, 3, 10, 10))
  expect(await tabShows($, 'dothey', /Planning/)).toBe(true)
  expect(await tabShows($, 'dothey', /Biggest.*Planning|Planning.*biggest/i)).toBe(true)
})

test('dotHey shows the share of input read from the cache', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  on('turn.step', async function* ($, e) {
    yield { kind: 'text', index: 0, text: 'a' }
    return { turnId: e.turnId, index: e.index, answer: 'a', toolUses: [], stopReason: 'end_turn', usage: CACHED }
  })
  await start($)
  for await (const _ of $.turn.step({ turnId: 't', index: 0, model: MODEL, messageCount: 1 })) continue
  expect(await tabShows($, 'dothey', /90%/)).toBe(true)
})

test('dotHey shows the model in use', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  on('prompt.compose', ($, e) => ({ sections: [] }))
  await start($)
  await $.prompt.compose({ ...COMPOSE, model: MODEL, promptModel: MODEL })
  expect(await tabShows($, 'dothey', new RegExp(MODEL))).toBe(true)
})

test('a context past its threshold says to compact', async ($, on) => {
  const clock = session(on, { status: () => READY, answers: answering() })
  await start($)
  await $.session.measure(measured(clock, 1, 85, 10))
  expect(await tabShows($, 'dothey', /compact/i)).toBe(true)
})

// Edge

test('with one measure, nothing is forecast', async ($, on) => {
  const clock = session(on, { status: () => READY, answers: answering() })
  await start($)
  await $.session.measure(measured(clock, 1, 10, 20))
  expect(await tabShows($, 'dothey', /USD\/h/)).toBe(false)
  expect(await tabShows($, 'dothey', /at this pace/i)).toBe(false)
})

test('a limit that lasts past its reset is not forecast to run out', async ($, on) => {
  const clock = session(on, { status: () => READY, answers: answering() })
  await start($)
  await $.session.measure(measured(clock, 1, 10, 20))
  await clock.advance(30 * MINUTE)
  await $.session.measure(measured(clock, 1, 10, 21))
  expect(await tabShows($, 'dothey', /at this pace/i)).toBe(false)
})

test('a context under its threshold gives no advice', async ($, on) => {
  const clock = session(on, { status: () => READY, answers: answering() })
  await start($)
  await $.session.measure(measured(clock, 1, 40, 10))
  expect(await tabShows($, 'dothey', /compact/i)).toBe(false)
})
