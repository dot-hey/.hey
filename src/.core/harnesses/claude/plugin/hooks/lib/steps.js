// The steps the transcript shows, from the tool calls behind them. Claude
// Code draws one row per call, so the first call of a step holds the whole
// step and the others draw nothing. Pure: calls in, steps out.

import { derive, reactionTo, rowOfCall } from './events.js'
import { firstLine } from './format.js'
import { showsIn } from './modes.js'

const FIRST_MODE = 'focus'
const ITEMS_FROM = 'default'
const DETAILS_FROM = 'verbose'
const QUESTION_VIEW = 'question'
const FAILED = 'Failed'

// What the listeners' rows say about <call> ({ tool, input, text, output,
// deny, isRunning, isErrored, isInterrupted, hasStage: whether a stage was in
// progress }), whatever the mode, or the plain row of a call that is no fact;
// null when there's none.
export function partsOf(compiled, call, source) {
  const before = derive(compiled, 'tool', { tool: call.tool, input: call.input }, source)
  const result = { isError: call.isErrored, deny: call.deny }
  const after = call.isRunning ? [] : derive(compiled, 'result', { tool: call.tool, input: call.input, result, output: call.text }, source)
  const parts = { title: '', service: '', view: '', from: FIRST_MODE, details: [], items: [], outcome: null, isRunning: Boolean(call.isRunning) }
  let isDeclared = false
  for (const row of before.map((event) => reactionTo(compiled, event).row)) {
    if (!row) continue
    isDeclared = true
    const from = (!call.hasStage && row.fromWithoutStage) || row.from || FIRST_MODE
    if (!parts.title && row.title) Object.assign(parts, { title: row.title, service: row.service || '', from, view: row.view || '' })
    add(parts, row, '')
  }
  // What a result says wins: a refused call is about the rule, not the call
  for (const row of after.map((event) => reactionTo(compiled, event).row)) {
    if (!row) continue
    isDeclared = true
    if (row.title) Object.assign(parts, { title: row.title, from: row.from || FIRST_MODE, details: [], items: [] })
    add(parts, row, call.text)
  }
  if (!isDeclared) {
    // A fact with no row is hidden on purpose; only other calls get a plain one
    const isFact = before.length > 0 || after.length > 0
    const row = isFact ? null : rowOfCall(compiled, call.tool, call.input)
    if (!row) return null
    Object.assign(parts, { title: row.title, service: row.service || '', from: row.from || FIRST_MODE, view: row.view || '' })
    add(parts, row, call.text)
  }
  // A failure nothing else tells
  if (call.isErrored && !parts.outcome) parts.outcome = { text: firstLine(call.text) || FAILED, isError: true, from: ITEMS_FROM }
  if (call.isInterrupted) parts.outcome = { text: 'Interrupted', isError: true, from: parts.from }
  if (parts.view === QUESTION_VIEW) parts.questions = questionsOf(call)
  return parts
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

// Every call's step in <mode>, by the call's id: the step on the first call
// of it, null on the rest and on calls that show nothing. <entries> are calls
// ({ id, parts }) and breaks ({ breaksFrom }: what shows between steps, from
// that mode on).
export function layout(entries, mode) {
  const steps = new Map()
  let current = null
  for (const entry of entries) {
    if (entry.breaksFrom) {
      if (showsIn(mode, entry.breaksFrom)) current = null
      continue
    }
    const step = stepIn(entry.parts, mode)
    if (step && current && joins(current, step)) {
      merge(current, step)
      steps.set(entry.id, null)
      continue
    }
    steps.set(entry.id, step)
    if (step) current = step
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
