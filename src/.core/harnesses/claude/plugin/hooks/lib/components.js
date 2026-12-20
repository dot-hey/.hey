// dotHey's interface building blocks. Each takes the elements a render site
// resolved (`el`, from $.ui.resolve(e)) and plain data, and returns a tree,
// so every drawing goes through the same tokens (theme.js).

import { CARD, ICONS, PANEL, ROLES, SPINNER } from './theme.js'
import { indexOf } from '../listeners/progress.js'
import { linkPieces } from './report.js'
import { clip } from './format.js'
import { spentText } from './usage.js'

// The most characters of one line of a step, and the most items it lists
// before it counts the rest.
const LINE_LIMIT = 200
const ITEM_LIMIT = 8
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

// A piece of text in one of the theme's roles.
export function span(el, role, text, extra = {}) {
  return el.Text({ ...(ROLES[role] || {}), ...extra, children: [String(text)] })
}

// One line of spans.
export function line(el, parts, extra = {}) {
  return el.Box({ flexDirection: 'row', columnGap: 1, ...extra, children: parts.filter(Boolean) })
}

// Nothing to draw.
export function nothing(el) {
  return el.Box({ height: 0, children: [] })
}

const spin = (frame) => SPINNER[frame % SPINNER.length]

// A line under a step, its icon indented.
function under(el, role, icon, text) {
  return line(el, [span(el, role, icon), span(el, role === 'muted' ? 'muted' : 'text', clip(text, LINE_LIMIT))], { paddingLeft: 2 })
}

// A step (lib/steps.js): its title, then what it ran, found and came to, one
// line each. Paths under <root> are shown from it.
export function stepBlock(el, step, { frame = 0, root = '' } = {}) {
  // While it's asked, Claude Code's own dialog shows it
  if (step.view === 'question') return step.isRunning ? nothing(el) : questionBlock(el, step.questions)
  const short = (text) => (root ? text.split(root + '/').join('') : text)
  const rows = []
  if (step.title) {
    const service = step.service ? span(el, 'title', '[' + step.service + ']') : null
    // Its state: turning while it runs, then done or failed
    const hasFailed = Boolean(step.outcome?.isError)
    const icon = step.isRunning ? span(el, 'next', spin(frame)) : span(el, hasFailed ? 'error' : 'success', hasFailed ? ICONS.error : ICONS.success)
    rows.push(line(el, [icon, service, span(el, 'title', clip(short(step.title), LINE_LIMIT))]))
  }
  for (const text of [...step.details, ...step.items.slice(0, ITEM_LIMIT)]) rows.push(under(el, 'muted', ICONS.item, short(text)))
  if (step.items.length > ITEM_LIMIT) rows.push(under(el, 'muted', ICONS.item, step.items.length - ITEM_LIMIT + ' more'))
  if (step.outcome && !step.isRunning) {
    const { isError, text } = step.outcome
    rows.push(under(el, isError ? 'error' : 'success', isError ? ICONS.error : ICONS.success, short(text)))
  }
  return el.Box({ flexDirection: 'column', ...(step.title ? { marginTop: 1 } : {}), children: rows })
}

