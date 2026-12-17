// dotHey's mod for Claude Code: wiring only. Claude Code's events become
// dotHey's (lib/events.js, from the declarations in events.json, core's and
// each plugin's, read through bash hey events:rules); listeners
// (listeners/) turn them into effects, applied here; lib/steps.js tells
// which steps the tool calls make, and lib/components.js draws them (d003,
// f006).

import { compile, derive, reactionTo } from './lib/events.js'
import { handle } from './listeners/index.js'
import { initial, labelOf, summary } from './listeners/progress.js'
import { currentStep, indicator, nothing, reply, reportCard, statusPanel, stepList } from './lib/components.js'
import { outputText, sentence } from './lib/format.js'
import { createLog, isStoring, STORE } from './lib/log.js'
import { choose, DEFAULT_MODE, MODES, OFF, showsIn } from './lib/modes.js'
import { drawn, followed, isUndecided, split, turnStarted } from './lib/replies.js'
import { parseReport } from './lib/report.js'
import { layout, partsOf, stepIn } from './lib/steps.js'

const SESSION_HEADER = '# dotHey session context'
const PANE = 'dothey-status'
// The band's button presses on this digit, typed alone in an empty prompt.
const HOTKEY = '0'
const SOURCE = { harness: 'claude' }
// The events whose result comes as a stream: a request to the model, with a
// hook of its own for the activity log, and a process another mod runs, whose
// output goes on unrecorded.
const REQUEST = 'turn.step'
const PROCESS_STREAM = 'process.spawn'
// How often the activity log is stored, in milliseconds, and the events it's
// always stored after; the session's end waits for it.
const STORE_MS = 1000
const STORE_AFTER = ['turn.complete', 'session.end']
const SESSION_END = 'session.end'
// How often the spinners turn, in milliseconds.
const FRAME_MS = 100
// What the current step says when nothing names it.
const WORKING = 'Working'
// The mode each kind of reply before a tool call shows from.
const REPLIES_FROM = { opening: 'focus', narration: 'verbose' }

// What the mod holds for the session.
let compiled = compile(null)
let context = ''
let status = null
// The status code each conversation (by its id) last got with a message.
const told = new Map()
let root = ''
let step = ''
let stages = initial()
let isPaneOpen = false
// How much shows (lib/modes.js).
let mode = DEFAULT_MODE
let isWorking = false
let frame = 0
let spinner = null
let columns = 0
let replies = turnStarted()
// The replies a listener hides, and each reply's banners drawn as steps.
const hiddenReplies = new Set()
const bannerSteps = new Map()
// Skill calls whose banner is still to come: their row already shows the step.
let announcedSkills = 0
// The session's calls that declare a row, and what shows between them, in
// order (lib/steps.js), and the steps they make in the current mode.
let entries = []
const calls = new Map()
let steps = null
// The latest reading of the context and the status under way.
let refreshing = Promise.resolve()
// The activity log (metrics.log), the conversation its lines are stored
// under, and the run storing them now.
const log = createLog()
let conversation = ''
let storing = null
let storedAt = 0

// The settings the interface follows (.hey/hey.json › ui).
const hasToasts = () => mode !== OFF && status?.ui?.toasts === true
const hasPromptLine = () => mode !== OFF && status?.ui?.promptLine === true

// The band as plain text, for VS Code's status line.
function bandLine(current) {
  const parts = ['dotHey', current.status]
  if (stages.current) parts.push(summary(compiled.stages, stages))
  if (current.feature) parts.push(current.feature.id + ' ' + current.feature.name)
  return parts.join(' · ')
}

// Records a call's <changes>, and what its row shows from then on.
function track(id, changes) {
  const call = { ...calls.get(id)?.call, ...changes }
  const parts = partsOf(compiled, call, SOURCE)
  const known = calls.get(id)
  if (known) Object.assign(known, { call, parts })
  else {
    const entry = { id, call, parts }
    calls.set(id, entry)
    entries.push(entry)
  }
  steps = null
}

