// The status panel's tabs (f011): Task, Project and dotHey, under a row of
// buttons, with the session's notices on each, never framed. Each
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
  { id: 'task', label: 'Task' },
  { id: 'project', label: 'Project' },
  { id: 'dothey', label: 'dotHey' },
]
export const TAB_IDS = TABS.map((tab) => tab.id)
// How many records of a group Project shows before "+N more", how
// wide one of its rows gets, and the bars' width.
const FIRST = 3
const ROW_WIDTH = 72
// The most of the project's description Project shows: a few rows' worth.
const DESCRIPTION_WIDTH = 3 * ROW_WIDTH
const BAR_WIDTH = 16
const RULE_WIDTH = 30
// The column the labels of a tab's rows fill, and the meters' labels.
const LABEL_WIDTH = 9
const METER_LABEL_WIDTH = 13
// What the tab row's line under it spans when the panel's width isn't known.
const LINE_WIDTH = 30
// A record's status drawn as a mark: done ones checked, planned ones waiting.
const MARKS = { built: ICONS.done, accepted: ICONS.done, planned: '⏱' }
// The Context group's lists, in order, by how their files were loaded.
const LOADED_BY = [['start', 'session start'], ['imports', 'imports'], ['memory', 'memory'], ['demand', 'on demand']]
// Between an imported file and the file whose @ import brought it.
const IMPORTED_FROM = ' ← '
const RELEASE = /^\d+\.\d+\.\d+$/
const SETUP_ITEM = 'context'
// The marks of a list that opens in place, closed and open.
const CLOSED = '▾'
const OPEN = '▴'

// The rows of the usage meters: what each says to do past THRESHOLD.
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
  // Too narrow for every tab, the row wraps: no tab is ever cut
  return el.Box({ flexDirection: 'column', children: [line(el, [...row, edge()], { flexWrap: 'wrap', columnGap: 0 }), span(el, 'muted', '─'.repeat(width))] })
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

// A file of the Context group as one line: an import with its origin.
const fileLine = (file) => (typeof file === 'string' ? file : file.parent ? file.path + IMPORTED_FROM + file.parent : file.path)

// The files Claude Code confirms it sent to the model, by how they were
// loaded; a group with none is left out, and nothing stands in for them.
function contextRows(el, project, on) {
  const rows = []
  for (const [id, label] of LOADED_BY) {
    const files = project.files?.[id] || []
    if (files.length) rows.push(...fileList(el, id, label, files.map(fileLine), project, on))
  }
  return rows
}

// dotHey: its version, tips, the context window, plugins and usage.
function dotheyTab(el, view, on) {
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
  children.push(tipsSection(el, project, on))
  const checks = [['setup', isSetUp(status?.setup)], ['context', isReady], ['mod', project.isLoaded]]
  if (status && checks.some(([, isDone]) => !isDone)) children.push(line(el, checks.flatMap(([label, isDone]) => check(el, label, isDone))))
  if (status?.status && !isReady && status.next) children.push(line(el, [span(el, 'next', ICONS.next), span(el, 'text', status.next)]))

  children.push(section(el, 'Context window', contextRows(el, project, on)))
  const plugins = list(project.plugins).map((plugin) => String(plugin?.name || '')).filter(Boolean).sort(byText)
  children.push(recordGroup(el, 'Plugins', 'more:plugins', plugins, project.expanded, on.expand))
  children.push(section(el, 'Usage', usageRows(el, view.usage)))
  return children
}

// Tips: one numbered tip, with ‹ and › to move through them; none without tips.
function tipsSection(el, project, on) {
  if (!project.tips.length) return null
  const tip = tipAt(project.tips, project.tip)
  const moves = line(el, [small(el, 'tip:prev', '‹', () => on.tip(-1), { dimColor: true }), span(el, 'muted', tip.number + '/' + project.tips.length), small(el, 'tip:next', '›', () => on.tip(1), { dimColor: true })], { columnGap: 0 })
  return section(el, 'Tips', [el.Box({ key: 'tip', children: [span(el, 'note', tip.text)] }), moves])
}

// A group of a record tab: its title and count, the first records, and a
// button for the rest.
function recordGroup(el, title, key, rows, expanded, expand) {
  if (!rows.length) return null
  const isOpen = expanded.has(key)
  const shown = isOpen ? rows : rows.slice(0, FIRST)
  const children = shown.map((text) => span(el, 'text', recordText(text)))
  if (rows.length > FIRST) children.push(toggle(el, key, isOpen ? 'less ' + OPEN : '+' + (rows.length - FIRST) + ' more ' + CLOSED, expand))
  return section(el, title + ' ' + rows.length, children)
}

// A record's mark for its stage or status: done ones checked, planned ones
// waiting, any other in brackets.
const chip = (text) => (!text ? '' : MARKS[text] ? ' ' + MARKS[text] : ' [' + text + ']')
const list = (rows) => (Array.isArray(rows) ? rows : [])
const byText = (a, b) => a.localeCompare(b)
// A file or record as a row: its path from the project's root, then <mark>.
const pathRow = (mark = () => '') => (entry) => String(entry?.path || '') + mark(entry)

