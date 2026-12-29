// dotHey's interface building blocks. Each takes the elements a render site
// resolved (`el`, from $.ui.resolve(e)) and plain data, and returns a tree,
// so every drawing goes through the same tokens (theme.js).

import { ANSWER, CARD, COLORS, ICONS, LABEL, MESSAGE, ROLES } from './theme.js'
import { DONE, shown, summary } from '../listeners/progress.js'
import { BACKGROUND_VIEW } from './background.js'
import { DEFAULT_TITLE, linkPieces, plainText } from './card.js'
import { linesText } from './changes.js'
import { clip, duration } from './format.js'
import { spentText } from './usage.js'

// The most characters of one line of a step, and the most items it lists
// before it counts the rest.
const LINE_LIMIT = 200
const ITEM_LIMIT = 8
const SEPARATOR = ' · '
// The results card: its widest, what its border and padding take, and the
// column its labels fill.
const CARD_WIDTH = 78
const CARD_FRAME = 4
const LABEL_WIDTH = 13
const HEADS_UP = 'Heads-up:'
const ACTION = 'Action:'
// A card is a quick report: this many rows and heads-ups at most, one line each.
const CARD_ROWS = 6
const CARD_HEADS_UP = 3
// The results a card needs to be a table: with fewer, it's a box.
const TABLE_RESULTS = 2
// The status that means dotHey is ready.
export const READY = 'READY'

// A piece of text in one of the theme's roles.
export function span(el, role, text, extra = {}) {
  return el.Text({ ...(ROLES[role] || {}), ...extra, children: [String(text)] })
}

// An icon in <role>, in the color of what it means, when it means one.
export function icon(el, role, glyph) {
  return span(el, role, glyph, COLORS[role] ? { color: COLORS[role] } : {})
}

// One line of spans.
export function line(el, parts, extra = {}) {
  return el.Box({ flexDirection: 'row', columnGap: 1, ...extra, children: parts.filter(Boolean) })
}

// Nothing to draw.
export function nothing(el) {
  return el.Box({ height: 0, children: [] })
}

// A line under a step, its icon indented: a result's in one color as a whole.
const UNDER_TEXT = { muted: 'muted', error: 'error', success: 'outcome' }
function under(el, role, glyph, text) {
  return line(el, [icon(el, role, glyph), span(el, UNDER_TEXT[role] || 'text', clip(text, LINE_LIMIT))], { paddingLeft: 2 })
}

// <texts> on one line: the first ones that fit, the rest counted.
function joined(texts) {
  const kept = []
  let length = 0
  for (const text of texts) {
    length += text.length + SEPARATOR.length
    if (kept.length && (length > LINE_LIMIT / 2 || kept.length === ITEM_LIMIT)) break
    kept.push(text)
  }
  const rest = texts.length - kept.length
  return [...kept, ...(rest ? [rest + ' more'] : [])].join(SEPARATOR)
}

// A step's mark: a dot, plain while it runs, then in the color of how it ended.
function markOf(el, step) {
  if (step.isRunning) return span(el, 'text', ICONS.step)
  if (step.view === BACKGROUND_VIEW && !step.outcome) return icon(el, 'info', ICONS.background)
  return icon(el, step.outcome?.isError ? 'error' : 'success', ICONS.step)
}

// A step (lib/steps.js): its title and what it acts on, then the command
// behind it, what it read, what it found or changed, and what it came to.
// Paths under <root> are shown from it.
export function stepBlock(el, step, { root = '' } = {}) {
  // While it's asked, Claude Code's own dialog shows it
  if (step.view === 'question') return step.isRunning ? nothing(el) : questionBlock(el, step.questions)
  const short = (text) => (root ? text.split(root + '/').join('') : text)
  const rows = []
  if (step.title) {
    const service = step.service ? el.Text({ ...LABEL, children: ['[' + step.service + ']'] }) : null
    const target = step.target ? span(el, 'muted', clip(short(step.target), LINE_LIMIT / 2)) : null
    rows.push(line(el, [markOf(el, step), service, span(el, step.outcome?.isError ? 'error' : 'title', clip(short(step.title), LINE_LIMIT)), step.view === BACKGROUND_VIEW && target ? span(el, 'muted', SEPARATOR.trim()) : null, target]))
  }
  for (const text of step.details) rows.push(under(el, 'muted', ICONS.command, short(text)))
  if (step.sources.length) rows.push(under(el, 'muted', ICONS.item, joined(step.sources.map(short))))
  const changes = [...step.changes].map(([file, lines]) => [plainText(short(file)), linesText(lines)].filter(Boolean).join(' '))
  const found = [...step.items, ...changes]
  for (const text of found.slice(0, ITEM_LIMIT)) rows.push(under(el, 'muted', ICONS.item, short(text)))
  if (found.length > ITEM_LIMIT) rows.push(under(el, 'muted', ICONS.item, found.length - ITEM_LIMIT + ' more'))
  if (step.outcome?.text && !step.isRunning) {
    const { isError, text } = step.outcome
    rows.push(under(el, isError ? 'error' : 'success', isError ? ICONS.error : ICONS.success, short(text)))
  }
  return el.Box({ flexDirection: 'column', ...(step.title ? { marginTop: 1 } : {}), children: rows })
}

