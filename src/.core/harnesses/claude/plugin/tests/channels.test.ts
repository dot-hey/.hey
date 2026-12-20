import { expect, test } from 'claude-code/testing'
import { COMPOSE, CONTEXT, STATUS, session, start } from './session.ts'

const MIGRATE = { status: 'HEY-MIGRATE', message: 'HEY-MIGRATE: Ask the user to run bash hey migrate.', feature: null }
// What goes to Claude beside a message.
const sent = async ($) => (await $.prompt.submit({ text: 'hi', wait: false })).context

// Golden

test('the session context joins the system prompt', async ($, on) => {
  session(on)
  on('prompt.compose', () => ({ sections: [{ id: 'intro', text: 'Hi', scope: 'shared' }] }))
  await start($)
  expect((await $.prompt.compose(COMPOSE)).sections.at(-1)).toEqual({ id: 'dothey:session', text: CONTEXT, scope: 'session' })
})

test("the hook's copy of the context is dropped", async ($, on) => {
  session(on)
  on('prompt.attachment', ($, e) => ({ text: e.text }))
  await start($)
  expect((await $.prompt.attachment({ type: 'hook_additional_context', text: 'SessionStart hook additional context: ' + CONTEXT, origin: { kind: 'hook', event: 'SessionStart' } })).text).toBeNull()
  expect((await $.prompt.attachment({ type: 'file', text: CONTEXT, origin: { kind: 'engine' } })).text).toBe(CONTEXT)
})

test('a record created gets a toast', async ($, on) => {
  const toasts: string[] = []
  session(on, { toasts })
  await start($)
  await $.tool.call({ tool: 'Bash', command: 'bash hey decisions:create "X" --statement s --explanation e' })
  expect(toasts).toEqual(['dotHey: decision created'])
})

test("a guard's refusal is named in the transcript", async ($, on) => {
  session(on, { tool: () => ({ deny: 'HEY-G-GITDIR: Nothing reads or changes .git/.' }) })
  await start($)
  await $.tool.call({ tool: 'Read', file_path: '/work/.git/HEAD', tool_use_id: 'r' })
  const row = await $.ui.mount({ plugin: 'dothey', component: 'ToolUse', requestId: 'r', surface: 'terminal', viewport: { columns: 80, rows: 20 }, props: { tool: 'Read', input: { file_path: '/work/.git/HEAD' }, isRunning: false, isErrored: true, isInterrupted: false } })
  expect(await row.find({ type: 'Text', text: 'Nothing reads or changes .git/.' })).toBeDefined()
})

test('/hey runs bash hey and prints its output', async ($, on) => {
  const runs: string[][] = []
  session(on, { runs })
  await start($)
  expect((await $.command.run({ command: 'hey', args: 'tasks:list --json' })).text).toBe('ran tasks:list --json')
  expect(runs.at(-1)).toEqual(['bash', '/work/hey', 'tasks:list', '--json'])
})

test("dotHey's step shows in place of the spinner until the turn ends", async ($, on) => {
  session(on)
  await start($)
  await $.tool.call({ tool: 'Bash', command: 'bash hey decisions:impact --term x' })
  const spinner = await $.ui.mount({ plugin: 'dothey', component: 'Spinner', surface: 'terminal', props: { word: 'Thinking', message: '', suffix: '', mode: 'working' } })
  expect(await spinner.find({ type: 'Text', text: 'Checking decisions' })).toBeDefined()
  await spinner.unmount()
  await $.turn.complete({ turnId: 't', answer: 'Plain answer.', durationMs: 1, isAborted: false, usage: null })
  const after = await $.ui.mount({ plugin: 'dothey', component: 'Spinner', surface: 'terminal', props: { word: 'Thinking', message: '', suffix: '', mode: 'working' } })
  expect(await after.find({ type: 'Text', text: 'Checking decisions' })).toBeUndefined()
})

test('Claude gets the status with the first message, then only when it changed', async ($, on) => {
  let current = MIGRATE
  session(on, { status: () => current })
  await start($)
  expect(await sent($)).toEqual(["dotHey's status now: " + MIGRATE.message])
  expect(await sent($)).toBeUndefined()
  current = STATUS
  expect(await sent($)).toEqual(["dotHey's status now: " + STATUS.message])
  expect(await sent($)).toBeUndefined()
})

// Edge

test('another conversation, or a compacted one, gets the status again', async ($, on) => {
  let id = 'one'
  session(on, { id: () => id })
  await start($)
  await sent($)
  id = 'two'
  expect(await sent($)).toEqual(["dotHey's status now: " + STATUS.message])
  expect(await sent($)).toBeUndefined()
  await $.session.compact({ trigger: 'manual', messages: [{ role: 'user', text: 'hi', toolUses: [] }] })
  expect(await sent($)).toEqual(["dotHey's status now: " + STATUS.message])
})

test("a status that can't be read sends nothing, and is sent once it can", async ($, on) => {
  let current: unknown = null
  session(on, { status: () => current })
  await start($)
  expect(await sent($)).toBeUndefined()
  current = STATUS
  expect(await sent($)).toEqual(["dotHey's status now: " + STATUS.message])
})

