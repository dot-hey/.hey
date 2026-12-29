// When work starts, goes on and ends: chat stays chat, work with no plan ends
// with its turn, and planned work goes on until its finish (f014).
import { expect, test } from 'claude-code/testing'
import { inDefault, session, start } from '../session.ts'
import { PANE_ID, READY, answering, onTab, shown } from '../f011--claude-mod-panel-tabs/panel.ts'
import { finish, holds, append, reply } from '../f010--claude-mod-turns/turns.ts'
import { end, play, working } from './work.ts'

const PLAN = 'Fix login: writing-tests,coding,verifying'
const next = async ($, turnId = 't2') => {
  await end($)
  await $.turn.start({ turnId })
}

// Golden

test('a turn with no call is a chat while planned work is open', async ($, on) => {
  await working($, on)
  await play($, PLAN, 'code')
  await next($)
  expect((await end($, 'Because of the cookie.', 't2')).text).toBe('Because of the cookie.')
})

test('planned work goes on with the next call', async ($, on) => {
  const { work } = await working($, on)
  await play($, PLAN, 'test')
  await next($)
  await play($, 'code')
  expect(work()).toMatchObject({ title: 'Fix login', current: 'coding', reached: ['writing-tests', 'coding'] })
})

test('work with no plan starts from nothing in the next turn', async ($, on) => {
  const { work } = await working($, on)
  await play($, 'test', 'code')
  await next($)
  await play($, 'read')
  expect(work().reached).toEqual(['exploring'])
})

test('planned work opens the panel', async ($, on) => {
  const opens: any[] = []
  await working($, on, { opens, status: () => READY })
  await play($, PLAN)
  expect(opens).toMatchObject([{ id: PANE_ID }])
})

test('work with no plan opens no panel and gives no toast', async ($, on) => {
  const opens: any[] = []
  const toasts: string[] = []
  await working($, on, { opens, toasts, status: () => READY })
  await play($, 'read', 'test', 'code', 'run')
  expect([opens, toasts]).toEqual([[], []])
})

test("planned work's title shows on Task", async ($, on) => {
  await working($, on, { status: () => READY, answers: answering() })
  await play($, PLAN)
  expect(await shown(await onTab($, 'task'), 'Fix login')).toBe(true)
})

// Edge

test('work with no plan is kept on Task once its turn ends', async ($, on) => {
  await working($, on, { status: () => READY, answers: answering() })
  await play($, 'code')
  await end($)
  expect(await shown(await onTab($, 'task'), /1 file/)).toBe(true)
})

test("a skill's closing banner doesn't finish the plan it runs in", async ($, on) => {
  const places: unknown[] = []
  const { work } = await working($, on, { places })
  await play($, 'Add login: specifying,coding', 'hey-document-feature')
  await append($, 'm1', '🧮🧮🧮 BEGIN DOCUMENTING FEATURE')
  await append($, 'm2', '✅✅✅ DONE DOCUMENTING FEATURE')
  await end($)
  expect(places).toEqual([])
  expect(work().current).toBe('specifying')
})

test('a reply of banners alone stays hidden in a turn with no call', async ($, on) => {
  await working($, on)
  await inDefault($)
  await play($, 'hey-document-feature')
  await next($)
  const banner = '🧮🧮🧮 BEGIN DOCUMENTING FEATURE'
  expect(await holds($, 'AssistantMessage', reply(banner), /BEGIN/, 'm9')).toBe(false)
})

test('a reload keeps the plan', async ($, on) => {
  const stages = { owner: 'plan', title: 'Fix login', planned: ['coding', 'verifying'], current: 'coding', reached: ['coding'] }
  session(on, { status: () => READY, answers: answering(), saved: { mode: 'verbose', stages, process: true, isPaneOpen: true, tab: 'task' } })
  await start($)
  expect(await shown(await onTab($, 'task'), 'Fix login')).toBe(true)
})

// Adversarial

test('a state saved out of shape is left aside', async ($, on) => {
  session(on, { status: () => READY, answers: answering(), saved: { mode: 'verbose', stages: { owner: 'x', title: 9, planned: 'coding', current: 'coding', reached: ['coding'] }, process: true, isPaneOpen: true, tab: 'task' } })
  await start($)
  expect(await shown(await onTab($, 'task'), /Coding/)).toBe(false)
})

test('a crafted title shows as plain text on one line', async ($, on) => {
  await working($, on, { status: () => READY, answers: answering() })
  await play($, 'Fix \u001b[31mlogin\u001b[0m: coding')
  expect(await shown(await onTab($, 'task'), 'Fix login')).toBe(true)
})
