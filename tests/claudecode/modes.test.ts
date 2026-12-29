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
    expect(await shows($, 'Exploring', 'Spinner', SPINNER)).toBe(mode !== 'off')
  }
  await setMode($, 'focused')
  await emit($, 'hey.work.stage.started stage=coding')
  expect(await shows($, 'Coding', 'Spinner', SPINNER)).toBe(true)
})

test("in a task, a skill's banner lines show only in off, and the rest of the reply stays where replies like it show (f010)", async ($, on) => {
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
    expect(markdown?.props.text ?? null).toBe(['off', 'quiet'].includes(mode) ? null : 'On it.')
    expect(await shows($, NATIVE, 'AssistantMessage', begin, 'begin')).toBe(mode === 'off')
    expect(await shows($, /./, 'AssistantMessage', done, 'done')).toBe(mode === 'off')
  }
})

test('narration shows dimmed, in verbose only (f015)', async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  for (const id of ['opening', 'narration']) {
    await shows($, NATIVE, 'AssistantMessage', { text: 'Looking.', isFirstOfReply: true }, id)
    await $.tool.call({ tool: 'Read', file_path: '/work/a' })
  }
  const dimmed: boolean[] = []
  for (const mode of ['quiet', 'focused', 'verbose']) {
    await setMode($, mode)
    const message = await $.ui.mount(site('AssistantMessage', { text: 'Looking.', isFirstOfReply: true }, 'narration'))
    dimmed.push((await message.find({ type: 'Markdown' }))?.props?.dimColor === true)
    await message.unmount()
  }
  expect(dimmed).toEqual([false, false, true])
})

test('toasts and the line above the prompt turn on each on its own', async ($, on) => {
  const toasts: string[] = []
  let ui = { toasts: false, promptLine: true }
  session(on, { toasts, status: () => withUi(ui) })
  await start($)
  await emit($, 'hey.work.stage.started stage=coding')
  await $.command.run({ command: 'hey-status', args: '' })
  expect(toasts).toEqual([])
  expect(await shows($, 'READY', 'AbovePrompt', BAND)).toBe(true)
  ui = { toasts: true, promptLine: false }
  await $.prompt.submit({ text: 'hi', wait: false })
  await emit($, 'hey.work.stage.started stage=planning')
  expect(toasts).toHaveLength(1)
  expect(await shows($, 'READY', 'AbovePrompt', BAND)).toBe(false)
})

test("the line under a task's answer shows only when it's turned on", async ($, on) => {
  let ui = {}
  session(on, { status: () => withUi(ui) })
  await start($)
  const answer = 'Done.'
  const isAdded: boolean[] = []
  for (ui of [{}, { answerLine: true }]) {
    await $.prompt.submit({ text: 'hi', wait: false })
    await $.turn.start({ turnId: 't' })
    await $.tool.call({ tool: 'Read', file_path: '/work/a' })
    isAdded.push((await $.turn.complete({ turnId: 't', reason: 'answer', answer, durationMs: 1500, isAborted: false, usage: null })).text !== answer)
  }
  expect(isAdded).toEqual([false, true])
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
  expect(await setMode($, 'focused')).toContain('stays off')
  isDown = false
  await $.prompt.submit({ text: 'hi', wait: false })
  expect(await setMode($, '')).toContain('The mode is verbose.')
})

test("Claude Code's full view (ctrl+o) is left as it is", async ($, on) => {
  session(on)
  await start($)
  expect(await shows($, NATIVE, 'ToolUse', toolUse('Read', { file_path: '/work/a.js' }, { isExpanded: true }))).toBe(true)
})
