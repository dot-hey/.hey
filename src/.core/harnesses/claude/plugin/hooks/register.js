// dotHey's mod for Claude Code: wiring only. Claude Code's events become
// dotHey's (lib/events.js, from the declarations in events.json, core's and
// each plugin's, read through bash hey events:rules); listeners
// (listeners/) turn them into effects, applied here; lib/components.js
// draws what the listeners declared (d003, f006).

import { compile, derive, reactionTo } from './lib/events.js'
import { handle } from './listeners/index.js'
import { initial, labelOf, summary } from './listeners/progress.js'
import { eventCard, indicator, nothing, reply, statusPanel } from './lib/components.js'
import { firstLine, outputText, shortPath } from './lib/format.js'
import { drawn, followed, turnStarted } from './lib/replies.js'

const SESSION_HEADER = '# dotHey session context'
const PANE = 'dothey-status'
// The band's button presses on this digit, typed alone in an empty prompt.
const HOTKEY = '0'
const SOURCE = { harness: 'claude' }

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
// Focus: only dotHey's work shows (the default); off, Claude Code's too.
let isFocused = true
let isWorking = false
let frame = 0
let spinner = null
let columns = 0
let replies = turnStarted()
// The replies a listener hides in focus, and the calls dotHey drew (their
// results fold into their cards).
const hiddenReplies = new Set()
const dotheyCalls = new Set()

// The band as plain text, for VS Code's status line.
function bandLine(current) {
  const parts = ['dotHey', current.status]
  if (stages.current) parts.push(summary(compiled.stages, stages))
  if (current.feature) parts.push(current.feature.id + ' ' + current.feature.name)
  return parts.join(' · ')
}

