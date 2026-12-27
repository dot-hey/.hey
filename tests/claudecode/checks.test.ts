// /hey's suggestions, what still runs, protected files put back and the
// session's health (f009).
import { expect, test } from 'claude-code/testing'
import { session, site, start, toolUse } from './session.ts'

const PANE = { title: 'dotHey · status', isFocused: false, bodyColumns: 40, placement: 'dock', scroll: { offset: 0, bodyRows: 20 }, view: {} }
// What bash hey answers about its commands and the project's decisions.
const ANSWERS = {
  '--json': { commands: [{ name: 'tasks:list', description: "List the project's tasks." }, { name: 'tasks:get', description: 'Show a task.' }, { name: 'decisions:update', description: "Change a decision's status." }] },
  'help decisions:update --json': { arguments: [{ name: '<decision>' }] },
  'help tasks:list --json': { arguments: [] },
  'frontmatter:show Decisions --json': [{ file: '.hey/Decisions/d001--core.md', frontmatter: { description: 'The core.' } }, { file: '.hey/Decisions/d002--cli.md', frontmatter: { description: 'The CLI.' } }],
}
const typed = async ($, text) => {
  const token = text.slice(text.lastIndexOf(' ') + 1)
  return (await $.prompt.autocomplete({ text, cursor: text.length, token, start: text.length - token.length })).suggestions
}
const onPanel = async ($, text) => {
  const pane = await $.ui.mount(site('Pane', PANE, 'dothey-status'))
  const isShown = (await pane.find({ type: 'Text', text })) !== undefined
  await pane.unmount()
  return isShown
}
const loaded = ($, file_path) => $.classic.InstructionsLoaded({ file_path, memory_type: 'Project', load_reason: 'session_start' })
const stop = ($, count) => $.classic.Stop({ stop_hook_active: false, background_tasks: Array.from({ length: count }, (_, index) => ({ id: String(index), type: 'shell', status: 'running', description: 'x' })) })
// The notice of dotHey's watch, as its hook hands it to Claude.
const NOTICE = { additionalContext: ['HEY-G-RESTORED: It was put back. Put back: settings.one, settings.two. The changed files are in /x.'] }
const COMMAND = { command: 'python3 change.py', description: 'Run it' }
const run = async ($) => {
  await $.tool.call({ tool: 'Bash', ...COMMAND, tool_use_id: 'p' })
  return $.classic.PostToolUse({ tool_name: 'Bash', tool_input: COMMAND, tool_response: 'ok', tool_use_id: 'p' })
}
const onStep = async ($, text) => {
  const row = await $.ui.mount(site('ToolUse', toolUse('Bash', COMMAND), 'p'))
  const isShown = (await row.find({ type: 'Text', text })) !== undefined
  await row.unmount()
  return isShown
}

// Golden

test("/hey offers dotHey's commands that match, with what they do", async ($, on) => {
  session(on, { answers: ANSWERS })
  await start($)
  expect(await typed($, '/hey tas')).toMatchObject([{ text: 'tasks:list', description: "List the project's tasks." }, { text: 'tasks:get' }])
})

test("a command that takes a record is offered the project's", async ($, on) => {
  session(on, { answers: ANSWERS })
  await start($)
  expect(await typed($, '/hey decisions:update d00')).toMatchObject([{ text: 'd001', description: 'The core.' }, { text: 'd002', description: 'The CLI.' }])
})

test('what is still running is said once as the turn ends, in every mode but off', async ($, on) => {
  const logs: string[] = []
  session(on, { logs })
  await start($)
  const said: number[] = []
  for (const mode of ['focus', 'default', 'verbose', 'off']) {
    logs.length = 0
    await $.command.run({ command: 'hey-mode', args: mode })
    await stop($, 3)
    said.push(logs.filter((line) => /\b3\b/.test(line)).length)
  }
  expect(said).toEqual([1, 1, 1, 0])
})

