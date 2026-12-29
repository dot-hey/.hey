// How work closes: a line with no plan, a card with one, from the same facts (f014).
import { expect, test } from 'claude-code/testing'
import { NATIVE, drawn, finish, textsOf } from '../f010--claude-mod-turns/turns.ts'
import { end, play, working } from './work.ts'

const PLAN = 'Fix login: coding,verifying'

// The texts of the card placed, once the turn ends.
async function card($, places) {
  await end($)
  expect(places).toHaveLength(1)
  return textsOf(await drawn($, 'Placed', { plugin: 'dothey', id: places[0].id }, 'placed'))
}

// Golden

test('the line tells the changes and that the tests passed', async ($, on) => {
  await working($, on)
  await play($, 'code', 'run')
  const { text } = await end($)
  expect(text).toMatch(/1 file · \+1 −1 · Tests passed/)
})

test('planned work closes with one card, titled by its plan', async ($, on) => {
  const places: any[] = []
  await working($, on, { places })
  await play($, PLAN, 'code', 'run', 'finish')
  expect(await card($, places)).toContain('Fix login')
})

test("the finish's title wins over the plan's", async ($, on) => {
  const places: any[] = []
  await working($, on, { places })
  await play($, PLAN, 'code')
  await finish($, 'title="Login fixed"')
  expect(await card($, places)).toContain('Login fixed')
})

// Edge

test('a change after the last run makes the tests not run', async ($, on) => {
  await working($, on)
  await play($, 'code', 'run', 'code')
  expect((await end($)).text).toMatch(/Tests not run/)
})

test('work that changed no code says nothing of tests', async ($, on) => {
  await working($, on)
  await play($, 'docs')
  expect((await end($)).text).not.toMatch(/Tests/)
})

test('a failed run shows as failed', async ($, on) => {
  const { red } = await working($, on)
  red.is = true
  await play($, 'code', 'run')
  expect((await end($)).text).toMatch(/Tests failed/)
})

test("a subagent's files count in the result", async ($, on) => {
  await working($, on)
  await play($, 'code', 'subagentCode')
  expect((await end($)).text).toMatch(/2 files/)
})

test('a finish with no plan and no procedure closes nothing', async ($, on) => {
  const places: any[] = []
  await working($, on, { places })
  await play($, 'code', 'finish')
  await end($)
  expect(places).toEqual([])
})

test("other work planned leaves the first's changes out of its card", async ($, on) => {
  const places: any[] = []
  await working($, on, { places })
  await play($, PLAN, 'code', 'Add export: documenting', 'finish')
  expect((await card($, places)).join(' ')).not.toMatch(/1 file/)
})
