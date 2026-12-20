// The mod's session for tests: bash hey's answers stubbed, with dotHey's real
// event declarations (events.fixture.js).
import { mock } from 'claude-code/testing'
import core from './events.fixture.js'

export const CONTEXT = '# dotHey session context\nstatus: READY'
export const STATUS = { status: 'READY', message: 'READY: Work as usual.', feature: { id: 'f006', name: 'claude-mod', stage: 'planned' }, ui: { toasts: true, promptLine: true } }
export const COMPOSE = { model: 'claude-test', promptModel: 'claude-test', surfaces: ['terminal'], tools: [], outputStyle: null, traits: [] }

// What Claude Code measures of a session with no answer yet.
export const USAGE = { startedAt: 0, context: { window: 200000 }, rateLimits: [] }

// <answers> are what bash hey <arguments> prints as JSON, and <hooks> what the
// person's own hooks answer an event.
type Options = { surfaces?: string[]; fail?: boolean | (() => boolean); toasts?: string[]; logs?: string[]; runs?: string[][]; opens?: unknown[]; statuses?: string[]; stored?: string[]; status?: () => unknown; id?: () => string; tool?: (e: any) => any; usage?: () => unknown; answers?: Record<string, unknown>; hooks?: Record<string, unknown>; suggestions?: unknown[] }

export function session(on, { surfaces = ['terminal'], fail = false, toasts = [], logs = [], runs = [], opens = [], statuses = [], stored = [], status =() => STATUS, id = () => 'one', tool, usage = () => USAGE, answers = {}, hooks = {}, suggestions = [] }: Options = {}) {
  const clock = mock.clock(on)
  on('session.usage', () => ({ value: usage() }))
  on('session.measure', ($, e) => ({ changed: e.changed }))
  on('prompt.autocomplete', () => ({ suggestions }))
  on('classic.Stop', () => hooks.Stop ?? {})
  on('classic.PostToolUse', () => hooks.PostToolUse ?? {})
  on('classic.InstructionsLoaded', () => ({}))
  on('session.start', () => ({ cwd: '/work' }))
  on('session.root', () => ({ value: '/work' }))
  on('session.surfaces', () => ({ value: surfaces }))
  on('session.id', () => ({ value: id() }))
  on('session.end', () => ({ sessionId: id() }))
  on('session.compact', ($, e) => ({ messages: e.messages }))
  on('prompt.submit', ($, e) => ({ text: e.text, context: e.context }))
  on('command.register', () => ({ value: undefined }))
  on('ui.status', ($, e) => { statuses.push(e.text); return { value: undefined } })
  on('ui.toast', ($, e) => { toasts.push(e.text); return { value: undefined } })
  on('ui.log', ($, e) => { logs.push(e.text); return { value: undefined } })
  on('ui.open', ($, e) => { opens.push(e); return { value: { isPlaced: true } } })
  on('ui.close', () => ({ value: undefined }))
  on('tool.call', ($, e) => (tool ? tool(e) : { result: 'ok' }))
  on('turn.start', ($, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
  on('ui.render', ($, e) => ({ type: 'Text', props: {}, children: ['drawn by Claude Code' + (e.props?.suffix ?? '')] }))
  on('process.run', async ($, e) => {
    if (e.argv.includes('metrics:append')) {
      stored.push(e.init.stdin)
      return { value: { exitCode: 0, stdout: '', stderr: '' } }
    }
    runs.push([...e.argv])
    if (typeof fail === 'function' ? fail() : fail) return { value: { exitCode: 1, stdout: '', stderr: 'boom' } }
    const named = answers[e.argv.slice(2).join(' ')]
    if (named) return { value: { exitCode: 0, stdout: JSON.stringify(named), stderr: '' } }
    const answer = e.argv.includes('events:rules') ? { core, plugins: [] }
      : e.argv.includes('hooks:run') ? { hookSpecificOutput: { additionalContext: CONTEXT } }
      : e.argv.includes('status:show') ? await status() : null
    return { value: { exitCode: 0, stdout: answer ? JSON.stringify(answer) : 'ran ' + e.argv.slice(2).join(' '), stderr: '' } }
  })
  return clock
}

export const start = ($, surface = 'terminal') => $.session.start({ surface, isInteractive: true, cwd: '/work' })

// The default mode, where narration is hidden: a session starts in verbose.
export const inDefault = ($) => $.command.run({ command: 'hey-mode', args: 'default' })

// A turn that did work, as a report closes it.
export const working = async ($, turnId = 't') => {
  await $.turn.start({ turnId })
  await emit($, 'hey.work.stage.started stage=coding')
}

export const site = (component: string, props: Record<string, unknown>, requestId = 'id-1', surface = 'terminal') => ({ plugin: 'dothey', component, requestId, surface, viewport: { columns: 120, rows: 40 }, props })

export const emit = ($, args: string) => $.tool.call({ tool: 'Bash', command: 'bash hey events:emit ' + args })

export const toolUse = (tool: string, input: Record<string, unknown>, extra: Record<string, unknown> = {}) => ({ tool, input, output: 'ok', isRunning: false, isErrored: false, isInterrupted: false, ...extra })
