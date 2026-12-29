// The mod's session for tests: bash hey's answers stubbed, with dotHey's real
// event declarations (events.fixture.js).
import { mock } from 'claude-code/testing'
import core from './events.fixture.js'

export const CONTEXT = '# dotHey session context\nstatus: READY'
export const STATUS = { status: 'READY', message: 'READY: Work as usual.', feature: { id: 'f006', name: 'claude-mod', stage: 'planned' }, ui: { toasts: true, promptLine: true, answerLine: true } }
// The spinner events:rules gives, with frames of the tests' own.
export const SPINNER = { frames: ['◰', '◳', '◲', '◱'], ms: 250 }
export const COMPOSE = { model: 'claude-test', promptModel: 'claude-test', surfaces: ['terminal'], tools: [], outputStyle: null, traits: [] }

// What Claude Code measures of a session with no answer yet.
// The commands only the panel runs, which answer nothing unless a test says.
const QUIET = ['context:list', 'plugins:list', 'upgrade:check']

export const USAGE = { startedAt: 0, context: { window: 200000 }, rateLimits: [] }

// <answers> are what bash hey <arguments> prints as JSON (a function: asked
// again at each run), <dirs> what each folder lists ($.fs.list), <files> what each file holds
// ($.fs.read), and <hooks> what the
// person's own hooks answer an event. <failOn> are the commands whose runs
// fail, <places> the rows placed in the transcript (drawn only with
// <isPlaced>), <raw> what a command prints as it is, <rejectOn> the commands
// whose runs never end (rejected as a timeout), <policy> the managed settings, <context> the session context hooks:run gives, <settings> the merged ones, <saved> the mod's $.state
// snapshot as a session holds it, <written> each one it writes, and <inputs>
// what each run of bash hey is given on stdin, beside its arguments in <runs>.
type Options = { surfaces?: string[]; fail?: boolean | (() => boolean); failOn?: string[]; toasts?: string[]; logs?: string[]; runs?: string[][]; opens?: unknown[]; statuses?: string[]; stored?: string[]; status?: () => unknown; id?: () => string; tool?: (e: any) => any; usage?: () => unknown; answers?: Record<string, unknown>; hooks?: Record<string, unknown>; suggestions?: unknown[]; raw?: Record<string, string>; rejectOn?: string[]; places?: unknown[]; isPlaced?: boolean; policy?: () => unknown; context?: string; settings?: () => unknown; dirs?: Record<string, unknown[]>; files?: Record<string, string>; saved?: unknown; written?: unknown[]; inputs?: unknown[] }