// A call as a render site gives it ({ tool, input, output, isRunning, … }).
function callOf(props) {
  const text = outputText(props.output)
  return { tool: props.tool, input: props.input || {}, output: props.output, text, deny: props.isErrored ? text : undefined, isRunning: props.isRunning, isErrored: props.isErrored, isInterrupted: props.isInterrupted }
}

// Records a call as it starts, after the replies it follows, and returns their
// events. Its row may be drawn before its event comes, or after: the first of
// the two gives it its place and its stage, so it's drawn the same from then on.
function begin(id, call) {
  const events = follow()
  const hasStage = calls.get(id)?.call.hasStage ?? (Boolean(stages.current) && stages.current !== 'done')
  track(id, { ...call, isRunning: true, hasStage })
  return events
}

// The events of the replies a tool call follows.
function follow() {
  const before = followed(replies)
  replies = before.replies
  if (before.kind) entries.push({ breaksFrom: REPLIES_FROM[before.kind] })
  return before.ids.flatMap((id) => derive(compiled, before.kind, { id }, SOURCE))
}

// Records the rows of <shown> drawn before their call's event.
async function beginDrawn($, shown) {
  for (const [id, props] of shown) {
    if (props.isRunning && !calls.has(id)) await publish($, begin(id, callOf(props)))
  }
}

// The steps that the rows of <shown> ([id, props] pairs) draw: a call seen
// running is drawn from the session's record, any other (a resumed session's)
// on its own. A call the record has as finished never runs again, though its
// row may still say so for a moment.
function stepsOf(shown) {
  const unknown = []
  for (const [id, props] of shown) {
    const known = calls.get(id)
    if (!known) unknown.push({ id, parts: partsOf(compiled, callOf(props), SOURCE) })
    else if (!props.isRunning && (known.call.isRunning || Boolean(known.call.isInterrupted) !== Boolean(props.isInterrupted))) track(id, { ...callOf(props), isRunning: false })
  }
  const alone = layout(unknown, mode)
  steps ??= layout(entries, mode)
  return shown.map(([id]) => (calls.has(id) ? steps.get(id) : alone.get(id))).filter(Boolean)
}

const isStepRunning = () => {
  steps ??= layout(entries, mode)
  return [...steps.values()].some((one) => one?.isRunning)
}

// The steps the banners of reply <id> show: an opening one, unless the skill's
// call already shows it; a closing one shows nothing.
function stepsOfReply(id, events) {
  if (!bannerSteps.has(id)) {
    const rows = []
    for (const event of events) {
      const row = reactionTo(compiled, event).row
      const isBanner = row?.view === 'banner'
      if (!row || (isBanner && event.payload.phase !== 'BEGIN')) continue
      if (isBanner && announcedSkills > 0) {
        announcedSkills -= 1
        continue
      }
      rows.push({ title: isBanner ? sentence(row.title) : row.title || '', service: row.service || '', view: '', from: row.from || 'focus', details: [], items: row.item ? [{ text: row.item, from: row.itemFrom || 'default' }] : [], outcome: null, isRunning: false })
    }
    bannerSteps.set(id, rows)
  }
  return bannerSteps.get(id).map((parts) => stepIn(parts, mode)).filter(Boolean)
}

// Runs bash hey <args> in the project, never through a shell.
async function hey($, args, stdin) {
  return $.process.run(['bash', root + '/hey', ...args], { cwd: root, env: { NO_COLOR: '1' }, stdin, timeoutMs: 20000 })
}

async function heyJson($, args, stdin) {
  try {
    const run = await hey($, args, stdin)
    return run.exitCode === 0 && run.stdout.trim() ? JSON.parse(run.stdout) : null
  } catch {
    return null
  }
}