// What Claude asked, and what the person answered.
function questionBlock(el, questions) {
  const rows = questions.flatMap(({ question, answer }) => [
    line(el, [span(el, 'title', ICONS.question), span(el, 'title', question)]),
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

// What's under way, in place of Claude Code's spinner.
export function currentStep(el, label, frame) {
  return line(el, [span(el, 'next', spin(frame)), span(el, 'title', label)], { marginTop: 1 })
}

// A reply's text under the steps its lines became; dim when it's narration.
export function reply(el, steps, text, { isDim = false, ...options } = {}) {
  const children = steps.map((step) => stepBlock(el, step, options))
  if (text) children.push(el.Markdown({ text, ...(isDim ? { dimColor: true } : {}) }))
  if (!children.length) return nothing(el)
  return children.length === 1 ? children[0] : el.Box({ flexDirection: 'column', children })
}

// A results card's value, its links underlined.
function cardValue(el, role, value) {
  const pieces = linkPieces(value).map((piece) => (piece.href ? el.Text({ underline: true, children: [el.Link({ href: piece.href, label: piece.text })] }) : piece.text))
  return el.Box({ flexShrink: 1, children: [el.Text({ ...ROLES[role], wrap: 'wrap', children: pieces })] })
}

function cardRow(el, label, value, role = 'text') {
  return el.Box({ flexDirection: 'row', children: [el.Box({ width: LABEL_WIDTH, flexShrink: 0, children: [span(el, 'title', label)] }), cardValue(el, role, value)] })
}

// The card that reports finished work (lib/report.js): the outcome and its
// state, the rows that apply, with the mod's own after them (<facts>, { label,
// value } too), the heads-ups and the action; the rest goes under it. Each
// on one line, cut to fit, and only the first ones.
export function reportCard(el, report, columns = 0, facts = []) {
  const width = Math.max(LABEL_WIDTH * 2, Math.min(CARD_WIDTH, (columns || CARD_WIDTH) - CARD_FRAME))
  const rule = () => span(el, 'muted', '─'.repeat(width - CARD_FRAME), { wrap: 'truncate-end' })
  const title = 'Report' + (report.title ? ' · ' + report.title : '')
  const state = (report.hasFailed ? ICONS.error + ' ' : '') + report.state
  const children = [el.Box({ flexDirection: 'row', justifyContent: 'space-between', columnGap: 2, children: [span(el, 'title', title), span(el, report.hasFailed ? 'error' : 'title', state)] })]
  const fit = (text) => clip(text, width - CARD_FRAME - LABEL_WIDTH)
  const rows = [...report.rows.slice(0, CARD_ROWS - facts.length), ...facts]
  if (rows.length) children.push(rule(), ...rows.map((row) => cardRow(el, row.label, fit(row.value))))
  const headsUp = report.headsUp.slice(0, CARD_HEADS_UP)
  if (headsUp.length) {
    const isList = headsUp.length > 1
    children.push(rule(), ...headsUp.map((text, index) => cardRow(el, index ? '' : HEADS_UP, fit(isList ? index + 1 + '. ' + text : text))))
  }
  if (report.actions.length) children.push(rule(), cardRow(el, ACTION, fit(report.actions[0])))
  const card = el.Box({ ...CARD, flexDirection: 'column', width, children })
  const parts = report.outside ? [card, el.Markdown({ text: report.outside })] : [card]
  return el.Box({ flexDirection: 'column', marginTop: 1, rowGap: 1, children: parts })
}

// The stages as a vertical stepper: done, current (spinning while Claude
// works), and still to come; under each, what it <spent> (lib/usage.js).
export function stepper(el, stages, state, { isWorking = false, frame = 0, spent = new Map() } = {}) {
  const current = indexOf(stages, state.current)
  const row = (stage, index) => {
    if (index === current) {
      const bullet = isWorking && stage.id !== 'done' ? spin(frame) : ICONS.current
      return line(el, [span(el, stage.id === 'done' ? 'success' : 'next', bullet), span(el, 'title', stage.label)])
    }
    if (state.reached.includes(stage.id) || (current >= 0 && index < current)) return line(el, [span(el, 'success', ICONS.done), span(el, 'secondary', stage.label)])
    return line(el, [span(el, 'muted', ICONS.pending), span(el, 'muted', stage.label)])
  }
  const numbers = (stage) => (spent.has(stage.id) ? [line(el, [span(el, 'muted', spentText(spent.get(stage.id)))], { paddingLeft: 2 })] : [])
  return el.Box({ flexDirection: 'column', children: stages.flatMap((stage, index) => [row(stage, index), ...numbers(stage)]) })
}

// A progress bar of <width> cells for <done> of <total>.
export function bar(el, done, total, width = 16) {
  const filled = total > 0 ? Math.round((Math.max(done, 0) / total) * width) : 0
  return line(el, [span(el, 'next', '━'.repeat(filled)), span(el, 'muted', '─'.repeat(width - filled))], { columnGap: 0 })
}

// The status panel: the feature, the bar, the stepper with what each stage
// <spent> and their <total>, the session's <measures> ([label, value] lines),
// and its <notices> ({ role, icon, text }).
export function statusPanel(el, stages, state, status, options = {}) {
  const children = [line(el, [span(el, 'brand', ICONS.brand + ' dotHey'), span(el, 'heading', 'Status'), status?.status ? span(el, status.status === 'READY' ? 'success' : 'warning', status.status) : null])]
  if (status?.feature) children.push(line(el, [span(el, 'command', status.feature.id), span(el, 'secondary', status.feature.name)]))
  children.push(bar(el, indexOf(stages, state.current) + 1, stages.length))
  children.push(state.current ? stepper(el, stages, state, options) : span(el, 'muted', 'Nothing in progress yet.'))
  const { spent, total, measures = [], notices = [] } = options
  if (spent?.size) children.push(line(el, [span(el, 'title', 'Total'), span(el, 'text', spentText(total))]))
  if (measures.length) children.push(el.Box({ flexDirection: 'column', children: measures.map(([label, value]) => line(el, [span(el, 'title', label), span(el, 'text', value)])) }))
  if (notices.length) children.push(el.Box({ flexDirection: 'column', children: notices.map(({ role, icon, text }) => line(el, [span(el, role, icon), span(el, 'text', text)])) }))
  return el.Box({ ...PANEL, flexDirection: 'column', rowGap: 1, children })
}

// The one-line indicator above the prompt, with the panel's toggle.
export function indicator(el, stages, state, status, { isWorking = false, frame = 0, toggle, hotkey = '0' } = {}) {
  const parts = [span(el, 'brand', ICONS.brand + ' dotHey')]
  if (status?.status) parts.push(span(el, status.status === 'READY' ? 'success' : 'warning', status.status))
  if (state.current) {
    const current = indexOf(stages, state.current)
    const bullet = isWorking && state.current !== 'done' ? spin(frame) : ICONS.current
    parts.push(span(el, 'muted', ICONS.separator), span(el, 'next', bullet), span(el, 'title', current + 1 + '/' + stages.length + ' ' + stages[current].label))
  }
  if (status?.feature) parts.push(span(el, 'muted', ICONS.separator), span(el, 'command', status.feature.id), span(el, 'secondary', status.feature.name))
  if (toggle) parts.push(span(el, 'muted', ICONS.separator), el.Button({ key: 'status', label: 'status', hotkey, plain: true, dimColor: true, onPress: toggle }))
  return line(el, parts, { flexWrap: 'nowrap' })
}