// The groups of Project, each [title, key, rows], from bash hey's listing:
// Context (the instructions and the context files, in one list) first, the
// records in alphabetical order, then what the harness is given, agents and
// skills, last.
const contextGroup = (listing) => ['Context', 'context', [...list(listing.instructions), ...list(listing.files)].map(pathRow())]
const recordGroups = (listing) => [
  ['Decisions', 'decisions', list(listing.decisions).map(pathRow((record) => chip(record.status)))],
  ['Features', 'features', list(listing.features).map(pathRow((record) => chip(record.stage)))],
  ['Notes', 'notes', list(listing.notes).map(pathRow())],
  ['Reports', 'reports', list(listing.reports).map(pathRow())],
  ['Tasks', 'tasks', list(listing.tasks).map(pathRow((task) => chip(task.status)))],
  ['Xrays', 'xrays', list(listing.xrays).map(pathRow((record) => (record.waiting > 0 ? ' ' + record.waiting + ' 🛎️' : chip(record.status))))],
]
const harnessGroups = (listing) => [
  ['Agents', 'agents', list(listing.agents).map(String)],
  ['Skills', 'skills', list(listing.skills).map(String)],
]
const byTitle = ([a], [b]) => byText(a, b)
const projectGroups = (listing) => [contextGroup(listing), ...recordGroups(listing).sort(byTitle), ...harnessGroups(listing).sort(byTitle)]

// The project's name, in bold, and its description under it, each only
// when it's text; no label, no heading.
function projectHeading(el, project) {
  const isText = (value) => typeof value === 'string' && plainText(value) !== ''
  const rows = []
  if (isText(project?.name)) rows.push(span(el, 'text', recordText(project.name), { weight: 'bold' }))
  if (isText(project?.description)) rows.push(span(el, 'text', clip(plainText(project.description), DESCRIPTION_WIDTH)))
  return rows.length ? el.Box({ flexDirection: 'column', children: rows }) : null
}

// Project: the project's name and description, then its instructions,
// context and work, each group's rows in alphabetical order.
function projectTab(el, view, on) {
  const listing = view.context.listing
  if (!listing) return [span(el, 'muted', "The project's context couldn't be read yet.")]
  const expanded = view.context.expanded
  const groups = projectGroups(listing).map(([title, key, rows]) => recordGroup(el, title, 'more:' + key, [...rows].sort(byText), expanded, on.expand))
  return [projectHeading(el, listing.project), ...groups]
}

// Task: the work under way, or what the last one came to.
function taskTab(el, view) {
  const { task: wip, status } = view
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

// Usage, in one group: what the session spends, to decide by.
function usageRows(el, usage) {
  const { latest, now } = usage
  const money = []
  if (typeof latest.cost?.usd === 'number') money.push(row(el, 'Session', [cost(latest.cost.usd), usage.startedAt ? duration(now - usage.startedAt) : ''].filter(Boolean).join(' · ')))
  const ahead = forecasts(usage.samples, now)
  if (ahead.perHour !== null) money.push(row(el, 'Spend', cost(ahead.perHour) + '/h'))

  const meters = []
  const context = latest.context
  if (typeof context?.percent === 'number') meters.push(meter(el, 'Context', context.percent, '', ADVICE.context))
  for (const limit of latest.rateLimits || []) {
    if (typeof limit.percentUsed !== 'number') continue
    const left = Date.parse(limit.resetsAt) - now
    meters.push(meter(el, limitLabel(limit.kind), limit.percentUsed, left > 0 ? 'resets in ' + duration(left, { isLong: true }) : '', ADVICE.limit))
  }

  const pace = []
  if (ahead.context !== null && ahead.context > 0) pace.push('Context full in ' + duration(ahead.context, { isLong: true }) + ' at this pace')
  for (const limit of ahead.limits) pace.push(limit.label + ' runs out in ' + duration(limit.left, { isLong: true }) + ' at this pace')

  const stages = []
  const spent = usage.spent
  if (spent.size) {
    stages.push(...[...spent].map(([id, numbers]) => el.Box({ flexDirection: 'column', children: [span(el, 'title', labelOf(usage.stages, id) || id), span(el, 'text', spentText(numbers))] })))
    stages.push(row(el, 'Total', spentText(usage.total)))
    const biggest = [...spent].filter(([, numbers]) => typeof numbers.usd === 'number').sort((a, b) => b[1].usd - a[1].usd)[0]
    if (biggest && spent.size > 1) stages.push(span(el, 'text', 'Biggest: ' + (labelOf(usage.stages, biggest[0]) || biggest[0])))
  }

  const share = cacheShare(usage.tokens)
  const facts = []
  if (share !== null) facts.push(row(el, 'Cache', share + '% of the input read from it'))
  if (usage.model) facts.push(row(el, 'Model', usage.model))
  return [...money, ...meters, ...pace.map((text) => span(el, 'text', text)), ...stages, ...facts]
}

const DRAW = { task: taskTab, project: projectTab, dothey: dotheyTab }

// The panel: the tab row, the notices, and the open tab. <on> holds what the
// buttons do: pick(tab), expand(key), tip(step), check().
export function statusTabs(el, view, on) {
  const draw = DRAW[view.tab] || dotheyTab
  const content = el.Box({ flexDirection: 'column', rowGap: 1, overflowY: 'scroll', children: draw(el, view, on).filter(Boolean) })
  // The tabs and the notices stay at the top: only the open tab scrolls
  const children = [tabRow(el, view.tab, on.pick, view.columns), noticeLines(el, view.notices), content].filter(Boolean)
  return el.Box({ ...PANEL, flexDirection: 'column', rowGap: 1, children })
}

