import { expect, test } from 'claude-code/testing'
import { MODES } from '../hooks/lib/modes.js'
import { STATUS, emit, session, site, start, toolUse } from './session.ts'

const NATIVE = /drawn by Claude Code/
const SPINNER = { word: 'Thinking', message: null, suffix: '…', mode: 'thinking' }
const BAND = { hasSurvey: false, isWorking: true, maxRows: 3, bodyColumns: 120 }
const setMode = async ($, args) => (await $.command.run({ command: 'hey-mode', args })).text
const withUi = (ui) => ({ ...STATUS, ui })
// Whether <text> shows in what <component> draws.
const shows = async ($, text, component, props, id = 'id-1') => {
  const drawn = await $.ui.mount(site(component, props, id))
  const isShown = (await drawn.find({ type: 'Text', text })) !== undefined
  await drawn.unmount()
  return isShown
}

// Golden

test('/hey-mode sets each mode by name; with no argument it says the current one', async ($, on) => {
  session(on)
  await start($)
  expect(await setMode($, '')).toMatch(/^The mode is verbose\./)
  for (const mode of MODES) {
    expect(await setMode($, mode)).toContain('Mode ' + mode)
    expect(await setMode($, '')).toContain('The mode is ' + mode + '.')
  }
})

test("Claude Code's own rows show only in off", async ($, on) => {
  session(on)
  await start($)
  for (const mode of MODES) {
    await setMode($, mode)
    expect(await shows($, NATIVE, 'ToolUse', toolUse('Read', { file_path: '/work/a.js' }))).toBe(mode === 'off')
    expect(await shows($, NATIVE, 'ToolResult', { tool: 'Read', output: 'x', isErrored: false })).toBe(mode === 'off')
  }
})

test("in a task, the current step stands in for Claude Code's spinner, except in off", async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  await $.tool.call({ tool: 'Read', file_path: '/work/a', tool_use_id: 'r' })
  for (const mode of MODES) {
    await setMode($, mode)
    expect(await shows($, NATIVE, 'Spinner', SPINNER)).toBe(mode === 'off')
    expect(await shows($, 'Working', 'Spinner', SPINNER)).toBe(mode !== 'off')
  }
  await setMode($, 'default')
  await emit($, 'hey.work.stage.started stage=coding')
  expect(await shows($, 'Coding', 'Spinner', SPINNER)).toBe(true)
})

test("in a task, a skill's banner lines show only in off, and the rest of the reply stays (f010)", async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  await $.tool.call({ tool: 'Skill', skill: 'hey-create-task', tool_use_id: 's' })
  const begin = { text: 'On it.\n📌📌📌 BEGIN CREATING TASK', isFirstOfReply: true }
  const done = { text: '✅✅✅ DONE CREATING TASK', isFirstOfReply: true }
  for (const mode of MODES) {
    await setMode($, mode)
    const drawn = await $.ui.mount(site('AssistantMessage', begin, 'begin'))
    const markdown = await drawn.find({ type: 'Markdown' })
    await drawn.unmount()
    expect(markdown?.props.text ?? null).toBe(mode === 'off' ? null : 'On it.')
    expect(await shows($, NATIVE, 'AssistantMessage', begin, 'begin')).toBe(mode === 'off')
    expect(await shows($, /./, 'AssistantMessage', done, 'done')).toBe(mode === 'off')
  }
})

test('narration shows in verbose, dim, and not in focus or default', async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  for (const id of ['opening', 'narration']) {
    await shows($, NATIVE, 'AssistantMessage', { text: 'Looking.', isFirstOfReply: true }, id)
    await $.tool.call({ tool: 'Read', file_path: '/work/a' })
  }
  for (const mode of ['focus', 'default', 'verbose']) {
    await setMode($, mode)
    const message = await $.ui.mount(site('AssistantMessage', { text: 'Looking.', isFirstOfReply: true }, 'narration'))
    const text = await message.find({ type: 'Markdown' })
    if (mode === 'verbose') expect(text).toMatchObject({ props: { dimColor: true } })
    else expect(text).toBeUndefined()
    await message.unmount()
  }
})

test('toasts and the line above the prompt turn on each on its own', async ($, on) => {
  const toasts: string[] = []
  let ui = { toasts: false, promptLine: true }
  session(on, { toasts, status: () => withUi(ui) })
  await start($)
  await $.command.run({ command: 'hey-status', args: '' })
  await emit($, 'hey.work.stage.started stage=coding')
  expect(toasts).toEqual([])
  expect(await shows($, 'READY', 'AbovePrompt', BAND)).toBe(true)
  ui = { toasts: true, promptLine: false }
  await $.prompt.submit({ text: 'hi', wait: false })
  await emit($, 'hey.work.stage.started stage=planning')
  expect(toasts).toHaveLength(1)
  expect(await shows($, 'READY', 'AbovePrompt', BAND)).toBe(false)
})

// Edge

test('a wrong mode says which ones exist and changes nothing', async ($, on) => {
  session(on)
  await start($)
  const answer = await setMode($, 'loud')
  for (const mode of MODES) expect(answer).toContain(mode)
  expect(await setMode($, '')).toContain('The mode is verbose.')
})

test('a status with no ui settings shows neither, and the panel still opens', async ($, on) => {
  const toasts: string[] = []
  const opens: unknown[] = []
  session(on, { toasts, opens, status: () => withUi(undefined) })
  await start($)
  await emit($, 'hey.work.stage.started stage=coding')
  expect(toasts).toEqual([])
  expect(await shows($, 'READY', 'AbovePrompt', BAND)).toBe(false)
  await $.command.run({ command: 'hey-status', args: '' })
  expect(opens).toHaveLength(1)
})

test("declarations that couldn't be read at the start are read with a later message", async ($, on) => {
  let isDown = true
  session(on, { fail: () => isDown })
  await start($)
  await $.prompt.submit({ text: 'hi', wait: false })
  expect(await setMode($, 'focus')).toContain('stays off')
  isDown = false
  await $.prompt.submit({ text: 'hi', wait: false })
  expect(await setMode($, '')).toContain('The mode is verbose.')
})

test("Claude Code's full view (ctrl+o) is left as it is", async ($, on) => {
  session(on)
  await start($)
  expect(await shows($, NATIVE, 'ToolUse', toolUse('Read', { file_path: '/work/a.js' }, { isExpanded: true }))).toBe(true)
})