export function session(on, { surfaces = ['terminal'], fail = false, failOn = [], toasts = [], logs = [], runs = [], opens = [], statuses = [], stored = [], status =() => STATUS, id = () => 'one', tool, usage = () => USAGE, answers = {}, hooks = {}, suggestions = [], raw = {}, rejectOn = [], places = [], isPlaced = true, policy = () => ({}), context = CONTEXT, settings = () => ({}), dirs = {}, files = {}, saved, written = [], inputs = [] }: Options = {}) {
  const clock = mock.clock(on)
  on('ui.place', ($, e) => {
    places.push(e)
    return { value: isPlaced ? { isPlaced: true, requestId: 'placed-' + e.id } : { isPlaced: false, reason: 'no attached surface draws placed rows yet' } }
  })
  on('settings.read', ($, e) => ({ value: e.source === 'policy' ? policy() : settings() }))
  on('state.get', () => ({ value: { value: saved, version: saved === undefined ? 0 : 1 } }))
  on('state.set', ($, e) => {
    written.push(e.value)
    return { value: { isSet: true, version: written.length + 1 } }
  })
  on('session.usage', () => ({ value: usage() }))
  on('session.measure', ($, e) => ({ changed: e.changed }))
  on('prompt.autocomplete', () => ({ suggestions }))
  on('classic.Stop', () => hooks.Stop ?? {})
  on('classic.PostToolUse', () => hooks.PostToolUse ?? {})
  on('classic.InstructionsLoaded', () => ({}))
  on('classic.SessionStart', () => ({}))
  on('classic.FileChanged', () => ({}))
  on('fs.list', ($, e) => (dirs[e.path] ? { value: dirs[e.path] } : { deny: 'no such folder' }))
  on('fs.read', ($, e) => (files[e.path] !== undefined ? { value: files[e.path] } : { deny: 'no such file' }))
  on('session.start', () => ({ cwd: '/work' }))
  on('session.root', () => ({ value: '/work' }))
  on('session.surfaces', () => ({ value: surfaces }))
  on('session.attach', ($, e) => ({ clientId: e.clientId }))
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
  on('tool.call', ($, e) => (tool ? tool(e) : ran(e)))
  on('turn.start', ($, e) => ({ turnId: e.turnId }))
  // As Claude Code answers: the turn's answer itself, which shows nothing more
  on('turn.complete', ($, e) => ({ text: e.answer ?? '' }))
  on('ui.render', ($, e) => ({ type: 'Text', props: {}, children: ['drawn by Claude Code' + (e.props?.suffix ?? '')] }))
  on('process.run', async ($, e) => {
    if (e.argv.includes('metrics:append')) {
      stored.push(e.init.stdin)
      return { value: { exitCode: 0, stdout: '', stderr: '' } }
    }
    runs.push([...e.argv])
    inputs.push(e.init?.stdin)
    if (rejectOn.includes(e.argv[2])) return { deny: 'timed out after 20000 ms' }
    if (raw[e.argv.slice(2).join(' ')] !== undefined) return { value: { exitCode: 0, stdout: raw[e.argv.slice(2).join(' ')], stderr: '' } }
    if ((typeof fail === 'function' ? fail() : fail) || failOn.includes(e.argv[2])) return { value: { exitCode: 1, stdout: '', stderr: 'boom' } }
    const given = answers[e.argv.slice(2).join(' ')]
    const named = typeof given === 'function' ? given() : given
    if (named) return { value: { exitCode: 0, stdout: JSON.stringify(named), stderr: '' } }
    const answer = e.argv.includes('events:rules') ? { core, plugins: [], spinner: SPINNER }
      : e.argv.includes('hooks:run') ? { hookSpecificOutput: { additionalContext: context } }
      : e.argv.includes('status:show') ? await status() : null
    // What the panel reads, with nothing to say unless a test gives it
    if (!answer && QUIET.some((command) => e.argv.includes(command))) return { value: { exitCode: 0, stdout: '', stderr: '' } }
    return { value: { exitCode: 0, stdout: answer ? JSON.stringify(answer) : 'ran ' + e.argv.slice(2).join(' '), stderr: '' } }
  })
  return clock
}

// What a Bash call prints as Claude Code gives it back: bash hey events:emit
// prints its event's envelope, as the command does; anything else, ok.
const EMIT = /^bash hey events:emit (\S+)(.*)$/
const PLAN = /^bash hey work:start "([^"]*)" --stages (\S+)$/
export function ran(e) {
  const plan = e.tool === 'Bash' ? PLAN.exec(e.command || '') : null
  if (plan) return { result: { stdout: JSON.stringify(envelope('hey.work.started', ` title="${plan[1]}" stages=${plan[2]}`)) + '\n\nThe guides.\n', stderr: '', interrupted: false } }
  const found = e.tool === 'Bash' ? EMIT.exec(e.command || '') : null
  if (!found) return { result: 'ok' }
  return { result: { stdout: JSON.stringify(envelope(found[1], found[2])) + '\n', stderr: '', interrupted: false } }
}

// The envelope bash hey events:emit prints for <name> and its key=value <args>.
export function envelope(name: string, args = '') {
  const payload = {}
  for (const pair of args.matchAll(/([A-Za-z][\w-]*)=(?:"([^"]*)"|'([^']*)'|(\S+))/g)) payload[pair[1]] = pair[2] ?? pair[3] ?? pair[4] ?? ''
  return { name, id: 'hey-test', time: '2026-12-21T00:00:00Z', version: 1, source: { kind: 'emit' }, payload }
}

export const start = ($, surface = 'terminal') => $.session.start({ surface, isInteractive: true, cwd: '/work' })

// A turn that did work, as a report closes it.
export const working = async ($, turnId = 't') => {
  await $.turn.start({ turnId })
  await emit($, 'hey.work.stage.started stage=coding')
}

export const site = (component: string, props: Record<string, unknown>, requestId = 'id-1', surface = 'terminal') => ({ plugin: 'dothey', component, requestId, surface, viewport: { columns: 120, rows: 40 }, props })

export const emit = ($, args: string) => $.tool.call({ tool: 'Bash', command: 'bash hey events:emit ' + args })

// Work the agent plans from dotHey's stages (f014).
export const plan = ($, title: string, stages: string, id = 'plan') => $.tool.call({ tool: 'Bash', command: `bash hey work:start "${title}" --stages ${stages}`, tool_use_id: id })

export const toolUse = (tool: string, input: Record<string, unknown>, extra: Record<string, unknown> = {}) => ({ tool, input, output: 'ok', isRunning: false, isErrored: false, isInterrupted: false, ...extra })
