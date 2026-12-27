// Project: the project's instructions, context and work, in sorted lists (f011).
import { expect, test } from 'claude-code/testing'
import { session, start } from '../session.ts'
import { LISTING, READY, answering, onTab, shown } from './panel.ts'

// How many of a group show before "+N more".
const FIRST = 3
const withListing = (more) => answering({ 'context:list --json': { ...LISTING, ...more } })
const sorted = (texts: string[]) => [...texts].sort((a, b) => a.localeCompare(b))
// The groups' titles, each with its count, as the tab draws them.
const titlesIn = async (pane) => (await pane.findAll({ type: 'Text' })).map((node) => String(node.text)).filter((text) => /^─ [A-Z]\w* \d+ /.test(text)).map((text) => text.split(' ')[1])

async function tabShowsOnce($, text) {
  const pane = await onTab($, 'project')
  const isShown = await shown(pane, text)
  await pane.unmount()
  return isShown
}

// Golden

test("Project opens with the project's name in bold and its description under it", async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'project')
  const texts = (await pane.findAll({ type: 'Text' })).map((node) => String(node.text))
  const name = await pane.find({ type: 'Text', text: LISTING.project.name })
  expect(name?.props.weight).toBe('bold')
  expect(texts.indexOf(LISTING.project.description)).toBeGreaterThan(texts.indexOf(LISTING.project.name))
  expect(texts.indexOf(LISTING.project.description)).toBeLessThan(texts.findIndex((text) => text.startsWith('─ Context')))
  for (const label of [/^Name/, /^About/, /─ Overview/]) expect(await shown(pane, label)).toBe(false)
})

test('Project shows Context first, the records in alphabetical order, then agents and skills last', async ($, on) => {
  session(on, { status: () => READY, answers: withListing({ agents: ['reviewer'] }) })
  await start($)
  const pane = await onTab($, 'project')
  const titles = await titlesIn(pane)
  expect(titles).toEqual(['Context', 'Decisions', 'Features', 'Notes', 'Reports', 'Tasks', 'Xrays', 'Agents', 'Skills'])
})

test('Context holds the instructions and the context files, in one alphabetical list', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'project')
  await pane.press({ key: 'more:context' })
  const expected = [...LISTING.instructions, ...LISTING.files].map((file) => file.path).sort((a, b) => a.localeCompare(b))
  const rows = (await pane.findAll({ type: 'Text' })).map((node) => String(node.text)).filter((text) => expected.includes(text))
  expect(rows).toEqual(expected)
  expect(await shown(pane, new RegExp('─ Context ' + expected.length + ' '))).toBe(true)
  expect(await shown(pane, /─ Instructions/)).toBe(false)
})

test("each group's title carries its count", async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'project')
  const counts = [['Features', LISTING.features], ['Tasks', LISTING.tasks], ['Skills', LISTING.skills]]
  for (const [title, rows] of counts) expect(await shown(pane, new RegExp('─ ' + title + ' ' + rows.length + ' '))).toBe(true)
})

test('files and records show as their path, with its extension, and their mark', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'project')
  const built = sorted(LISTING.features.map((record) => record.path))[0]
  const task = sorted(LISTING.tasks.map((one) => one.path))[0]
  const rows = [sorted([...LISTING.instructions, ...LISTING.files].map((file) => file.path))[0], LISTING.decisions[0].path + ' ✓', built, task, LISTING.xrays[0].path + ' ' + LISTING.xrays[0].waiting + ' 🛎️', LISTING.reports[0].path]
  for (const text of rows) expect(await shown(pane, new RegExp(text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')))).toBe(true)
  expect(await shown(pane, /\[doing\]|\[todo\]/)).toBe(true)
})

test("a group's rows are in alphabetical order, the first few shown and the rest in place", async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'project')
  const expected = sorted(LISTING.notes.map((note) => note.path))
  const shownRows = async () => (await pane.findAll({ type: 'Text' })).map((node) => String(node.text)).filter((text) => text.startsWith('.hey/Notes/'))
  expect(await shownRows()).toEqual(expected.slice(0, FIRST))
  expect((await pane.find({ key: 'more:notes' }))?.text).toMatch(new RegExp('\\+' + (expected.length - FIRST)))
  await pane.press({ key: 'more:notes' })
  expect(await shownRows()).toEqual(expected)
})

