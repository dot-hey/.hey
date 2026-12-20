// The steps the transcript shows, from the tool calls behind them. Claude
// Code draws one row per call, and a call may make several steps, so the row
// where a step starts holds the whole of it. Pure: calls in, steps out.

import { derive, reactionTo, rowOfCall } from './events.js'
import { firstLine } from './format.js'
import { commandsOf } from './shell.js'
import { showsIn } from './modes.js'

const FIRST_MODE = 'focus'
const ITEMS_FROM = 'default'
const DETAILS_FROM = 'verbose'
const QUESTION_VIEW = 'question'
const FAILED = 'Failed'

// Where a call is, from its row's <props>: writing (the model still writes it),
// waiting (written, and not running yet), running, or finished. isRunning is
// false both before a call runs and after it: only its output says which.
export function stateOf({ input, output, isRunning, isErrored, isInterrupted }) {
  if (isRunning) return 'running'
  if (isErrored || isInterrupted || output != null) return 'finished'
  return Object.keys(input || {}).length ? 'waiting' : 'writing'
}

// What the listeners' rows say about <call> ({ tool, input, text, output,
// deny, isRunning, isErrored, isInterrupted, hasStage: whether a stage was in
// progress }), whatever the mode: one part for each step it makes, in order,
// as a shell call may hold several commands. A part never gives way to another
// as the call goes on, so what was shown keeps its place and its title. A call
// whose changes dotHey's watch put back ({ restored }: the files) ends with that.
export function partsOf(compiled, call, source) {
  const before = derive(compiled, 'tool', { tool: call.tool, input: call.input }, source)
  const result = { isError: call.isErrored, deny: call.deny, result: call.output }
  const after = call.isRunning ? [] : derive(compiled, 'result', { tool: call.tool, input: call.input, result, output: call.text }, source)
  const commands = typeof call.input?.command === 'string' ? commandsOf(call.input.command) : []
  const parts = new Map()
  const isShown = () => [...parts.values()].some((part) => part.title && showsIn(ITEMS_FROM, part.from))
  for (const event of before) declare(parts, event, reactionTo(compiled, event).row, call)
  // The call's own plain row: for a call that is no fact, or whose commands
  // aren't all facts, when nothing else of it shows
  const isFact = before.length > 0 && commands.every((_, at) => before.some((event) => event.at === at))
  if (!isFact && !isShown()) plain(compiled, parts, call)
  for (const event of after) declare(parts, event, reactionTo(compiled, event).row, call)
  if (call.isErrored && ![...parts.values()].some((part) => part.outcome)) {
    // A failure nothing else tells: of one of several commands, the call's
    const isOneCommands = new Set(commands.map((one) => one.pipeline)).size < 2
    if (!parts.has(PLAIN) && (!isOneCommands || !parts.size)) plain(compiled, parts, call)
    const failed = parts.get(PLAIN) || [...parts.values()].at(-1)
    if (failed) failed.outcome = { text: firstLine(call.text) || FAILED, isError: true, from: ITEMS_FROM }
  }
  const last = [...parts.values()].at(-1)
  if (call.isInterrupted && last) last.outcome = { text: 'Interrupted', isError: true, from: last.from }
  if (call.restored) {
    if (!parts.size) plain(compiled, parts, call)
    const changed = [...parts.values()].at(-1)
    if (changed) changed.outcome = { text: 'Put back: ' + call.restored, isError: true, from: FIRST_MODE }
  }
  for (const part of parts.values()) if (part.view === QUESTION_VIEW) part.questions = questionsOf(call)
  return [...parts.values()]
}

const PLAIN = 'plain'

// The files the watch put back, from its notice among what the hooks told
// Claude (guarantees/watch.sh); empty when it had nothing to.
export function restoredIn(contexts) {
  const notice = (contexts || []).find((text) => /^\s*HEY-G-RESTORED\b/.test(text))
  return /\bPut back: ([\s\S]+?)\.(?: The changed files are in |\s*$)/.exec(notice || '')?.[1] || ''
}

const newPart = (call) => ({ title: '', service: '', view: '', from: FIRST_MODE, details: [], items: [], outcome: null, isRunning: Boolean(call.isRunning) })

