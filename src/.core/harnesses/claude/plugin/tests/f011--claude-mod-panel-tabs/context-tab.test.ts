// Context: the project's context, listed and kept live (f011).
import { expect, test } from 'claude-code/testing'
import { session, start } from '../session.ts'
import { LISTING, READY, answering, onTab, shown } from './panel.ts'

// How many of a group show before "+N more".
const FIRST = 3
const nameOf = (file) => file.name.replace(/\.md$/, '')
const withListing = (more) => answering({ 'context:list --json': { ...LISTING, ...more } })

// Golden

test('Context lists the project files, decisions, notes, xrays and reports, each group with its count', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'context')
  const titles = [['Project', LISTING.files], ['Decisions', LISTING.decisions], ['Notes', LISTING.notes], ['Xrays', LISTING.xrays], ['Reports', LISTING.reports]]
  for (const [title, rows] of titles) expect(await shown(pane, new RegExp('─ ' + title + ' ' + rows.length + ' '))).toBe(true)
  for (const text of [nameOf(LISTING.files[0]), /d003 guarantees ✓/, /n005 note-5/, /x007 status-panel 3 🛎️/, /report001-audit/]) expect(await shown(pane, text)).toBe(true)
})

test('instructions and work are not listed in Context', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'context')
  for (const text of [/AGENTS/, /RULES/, /─ Features/, /─ Tasks/, /─ Skills/]) expect(await shown(pane, text)).toBe(false)
})

test('a long group shows its first records, and the rest open in place', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'context')
  const last = LISTING.notes.at(-1).name
  expect(await shown(pane, last)).toBe(false)
  expect((await pane.find({ key: 'more:notes' }))?.text).toMatch(new RegExp('\\+' + (LISTING.notes.length - FIRST)))
  await pane.press({ key: 'more:notes' })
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
  session(on, { status: () => READY, answers: withListing({ xrays: [], reports: [] }) })
  await start($)
  const pane = await onTab($, 'context')
  for (const title of [/─ Xrays/, /─ Reports/]) expect(await shown(pane, title)).toBe(false)
})

test('a listing from before, with no notes or reports, still draws the rest', async ($, on) => {
  const { notes, reports, ...older } = LISTING
  session(on, { status: () => READY, answers: answering({ 'context:list --json': older }) })
  await start($)
  const pane = await onTab($, 'context')
  expect(await shown(pane, /─ Decisions/)).toBe(true)
  expect(await shown(pane, /─ Notes/)).toBe(false)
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
  session(on, { status: () => READY, answers: withListing({ decisions: [crafted] }) })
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
