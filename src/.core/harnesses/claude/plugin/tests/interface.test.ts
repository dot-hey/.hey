import { expect, test } from 'claude-code/testing'
import { CARD, PANEL, ROLES } from '../hooks/lib/theme.js'
import { STATUS, emit, inDefault, working, session, site, start, toolUse } from './session.ts'

const PANE = { title: 'dotHey · status', isFocused: false, bodyColumns: 40, placement: 'dock', scroll: { offset: 0, bodyRows: 20 }, view: {} }
const BAND = { hasSurvey: false, isWorking: true, maxRows: 3, bodyColumns: 120 }
const NATIVE = 'drawn by Claude Code'
const shows = async ($, id, text) => {
  const message = await $.ui.mount(site('AssistantMessage', { text, isFirstOfReply: true }, id))
  const isShown = (await message.find({ type: 'Text', text: NATIVE })) !== undefined
  await message.unmount()
  return isShown
}

// Golden

test('the status panel opens with the session, and verbose is the mode', async ($, on) => {
  const opens: any[] = []
  session(on, { opens })
  await start($)
  expect(opens).toMatchObject([{ id: 'dothey-status' }])
  expect((await $.command.run({ command: 'hey-mode', args: '' })).text).toMatch(/^The mode is verbose\./)
})

test('a step says it runs, then that it is done or failed', async ($, on) => {
  session(on)
  await start($)
  const icons = async (id, extra) => {
    const row = await $.ui.mount(site('ToolUse', toolUse('Read', { file_path: '/work/' + id }, extra), id))
    const shown = { done: (await row.find({ type: 'Text', text: '✓' })) !== undefined, failed: (await row.find({ type: 'Text', text: '✗' })) !== undefined }
    await row.unmount()
    return shown
  }
  expect(await icons('a', { isRunning: true, output: undefined })).toEqual({ done: false, failed: false })
  expect(await icons('b', {})).toEqual({ done: true, failed: false })
  expect(await icons('c', { isErrored: true, output: 'no' })).toEqual({ done: false, failed: true })
})

test("a step stands in for Claude Code's own rows; their results and progress are hidden", async ($, on) => {
  session(on)
  await start($)
  for (const component of ['ToolUse', 'ToolResult', 'ToolGroup', 'ToolProgress']) {
    const props = component === 'ToolUse' ? toolUse('Read', { file_path: '/work/src/a.js' }) : component === 'ToolGroup' ? { calls: [{ tool: 'Read', input: { file_path: '/work/src/a.js' }, output: 'x' }], isActive: false, isExpanded: false } : { tool: 'Read', output: 'x', isErrored: false, kind: 'background_hint', hint: '', word: '', message: null }
    const hasStep = component === 'ToolUse' || component === 'ToolGroup'
    const row = await $.ui.mount(site(component, props))
    expect(await row.find({ type: 'Text', text: NATIVE })).toBeUndefined()
    expect((await row.find({ type: 'Text', text: 'Exploring' })) !== undefined).toBe(hasStep)
    await row.unmount()
  }
})

test('a stage in progress says its code changes, so they show only in verbose', async ($, on) => {
  session(on)
  await start($)
  await emit($, 'hey.work.stage.started stage=coding')
  const input = { file_path: '/work/src/a.js' }
  await $.tool.call({ tool: 'Edit', ...input, tool_use_id: 'edit' })
  for (const mode of ['focus', 'default', 'verbose']) {
    await $.command.run({ command: 'hey-mode', args: mode })
    const row = await $.ui.mount(site('ToolUse', toolUse('Edit', input), 'edit'))
    expect((await row.find({ type: 'Text', text: 'Changing code' })) !== undefined).toBe(mode === 'verbose')
    await row.unmount()
  }
})

test('the opening reply and the last one stay; the narration between is hidden', async ($, on) => {
  session(on)
  await start($)
  await inDefault($)
  await $.turn.start({ turnId: 't' })
  const texts = { m1: 'On it.', m2: 'Let me look at the tests.', m3: 'The answer is 42.' }
  for (const [id, text] of Object.entries(texts)) {
    const message = await $.ui.mount(site('AssistantMessage', { text, isFirstOfReply: true }, id))
    await message.unmount()
    if (id !== 'm3') await $.tool.call({ tool: 'Read', file_path: '/work/a' })
  }
  await $.turn.complete({ turnId: 't', answer: texts.m3, durationMs: 1, isAborted: false, usage: null })
  expect(await shows($, 'm1', texts.m1)).toBe(true)
  expect(await shows($, 'm2', texts.m2)).toBe(false)
  expect(await shows($, 'm3', texts.m3)).toBe(true)
})

