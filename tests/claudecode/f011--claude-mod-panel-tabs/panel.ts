// The status panel's tabs (f011): what bash hey and Claude Code answer, and
// how a test opens a tab and reads it.
import { STATUS, site } from '../session.ts'

export const PANE = { title: 'dotHey · status', isFocused: false, bodyColumns: 40, placement: 'dock', scroll: { offset: 0, bodyRows: 40 }, view: {} }
export const PANE_ID = 'dothey-status'
export const TABS = ['task', 'project', 'dothey']

export const READY = { ...STATUS, version: '0.1.11', next: 'Work as usual.', setup: { harnesses: ['claude'], pending: [] } }
export const SETTING_UP = { ...READY, status: 'HEY-CONTEXT', meaning: "The project's context isn't ready yet.", next: 'Run the hey-core-context skill.', setup: { harnesses: ['claude'], pending: ['context'] } }

const feature = (n: number) => ({ id: 'f00' + n, name: 'feature-' + n, path: '.hey/Features/f00' + n + '--feature-' + n + '.md', stage: n === 5 ? 'planned' : 'built' })
export const LISTING = {
  dir: '.hey',
  project: { name: 'Acme', description: 'A shop for things, run by a small team.' },
  instructions: [{ path: '.hey/AGENTS.md', name: 'AGENTS.md' }, { path: 'CLAUDE.md', name: 'CLAUDE.md' }, { path: '.hey/USER.md', name: 'USER.md' }, { path: '.hey/RULES.md', name: 'RULES.md' }, { path: '.hey/SECURITY.md', name: 'SECURITY.md' }],
  files: [{ path: '.hey/PRODUCT.md', name: 'PRODUCT.md' }, { path: '.hey/DESIGN.md', name: 'DESIGN.md' }],
  features: [5, 4, 3, 2, 1].map(feature),
  decisions: [{ id: 'd003', name: 'guarantees', path: '.hey/Decisions/d003--guarantees.md', status: 'accepted' }],
  notes: [5, 4, 3, 2, 1].map((n) => ({ id: 'n00' + n, name: 'note-' + n, path: '.hey/Notes/n00' + n + '--note-' + n + '.md' })),
  xrays: [{ id: 'x007', name: 'status-panel', path: '.hey/Xrays/x007--status-panel.md', status: 'open', waiting: 3 }],
  reports: [{ path: '.hey/Reports/report001-audit.md', name: 'report001-audit' }],
  tasks: [{ id: 't002', title: 'Add the mode command', path: '.hey/Tasks/t002--add-the-mode-command.md', status: 'doing' }, { id: 't001', title: 'Remove the colors', path: '.hey/Tasks/t001--remove-the-colors.md', status: 'todo' }],
  skills: ['hey-learn', 'hey-core-setup', 'hey-core-tools', 'hey-xray'],
  agents: [],
  counts: { decisions: 3, features: 5, notes: 5, reports: 1, tasks: 2, xrays: 1 },
}
export const PLUGINS = [{ name: 'acme/lint', origin: 'acme/lint', ref: 'main', commit: 'abc' }, { name: 'acme/more', origin: 'acme/more', ref: 'main', commit: 'def' }]
export const NEWER = { installed: { version: '0.1.11', commit: 'a'.repeat(40) }, latest: { version: '0.1.12', commit: 'b'.repeat(40) }, isNewer: true }
export const SAME = { ...NEWER, latest: NEWER.installed, isNewer: false }

// bash hey's answers for a panel: <more> on top.
export const answering = (more = {}) => ({ 'context:list --json': LISTING, 'plugins:list --json': PLUGINS, 'upgrade:check --json': SAME, ...more })

// The project's skills and agents, as Claude Code's folders list them.
export const DIRS = {
  '/work/.claude/skills': [{ name: 'hey-core-tools', kind: 'dir' }, { name: 'hey-learn', kind: 'dir' }, { name: 'hey-xray', kind: 'dir' }],
  '/work/.claude/agents': [{ name: 'reviewer.md', kind: 'file' }],
}

export const panel = ($) => $.ui.mount(site('Pane', PANE, PANE_ID))
export const shown = async (pane, text) => (await pane.find({ type: 'Text', text })) !== undefined

// The panel on <tab>, picked by its button.
export async function onTab($, tab) {
  const pane = await panel($)
  await pane.press({ key: 'tab:' + tab })
  return pane
}

// Whether <text> shows on <tab>.
export async function tabShows($, tab, text) {
  const pane = await onTab($, tab)
  const isShown = await shown(pane, text)
  await pane.unmount()
  return isShown
}

export const loaded = ($, file_path, load_reason = 'session_start') => $.classic.InstructionsLoaded({ file_path, memory_type: 'Project', load_reason })

// An instruction file as prompt.context gives it: <path> from the project's
// root, of <kind>, brought by <parent>'s @ import when one is given.
export const instructionFile = (path: string, kind = 'project', parent?: string) => ({ path: '/work/' + path, kind, content: 'Text of ' + path, ...(parent ? { parent: '/work/' + parent } : {}) })

// The context Claude Code builds for a conversation, its claudeMd block made
// of <files>, as their text.
export const contextOf = (files) => ({ blocks: [{ name: 'claudeMd', text: files.map((file) => file.content).join('\n') }, { name: 'currentDate', text: 'Today.' }], instructionFiles: files })

// An on-demand instruction file's attachment, as Claude Code frames <path>.
export const nestedMemory = (path: string, more = {}) => ({ type: 'nested_memory', text: 'Contents of /work/' + path + ':\n\nText of ' + path, origin: { kind: 'engine' }, ...more })

// Claude Code's answer to prompt.context: by default the blocks as built, the
// files behind them left as they came.
export const answeringContext = (on, answer = (e) => ({ blocks: e.blocks })) => on('prompt.context', ($, e) => answer(e))
