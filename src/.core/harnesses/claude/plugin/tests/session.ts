// The mod's session for tests: bash hey's answers stubbed, with dotHey's real
// event declarations (events.fixture.js).
import { mock } from 'claude-code/testing'
import core from './events.fixture.js'

export const CONTEXT = '# dotHey session context\nstatus: READY'
export const STATUS = { status: 'READY', feature: { id: 'f006', name: 'claude-mod', stage: 'planned' } }
export const COMPOSE = { model: 'claude-test', promptModel: 'claude-test', surfaces: ['terminal'], tools: [], outputStyle: null, traits: [] }

type Options = { surfaces?: string[]; fail?: boolean; toasts?: string[]; logs?: string[]; runs?: string[][]; opens?: unknown[]; statuses?: string[]; tool?: (e: any) => any }

export function session(on, { surfaces = ['terminal'], fail = false, toasts = [], logs = [], runs = [], opens = [], statuses = [], tool }: Options = {}) {
  const clock = mock.clock(on)
  on('session.start', () => ({ cwd: '/work' }))
  on('session.root', () => ({ value: '/work' }))
  on('session.surfaces', () => ({ value: surfaces }))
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
  on('process.run', ($, e) => {
    runs.push([...e.argv])
    if (fail) return { value: { exitCode: 1, stdout: '', stderr: 'boom' } }
    const answer = e.argv.includes('events:rules') ? { core, plugins: [] }
      : e.argv.includes('hooks:run') ? { hookSpecificOutput: { additionalContext: CONTEXT } }
      : e.argv.includes('status:show') ? STATUS : null
    return { value: { exitCode: 0, stdout: answer ? JSON.stringify(answer) : 'ran ' + e.argv.slice(2).join(' '), stderr: '' } }
  })
  return clock
}

export const start = ($, surface = 'terminal') => $.session.start({ surface, isInteractive: true, cwd: '/work' })

export const site = (component: string, props: Record<string, unknown>, requestId = 'id-1') => ({ plugin: 'dothey', component, requestId, surface: 'terminal', viewport: { columns: 120, rows: 40 }, props })

export const emit = ($, args: string) => $.tool.call({ tool: 'Bash', command: 'bash hey events:emit ' + args })

export const toolUse = (tool: string, input: Record<string, unknown>, extra: Record<string, unknown> = {}) => ({ tool, input, isRunning: false, isErrored: false, isInterrupted: false, ...extra })