test('a later reply never shows and then hides: it waits until it is known to be the answer', async ($, on) => {
  session(on)
  await start($)
  await inDefault($)
  await $.turn.start({ turnId: 't' })
  expect(await shows($, 'm1', 'On it.')).toBe(true)
  await $.tool.call({ tool: 'Read', file_path: '/work/a' })
  for (const id of ['m2', 'm3']) expect(await shows($, id, 'The answer is 42.')).toBe(false)
  await $.turn.complete({ turnId: 't', answer: 'The answer is 42.', durationMs: 1, isAborted: false, usage: null })
  for (const id of ['m2', 'm3']) expect(await shows($, id, 'The answer is 42.')).toBe(true)
})

test('a report shows as its card from the first drawing, and stays after the turn in every mode but off', async ($, on) => {
  session(on)
  await start($)
  await working($)
  await shows($, 'm1', 'On it.')
  await $.tool.call({ tool: 'Read', file_path: '/work/a' })
  const text = '✅ Built it · Ready for review\n- Tests: 3 passed'
  const hasCard = async () => {
    const card = await $.ui.mount(site('AssistantMessage', { text, isFirstOfReply: true }, 'm2'))
    const isShown = (await card.find({ type: 'Text', text: 'Tests' })) !== undefined
    await card.unmount()
    return isShown
  }
  expect(await hasCard()).toBe(true)
  await $.turn.complete({ turnId: 't', answer: text, durationMs: 1, isAborted: false, usage: null })
  for (const mode of ['focus', 'default', 'verbose']) {
    await $.command.run({ command: 'hey-mode', args: mode })
    expect(await hasCard()).toBe(true)
  }
})

test('a reply on hold keeps a row of its own', async ($, on) => {
  session(on)
  await start($)
  await inDefault($)
  await $.turn.start({ turnId: 't' })
  await shows($, 'm1', 'On it.')
  await $.tool.call({ tool: 'Read', file_path: '/work/a' })
  const held = await $.ui.mount(site('AssistantMessage', { text: 'The answer is 42.', isFirstOfReply: true }, 'm2'))
  expect(await held.find({ type: 'Text', text: /^ $/ })).toBeDefined()
})

test("a subagent's turn doesn't start the main one over", async ($, on) => {
  session(on)
  await start($)
  await inDefault($)
  await $.turn.start({ turnId: 't' })
  await shows($, 'm1', 'On it.')
  await $.tool.call({ tool: 'Read', file_path: '/work/a' })
  await $.turn.start({ turnId: 's', agentId: 'sub' })
  expect(await shows($, 'm2', 'Let me look.')).toBe(false)
})

test('a row drawn before its call starts draws the same after it', async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  const isDrawn = async (id) => {
    const row = await $.ui.mount(site('ToolUse', toolUse('Read', { file_path: '/work/' + id }, { isRunning: true }), id))
    const isShown = (await row.find({ type: 'Text', text: 'Exploring' })) !== undefined
    await row.unmount()
    return isShown
  }
  const before = [await isDrawn('a'), await isDrawn('b')]
  expect(before).toEqual([true, false])
  for (const id of ['a', 'b']) await $.tool.call({ tool: 'Read', file_path: '/work/' + id, tool_use_id: id })
  expect([await isDrawn('a'), await isDrawn('b')]).toEqual(before)
})

test("a bash hey command's result never waits for the status to be read again", async ($, on) => {
  let release = () => {}
  let status: unknown = STATUS
  session(on, { status: () => status })
  await start($)
  status = new Promise((resolve) => { release = () => resolve(STATUS) })
  let isDone = false
  const call = $.tool.call({ tool: 'Bash', command: 'bash hey link', tool_use_id: 'link' }).then(() => { isDone = true })
  for (let tick = 0; tick < 50; tick += 1) await $.ui.mount(site('Pane', PANE, 'other')).then((pane) => pane.unmount())
  const wasDone = isDone
  release()
  await call
  expect(wasDone).toBe(true)
})