// A background task's <ending> (lib/background.js): how it ended, its name and
// how long it took, and under it what else there is to say.
export function taskEnding(el, { title, role, icon: glyph, name, ms, note }) {
  const said = [name ? span(el, 'text', clip(name, LINE_LIMIT / 2)) : null, ms ? span(el, 'muted', duration(ms)) : null].filter(Boolean)
  const parts = said.flatMap((part) => [span(el, 'muted', SEPARATOR.trim()), part])
  const rows = [line(el, [icon(el, role, ICONS[glyph]), span(el, role === 'error' ? 'error' : 'title', title), ...parts])]
  if (note) rows.push(under(el, 'muted', ICONS.item, note))
  return el.Box({ flexDirection: 'column', marginTop: 1, children: rows })
}

// What Claude asked, and what the person answered.
function questionBlock(el, questions) {
  const rows = questions.flatMap(({ question, answer }) => [
    line(el, [span(el, 'question', ICONS.question), span(el, 'question', question)]),
    answer ? line(el, [span(el, 'title', ICONS.answer), span(el, 'value', answer)]) : null,
  ])
  return el.Box({ flexDirection: 'column', marginTop: 1, children: rows.filter(Boolean) })
}

// Steps one under another.
export function stepList(el, steps, options) {
  if (!steps.length) return nothing(el)
  if (steps.length === 1) return stepBlock(el, steps[0], options)
  return el.Box({ flexDirection: 'column', children: steps.map((step) => stepBlock(el, step, options)) })
}

// What's under way, in place of Claude Code's spinner: its mark alone until
// there's a <label> to say. <mark> is the spinner's frame.
export function currentStep(el, label, mark) {
  return line(el, [span(el, 'next', mark), label ? span(el, 'title', label) : null], { marginTop: 1 })
}

// Claude's <text> between two steps: a plain dot, and the text dimmed.
export function narration(el, text) {
  const body = el.Box({ flexDirection: 'column', flexShrink: 1, children: [el.Markdown({ text, dimColor: true })] })
  return line(el, [span(el, 'muted', ICONS.step), body], { marginTop: 1 })
}

// What the person typed, and Claude's answer.
export const messageBox = (el, body) => el.Box({ ...MESSAGE, flexDirection: 'column', marginTop: 1, children: [body] })
export const answerBox = (el, body) => el.Box({ ...ANSWER, flexDirection: 'column', marginTop: 1, children: [body] })

// A reply's <text>; nothing when none is left of it.
export function reply(el, text, { isNarration = false } = {}) {
  if (!text) return nothing(el)
  return isNarration ? narration(el, text) : el.Markdown({ text })
}

// A results card's value, its links underlined.
function cardValue(el, role, value) {
  const pieces = linkPieces(value).map((piece) => (piece.href ? el.Text({ underline: true, children: [el.Link({ href: piece.href, label: piece.text })] }) : piece.text))
  return el.Box({ flexShrink: 1, children: [el.Text({ ...ROLES[role], wrap: 'wrap', children: pieces })] })
}

function cardRow(el, label, value, role = 'text') {
  return el.Box({ flexDirection: 'row', children: [el.Box({ width: LABEL_WIDTH, flexShrink: 0, children: [span(el, 'title', label)] }), cardValue(el, role, value)] })
}

// The results card (lib/card.js): a table when there are several results to
// tell, a box otherwise.
export function reportCard(el, report, columns = 0) {
  const results = report.rows.filter((row) => !row.isSpent).length
  return results >= TABLE_RESULTS ? reportTable(el, report, columns) : reportBox(el, report, columns)
}

const widthOf = (columns) => Math.max(LABEL_WIDTH * 2, Math.min(CARD_WIDTH, (columns || CARD_WIDTH) - CARD_FRAME))

