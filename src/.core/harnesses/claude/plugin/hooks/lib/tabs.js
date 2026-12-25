// The status panel's tabs (f011): Project, Context, WIP and Usage, under a
// row of buttons, with the session's notices on each, never framed. Each
// drawing takes the elements a render site resolved (`el`) and the view the
// mod put together, and returns a tree.

import { FILL, ICONS, PANEL, TAB } from './theme.js'
import { READY, bar, line, span, stepper } from './components.js'
import { indexOf, labelOf } from '../listeners/progress.js'
import { plainText } from './card.js'
import { changesText } from './changes.js'
import { clip, cost, duration } from './format.js'
import { THRESHOLD, cacheShare, forecasts, limitLabel, spentText } from './usage.js'
import { tipAt } from './tips.js'

export const TABS = [
  { id: 'project', label: 'Project' },
  { id: 'context', label: 'Context' },
  { id: 'wip', label: 'WIP' },
  { id: 'usage', label: 'Usage' },
]
export const TAB_IDS = TABS.map((tab) => tab.id)
// How many records of a group the Context tab shows before "+N more", how
// wide one of its rows gets, and the bars' width.
const FIRST = 3
const ROW_WIDTH = 40
const BAR_WIDTH = 16
const RULE_WIDTH = 30
// The column the labels of a tab's rows fill, and the meters' labels.
const LABEL_WIDTH = 9
const METER_LABEL_WIDTH = 13
// What the tab row's line under it spans when the panel's width isn't known.
const LINE_WIDTH = 30
// A record's status drawn as a mark: done ones checked, planned ones waiting.
const MARKS = { built: ICONS.done, accepted: ICONS.done, planned: '⏱' }
// How the session context reached Claude, in words.
const VIA = { 'system prompt': 'in the system prompt', hook: 'from the SessionStart hook' }
const RELEASE = /^\d+\.\d+\.\d+$/
const SETUP_ITEM = 'context'
// The marks of a list that opens in place, closed and open.
const CLOSED = '▾'
const OPEN = '▴'

// The rows of the Usage tab's meters: what each says to do past THRESHOLD.
const ADVICE = {
  context: 'Compact soon: /compact keeps what is on disk',
  limit: 'Close to the limit: lighter turns until it resets',
}

// A rule with <title> in it: every tab's sections start with one.
function rule(el, title) {
  const dots = '─'.repeat(Math.max(2, RULE_WIDTH - title.length))
  return span(el, 'muted', '─ ' + title + ' ' + dots)
}

// A section of a tab: its rule, then <rows>; nothing when it has none.
function section(el, title, rows) {
  const shown = rows.filter(Boolean)
  if (!shown.length) return null
  return el.Box({ flexDirection: 'column', children: [rule(el, title), ...shown] })
}

// A row of a section: <label> in its column, then <value>.
function row(el, label, value, role = 'text') {
  return line(el, [el.Box({ width: LABEL_WIDTH, children: [span(el, 'title', label)] }), span(el, role, value)])
}

// A button of one character: a column of room on each side, inside the
// button, so what the pointer and the focus light is wider than the glyph.
// <label> names it; <isFilled> draws it on a filled background.
function small(el, key, label, onPress, { isFilled = false, ...extra } = {}) {
  const button = el.Button({ key, label, plain: true, onPress, ...extra, children: [' ' + label + ' '] })
  return isFilled ? el.Box({ ...FILL, children: [button] }) : button
}

// The row of tabs over a solid line, styled as TAB says; the whole tab,
// its room on either side too, lights under the pointer.
function tabRow(el, open, pick, columns) {
  // Between the tabs and at their ends, a column of the panel's own
  // background: a fixed edge that never lights
  const edge = () => el.Text({ children: [' '] })
  const tabs = TABS.map((tab) => {
    const isOpen = tab.id === open
    const look = isOpen ? TAB.active : TAB.idle
    const button = el.Button({ key: 'tab:' + tab.id, label: tab.label, plain: true, variant: isOpen ? 'primary' : 'secondary', hover: { scope: 'tab:' + tab.id, ...TAB.active }, onPress: () => pick(tab.id), children: [el.Text({ color: look.color, weight: isOpen ? 'bold' : undefined, children: [' ' + tab.label + ' '] })] })
    return el.Box({ backgroundColor: look.backgroundColor, children: [button] })
  })
  const width = columns > 0 ? columns : LINE_WIDTH
  const row = tabs.flatMap((tab) => [edge(), tab])
  return el.Box({ flexDirection: 'column', children: [line(el, [...row, edge()], { flexWrap: 'nowrap', columnGap: 0 }), span(el, 'muted', '─'.repeat(width))] })
}