// What a tool call's row shows: the card of its first event that declares
// one (a listener can declare none, to hide it), and the outcome its result
// events declare.
function shownCall(tool, input, output, isErrored) {
  const before = derive(compiled, 'tool', { tool, input }, SOURCE).map((event) => reactionTo(compiled, event))
  const card = before.map((reaction) => reaction.card).find((one) => one !== undefined)
  if (!card) return null
  const text = outputText(output)
  const after = output === undefined ? [] : derive(compiled, 'result', { tool, input, result: { isError: isErrored }, output: text }, SOURCE).map((event) => reactionTo(compiled, event))
  return { card, outcome: after.map((reaction) => reaction.outcome).find(Boolean) || firstLine(text) }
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

// The session context and the status, read again from bash hey.
async function refresh($) {
  const answer = await heyJson($, ['hooks:run', 'SessionStart', '--harness', 'claude'], '{"hook_event_name":"SessionStart","source":"startup"}')
  context = answer?.hookSpecificOutput?.additionalContext || ''
  status = await heyJson($, ['status:show', '--json'])
  const surfaces = await $.session.surfaces()
  if (status && surfaces.includes('vscode') && !surfaces.includes('terminal')) await $.ui.status(bandLine(status))
  $.ui.invalidate('ui.render')
}

// Starts or stops the spinners' timer as Claude works.
function setWorking($, value) {
  isWorking = value
  spinner?.cancel()
  spinner = value
    ? $.clock.every(100, () => {
        frame += 1
        if (isPaneOpen || stages.current || step) $.ui.invalidate('ui.render')
      })
    : null
}

// Hands <events> to the listeners and applies their effects.
async function publish($, events) {
  if (!events.length) return
  const effects = handle(compiled, events, { stages: compiled.stages, state: stages, steps: compiled.steps, isPanelOpen: isPaneOpen }, reactionTo)
  for (const effect of effects) {
    if (effect.type === 'stage') stages = effect.state
    else if (effect.type === 'toast') await $.ui.toast(effect.text)
    else if (effect.type === 'log') $.ui.log(effect.text)
    else if (effect.type === 'step') step = effect.text
    else if (effect.type === 'refresh') await refresh($)
    else if (effect.type === 'working') setWorking($, effect.isWorking)
    else if (effect.type === 'hide') hiddenReplies.add(effect.id)
  }
  $.ui.invalidate('ui.render')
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
  on('session.start', async ($, e, next) => {
    root = await $.session.root()
    compiled = compile(await heyJson($, ['events:rules', '--json']))
    // Without dotHey's declarations there's nothing to focus on
    if (!compiled.rules.length) isFocused = false
    await publish($, derive(compiled, 'session', {}, SOURCE))
    try {
      await $.command.register({ name: 'hey', description: 'Run a dotHey command (bash hey …) without a turn', argumentHint: '<command> [args]', immediate: true })
      await $.command.register({ name: 'hey-status', description: "Show or hide dotHey's status panel (or press " + HOTKEY + ' in an empty prompt)', immediate: true })
      await $.command.register({ name: 'hey-focus', description: "Show only dotHey's work (on), or Claude Code's too (off); toggles", argumentHint: '[on|off]', immediate: true })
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
  // keeps the system prompt it started with, which may hold an older status
  on('prompt.submit', async ($, e, next) => {
    const current = await heyJson($, ['status:show', '--json'])
    const conversation = await $.session.id()
    if (!current?.message || told.get(conversation) === current.status) return next(e)
    if (current.status !== status?.status) await refresh($)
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

  on('turn.start', async ($, e, next) => {
    replies = turnStarted(replies)
    await publish($, derive(compiled, 'turn-start', {}, { ...SOURCE, turn: e.turnId }))
    return next(e)
  })

  // The reply that ends a turn: its events (a report closes the work), then
  // the turn's end
  on('turn.complete', async ($, e, next) => {
    if (!e.agentId) {
      const source = { ...SOURCE, turn: e.turnId }
      await publish($, [...derive(compiled, 'reply', { text: e.answer }, source), ...derive(compiled, 'turn-end', {}, source)])
    }
    return next(e)
  })

  // Every tool call: the reply it follows, and its events before the call and
  // after it, go to the listeners
  on('tool.call', async ($, e, next) => {
    const before = followed(replies)
    replies = before.replies
    await publish($, [...derive(compiled, before.kind, { id: before.id }, SOURCE), ...derive(compiled, 'tool', { tool: e.tool, input: e }, SOURCE)])
    const result = await next(e)
    await publish($, derive(compiled, 'result', { tool: e.tool, input: e, result, output: outputText(result.result ?? result.output) }, SOURCE))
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

  on('command.run', { command: 'hey-focus' }, async ($, e) => {
    const wanted = (e.args || '').trim()
    isFocused = wanted === 'on' ? true : wanted === 'off' ? false : !isFocused
    $.ui.invalidate('ui.render')
    return { text: isFocused ? "Focus on: only dotHey's work shows." : "Focus off: Claude Code's activity shows too." }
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
    if (!status && !stages.current) return next(e)
    const toggle = () => toggleStatus($)
    return indicator($.ui.resolve(e), compiled.stages, stages, status, { isWorking, frame, toggle, hotkey: HOTKEY })
  })

  on('ui.render', { component: 'Spinner' }, async ($, e, next) => {
    const label = step || labelOf(compiled.stages, stages.current)
    if (!label || (stages.current === 'done' && !step)) return next(e)
    return next({ ...e, props: { ...e.props, suffix: ' · dotHey: ' + label.toLowerCase() + '…' } })
  })

  // A tool call's row: a dotHey card where a listener declares one; in focus,
  // Claude Code's own rows are hidden
  on('ui.render', { component: 'ToolUse' }, async ($, e, next) => {
    const shown = shownCall(e.props.tool, e.props.input || {}, e.props.isRunning ? undefined : e.props.output, e.props.isErrored)
    if (!shown) return isFocused ? nothing($.ui.resolve(e)) : next(e)
    dotheyCalls.add(e.requestId)
    const card = { ...shown.card, path: shortPath(shown.card.path, root) }
    return eventCard($.ui.resolve(e), card, e.props, e.props.isRunning ? '' : shown.outcome, frame)
  })

  on('ui.render', { component: 'ToolResult' }, async ($, e, next) => {
    if (dotheyCalls.has(e.requestId) || isFocused) return nothing($.ui.resolve(e))
    return next(e)
  })

  on('ui.render', { component: 'ToolGroup' }, async ($, e, next) => (isFocused ? nothing($.ui.resolve(e)) : next(e)))
  on('ui.render', { component: 'ToolProgress' }, async ($, e, next) => (isFocused ? nothing($.ui.resolve(e)) : next(e)))

  // A reply: the lines its events declare, a report card; in focus, nothing
  // for one a listener hides
  on('ui.render', { component: 'AssistantMessage' }, async ($, e, next) => {
    replies = drawn(replies, e.requestId, isWorking)
    const lines = derive(compiled, 'text', { text: e.props.text }, SOURCE).map((event) => ({ line: event.line, shown: reactionTo(compiled, event).line })).filter((one) => one.shown)
    const isReport = derive(compiled, 'reply', { text: e.props.text }, SOURCE).some((event) => reactionTo(compiled, event).card?.view === 'report')
    const isHidden = isFocused && hiddenReplies.has(e.requestId) && !isReport
    if (!lines.length && !isReport && !isHidden) return next(e)
    return reply($.ui.resolve(e), lines, e.props.text, { isReport, isHidden })
  })
}