test('a report with lists and wrapped lines under its lines is still a card', async ($, on) => {
  session(on)
  await start($)
  await working($)
  const text = '✅ Built f006:\n- **Focus:** hides activity,\n  wrapped here.\n\n⚠ One heads-up.\n🔷 Try it.'
  const card = await $.ui.mount(site('AssistantMessage', { text, isFirstOfReply: true }))
  expect(await card.find({ type: 'Text', text: 'Focus' })).toBeDefined()
  expect(await card.find({ type: 'Text', text: 'Heads-up:' })).toBeDefined()
})

test('a reply that only mentions an icon later is not a report', async ($, on) => {
  session(on)
  await start($)
  const plain = await $.ui.mount(site('AssistantMessage', { text: 'The answer is 42.\n✅ means success.', isFirstOfReply: true }))
  expect(await plain.find({ type: 'Text', text: 'drawn by Claude Code' })).toBeDefined()
})

test('the status panel shows the stages, the current one spinning while Claude works', async ($, on) => {
  const clock = session(on)
  await start($)
  await emit($, 'hey.work.stage.started stage=planning')
  await $.turn.start({ turnId: 't' })
  await clock.advance(300)
  const pane = await $.ui.mount(site('Pane', PANE, 'dothey-status'))
  expect(await pane.find({ type: 'Text', text: 'Planning' })).toMatchObject({ props: { weight: 'semibold' } })
  expect(await pane.find({ type: 'Text', text: /^[⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏]$/ })).toBeDefined()
  expect(await pane.find({ type: 'Text', text: 'Coding' })).toMatchObject({ props: { dimColor: true } })
})

test('the band shows the status, the stage and the feature, with the panel toggle', async ($, on) => {
  const opens: any[] = []
  session(on, { opens })
  await start($)
  await emit($, 'hey.work.stage.started stage=coding')
  const band = await $.ui.mount(site('AbovePrompt', BAND))
  expect(await band.find({ type: 'Text', text: 'READY' })).toBeDefined()
  expect(await band.find({ type: 'Text', text: /^4\/8 Coding$/ })).toBeDefined()
  expect(await band.find({ type: 'Text', text: 'f006' })).toBeDefined()
  expect(await band.find({ key: 'status' })).toMatchObject({ props: { hotkey: '0' } })
  expect(opens).toHaveLength(1)
  await band.press({ key: 'status' })
  await band.press({ key: 'status' })
  expect(opens.at(-1)).toMatchObject({ id: 'dothey-status', columns: 40 })
})

test('a stage change is toasted while the panel is closed', async ($, on) => {
  const toasts: string[] = []
  session(on, { toasts })
  await start($)
  await $.command.run({ command: 'hey-status', args: '' })
  await emit($, 'hey.work.stage.started stage=writing-tests')
  expect(toasts).toEqual(['dotHey: 3/8 Writing tests'])
})

test("the theme sets no colors, so Claude Code's defaults apply", () => {
  for (const props of [CARD, PANEL, ...Object.values(ROLES)]) {
    for (const name of ['color', 'backgroundColor', 'borderColor', 'inverse']) expect(props).not.toHaveProperty(name)
  }
})

// Edge

test('a banner and text in one reply: the banner as a step, the text kept', async ($, on) => {
  session(on)
  await start($)
  const message = await $.ui.mount(site('AssistantMessage', { text: 'Starting the plan.\n🗺️🗺️🗺️ BEGIN DRAFTING PLAN', isFirstOfReply: true }))
  expect(await message.find({ type: 'Text', text: 'Drafting plan' })).toBeDefined()
  expect(await message.find({ type: 'Markdown' })).toMatchObject({ props: { text: 'Starting the plan.' } })
})

test('no toast while the panel is open; closing it brings them back', async ($, on) => {
  const toasts: string[] = []
  session(on, { toasts })
  await start($)
  await emit($, 'hey.work.stage.started stage=specifying')
  expect(toasts).toEqual([])
  await $.command.run({ command: 'hey-status', args: '' })
  await emit($, 'hey.work.stage.started stage=planning')
  expect(toasts).toEqual(['dotHey: 2/8 Planning'])
})

