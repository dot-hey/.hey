// The status panel (f006): dotHey itself while no work is under way, the
// stages while one is, never framed.
import { expect, test } from 'claude-code/testing'
import { STATUS, emit, session, site, start } from './session.ts'

const PANE = { title: 'dotHey · status', isFocused: false, bodyColumns: 40, placement: 'dock', scroll: { offset: 0, bodyRows: 20 }, view: {} }
const OVERVIEW = { ...STATUS, version: '0.1.11', next: 'Work as usual.', setup: { harnesses: ['claude'], pending: [] }, context: { rules: ['.hey/RULES.md', '.hey/SECURITY.md'], preferences: '.hey/USER.md' } }
const SETTING_UP = { ...OVERVIEW, status: 'HEY-SETUP', message: "HEY-SETUP: dotHey's setup isn't finished. Run the hey-setup skill.", next: 'Run the hey-setup skill.', setup: { harnesses: [], pending: [] } }
const LOADED = '/work/CLAUDE.md'
const MEMORY = '.hey/AI/Claude/Memory'
const MEMORY_DIR = { autoMemoryDirectory: MEMORY }

const loaded = ($, file_path) => $.classic.InstructionsLoaded({ file_path, memory_type: 'Project', load_reason: 'session_start' })
const panel = ($) => $.ui.mount(site('Pane', PANE, 'dothey-status'))
const shown = async (pane, text) => (await pane.find({ type: 'Text', text })) !== undefined

// Golden

test('with no work under way, the panel shows the version, the status, setup, context and the files in context', async ($, on) => {
  session(on, { status: () => OVERVIEW, settings: () => MEMORY_DIR })
  await start($)
  await loaded($, LOADED)
  const pane = await panel($)
  expect(await shown(pane, new RegExp(OVERVIEW.version.replace(/\./g, '\\.')))).toBe(true)
  expect(await shown(pane, OVERVIEW.status)).toBe(true)
  expect(await shown(pane, new RegExp(OVERVIEW.setup.harnesses[0]))).toBe(true)
  for (const file of [...OVERVIEW.context.rules, OVERVIEW.context.preferences]) expect(await shown(pane, file)).toBe(true)
  expect(await shown(pane, LOADED.slice('/work/'.length))).toBe(true)
  expect(await shown(pane, new RegExp(MEMORY))).toBe(true)
  expect(await shown(pane, OVERVIEW.next)).toBe(false)
})

test('while the status is not READY, the panel says the next step', async ($, on) => {
  session(on, { status: () => SETTING_UP })
  await start($)
  const pane = await panel($)
  expect(await shown(pane, SETTING_UP.status)).toBe(true)
  expect(await shown(pane, SETTING_UP.next)).toBe(true)
})

test('a piece of work under way shows its stages instead, and done brings dotHey back', async ($, on) => {
  session(on, { status: () => OVERVIEW })
  await start($)
  await emit($, 'hey.work.stage.started stage=planning')
  const working = await panel($)
  expect(await shown(working, 'Planning')).toBe(true)
  expect(await shown(working, OVERVIEW.context.rules[0])).toBe(false)
  await working.unmount()
  await emit($, 'hey.work.finished')
  const finished = await panel($)
  expect(await shown(finished, OVERVIEW.context.rules[0])).toBe(true)
})

test('neither view draws a frame', async ($, on) => {
  session(on, { status: () => OVERVIEW })
  await start($)
  const framed = async () => {
    const pane = await panel($)
    const boxes = await pane.findAll({ type: 'Box' })
    await pane.unmount()
    return boxes.some((box) => box.props.borderStyle !== undefined)
  }
  expect(await framed()).toBe(false)
  await emit($, 'hey.work.stage.started stage=coding')
  expect(await framed()).toBe(false)
})

// Edge

test("when dotHey can't say where it stands, the panel still names the files Claude Code loaded", async ($, on) => {
  session(on, { failOn: ['status:show'] })
  await start($)
  await loaded($, LOADED)
  const pane = await panel($)
  expect(await shown(pane, LOADED.slice('/work/'.length))).toBe(true)
  expect(await shown(pane, OVERVIEW.status)).toBe(false)
})

test('no auto-memory folder set, no memory line', async ($, on) => {
  session(on, { status: () => OVERVIEW })
  await start($)
  const pane = await panel($)
  expect(await shown(pane, new RegExp(MEMORY))).toBe(false)
})
