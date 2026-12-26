// Work: what guides the work, its features, tasks, skills and agents (f011).
import { expect, test } from 'claude-code/testing'
import { session, start } from '../session.ts'
import { LISTING, READY, answering, onTab, shown } from './panel.ts'

// How many of a group show before "+N more".
const FIRST = 3
const withListing = (more) => answering({ 'context:list --json': { ...LISTING, ...more } })

// Golden

test('Work lists the features with their stage, the tasks with their status, and the skills, each group with its count', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'work')
  const titles = [['Features', LISTING.features], ['Tasks', LISTING.tasks], ['Skills', LISTING.skills]]
  for (const [title, rows] of titles) expect(await shown(pane, new RegExp('─ ' + title + ' ' + rows.length + ' '))).toBe(true)
  const task = LISTING.tasks[0]
  for (const text of [/feature-5 ⏱/, /feature-4 ✓/, new RegExp(task.id + ' ' + task.title + ' \\[' + task.status + '\\]'), LISTING.skills[0]]) expect(await shown(pane, text)).toBe(true)
})

test('agents are listed by name when dotHey links any', async ($, on) => {
  const agents = ['reviewer']
  session(on, { status: () => READY, answers: withListing({ agents }) })
  await start($)
  const pane = await onTab($, 'work')
  expect(await shown(pane, new RegExp('─ Agents ' + agents.length + ' '))).toBe(true)
  expect(await shown(pane, agents[0])).toBe(true)
})

test('a long group shows its first rows, and the rest open in place', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'work')
  const last = LISTING.skills.at(-1)
  expect(await shown(pane, last)).toBe(false)
  expect((await pane.find({ key: 'more:skills' }))?.text).toMatch(new RegExp('\\+' + (LISTING.skills.length - FIRST)))
  await pane.press({ key: 'more:skills' })
  expect(await shown(pane, last)).toBe(true)
})

test('context records are not listed in Work', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'work')
  for (const text of [/─ Decisions/, /─ Notes/, /PRODUCT/, /AGENTS/]) expect(await shown(pane, text)).toBe(false)
})

// Edge

test('with no agent linked, the Agents group is not drawn', async ($, on) => {
  session(on, { status: () => READY, answers: withListing({ agents: [] }) })
  await start($)
  const pane = await onTab($, 'work')
  expect(await shown(pane, /─ Agents/)).toBe(false)
})

test('tasks kept in another service are not drawn, never as empty', async ($, on) => {
  session(on, { status: () => READY, answers: withListing({ tasks: null }) })
  await start($)
  const pane = await onTab($, 'work')
  expect(await shown(pane, /─ Tasks/)).toBe(false)
  expect(await shown(pane, /─ Features/)).toBe(true)
})

// Adversarial

test("a task's crafted title shows as plain text on one line", async ($, on) => {
  const crafted = { id: 't009', title: 'evil\u001b[31m\nsecond-line' + 'x'.repeat(300), status: 'doing' }
  session(on, { status: () => READY, answers: withListing({ tasks: [crafted] }) })
  await start($)
  const pane = await onTab($, 'work')
  const row = await pane.find({ type: 'Text', text: /evil/ })
  expect(row?.text).not.toMatch(/[\u0000-\u001f\u007f]/)
  expect(row?.text.length).toBeLessThan(crafted.title.length)
})