test('an emitted stage draws as its step, not as a command', async ($, on) => {
  session(on)
  await start($)
  const row = await $.ui.mount(site('ToolUse', toolUse('Bash', { command: 'bash hey events:emit hey.work.stage.started stage=coding' })))
  expect(await row.find({ type: 'Text', text: 'Coding' })).toBeDefined()
  expect(await row.find({ type: 'Text', text: /bash hey/ })).toBeUndefined()
})

test('a failed dotHey call shows its error mark', async ($, on) => {
  session(on)
  await start($)
  const card = await $.ui.mount(site('ToolUse', toolUse('Bash', { command: 'bash hey link -y' }, { isErrored: true, output: { stdout: '', stderr: "Couldn't link" } })))
  expect(await card.find({ type: 'Text', text: '✗' })).toBeDefined()
})

test('the bullet stops spinning when the turn ends', async ($, on) => {
  const clock = session(on)
  await start($)
  await emit($, 'hey.work.stage.started stage=coding')
  await $.turn.start({ turnId: 't' })
  await clock.advance(200)
  await $.turn.complete({ turnId: 't', answer: 'ok', durationMs: 1, isAborted: false, usage: null })
  const pane = await $.ui.mount(site('Pane', PANE, 'dothey-status'))
  expect(await pane.find({ type: 'Text', text: '●' })).toBeDefined()
})

test("an earlier turn's answer drawn again while Claude works is never taken as narration", async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't1' })
  await shows($, 'old', 'The answer is 42.')
  await $.turn.complete({ turnId: 't1', answer: 'The answer is 42.', durationMs: 1, isAborted: false, usage: null })
  await $.turn.start({ turnId: 't2' })
  await shows($, 'new-1', 'On it.')
  await $.tool.call({ tool: 'Read', file_path: '/work/a' })
  await shows($, 'old', 'The answer is 42.')
  await $.tool.call({ tool: 'Read', file_path: '/work/b' })
  expect(await shows($, 'old', 'The answer is 42.')).toBe(true)
})

// What the stream and the rows say (f008)

const PIECES = { text: (index, text = 'x') => ({ kind: 'text', index, text }), tool: (index) => ({ kind: 'tool', index, id: 'c' + index, name: 'Bash' }), stop: (stopReason) => ({ kind: 'stop', stopReason, usage: null }) }
// One request to the model whose answer is <pieces>; <between> runs before each.
const request = async ($, on, between: (piece) => Promise<void> = async () => {}) => {
  for await (const piece of $.turn.step({ turnId: 't', index: 0, model: 'claude-test', messageCount: 1 })) await between(piece)
}
const streams = (on, requests) => on('turn.step', async function* ($, e) {
  yield* requests.shift()
  return { turnId: e.turnId, index: 0, answer: '', toolUses: [], usage: null }
})
const append = ($, uuid, text) => $.session.append({ door: 'response', uuid, origin: { kind: 'model', model: 'm' }, message: { type: 'assistant', role: 'assistant', content: [{ type: 'text', text }] } })
const isBlank = async ($, id, text) => {
  const message = await $.ui.mount(site('AssistantMessage', { text, isFirstOfReply: true }, id))
  const isShown = (await message.find({ type: 'Text', text: /^ $/ })) !== undefined
  await message.unmount()
  return isShown
}

test("narration is hidden as its call begins to be written, and the answer shows before the turn's end", async ($, on) => {
  session(on)
  streams(on, [[PIECES.text(0), PIECES.tool(1), PIECES.stop('tool_use')], [PIECES.text(0), PIECES.tool(1), PIECES.stop('tool_use')], [PIECES.text(0), PIECES.stop('end_turn')]])
  await start($)
  await inDefault($)
  await $.turn.start({ turnId: 't' })
  for (const id of ['m1', 'm2', 'm3']) {
    await request($, on, async (piece) => {
      if (piece.kind === 'text') await append($, id, 'Reply ' + id)
      if (piece.kind === 'text' && id !== 'm1') expect(await isBlank($, id, 'Reply ' + id)).toBe(true)
    })
  }
  expect(await shows($, 'm1', 'Reply m1')).toBe(true)
  expect(await shows($, 'm2', 'Reply m2')).toBe(false)
  expect(await isBlank($, 'm2', 'Reply m2')).toBe(false)
  expect(await shows($, 'm3', 'Reply m3')).toBe(true)
})

