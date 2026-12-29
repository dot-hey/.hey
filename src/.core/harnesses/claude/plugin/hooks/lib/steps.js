// The steps the transcript shows, from the tool calls behind them. Claude
// Code draws one row per call, and a call may make several steps, so the row
// where a step starts holds the whole of it. Pure: calls in, steps out.

import { BACKGROUND_VIEW, STARTED, isLaunched, taskName } from './background.js'
import { plainText } from './card.js'
import { mergedChanges, withChanges } from './changes.js'
import { derive, reactionTo, rowOfCall } from './events.js'
import { firstLine, sentence, wordsOf } from './format.js'
import { commandsOf } from './shell.js'
import { FOCUSED, showsIn } from './modes.js'

// What was read, and the commands behind a step, show from here on.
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
// One left in the background is told as that alone.
export function partsOf(compiled, call, source) {
  const before = derive(compiled, 'tool', { tool: call.tool, input: call.input }, source)
  const result = { isError: call.isErrored, deny: call.deny, result: call.output }
  const after = call.isRunning ? [] : derive(compiled, 'result', { tool: call.tool, input: call.input, result, output: call.text }, source)
  const commands = typeof call.input?.command === 'string' ? commandsOf(call.input.command) : []
  const parts = new Map()
  const isShown = () => [...parts.values()].some((part) => part.title && showsIn(FOCUSED, part.from))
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
    if (failed) failed.outcome = { text: plainText(firstLine(call.text)) || FAILED, isError: true }
  }
  // A refused call did nothing of what its steps say
  if (call.deny) for (const part of parts.values()) part.outcome ??= { text: '', isError: true }
  const last = [...parts.values()].at(-1)
  if (call.isInterrupted && last) last.outcome = { text: 'Interrupted', isError: true, from: last.from }
  if (!call.isRunning && !call.isErrored && isLaunched(call.output)) {
    const known = before.length ? [...parts.values()].find((part) => part.title)?.title : ''
    parts.clear()
    parts.set(BACKGROUND_VIEW, launchedPart(call, known))
  }
  if (call.restored) {
    if (!parts.size) plain(compiled, parts, call)
    const changed = [...parts.values()].at(-1)
    if (changed) changed.outcome = { text: plainText('Put back: ' + call.restored), isError: true }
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

const newPart = (call) => ({ title: '', service: '', target: '', view: '', from: FOCUSED, details: [], sources: [], items: [], changes: new Map(), outcome: null, isRunning: Boolean(call.isRunning) })

// The part of a <call> whose work goes on in the background, <known> being
// dotHey's title for it.
const launchedPart = (call, known) => ({ ...newPart(call), title: STARTED, target: taskName(call.input, known), view: BACKGROUND_VIEW, details: [plainText(call.input?.command)].filter(Boolean) })

// What names a part, from its <row>.
const nameOf = (row, from) => ({ title: plainText(row.title), service: plainText(row.service), target: plainText(row.target), from: from || FOCUSED, view: row.view || '' })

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
  if (isNew && row.title) Object.assign(part, nameOf(row, (!call.hasStage && row.fromWithoutStage) || row.from))
  add(part, row, event.payload.output || '', call)
}

function plain(compiled, parts, call) {
  const row = rowOfCall(compiled, call.tool, call.input)
  if (!row) return
  const part = { ...newPart(call), ...nameOf(row, row.from) }
  add(part, row, call.text, call)
  parts.set(PLAIN, part)
}

// Adds what <row> declares of <call> to <part>.
function add(part, row, output, call) {
  const [detail, source, item, outcome] = [row.detail, row.source, row.item, row.outcome].map(plainText)
  if (detail) part.details.push(detail)
  if (source) part.sources.push(source)
  if (item) part.items.push({ text: item, from: row.itemFrom })
  for (const text of linesOf(row.lines, output)) part.items.push({ text, from: row.lines.from })
  // A file is told as changed once it surely is
  if (row.change && !call.isRunning && !call.isErrored) part.changes.set(row.change, withChanges(new Map(), call.output).get(row.change) ?? null)
  if (outcome) part.outcome = { text: outcome, isError: Boolean(row.isError) }
}

// $<name> in <item>, from a match's named <groups>, label being its slug in
// words.
function filledFrom(item, groups) {
  const fields = { ...groups, label: sentence(wordsOf(groups?.slug)) }
  return item.replace(/\$<(\w+)>/g, (_, name) => fields[name] ?? '')
}

// The lines of <output> a row asks for ({ pattern, item, max }): <item> filled
// from the pattern's named groups, else its first group or the whole match,
// each once.
function linesOf(lines, output) {
  if (!lines?.pattern || !output) return []
  let pattern
  try {
    pattern = new RegExp(lines.pattern)
  } catch {
    return []
  }
  const found = output.split('\n').map((line) => pattern.exec(line)).filter(Boolean).map((match) => plainText(lines.item ? filledFrom(lines.item, match.groups) : (match[1] ?? match[0])))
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
    target: parts.target,
    view: parts.view,
    questions: parts.questions || [],
    details: showsIn(mode, DETAILS_FROM) ? [...parts.details] : [],
    sources: showsIn(mode, DETAILS_FROM) ? [...parts.sources] : [],
    items: parts.items.filter((item) => showsIn(mode, item.from)).map((item) => item.text),
    changes: new Map(parts.changes),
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

// A step goes on with the same title, on the same target or one that names
// none; what has no title is an item of it.
function joins(current, step) {
  if (current.view || step.view) return false
  return !step.title || (step.title === current.title && step.service === current.service && (!step.target || step.target === current.target))
}

function merge(current, step) {
  current.details.push(...step.details)
  current.sources = [...new Set([...current.sources, ...step.sources])]
  current.items = [...new Set([...current.items, ...step.items])]
  current.changes = mergedChanges(current.changes, step.changes)
  current.outcome = step.outcome || current.outcome
  current.isRunning = current.isRunning || step.isRunning
}