// Adds the <row> declared for <event> to the part of its command, or to one of
// its own when it has another title.
function declare(parts, event, row, call) {
  if (!row) return
  let key = event.at ?? 'call'
  const title = parts.get(key)?.title
  if (row.title && title && title !== row.title) key += ':' + row.title
  const isNew = !parts.has(key)
  if (isNew) parts.set(key, newPart(call))
  const part = parts.get(key)
  if (isNew && row.title) Object.assign(part, { title: row.title, service: row.service || '', from: (!call.hasStage && row.fromWithoutStage) || row.from || FIRST_MODE, view: row.view || '' })
  add(part, row, event.payload.output || '')
}

function plain(compiled, parts, call) {
  const row = rowOfCall(compiled, call.tool, call.input)
  if (!row) return
  const part = { ...newPart(call), title: row.title, service: row.service || '', from: row.from || FIRST_MODE, view: row.view || '' }
  add(part, row, call.text)
  parts.set(PLAIN, part)
}

// Adds what <row> declares to <parts>.
function add(parts, row, output) {
  const detail = trimmed(row.detail)
  const item = trimmed(row.item)
  const outcome = trimmed(row.outcome)
  if (detail) parts.details.push(detail)
  if (item) parts.items.push({ text: item, from: row.itemFrom || ITEMS_FROM })
  for (const text of linesOf(row.lines, output)) parts.items.push({ text, from: row.lines.from || ITEMS_FROM })
  if (outcome) parts.outcome = { text: outcome, isError: Boolean(row.isError), from: FIRST_MODE }
}

const trimmed = (text) => String(text ?? '').trim()

// The lines of <output> a row asks for ({ pattern, max }): the pattern's first
// group, or the whole match, each once.
function linesOf(lines, output) {
  if (!lines?.pattern || !output) return []
  let pattern
  try {
    pattern = new RegExp(lines.pattern)
  } catch {
    return []
  }
  const found = output.split('\n').map((line) => pattern.exec(line)).filter(Boolean).map((match) => trimmed(match[1] ?? match[0]))
  return [...new Set(found)].slice(0, lines.max || Infinity)
}

// The questions a call asked, each with its answer.
function questionsOf(call) {
  const answers = call.output?.answers || {}
  const asked = Array.isArray(call.input?.questions) ? call.input.questions : []
  return asked.map((one) => ({ question: String(one?.question ?? ''), answer: String(answers[one?.question] ?? '') }))
}

// What <parts> shows in <mode>; null when that's nothing. A failure shows its
// step even where the step itself wouldn't.
export function stepIn(parts, mode) {
  if (!parts) return null
  const hasFailed = Boolean(parts.outcome?.isError) && showsIn(mode, parts.outcome.from)
  if (!showsIn(mode, parts.from) && !hasFailed) return null
  return {
    title: parts.title,
    service: parts.service,
    view: parts.view,
    questions: parts.questions || [],
    details: showsIn(mode, DETAILS_FROM) ? [...parts.details] : [],
    items: parts.items.filter((item) => showsIn(mode, item.from)).map((item) => item.text),
    outcome: parts.outcome,
    isRunning: parts.isRunning,
  }
}

// The steps each call's row draws in <mode>, by the call's id: those it
// starts, none when it goes on with an earlier one or shows nothing. <entries>
// are calls ({ id, parts }) and breaks ({ breaksFrom }: what shows between
// steps, from that mode on).
export function layout(entries, mode) {
  const steps = new Map()
  let current = null
  for (const entry of entries) {
    if (entry.breaksFrom) {
      if (showsIn(mode, entry.breaksFrom)) current = null
      continue
    }
    const own = []
    for (const part of entry.parts) {
      const step = stepIn(part, mode)
      if (!step) continue
      if (current && joins(current, step)) merge(current, step)
      else {
        own.push(step)
        current = step
      }
    }
    steps.set(entry.id, own)
  }
  return steps
}

// A step goes on with the same title; what has no title is an item of it.
function joins(current, step) {
  if (current.view || step.view) return false
  return !step.title || (step.title === current.title && step.service === current.service)
}

function merge(current, step) {
  current.details.push(...step.details)
  current.items = [...new Set([...current.items, ...step.items])]
  current.outcome = step.outcome || current.outcome
  current.isRunning = current.isRunning || step.isRunning
}