test("the session watches dotHey's folder", async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const answer = await $.classic.SessionStart({ source: 'startup' })
  expect(answer.watchPaths).toContain('/work/' + LISTING.dir)
})

test("a file changed in dotHey's folder redraws the lists", async ($, on) => {
  const added = { id: 'x008', name: 'new-talk', path: '.hey/Xrays/x008--new-talk.md', status: 'open', waiting: 0 }
  let listing = LISTING
  session(on, { status: () => READY, answers: answering({ 'context:list --json': () => listing }) })
  await start($)
  expect(await tabShowsOnce($, /x008/)).toBe(false)
  listing = { ...LISTING, xrays: [...LISTING.xrays, added] }
  await $.classic.FileChanged({ file_path: '/work/' + added.path, event: 'add' })
  expect(await tabShowsOnce($, /x008/)).toBe(true)
})

// Edge

test('with no name, only the description shows, and with neither the groups start the tab', async ($, on) => {
  session(on, { status: () => READY, answers: withListing({ project: { name: null, description: LISTING.project.description } }) })
  await start($)
  const pane = await onTab($, 'project')
  expect(await shown(pane, LISTING.project.description)).toBe(true)
  expect((await pane.findAll({ type: 'Text' })).some((node) => node.props.weight === 'bold' && !String(node.text).startsWith(' '))).toBe(false)
})

test('a listing with no project draws the groups first', async ($, on) => {
  const { project, ...older } = LISTING
  session(on, { status: () => READY, answers: answering({ 'context:list --json': older }) })
  await start($)
  const pane = await onTab($, 'project')
  const texts = (await pane.findAll({ type: 'Text' })).map((node) => String(node.text)).filter((text) => text.trim())
  expect(texts.findIndex((text) => text.startsWith('─ Context'))).toBe(texts.findIndex((text) => !/^ (Task|Project|dotHey) $/.test(text) && !/^─+$/.test(text)))
})

test('a name or description that is not text is not drawn', async ($, on) => {
  session(on, { status: () => READY, answers: withListing({ project: { name: 42, description: { evil: true } } }) })
  await start($)
  const pane = await onTab($, 'project')
  for (const text of [/^42$/, /evil/, /object/]) expect(await shown(pane, text)).toBe(false)
})

test('a group with nothing in it is not drawn', async ($, on) => {
  session(on, { status: () => READY, answers: withListing({ agents: [], xrays: [], tasks: null }) })
  await start($)
  const titles = await titlesIn(await onTab($, 'project'))
  for (const title of ['Agents', 'Xrays', 'Tasks']) expect(titles).not.toContain(title)
  expect(titles).toContain('Features')
})

test('a listing that cannot be read says so', async ($, on) => {
  session(on, { status: () => READY, answers: answering(), failOn: ['context:list'] })
  await start($)
  const pane = await onTab($, 'project')
  expect(await shown(pane, /couldn't be read/)).toBe(true)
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

test("a record's crafted path shows as plain text on one line", async ($, on) => {
  const crafted = { id: 'd009', name: 'evil', path: '.hey/Decisions/evil\u001b[31m\nsecond-line' + 'x'.repeat(300) + '.md', status: 'accepted' }
  session(on, { status: () => READY, answers: withListing({ decisions: [crafted] }) })
  await start($)
  const pane = await onTab($, 'project')
  const row = await pane.find({ type: 'Text', text: /evil/ })
  expect(row?.text).not.toMatch(/[\u0000-\u001f\u007f]/)
  expect(row?.text.length).toBeLessThan(crafted.path.length)
})

test("a crafted name and description show as plain text, the name on one line", async ($, on) => {
  const name = 'evil\u001b[31m\nname' + 'x'.repeat(300)
  const description = 'bad\u0007\ntext' + 'y'.repeat(900)
  session(on, { status: () => READY, answers: withListing({ project: { name, description } }) })
  await start($)
  const pane = await onTab($, 'project')
  const shownName = await pane.find({ type: 'Text', text: /evil/ })
  const shownDescription = await pane.find({ type: 'Text', text: /bad/ })
  for (const row of [shownName, shownDescription]) expect(row?.text).not.toMatch(/[\u0000-\u001f\u007f]/)
  expect(shownName?.text.length).toBeLessThan(name.length)
  expect(shownDescription?.text.length).toBeLessThan(description.length)
})
