// dotHey's interface building blocks. Each takes the elements a render site
// resolved (`el`, from $.ui.resolve(e)) and plain data, and returns a tree,
// so every drawing goes through the same tokens (theme.js).

import { CARD, ICONS, PANEL, ROLES, SPINNER } from './theme.js'
import { indexOf } from '../listeners/progress.js'
import { clip } from './format.js'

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

// A call's status: running (the spinner's frame), failed, or done.
function statusIcon(el, call, frame) {
  if (call.isRunning) return span(el, 'next', SPINNER[frame % SPINNER.length])
  return call.isErrored ? span(el, 'error', ICONS.error) : span(el, 'success', ICONS.success)
}

// An event shown as a card ({ label, title, detail, path, code }, from its
// listener): what ran, its arguments, its path, how it went, and what it
// reported.
export function eventCard(el, card, call = {}, outcome = '', frame = 0) {
  const rows = [line(el, [statusIcon(el, call, frame), span(el, 'brand', ICONS.brand + ' dotHey'), span(el, 'muted', card.label), span(el, 'command', card.title)])]
  if (card.detail) rows.push(line(el, [span(el, 'muted', '  args'), span(el, card.code ? 'code' : 'value', clip(card.detail, 160))]))
  if (card.path) rows.push(line(el, [span(el, 'muted', '  path'), span(el, 'path', card.path)]))
  if (outcome) rows.push(line(el, [span(el, 'muted', '  ' + ICONS.next), span(el, call.isErrored ? 'error' : 'secondary', clip(outcome, 200))]))
  return el.Box({ ...CARD, flexDirection: 'column', children: rows })
}

// An event shown as one line ({ icon, tone, title }, from its listener).
export function eventLine(el, shown) {
  const tone = shown.tone || 'next'
  return line(el, [span(el, tone, shown.icon || ICONS.bullet), span(el, 'brand', 'dotHey'), span(el, tone === 'success' ? 'success' : 'title', shown.title)])
}

// A reply's text: the lines its events took ({ line, shown }) drawn as
// dotHey lines, the rest as Markdown, or a card when it's a report.
export function reply(el, lines, text, { isReport = false, isHidden = false } = {}) {
  const children = lines.map((one) => eventLine(el, one.shown))
  const rest = String(text || '').split('\n').filter((_, index) => !lines.some((one) => one.line === index)).join('\n').trim()
  if (rest && !isHidden) children.push(isReport ? el.Box({ ...CARD, children: [el.Markdown({ text: rest })] }) : el.Markdown({ text: rest }))
  if (children.length === 1 && !lines.length) return children[0]
  return children.length ? el.Box({ flexDirection: 'column', children }) : nothing(el)
}

// The stages as a vertical stepper: done, current (spinning while Claude
// works), and still to come.
export function stepper(el, stages, state, { isWorking = false, frame = 0 } = {}) {
  const current = indexOf(stages, state.current)
  return el.Box({
    flexDirection: 'column',
    children: stages.map((stage, index) => {
      if (index === current) {
        const bullet = isWorking && stage.id !== 'done' ? SPINNER[frame % SPINNER.length] : ICONS.current
        return line(el, [span(el, stage.id === 'done' ? 'success' : 'next', bullet), span(el, 'title', stage.label)])
      }
      if (state.reached.includes(stage.id) || (current >= 0 && index < current)) return line(el, [span(el, 'success', ICONS.done), span(el, 'secondary', stage.label)])
      return line(el, [span(el, 'muted', ICONS.pending), span(el, 'muted', stage.label)])
    }),
  })
}

// A progress bar of <width> cells for <done> of <total>.
export function bar(el, done, total, width = 16) {
  const filled = total > 0 ? Math.round((Math.max(done, 0) / total) * width) : 0
  return line(el, [span(el, 'next', '━'.repeat(filled)), span(el, 'muted', '─'.repeat(width - filled))], { columnGap: 0 })
}

// The status panel: the feature, the bar, and the stepper.
export function statusPanel(el, stages, state, status, options = {}) {
  const children = [line(el, [span(el, 'brand', ICONS.brand + ' dotHey'), span(el, 'heading', 'Status'), status?.status ? span(el, status.status === 'READY' ? 'success' : 'warning', status.status) : null])]
  if (status?.feature) children.push(line(el, [span(el, 'command', status.feature.id), span(el, 'secondary', status.feature.name)]))
  children.push(bar(el, indexOf(stages, state.current) + 1, stages.length))
  children.push(state.current ? stepper(el, stages, state, options) : span(el, 'muted', 'Nothing in progress yet.'))
  return el.Box({ ...PANEL, flexDirection: 'column', rowGap: 1, children })
}

// The one-line indicator above the prompt, with the panel's toggle.
export function indicator(el, stages, state, status, { isWorking = false, frame = 0, toggle, hotkey = '0' } = {}) {
  const parts = [span(el, 'brand', ICONS.brand + ' dotHey')]
  if (status?.status) parts.push(span(el, status.status === 'READY' ? 'success' : 'warning', status.status))
  if (state.current) {
    const current = indexOf(stages, state.current)
    const bullet = isWorking && state.current !== 'done' ? SPINNER[frame % SPINNER.length] : ICONS.current
    parts.push(span(el, 'muted', ICONS.separator), span(el, 'next', bullet), span(el, 'title', current + 1 + '/' + stages.length + ' ' + stages[current].label))
  }
  if (status?.feature) parts.push(span(el, 'muted', ICONS.separator), span(el, 'command', status.feature.id), span(el, 'secondary', status.feature.name))
  if (toggle) parts.push(span(el, 'muted', ICONS.separator), el.Button({ key: 'status', label: 'status', hotkey, plain: true, dimColor: true, onPress: toggle }))
  return line(el, parts, { flexWrap: 'nowrap' })
}
