// Context: the project's context, listed and kept live (f011).
import { expect, test } from 'claude-code/testing'
import { session, start } from '../session.ts'
import { LISTING, READY, answering, onTab, shown } from './panel.ts'

// How many of a group show before "+N more".
const FIRST = 3

// Golden

test('Context lists the rules, the context files, and the records with their status', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'context')
  for (const text of [/RULES/, /SECURITY/, /PRODUCT/, /feature-5 ⏱/, /feature-4 ✓/, /d003 guarantees ✓/, /x007/, /3 🛎️/]) expect(await shown(pane, text)).toBe(true)
})

test('a long group shows its first records, and the rest open in place', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'context')
  const last = LISTING.features.at(-1).name
  expect(await shown(pane, last)).toBe(false)
  expect((await pane.find({ key: 'more:features' }))?.text).toMatch(new RegExp('\\+' + (LISTING.features.length - FIRST)))
  await pane.press({ key: 'more:features' })
  expect(await shown(pane, last)).toBe(true)
})

test("the session watches dotHey's folder", async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const answer = await $.classic.SessionStart({ source: 'startup' })
  expect(answer.watchPaths).toContain('/work/' + LISTING.dir)
})

test("a file changed in dotHey's folder redraws the list", async ($, on) => {
  let listing = LISTING
  session(on, { status: () => READY, answers: answering({ 'context:list --json': () => listing }) })
  await start($)
  expect(await tabShowsOnce($, /x008/)).toBe(false)
  listing = { ...LISTING, xrays: [...LISTING.xrays, { id: 'x008', name: 'new-talk', status: 'open', waiting: 0 }] }
  await $.classic.FileChanged({ file_path: '/work/.hey/Xrays/x008--new-talk.md', event: 'add' })
  expect(await tabShowsOnce($, /x008/)).toBe(true)
})

// Edge

test('a group with nothing in it is not drawn', async ($, on) => {
  session(on, { status: () => READY, answers: answering({ 'context:list --json': { ...LISTING, xrays: [] } }) })
  await start($)
  const pane = await onTab($, 'context')
  expect(await shown(pane, /Xrays/)).toBe(false)
})

test('a file changed elsewhere reads nothing again', async ($, on) => {
  const runs: string[][] = []
  session(on, { runs, status: () => READY, answers: answering() })
  await start($)
  const before = runs.filter((argv) => argv.includes('context:list')).length
  await $.classic.FileChanged({ file_path: '/work/src/app.js', event: 'change' })
  expect(runs.filter((argv) => argv.includes('context:list')).length).toBe(before)
})

// Adversarial

test("a record's crafted name shows as plain text on one line", async ($, on) => {
  const crafted = { id: 'd009', name: 'evil\u001b[31m\nsecond-line' + 'x'.repeat(300), status: 'accepted' }
  session(on, { status: () => READY, answers: answering({ 'context:list --json': { ...LISTING, decisions: [crafted] } }) })
  await start($)
  const pane = await onTab($, 'context')
  const row = await pane.find({ type: 'Text', text: /evil/ })
  expect(row?.text).not.toMatch(/[\u0000-\u001f\u007f]/)
  expect(row?.text.length).toBeLessThan(crafted.name.length)
})

async function tabShowsOnce($, text) {
  const pane = await onTab($, 'context')
  const isShown = await shown(pane, text)
  await pane.unmount()
  return isShown
}