test('without dotHey the system prompt is left alone and the mode is off', async ($, on) => {
  session(on, { fail: true })
  on('prompt.compose', () => ({ sections: [{ id: 'intro', text: 'Hi', scope: 'shared' }] }))
  await start($)
  expect((await $.prompt.compose(COMPOSE)).sections.map((s) => s.id)).toEqual(['intro'])
  const row = await $.ui.mount({ plugin: 'dothey', component: 'ToolUse', requestId: 'r', surface: 'terminal', viewport: { columns: 80, rows: 20 }, props: { tool: 'Read', input: {}, isRunning: false, isErrored: false, isInterrupted: false } })
  expect(await row.find({ type: 'Text', text: 'drawn by Claude Code' })).toBeDefined()
})

test('a failed create gets no toast', async ($, on) => {
  const toasts: string[] = []
  session(on, { toasts, tool: () => ({ result: 'error', isError: true }) })
  await start($)
  await $.tool.call({ tool: 'Bash', command: 'bash hey notes:create x' })
  expect(toasts).toEqual([])
})

test('VS Code gets the band as the status line', async ($, on) => {
  const lines: string[] = []
  session(on, { surfaces: ['vscode'], statuses: lines })
  await start($, 'vscode')
  expect(lines).toEqual(['dotHey · READY · f006 claude-mod'])
})

// Adversarial

test('/hey arguments never reach a shell', async ($, on) => {
  const runs: string[][] = []
  session(on, { runs })
  await start($)
  await $.command.run({ command: 'hey', args: 'link; rm -rf . $(curl x)' })
  expect(runs.at(-1)).toEqual(['bash', '/work/hey', 'link;', 'rm', '-rf', '.', '$(curl', 'x)'])
})

// Reading the status again (f008)

const SPIN = { word: 'x', message: '', suffix: '', mode: 'thinking' }
const band = async ($, text) => {
  const row = await $.ui.mount({ plugin: 'dothey', component: 'AbovePrompt', requestId: 'b', surface: 'terminal', viewport: { columns: 120, rows: 40 }, props: { hasSurvey: false, isWorking: true, maxRows: 3, bodyColumns: 120 } })
  const isShown = (await row.find({ type: 'Text', text })) !== undefined
  await row.unmount()
  return isShown
}
const idle = async ($) => { for (let tick = 0; tick < 20; tick += 1) await $.ui.mount({ plugin: 'dothey', component: 'Spinner', surface: 'terminal', props: SPIN }).then((one) => one.unmount()) }
const link = ($) => $.tool.call({ tool: 'Bash', command: 'bash hey link', tool_use_id: 'l' })

test('both readings start before the hook that asks for them ends', async ($, on) => {
  const runs: string[][] = []
  session(on, { runs })
  await start($)
  runs.length = 0
  await link($)
  expect(runs.map((run) => run[2]).sort()).toEqual(['hooks:run', 'status:show'])
})

test('a reading that fails keeps what was known', async ($, on) => {
  let isFailing = false
  session(on, { fail: () => isFailing })
  await start($)
  isFailing = true
  await link($)
  await idle($)
  expect(await band($, 'READY')).toBe(true)
})

test('an older answer never replaces a newer one', async ($, on) => {
  const answers: ((value: unknown) => void)[] = []
  let isHeld = false
  session(on, { status: () => (isHeld ? new Promise((resolve) => answers.push(resolve)) : STATUS) })
  await start($)
  isHeld = true
  await link($)
  await link($)
  await idle($)
  answers[1]({ ...STATUS, status: 'NEWER' })
  await idle($)
  answers[0]({ ...STATUS, status: 'OLDER' })
  await idle($)
  expect(await band($, 'NEWER')).toBe(true)
})

test('a command that only reads has nothing read again', async ($, on) => {
  const runs: string[][] = []
  session(on, { runs })
  await start($)
  runs.length = 0
  for (const command of ['bash hey tasks:list', 'bash hey link --help']) await $.tool.call({ tool: 'Bash', command, tool_use_id: command })
  expect(runs).toEqual([])
})

test("the project's test commands are known from the status, as soon as they're recorded", async ($, on) => {
  let commands: string[] = []
  session(on, { status: () => ({ ...STATUS, tests: { commands } }) })
  await start($)
  const isTesting = async (id) => {
    await $.tool.call({ tool: 'Bash', command: './check.sh', tool_use_id: id })
    const row = await $.ui.mount({ plugin: 'dothey', component: 'ToolUse', requestId: id, surface: 'terminal', viewport: { columns: 80, rows: 20 }, props: { tool: 'Bash', input: { command: './check.sh' }, output: 'ok', isRunning: false, isErrored: false, isInterrupted: false } })
    const isShown = (await row.find({ type: 'Text', text: 'Testing' })) !== undefined
    await row.unmount()
    return isShown
  }
  expect(await isTesting('a')).toBe(false)
  commands = ['./check.sh']
  await $.tool.call({ tool: 'Bash', command: 'bash hey setup:tests "./check.sh"', tool_use_id: 's' })
  await idle($)
  expect(await isTesting('b')).toBe(true)
})