test('a reply left undecided by an interrupted turn shows as written', async ($, on) => {
  session(on)
  streams(on, [[PIECES.text(0), PIECES.tool(1), PIECES.stop('tool_use')], [PIECES.text(0)]])
  await start($)
  await inDefault($)
  await $.turn.start({ turnId: 't' })
  for (const id of ['m1', 'm2']) await request($, on, async (piece) => { if (piece.kind === 'text') await append($, id, 'Reply') })
  expect(await shows($, 'm2', 'Reply')).toBe(false)
  await $.turn.complete({ turnId: 't', answer: '', reason: 'aborted', durationMs: 1, isAborted: true, usage: null })
  expect(await shows($, 'm2', 'Reply')).toBe(true)
})

test("a subagent's request settles none of the main conversation's replies", async ($, on) => {
  session(on)
  streams(on, [[PIECES.text(0), PIECES.tool(1)], [PIECES.text(0)], [PIECES.tool(0), PIECES.stop('end_turn')]])
  await start($)
  await inDefault($)
  await $.turn.start({ turnId: 't' })
  for (const id of ['m1', 'm2']) await request($, on, async (piece) => { if (piece.kind === 'text') await append($, id, 'Reply') })
  for await (const _ of $.turn.step({ turnId: 's', agentId: 'sub', index: 0, model: 'm', messageCount: 1 }));
  expect(await isBlank($, 'm2', 'Reply')).toBe(true)
})

test('a row draws nothing while its call is written, then is under way until its output is there', async ($, on) => {
  session(on)
  await start($)
  const row = async (extra, input = { command: 'ls', description: 'List the files' }) => {
    const mounted = await $.ui.mount(site('ToolUse', { tool: 'Bash', input, isRunning: false, isErrored: false, isInterrupted: false, ...extra }, 'r'))
    const found = { title: (await mounted.find({ type: 'Text', text: 'List the files' })) !== undefined, done: (await mounted.find({ type: 'Text', text: '✓' })) !== undefined, any: (await mounted.find({ type: 'Text', text: 'Running a command' })) !== undefined }
    await mounted.unmount()
    return found
  }
  expect(await row({}, {} as any)).toEqual({ title: false, done: false, any: false })
  expect(await row({})).toEqual({ title: true, done: false, any: false })
  expect(await row({ isRunning: true })).toEqual({ title: true, done: false, any: false })
  expect(await row({ output: { stdout: 'a' } })).toEqual({ title: true, done: true, any: false })
})

test('the current step names the stage, and a skill only where there is none', async ($, on) => {
  session(on)
  await start($)
  const label = async (text) => {
    const spinner = await $.ui.mount(site('Spinner', { word: 'x', message: '', suffix: '', mode: 'thinking' }))
    const isShown = (await spinner.find({ type: 'Text', text })) !== undefined
    await spinner.unmount()
    return isShown
  }
  await $.tool.call({ tool: 'Skill', skill: 'hey-implement-feature', tool_use_id: 's' })
  expect(await label('Implementing')).toBe(true)
  await emit($, 'hey.work.stage.started stage=coding')
  await $.tool.call({ tool: 'Skill', skill: 'hey-tools', tool_use_id: 's2' })
  expect(await label('Coding')).toBe(true)
  expect(await label(/hey-/)).toBe(false)
})

test('the spinner turns no more than four times a second', async ($, on) => {
  const clock = session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  const frames = new Set()
  for (let time = 0; time < 1000; time += 50) {
    await clock.advance(50)
    const spinner = await $.ui.mount(site('Spinner', { word: 'x', message: '', suffix: '', mode: 'thinking' }))
    frames.add((await spinner.find({ type: 'Text', text: /^[⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏]$/ })).children[0])
    await spinner.unmount()
  }
  expect(frames.size).toBeGreaterThan(1)
  expect(frames.size).toBeLessThanOrEqual(5)
})