// Takes <current> as dotHey's status, with the settings it carries.
function setStatus(current) {
  status = current
  if (current) log.set(current.metrics?.log === true)
}

// Stores the log's lines, one run at a time and not more often than
// STORE_MS, but for <isDue>, once the run under way is over; what doesn't
// get through waits for the next event.
async function store($, isDue = false) {
  if (isDue) await storing
  else if (Date.now() - storedAt < STORE_MS) return
  if (storing || !root || !conversation || !log.isReady()) return
  storing = storeLines($)
  await storing
  storing = null
  storedAt = Date.now()
}

// The lines there are now, in as many runs as they take; never throws.
async function storeLines($) {
  let left = log.size()
  while (left > 0) {
    const batch = log.take()
    left -= batch.length
    try {
      const run = await hey($, [STORE, '--harness', SOURCE.harness, '--session', conversation], batch.join('\n') + '\n')
      if (run.exitCode === 0) continue
    } catch {
      // Given back below, as any run that fails
    }
    log.giveBack(batch)
    return
  }
}

// Reads dotHey's declarations. Without them there's nothing to show, so the
// mode is off until they're read; the calls made meanwhile get their rows then.
async function readDeclarations($) {
  const hadRules = compiled.rules.length > 0
  compiled = compile(await heyJson($, ['events:rules', '--json']))
  if (!compiled.rules.length) mode = OFF
  else if (!hadRules) {
    mode = DEFAULT_MODE
    for (const id of calls.keys()) track(id, {})
  }
}

// VS Code draws no band, so its status line stands in for it.
async function showStatusLine($) {
  const surfaces = await $.session.surfaces()
  if (!surfaces.includes('vscode') || surfaces.includes('terminal')) return
  await $.ui.status(status && hasPromptLine() ? bandLine(status) : undefined)
}

// The session context and the status, read again from bash hey.
async function refresh($) {
  const answer = await heyJson($, ['hooks:run', 'SessionStart', '--harness', 'claude'], '{"hook_event_name":"SessionStart","source":"startup"}')
  context = answer?.hookSpecificOutput?.additionalContext || ''
  setStatus(await heyJson($, ['status:show', '--json']))
  await showStatusLine($)
  $.ui.invalidate('ui.render')
}

// Starts or stops the spinners' timer as Claude works.
function setWorking($, value) {
  isWorking = value
  spinner?.cancel()
  spinner = value
    ? $.clock.every(FRAME_MS, () => {
        frame += 1
        if (mode !== OFF || isPaneOpen) $.ui.invalidate('ui.render')
      })
    : null
}

// Hands <events> to the listeners and applies their effects. What they read
// again from bash hey comes last, and is waited for only with <isWaiting>.
async function publish($, events, { isWaiting = false } = {}) {
  if (!events.length) return
  let needsRefresh = false
  const effects = handle(compiled, events, { stages: compiled.stages, state: stages, steps: compiled.steps, isPanelOpen: isPaneOpen }, reactionTo)
  for (const effect of effects) {
    if (effect.type === 'stage') stages = effect.state
    else if (effect.type === 'toast') {
      if (hasToasts()) await $.ui.toast(effect.text)
    } else if (effect.type === 'log') {
      if (mode !== OFF) $.ui.log(effect.text)
    } else if (effect.type === 'step') step = effect.text
    else if (effect.type === 'refresh') needsRefresh = true
    else if (effect.type === 'working') setWorking($, effect.isWorking)
    else if (effect.type === 'hide') hiddenReplies.add(effect.id)
  }
  $.ui.invalidate('ui.render')
  if (!needsRefresh) return
  // One at a time, so an older answer never replaces a newer one
  refreshing = refreshing.then(() => refresh($)).catch(() => {})
  if (isWaiting) await refreshing
}

