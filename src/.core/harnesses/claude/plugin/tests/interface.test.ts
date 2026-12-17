import { expect, test } from 'claude-code/testing'
import { CARD, PANEL, ROLES } from '../hooks/lib/theme.js'
import { emit, session, site, start, toolUse } from './session.ts'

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

test("in focus, Claude Code's own activity is hidden", async ($, on) => {
  session(on)
  await start($)
  for (const component of ['ToolUse', 'ToolResult', 'ToolGroup', 'ToolProgress']) {
    const props = component === 'ToolUse' ? toolUse('Read', { file_path: '/work/src/a.js' }) : component === 'ToolGroup' ? { calls: [{ tool: 'Read' }], isActive: false, isExpanded: false } : { tool: 'Read', output: 'x', isErrored: false, kind: 'background_hint', hint: '', word: '', message: null }
    const row = await $.ui.mount(site(component, props))
    expect(await row.find({ type: 'Text' })).toBeUndefined()
    await row.unmount()
  }
})

test("dotHey's calls draw as a card with their arguments and outcome", async ($, on) => {
  session(on)
  await start($)
  const card = await $.ui.mount(site('ToolUse', toolUse('Bash', { command: 'bash hey features:create "Claude mod" --json' }, { output: { stdout: '{"id":"f006--claude-mod","path":".hey/Features/f006--claude-mod.md"}' } })))
  expect(await card.find({ type: 'Box' })).toMatchObject({ props: { borderStyle: 'round' } })
  expect(await card.find({ type: 'Text', text: 'bash hey features:create' })).toBeDefined()
  expect(await card.find({ type: 'Text', text: '"Claude mod" --json' })).toBeDefined()
  expect(await card.find({ type: 'Text', text: '+ feature .hey/Features/f006--claude-mod.md' })).toBeDefined()
})

test("a skill's banners draw as dotHey lines", async ($, on) => {
  session(on)
  await start($)
  const message = await $.ui.mount(site('AssistantMessage', { text: '💻💻💻 BEGIN IMPLEMENTING', isFirstOfReply: true }))
  expect(await message.find({ type: 'Text', text: 'IMPLEMENTING' })).toMatchObject({ props: { weight: 'semibold' } })
  expect(await message.find({ type: 'Text', text: NATIVE })).toBeUndefined()
})

test('in focus, the opening reply and the last one stay; the narration between is hidden', async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  const texts = { m1: 'On it.', m2: 'Let me look at the tests.', m3: 'The answer is 42.' }
  for (const [id, text] of Object.entries(texts)) {
    const message = await $.ui.mount(site('AssistantMessage', { text, isFirstOfReply: true }, id))
    await message.unmount()
    if (id !== 'm3') await $.tool.call({ tool: 'Read', file_path: '/work/a' })
  }
  expect(await shows($, 'm1', texts.m1)).toBe(true)
  expect(await shows($, 'm2', texts.m2)).toBe(false)
  expect(await shows($, 'm3', texts.m3)).toBe(true)
})

test('reports draw as a card', async ($, on) => {
  session(on)
  await start($)
  const card = await $.ui.mount(site('AssistantMessage', { text: '✅ Done\n🔷 Run it', isFirstOfReply: true }))
  expect(await card.find({ type: 'Box' })).toMatchObject({ props: { borderStyle: 'round' } })
})

test('a report with lists and wrapped lines under its lines is still a card', async ($, on) => {
  session(on)
  await start($)
  const text = '✅ Built f006:\n- **Focus:** hides activity,\n  wrapped here.\n\n⚠ One heads-up.\n🔷 Try it.'
  const card = await $.ui.mount(site('AssistantMessage', { text, isFirstOfReply: true }))
  expect(await card.find({ type: 'Box' })).toMatchObject({ props: { borderStyle: 'round' } })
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
  await band.press({ key: 'status' })
  expect(opens.at(-1)).toMatchObject({ id: 'dothey-status', columns: 40 })
})

test('a stage change is toasted while the panel is closed', async ($, on) => {
  const toasts: string[] = []
  session(on, { toasts })
  await start($)
  await emit($, 'hey.work.stage.started stage=writing-tests')
  expect(toasts).toEqual(['dotHey: 3/8 Writing tests'])
})

test("the theme sets no colors, so Claude Code's defaults apply", () => {
  for (const props of [CARD, PANEL, ...Object.values(ROLES)]) {
    for (const name of ['color', 'backgroundColor', 'borderColor', 'inverse']) expect(props).not.toHaveProperty(name)
  }
})

// Edge

test('/hey-focus off shows Claude Code activity; no argument toggles back', async ($, on) => {
  session(on)
  await start($)
  expect((await $.command.run({ command: 'hey-focus', args: 'off' })).text).toMatch(/Focus off/)
  const row = await $.ui.mount(site('ToolUse', toolUse('Read', { file_path: '/work/a' })))
  expect(await row.find({ type: 'Text', text: NATIVE })).toBeDefined()
  expect((await $.command.run({ command: 'hey-focus', args: '' })).text).toMatch(/Focus on/)
  expect((await $.command.run({ command: 'hey-focus', args: 'on' })).text).toMatch(/Focus on/)
})

test("a dotHey call's result folds into its card, focus or not", async ($, on) => {
  session(on)
  await start($)
  await $.command.run({ command: 'hey-focus', args: 'off' })
  await $.ui.mount(site('ToolUse', toolUse('Bash', { command: 'bash hey link' }), 'call-1'))
  const result = await $.ui.mount(site('ToolResult', { tool: 'Bash', output: 'linked', isErrored: false }, 'call-1'))
  expect(await result.find({ type: 'Text' })).toBeUndefined()
})

test('a banner and text in one reply: the banner as a line, the text kept', async ($, on) => {
  session(on)
  await start($)
  const message = await $.ui.mount(site('AssistantMessage', { text: 'Starting the plan.\n🗺️🗺️🗺️ BEGIN DRAFTING PLAN', isFirstOfReply: true }))
  expect(await message.find({ type: 'Text', text: 'DRAFTING PLAN' })).toBeDefined()
  expect(await message.find({ type: 'Markdown' })).toMatchObject({ props: { text: 'Starting the plan.' } })
})

test('no toast while the panel is open; closing it brings them back', async ($, on) => {
  const toasts: string[] = []
  session(on, { toasts })
  await start($)
  await $.command.run({ command: 'hey-status', args: '' })
  await emit($, 'hey.work.stage.started stage=specifying')
  expect(toasts).toEqual([])
  await $.command.run({ command: 'hey-status', args: '' })
  await emit($, 'hey.work.stage.started stage=planning')
  expect(toasts).toEqual(['dotHey: 2/8 Planning'])
})

test('an emit call draws no card of its own', async ($, on) => {
  session(on)
  await start($)
  const row = await $.ui.mount(site('ToolUse', toolUse('Bash', { command: 'bash hey events:emit hey.work.stage.started stage=coding' })))
  expect(await row.find({ type: 'Text' })).toBeUndefined()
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