// The session's <notices> ({ role, icon, text }), one line each.
function noticeLines(el, notices) {
  if (!notices.length) return null
  return el.Box({ flexDirection: 'column', children: notices.map(({ role, icon, text }) => line(el, [span(el, role, icon), span(el, 'text', text)])) })
}

// A button that opens or closes <key>'s list in place.
function toggle(el, key, label, expand) {
  return el.Button({ key, label, plain: true, onPress: () => expand(key) })
}

// One line of a record: plain text, clipped.
const recordText = (text) => clip(plainText(text), ROW_WIDTH)

// Whether setup is done: a harness linked, and nothing left but the context.
const isSetUp = (setup) => Boolean(setup?.harnesses?.length) && (setup.pending || []).every((item) => item === SETUP_ITEM)

const check = (el, label, isDone) => [span(el, 'text', label), span(el, isDone ? 'success' : 'warning', isDone ? ICONS.done : ICONS.pending)]

// A count of <files>, under <label>, that opens its list in place (<id>).
function fileList(el, id, label, files, project, on) {
  const key = 'expand:' + id
  const isOpen = project.expanded.has(key)
  const rows = [toggle(el, key, label + '  ' + files.length + (files.length === 1 ? ' file' : ' files') + ' ' + (isOpen ? OPEN : CLOSED), on.expand)]
  if (isOpen) rows.push(...files.map((file) => span(el, 'path', '  ' + recordText(file))))
  return rows
}

// What is in the agent's context, as it came, never as the disk has it:
// whether dotHey's session context reached Claude and how, the files it
// names, the instruction files Claude Code loaded and imported, and the
// memory folder's files.
function contextRows(el, project, on) {
  const delivered = project.delivered
  const rows = [line(el, delivered
    ? [span(el, 'success', ICONS.done), span(el, 'text', 'session context, ' + (VIA[delivered.via] || delivered.via))]
    : [span(el, 'warning', ICONS.pending), span(el, 'text', 'session context not sent yet')])]
  if (delivered?.rules.length) rows.push(...fileList(el, 'rules', 'rules', delivered.rules, project, on))
  if (delivered?.index.length) rows.push(...fileList(el, 'index', 'index', delivered.index, project, on))
  if (delivered?.hasPreferences) rows.push(span(el, 'text', 'preferences, in full'))
  if (project.loaded.length) rows.push(...fileList(el, 'loaded', 'loaded', project.loaded, project, on))
  if (project.imports.length) rows.push(...fileList(el, 'imports', 'imports', project.imports, project, on))
  if (project.memory?.length) rows.push(...fileList(el, 'memory', 'memory folder', project.memory, project, on))
  return rows
}

// Project: dotHey and the project at a glance.
function projectTab(el, view, on) {
  const { status, project } = view
  const children = []
  const isReady = status?.status === READY
  const heading = [span(el, 'brand', 'dotHey')]
  if (status?.version) heading.push(span(el, 'muted', 'v' + status.version))
  heading.push(small(el, 'update:check', '↺', on.check, { isFilled: true }))
  // READY says nothing: only what's missing shows
  if (status?.status && !isReady) heading.push(span(el, 'warning', status.status))
  // A newer dotHey is said right under the version, with no gap
  const update = project.update
  const isNewer = update?.isNewer && RELEASE.test(update.latest?.version || '')
  const newer = isNewer ? span(el, 'title', '(v' + update.latest.version + ' is out: run bash hey upgrade)') : null
  children.push(el.Box({ flexDirection: 'column', children: [line(el, heading), newer].filter(Boolean) }))
  const checks = [['setup', isSetUp(status?.setup)], ['context', isReady], ['mod', project.isLoaded]]
  if (status && checks.some(([, isDone]) => !isDone)) children.push(line(el, checks.flatMap(([label, isDone]) => check(el, label, isDone))))
  if (status?.status && !isReady && status.next) children.push(line(el, [span(el, 'next', ICONS.next), span(el, 'text', status.next)]))

  children.push(section(el, 'Context', contextRows(el, project, on)))

  const counts = Object.entries({ ...(project.counts || {}), skills: project.skills, agents: project.agents, plugins: project.plugins }).filter(([, count]) => typeof count === 'number')
  if (counts.length) children.push(section(el, 'Project', [el.Box({ flexDirection: 'row', flexWrap: 'wrap', columnGap: 2, children: counts.map(([kind, count]) => el.Box({ key: 'count:' + kind, children: [span(el, 'text', count + ' ' + kind)] })) })]))

  if (!project.tips.length) return children
  const tip = tipAt(project.tips, project.tip)
  const moves = line(el, [small(el, 'tip:prev', '‹', () => on.tip(-1), { dimColor: true }), span(el, 'muted', tip.number + '/' + project.tips.length), small(el, 'tip:next', '›', () => on.tip(1), { dimColor: true })], { columnGap: 0 })
  children.push(section(el, 'Tips', [el.Box({ key: 'tip', children: [span(el, 'note', tip.text)] }), moves]))
  return children
}