// The outcome and its state on one line, and what else there is to say.
function reportBox(el, report, columns) {
  const width = widthOf(columns)
  const inside = width - CARD_FRAME
  const state = clip(report.state, LABEL_WIDTH * 2)
  const mark = report.hasFailed ? ICONS.failed : ICONS.finished
  // The icon takes two cells, and each of the four texts a space before it
  const title = clip(report.title || DEFAULT_TITLE, Math.max(LABEL_WIDTH, inside - state.length - 7))
  const fit = (text) => clip(text, inside - LABEL_WIDTH)
  const rows = report.rows.filter((row) => !row.isSpent).map((row) => cardRow(el, row.label, fit(row.value), row.role))
  if (report.headsUp.length) rows.push(cardRow(el, HEADS_UP, fit(report.headsUp[0])))
  if (report.actions.length) rows.push(cardRow(el, ACTION, fit(report.actions[0])))
  const outcome = line(el, [span(el, 'text', mark), span(el, 'title', title), span(el, 'muted', ICONS.separator), span(el, report.hasFailed ? 'error' : 'success', state)])
  return el.Box({ ...CARD, flexDirection: 'column', marginTop: 1, width, children: [outcome, ...rows] })
}

// The outcome and its state, the rows that apply, the heads-ups and the
// action. Each on one line, cut to fit, and only the first ones.
function reportTable(el, report, columns) {
  const width = widthOf(columns)
  const rule = () => span(el, 'muted', '─'.repeat(width - CARD_FRAME), { wrap: 'truncate-end' })
  const state = clip((report.hasFailed ? ICONS.error + ' ' : '') + report.state, LABEL_WIDTH * 2)
  const titleWidth = width - CARD_FRAME - state.length - 2
  const title = report.title ? [span(el, 'title', DEFAULT_TITLE + ' ·'), span(el, 'title', clip(report.title, titleWidth - DEFAULT_TITLE.length - 3))] : [span(el, 'title', DEFAULT_TITLE)]
  const children = [el.Box({ flexDirection: 'row', justifyContent: 'space-between', columnGap: 2, children: [line(el, title), span(el, report.hasFailed ? 'error' : 'success', state)] })]
  const fit = (text) => clip(text, width - CARD_FRAME - LABEL_WIDTH)
  const rows = report.rows.slice(0, CARD_ROWS)
  if (rows.length) children.push(rule(), ...rows.map((row) => cardRow(el, row.label, fit(row.value), row.role)))
  const headsUp = report.headsUp.slice(0, CARD_HEADS_UP)
  if (headsUp.length) {
    const isList = headsUp.length > 1
    children.push(rule(), ...headsUp.map((text, index) => cardRow(el, index ? '' : HEADS_UP, fit(isList ? index + 1 + '. ' + text : text))))
  }
  if (report.actions.length) children.push(rule(), cardRow(el, ACTION, fit(report.actions[0])))
  return el.Box({ ...CARD, flexDirection: 'column', marginTop: 1, width, children })
}

// The stages of the work as a vertical stepper: reached, current (with <mark>,
// the spinner's frame, while Claude works), and planned; under each, what it <spent> (lib/usage.js).
export function stepper(el, stages, state, { isWorking = false, mark = ICONS.current, spent = new Map() } = {}) {
  const row = (stage) => {
    if (stage.id === state.current) {
      const bullet = isWorking && stage.id !== DONE ? mark : ICONS.current
      return line(el, [stage.id === DONE ? icon(el, 'success', bullet) : span(el, 'next', bullet), span(el, 'title', stage.label)])
    }
    if (state.reached.includes(stage.id)) return line(el, [icon(el, 'success', ICONS.done), span(el, 'secondary', stage.label)])
    return line(el, [span(el, 'muted', ICONS.pending), span(el, 'muted', stage.label)])
  }
  const numbers = (stage) => (spent.has(stage.id) ? [line(el, [span(el, 'muted', spentText(spent.get(stage.id)))], { paddingLeft: 2 })] : [])
  return el.Box({ flexDirection: 'column', children: shown(stages, state).flatMap((stage) => [row(stage), ...numbers(stage)]) })
}

// A progress bar of <width> cells for <done> of <total>.
export function bar(el, done, total, width = 16) {
  const filled = total > 0 ? Math.round((Math.max(done, 0) / total) * width) : 0
  return line(el, [span(el, 'next', '━'.repeat(filled)), span(el, 'muted', '─'.repeat(width - filled))], { columnGap: 0 })
}

// The one-line indicator above the prompt.
export function indicator(el, stages, state, status, { isWorking = false, mark = ICONS.current } = {}) {
  const parts = [span(el, 'brand', ICONS.brand + ' dotHey')]
  if (status?.status) parts.push(span(el, status.status === READY ? 'success' : 'warning', status.status))
  const work = summary(stages, state)
  if (work) {
    const bullet = isWorking && state.current !== DONE ? mark : ICONS.current
    parts.push(span(el, 'muted', ICONS.separator), span(el, 'next', bullet), span(el, 'title', work))
  }
  if (status?.feature) parts.push(span(el, 'muted', ICONS.separator), span(el, 'command', status.feature.id), span(el, 'secondary', status.feature.name))
  return line(el, parts, { flexWrap: 'nowrap' })
}
