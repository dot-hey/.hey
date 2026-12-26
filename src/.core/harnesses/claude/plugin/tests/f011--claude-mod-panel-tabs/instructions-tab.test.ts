// Instructions: the files that instruct agents, in one list (f011).
import { expect, test } from 'claude-code/testing'
import { session, start } from '../session.ts'
import { LISTING, READY, answering, onTab, shown } from './panel.ts'

// How many of a group show before "+N more".
const FIRST = 3
const nameOf = (file) => file.name.replace(/\.md$/, '')
const withListing = (more) => answering({ 'context:list --json': { ...LISTING, ...more } })

// Golden

test('Instructions lists every instruction file in one group, with its count', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'instructions')
  expect(await shown(pane, new RegExp('─ Instructions ' + LISTING.instructions.length + ' '))).toBe(true)
  for (const file of LISTING.instructions.slice(0, FIRST)) expect(await shown(pane, nameOf(file))).toBe(true)
  for (const title of [/─ Rules/, /─ Preferences/]) expect(await shown(pane, title)).toBe(false)
})

test('a long list shows its first files, and the rest open in place', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'instructions')
  const last = nameOf(LISTING.instructions.at(-1))
  expect(await shown(pane, last)).toBe(false)
  await pane.press({ key: 'more:instructions' })
  expect(await shown(pane, last)).toBe(true)
})

test('context files are not listed as instructions', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'instructions')
  await pane.press({ key: 'more:instructions' })
  for (const file of LISTING.files) expect(await shown(pane, nameOf(file))).toBe(false)
})

// Edge

test('with no instruction file, the group is not drawn', async ($, on) => {
  session(on, { status: () => READY, answers: withListing({ instructions: [] }) })
  await start($)
  const pane = await onTab($, 'instructions')
  expect(await shown(pane, /─ Instructions/)).toBe(false)
})

test('a listing that cannot be read says so', async ($, on) => {
  session(on, { status: () => READY, answers: answering(), failOn: ['context:list'] })
  await start($)
  const pane = await onTab($, 'instructions')
  expect(await shown(pane, /couldn't be read/)).toBe(true)
})

// Adversarial

test("an instruction file's crafted name shows as plain text on one line", async ($, on) => {
  const crafted = { path: '.hey/X.md', name: 'evil\u001b[31m\nsecond-line' + 'x'.repeat(300) + '.md' }
  session(on, { status: () => READY, answers: withListing({ instructions: [crafted] }) })
  await start($)
  const pane = await onTab($, 'instructions')
  const row = await pane.find({ type: 'Text', text: /evil/ })
  expect(row?.text).not.toMatch(/[\u0000-\u001f\u007f]/)
  expect(row?.text.length).toBeLessThan(crafted.name.length)
})