// A group of the Context tab: its title and count, the first records, and a
// button for the rest.
function recordGroup(el, title, key, rows, expanded, expand) {
  if (!rows.length) return null
  const isOpen = expanded.has(key)
  const shown = isOpen ? rows : rows.slice(0, FIRST)
  const children = shown.map((text) => span(el, 'text', recordText(text)))
  if (rows.length > FIRST) children.push(toggle(el, key, isOpen ? 'less ' + OPEN : '+' + (rows.length - FIRST) + ' more ' + CLOSED, expand))
  return section(el, title + ' ' + rows.length, children)
}

// The names of context files, joined.
const names = (files) => files.map((file) => String(file.name || '').replace(/\.md$/, '')).filter(Boolean).map(plainText).join(' · ')

// Context: the project's context and its active records.
function contextTab(el, view, on) {
  const listing = view.context.listing
  if (!listing) return [span(el, 'muted', "The project's context couldn't be read yet.")]
  const expanded = view.context.expanded
  const children = []
  if (listing.rules?.length) children.push(section(el, 'Rules', [span(el, 'text', names(listing.rules))]))
  if (listing.files?.length) children.push(section(el, 'Context', [span(el, 'text', names(listing.files))]))
  const chip = (text) => (!text ? '' : MARKS[text] ? ' ' + MARKS[text] : ' [' + text + ']')
  children.push(
    recordGroup(el, 'Features', 'more:features', (listing.features || []).map((record) => record.id + ' ' + record.name + chip(record.stage)), expanded, on.expand),
    recordGroup(el, 'Decisions', 'more:decisions', (listing.decisions || []).map((record) => record.id + ' ' + record.name + chip(record.status)), expanded, on.expand),
    recordGroup(el, 'Xrays', 'more:xrays', (listing.xrays || []).map((record) => record.id + ' ' + record.name + chip(record.waiting > 0 ? record.waiting + ' 🛎️' : record.status)), expanded, on.expand),
  )
  return children
}

// WIP: the work under way, or what the last one came to.
function wipTab(el, view) {
  const { wip, status } = view
  const isUnderWay = Boolean(wip.state.current) && wip.state.current !== 'done'
  if (!isUnderWay) {
    const card = wip.lastCard
    if (!card) return [section(el, 'Work', [span(el, 'muted', 'Nothing ran yet in this session.')])]
    return [section(el, 'Last work', [span(el, 'title', card.title || 'Work done'), span(el, card.hasFailed ? 'error' : 'success', card.state), ...card.rows.map((one) => row(el, one.label, one.value, one.role))])]
  }
  const current = indexOf(wip.stages, wip.state.current)
  const work = [status?.feature ? line(el, [span(el, 'command', status.feature.id), span(el, 'secondary', status.feature.name)]) : null]
  work.push(line(el, [bar(el, current + 1, wip.stages.length), span(el, 'muted', current + 1 + '/' + wip.stages.length)]))
  work.push(stepper(el, wip.stages, wip.state, { isWorking: wip.isWorking, frame: wip.frame, spent: wip.spent }))
  const now = []
  if (wip.step) now.push(row(el, 'Now', wip.step))
  if (wip.files.size) now.push(row(el, 'Files', changesText(wip.files)))
  if (wip.tests) now.push(row(el, 'Tests', wip.tests === 'passed' ? 'passed' : 'failed'))
  return [section(el, 'Work', work), section(el, 'Now', now)]
}