// Opens or closes the status panel, a third of the window wide.
async function toggleStatus($) {
  if (isPaneOpen) {
    isPaneOpen = false
    await $.ui.close({ id: PANE })
  } else {
    isPaneOpen = true
    await $.ui.open({ id: PANE, title: 'dotHey · status', ...(columns ? { columns: Math.max(28, Math.floor(columns / 3)) } : {}) })
  }
  $.ui.invalidate('ui.render')
}

export function register(on) {
  // Every event there is, named nowhere, for the activity log. First, so it
  // sees each as it came and what all the other hooks made of it; it changes
  // nothing. Its own run of bash hey is the one event left out
  on('*', ($, e, next) => {
    const passed = next(e)
    if (!log.isWanted() || next.event === REQUEST || isStoring(e)) return passed
    const started = log.begin(next.event, e, next.origin)
    if (next.event === PROCESS_STREAM) {
      store($)
      return passed
    }
    const ended = async (outcome) => {
      log.end(started, outcome)
      const run = store($, STORE_AFTER.includes(next.event))
      if (next.event === SESSION_END) await run
    }
    return Promise.resolve(passed).then(
      async (result) => {
        await ended(['result', result])
        return result
      },
      async (error) => {
        await ended(['error', String(error?.message || error)])
        throw error
      },
    )
  })

  // Each request to the model, for the activity log: every piece of the
  // answer (text, thinking, tool calls) goes on as it comes, and they're
  // stored together with what the request came to
  on('turn.step', async function* ($, e, next) {
    if (!log.isWanted()) return yield* next(e)
    const started = log.begin(REQUEST, e, next.origin)
    const pieces = []
    const cut = ['error', 'cut short']
    let outcome = cut
    const answer = next(e)
    try {
      let piece = await answer.next()
      while (!piece.done) {
        pieces.push(piece.value)
        yield piece.value
        piece = await answer.next()
      }
      outcome = ['result', piece.value]
      return piece.value
    } catch (error) {
      outcome = ['error', String(error?.message || error)]
      throw error
    } finally {
      log.end(started, outcome, pieces)
      store($)
      // Whoever reads the answer stopped before its end, so it stops too
      if (outcome === cut) await answer.return?.()
    }
  })

  on('session.start', async ($, e, next) => {
    root = await $.session.root()
    conversation = await $.session.id()
    await readDeclarations($)
    await publish($, derive(compiled, 'session', {}, SOURCE), { isWaiting: true })
    try {
      await $.command.register({ name: 'hey', description: 'Run a dotHey command (bash hey …) without a turn', argumentHint: '<command> [args]', immediate: true })
      await $.command.register({ name: 'hey-status', description: "Show or hide dotHey's status panel", immediate: true })
      await $.command.register({ name: 'hey-mode', description: "Choose how much of the work shows, or say which mode it's in", argumentHint: '[' + MODES.join('|') + ']', immediate: true })
    } catch {
      // A name already taken: dotHey works without it
    }
    return next(e)
  })

  // dotHey's session context in the system prompt
  on('prompt.compose', async ($, e, next) => {
    const composed = await next(e)
    if (!context) return composed
    return { ...composed, sections: [...composed.sections, { id: 'dothey:session', text: context, scope: 'session' }] }
  })

  // dotHey's status, asked again with every message, goes to Claude with a
  // conversation's first one and whenever it changed: a running conversation
  // keeps the system prompt it started with, which may hold an older status.
  // The interface's settings come with it, so a change shows from then on
  on('prompt.submit', async ($, e, next) => {
    if (!compiled.rules.length) await readDeclarations($)
    const current = await heyJson($, ['status:show', '--json'])
    const previous = status
    if (current) {
      setStatus(current)
      await showStatusLine($)
      $.ui.invalidate('ui.render')
    }
    conversation = await $.session.id()
    if (!current?.message || told.get(conversation) === current.status) return next(e)
    if (current.status !== previous?.status) await refresh($)
    const sent = await next({ ...e, context: [...(e.context ?? []), "dotHey's status now: " + current.message] })
    if (!sent.drop) told.set(conversation, current.status)
    return sent
  })

  // A compacted conversation is rebuilt, so its next message says the status
  on('session.compact', async ($, e, next) => {
    const compacted = await next(e)
    if (!e.agentId) told.delete(await $.session.id())
    return compacted
  })

  // The SessionStart hook's copy, dropped while the system prompt has one
  // (Claude Code frames it as "SessionStart hook additional context: …")
  on('prompt.attachment', async ($, e, next) => {
    const attached = await next(e)
    const fromHook = e.origin?.kind === 'hook' && e.origin?.event === 'SessionStart'
    if (context && fromHook && typeof attached.text === 'string' && attached.text.includes(SESSION_HEADER)) return { text: null }
    return attached
  })

  // A subagent's turn is none of the main conversation's
  on('turn.start', async ($, e, next) => {
    if (e.agentId) return next(e)
    replies = turnStarted(replies)
    announcedSkills = 0
    entries.push({ breaksFrom: 'focus' })
    await publish($, derive(compiled, 'turn-start', {}, { ...SOURCE, turn: e.turnId }))
    return next(e)
  })

  // The reply that ends a turn: its events (a report closes the work), then
  // the turn's end
  on('turn.complete', async ($, e, next) => {
    if (!e.agentId) {
      const source = { ...SOURCE, turn: e.turnId }
      // A call the turn's end cut short is no longer running
      for (const { id, call } of calls.values()) if (call.isRunning) track(id, { isRunning: false, isInterrupted: true })
      await publish($, [...derive(compiled, 'reply', { text: split(compiled, e.answer, source).rest }, source), ...derive(compiled, 'turn-end', {}, source)])
    }
    return next(e)
  })

  // Every tool call: the reply it follows, and its events before the call and
  // after it, go to the listeners; a subagent's calls have no row here, and
  // follow none of the replies
  on('tool.call', async ($, e, next) => {
    const hasRow = !e.agentId && Boolean(e.tool_use_id)
    const events = derive(compiled, 'tool', { tool: e.tool, input: e }, SOURCE)
    if (!e.agentId && events.some((event) => event.name.startsWith('hey.skills.'))) announcedSkills += 1
    let before = []
    if (hasRow) before = begin(e.tool_use_id, { tool: e.tool, input: e })
    else if (!e.agentId) before = follow()
    await publish($, [...before, ...events])
    const result = await next(e)
    const output = result.result ?? result.output
    const text = result.deny || outputText(output) || result.text || ''
    if (hasRow) track(e.tool_use_id, { output, text, deny: result.deny, isRunning: false, isErrored: Boolean(result.deny || result.isError) })
    await publish($, derive(compiled, 'result', { tool: e.tool, input: e, result, output: text }, SOURCE))
    $.ui.invalidate('ui.render')
    return result
  })

  on('command.run', { command: 'hey' }, async ($, e) => {
    const args = (e.args || '').split(/\s+/).filter(Boolean)
    try {
      const run = await hey($, args)
      return { text: (run.stdout + (run.stderr ? '\n' + run.stderr : '')).trim() || 'bash hey ' + args.join(' ') + ' printed nothing.' }
    } catch (error) {
      return { text: "Couldn't run bash hey: " + (error?.message || error) }
    }
  })

  on('command.run', { command: 'hey-status' }, async ($) => {
    await toggleStatus($)
    return {}
  })

  on('command.run', { command: 'hey-mode' }, async ($, e) => {
    if (!compiled.rules.length) return { text: "dotHey's events can't be read, so the mode stays " + OFF + '.' }
    const chosen = choose(mode, (e.args || '').trim())
    mode = chosen.mode
    steps = null
    await showStatusLine($)
    $.ui.invalidate('ui.render')
    return { text: chosen.text }
  })

  on('ui.close', async ($, e, next) => {
    if (e.id === PANE) isPaneOpen = false
    return next(e)
  })

  on('ui.render', { component: 'Pane' }, async ($, e, next) => {
    if (e.viewport?.columns) columns = e.viewport.columns
    if (e.requestId !== PANE) return next(e)
    return statusPanel($.ui.resolve(e), compiled.stages, stages, status, { isWorking, frame })
  })

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    if (e.viewport?.columns) columns = e.viewport.columns
    if (!hasPromptLine()) return next(e)
    const toggle = () => toggleStatus($)
    return indicator($.ui.resolve(e), compiled.stages, stages, status, { isWorking, frame, toggle, hotkey: HOTKEY })
  })

  // The current step in place of Claude Code's spinner; nothing while a
  // step's own row is turning
  on('ui.render', { component: 'Spinner' }, async ($, e, next) => {
    if (mode === OFF) return next(e)
    const el = $.ui.resolve(e)
    if (isStepRunning()) return nothing(el)
    const stage = stages.current === 'done' ? '' : labelOf(compiled.stages, stages.current)
    return currentStep(el, step ? step.charAt(0).toUpperCase() + step.slice(1) : stage || WORKING, frame)
  })

  // A tool call's row: the step it starts, or nothing. Claude Code's own full
  // view (ctrl+o) stays as it is
  on('ui.render', { component: 'ToolUse' }, async ($, e, next) => {
    if (mode === OFF || e.props.isExpanded) return next(e)
    const shown = [[e.requestId, e.props]]
    await beginDrawn($, shown)
    return stepList($.ui.resolve(e), stepsOf(shown), { frame, root })
  })

  on('ui.render', { component: 'ToolGroup' }, async ($, e, next) => {
    if (mode === OFF || e.props.isExpanded) return next(e)
    const shown = e.props.calls.map((call, index) => [call.tool_use_id || e.requestId + '-' + index, call])
    await beginDrawn($, shown)
    return stepList($.ui.resolve(e), stepsOf(shown), { frame, root })
  })

  on('ui.render', { component: 'ToolResult' }, async ($, e, next) => (mode === OFF || e.props.isExpanded ? next(e) : nothing($.ui.resolve(e))))
  on('ui.render', { component: 'ToolProgress' }, async ($, e, next) => (mode === OFF ? next(e) : nothing($.ui.resolve(e))))

  // A reply: its banners as steps, a report as the results card, narration
  // only in verbose; any other text as Claude Code draws it. Where narration is
  // hidden, a reply that may still be some waits until that's known, so nothing
  // shows and then goes; a report never waits. The wait holds a blank row, as
  // one with no height may stay hidden once there's something to draw
  on('ui.render', { component: 'AssistantMessage' }, async ($, e, next) => {
    replies = drawn(replies, e.requestId, isWorking)
    if (mode === OFF) return next(e)
    const el = $.ui.resolve(e)
    const { events, rest } = split(compiled, e.props.text, SOURCE)
    const isReport = derive(compiled, 'reply', { text: rest }, SOURCE).some((event) => reactionTo(compiled, event).card === 'report')
    const isWaiting = !isReport && isWorking && isUndecided(replies, e.requestId)
    if (isWaiting && !showsIn(mode, REPLIES_FROM.narration)) return el.Text({ children: [' '] })
    const shown = stepsOfReply(e.requestId, events)
    if (isReport) {
      const card = reportCard(el, parseReport(rest), e.viewport?.columns)
      return shown.length ? el.Box({ flexDirection: 'column', children: [stepList(el, shown, { frame, root }), card] }) : card
    }
    const isNarration = hiddenReplies.has(e.requestId)
    if (!events.length && !isNarration) return next(e)
    const text = isNarration && !showsIn(mode, REPLIES_FROM.narration) ? '' : rest
    return reply(el, shown, text, { isDim: isNarration, frame, root })
  })
}