test('the protected files a call changed are named on its step, in every mode but off', async ($, on) => {
  session(on, { hooks: { PostToolUse: NOTICE } })
  await start($)
  await run($)
  for (const mode of ['focus', 'default', 'verbose']) {
    await $.command.run({ command: 'hey-mode', args: mode })
    expect(await onStep($, /settings\.one, settings\.two/)).toBe(true)
  }
})

test("Claude gets the watch's notice as it came", async ($, on) => {
  session(on, { hooks: { PostToolUse: NOTICE } })
  await start($)
  expect(await run($)).toEqual(NOTICE)
})

test("the panel says dotHey's instructions are there, or what to run", async ($, on) => {
  session(on)
  await start($)
  await loaded($, '/work/CLAUDE.md')
  expect(await onPanel($, /bash hey link/)).toBe(true)
  await loaded($, '/work/AGENTS.md')
  expect(await onPanel($, /bash hey link/)).toBe(false)
  expect(await onPanel($, /Instructions not loaded/)).toBe(false)
})

// Edge

test('only what follows /hey is answered', async ($, on) => {
  const runs: string[][] = []
  session(on, { runs, answers: ANSWERS })
  await start($)
  expect(await typed($, '/hey tas')).toHaveLength(2)
  runs.length = 0
  for (const text of ['tas', '/heyo tas', 'run /hey tas', '/hey-mode f']) expect(await typed($, text)).toEqual([])
  expect(runs).toEqual([])
})

test('a command that takes no record, or that nobody knows, gets nothing after it', async ($, on) => {
  session(on, { answers: ANSWERS })
  await start($)
  expect(await typed($, '/hey decisions:update d')).toHaveLength(2)
  for (const text of ['/hey tasks:list d', '/hey nothing:here d']) expect(await typed($, text)).toEqual([])
})

test('the commands are read once, and again only when they could not be', async ($, on) => {
  const runs: string[][] = []
  let isFailing = false
  session(on, { runs, fail: () => isFailing, answers: ANSWERS })
  await start($)
  isFailing = true
  expect(await typed($, '/hey tas')).toEqual([])
  isFailing = false
  await typed($, '/hey t')
  await typed($, '/hey ta')
  expect(runs.filter((one) => one[2] === '--json')).toHaveLength(2)
})

test("other suggestions stay beside dotHey's", async ($, on) => {
  session(on, { answers: ANSWERS, suggestions: [{ text: 'other' }] })
  await start($)
  expect((await typed($, '/hey tas')).map((one) => one.text)).toEqual(['other', 'tasks:list', 'tasks:get'])
})

test('nothing still running says nothing', async ($, on) => {
  const logs: string[] = []
  session(on, { logs })
  await start($)
  await stop($, 1)
  expect(logs).toHaveLength(1)
  await stop($, 0)
  expect(logs).toHaveLength(1)
})

test("another hook's words are no notice of dotHey's watch", async ($, on) => {
  session(on, { hooks: { PostToolUse: { additionalContext: ['Put back: settings.one.'] } } })
  await start($)
  await run($)
  expect(await onStep($, /settings\.one/)).toBe(false)
})

test('nothing is said of the instructions before Claude Code tells any', async ($, on) => {
  session(on)
  await start($)
  expect(await onPanel($, /Instructions not loaded/)).toBe(false)
})

// Adversarial

test('what is typed reaches bash hey only when it names a listed command', async ($, on) => {
  const runs: string[][] = []
  session(on, { runs, answers: ANSWERS })
  await start($)
  runs.length = 0
  for (const text of ['/hey x;touch d', '/hey --version d', '/hey $(id) d']) expect(await typed($, text)).toEqual([])
  expect(runs.map((one) => one.slice(2))).toEqual([['--json']])
})

test("another folder's instructions aren't this project's", async ($, on) => {
  session(on)
  await start($)
  await loaded($, '/elsewhere/AGENTS.md')
  expect(await onPanel($, /bash hey link/)).toBe(true)
})