// A meter: its label in a column of its own, so every bar starts at one
// place; under the bar its percent, and what to do past THRESHOLD.
function meter(el, label, percent, detail, advice) {
  const under = (child) => el.Box({ paddingLeft: METER_LABEL_WIDTH + 1, children: [child] })
  const children = [line(el, [el.Box({ width: METER_LABEL_WIDTH, children: [span(el, 'title', label)] }), bar(el, percent, 100, BAR_WIDTH)]), under(span(el, 'text', [percent + '%', detail].filter(Boolean).join(' · ')))]
  if (percent >= THRESHOLD) children.push(under(line(el, [span(el, 'next', ICONS.next), span(el, 'text', advice)])))
  return el.Box({ flexDirection: 'column', children })
}

// Usage: what the session spends, to decide by.
function usageTab(el, view) {
  const { usage } = view
  const { latest, now } = usage
  const children = []
  const money = []
  if (typeof latest.cost?.usd === 'number') money.push(row(el, 'Session', [cost(latest.cost.usd), usage.startedAt ? duration(now - usage.startedAt) : ''].filter(Boolean).join(' · ')))
  const ahead = forecasts(usage.samples, now)
  if (ahead.perHour !== null) money.push(row(el, 'Spend', cost(ahead.perHour) + '/h'))
  children.push(section(el, 'Cost', money))

  const meters = []
  const context = latest.context
  if (typeof context?.percent === 'number') meters.push(meter(el, 'Context', context.percent, '', ADVICE.context))
  for (const limit of latest.rateLimits || []) {
    if (typeof limit.percentUsed !== 'number') continue
    const left = Date.parse(limit.resetsAt) - now
    meters.push(meter(el, limitLabel(limit.kind), limit.percentUsed, left > 0 ? 'resets in ' + duration(left, { isLong: true }) : '', ADVICE.limit))
  }
  children.push(section(el, 'Meters', meters))

  const pace = []
  if (ahead.context !== null && ahead.context > 0) pace.push('Context full in ' + duration(ahead.context, { isLong: true }) + ' at this pace')
  for (const limit of ahead.limits) pace.push(limit.label + ' runs out in ' + duration(limit.left, { isLong: true }) + ' at this pace')
  children.push(section(el, 'Pace', pace.map((text) => span(el, 'text', text))))

  const spent = usage.spent
  if (spent.size) {
    const rows = [...spent].map(([id, numbers]) => el.Box({ flexDirection: 'column', children: [span(el, 'title', labelOf(usage.stages, id) || id), span(el, 'text', spentText(numbers))] }))
    rows.push(row(el, 'Total', spentText(usage.total)))
    const biggest = [...spent].filter(([, numbers]) => typeof numbers.usd === 'number').sort((a, b) => b[1].usd - a[1].usd)[0]
    if (biggest && spent.size > 1) rows.push(span(el, 'text', 'Biggest: ' + (labelOf(usage.stages, biggest[0]) || biggest[0])))
    children.push(section(el, 'Stages', rows))
  }

  const share = cacheShare(usage.tokens)
  const facts = []
  if (share !== null) facts.push(row(el, 'Cache', share + '% of the input read from it'))
  if (usage.model) facts.push(row(el, 'Model', usage.model))
  children.push(section(el, 'Session', facts))
  return children.filter(Boolean)
}

const DRAW = { project: projectTab, context: contextTab, wip: wipTab, usage: usageTab }

// The panel: the tab row, the notices, and the open tab. <on> holds what the
// buttons do: pick(tab), expand(key), tip(step), check().
export function statusTabs(el, view, on) {
  const draw = DRAW[view.tab] || projectTab
  const content = el.Box({ flexDirection: 'column', rowGap: 1, overflowY: 'scroll', children: draw(el, view, on).filter(Boolean) })
  // The tabs and the notices stay at the top: only the open tab scrolls
  const children = [tabRow(el, view.tab, on.pick, view.columns), noticeLines(el, view.notices), content].filter(Boolean)
  return el.Box({ ...PANEL, flexDirection: 'column', rowGap: 1, children })
}

