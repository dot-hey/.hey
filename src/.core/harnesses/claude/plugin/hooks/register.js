// dotHey's mod for Claude Code: wiring only. Claude Code's events become
// dotHey's (lib/events.js, from the declarations in events.json, core's and
// each plugin's, read through bash hey events:rules); listeners
// (listeners/) turn them into effects, applied here; lib/steps.js tells
// which steps the tool calls make, and lib/components.js draws them (d003,
// f006). What each turn is, a chat left as Claude Code draws it, a task or a
// process, comes from lib/turns.js, and a process closes with the results
// card lib/card.js makes of its facts (f010). The stages, of any work, are
// moved and kept by listeners/progress.js (f014).

import { compile, derive, envelope, factOfCall, isClosing, reactionTo } from './lib/events.js'
import { handle } from './listeners/index.js'
import { DONE, PLAN, PROCEDURE, initial, isUnderWay, labelOf, restored } from './listeners/progress.js'
import { BACKGROUND_VIEW, endingOf } from './lib/background.js'
import { cardOf, createFacts } from './lib/card.js'
import { changesText, withChanges } from './lib/changes.js'
import { READY, answerBox, currentStep, indicator, messageBox, nothing, reply, reportCard, stepList, taskEnding } from './lib/components.js'
import { statusTabs, TAB_IDS } from './lib/tabs.js'
import { firstTip, MOD_TIPS, tipsOf } from './lib/tips.js'
import { PANEL, PANEL_ELSEWHERE, PANEL_SURFACES } from './lib/theme.js'
import { chordsFrom } from './lib/keys.js'
import { groupedByLoad, holds, NO_FILES, sentFiles } from './lib/context.js'
import { cost, duration, outputText } from './lib/format.js'
import { createHealth, failureOf, RESERVED } from './lib/health.js'
import { createLog, isDraft, isStoring, STORE } from './lib/log.js'
import { choose, DEFAULT_MODE, MODES, OFF, savedMode, showsIn } from './lib/modes.js'
import { ANSWER, arrived, decided, drawn, followed, kindIfFollowed, split, streamed, turnStarted } from './lib/replies.js'
import { argumentsOf } from './lib/shell.js'
import { layout, partsOf, restoredIn, stateOf } from './lib/steps.js'
import { commandRows, recordRows, sourceOf, typedIn } from './lib/suggest.js'
import { CHAT, PROCESS, TASK, called, initial as noTurn, isTakenOver, processFinished, processStarted, turnStarted as nextTurn } from './lib/turns.js'
import { cacheDue, cacheText, createHistory, createMeter } from './lib/usage.js'

const SESSION_HEADER = '# dotHey session context'
const PANE = 'dothey-status'
// The panel's tabs (f011): the one it opens on, the one work brings up, how
// often it asks for a newer dotHey, and the reasons Claude Code loads an
// instruction file that make it an import.
const FIRST_TAB = 'dothey'
const WORK_TAB = 'task'
// The tabs a session saved before the panel had these three, and what
// replaced them.
const RENAMED_TABS = { wip: 'task', instructions: 'project', context: 'project', work: 'project', usage: 'dothey', status: 'dothey' }
const UPDATE_EVERY = 60 * 60000
// How Claude Code loads an instruction file during the session, on demand.
const ON_DEMAND = ['nested_traversal', 'path_glob_match']
// The attachment that carries an on-demand instruction file to the model.
const NESTED_MEMORY = 'nested_memory'
// dotHey's tips, in its folder.
const TIPS_FILE = '/.core/TIPS.md'
// The action of the chords that open and close the status panel.
const PANEL_ACTION = 'command:hey-status'
const SOURCE = { harness: 'claude' }
// The run of bash hey that tells dotHey the mod loaded for the session (f013).
const MOD_BEAT = ['hooks:run', 'ModStart', '--harness', 'claude']
// A skill's banner line, and the finish its closing one stands for.
const BANNER = 'hey.replies.banner.shown'
const FINISHED = 'hey.work.finished'
const OPENING = 'BEGIN'
// The events whose result comes as a stream: a request to the model, with a
// hook of its own, and a process another mod runs, whose
// output goes on unrecorded.
const REQUEST = 'turn.step'
const PROCESS_STREAM = 'process.spawn'
// How often the activity log is stored, in milliseconds, and the events it's
// always stored after; the session's end waits for it.
const STORE_MS = 1000
const STORE_AFTER = ['turn.complete', 'session.end']
const SESSION_END = 'session.end'
// The mode each kind of reply before a tool call shows from, dimmed; any other
// shows in every mode (f015).
const REPLIES_FROM = { opening: 'focused', narration: 'verbose' }
// What a reply is when its turn was cut short before saying it.
const CUT = 'cut'
// The mode the line under a task's answer shows from.
const LINE_FROM = 'focused'
// Where a message the person typed comes from: the prompt, or a device of theirs.
const TYPED = ['composer', 'bridge']
// Where the mod's state is kept for the session ($.state, types/index.d.ts).
const SNAPSHOT = { plugin: 'dothey', key: 'snapshot' }
// The results cards' rows in the transcript, each with an id of its own.
const CARD_ROW = 'dothey-card-'
const OPEN_QUOTE = "A quote in /hey's arguments is left open: close it, then run it again."
// What the log says of each stretch of work, for bash hey metrics:show.
const SPENT = 'hey.metrics.usage'
// dotHey's instructions: at the project's root, or where they're linked from,
// in a folder whose name starts with a dot.
const INSTRUCTIONS = /^\/(?:\.[^/]+\/(?:[^/]+\/)*)?AGENTS\.md$/
const IS_OVER = /^(?:completed|failed|killed|stopped|cancelled)$/

// What the mod holds for the session: dotHey's declarations, with the project's
// own test commands, as they're compiled.
let declarations = null
let testCommands = []
let compiled = compile(null)
let context = ''
let status = null
// The status code each conversation (by its id) last got with a message.
const told = new Map()
let root = ''
// What the current step says, and whether a stage in progress says it better.
const NO_STEP = { text: '', givesWay: false }
let step = NO_STEP
// The title of the turn's last call: what the spinner says when nothing else
// names the work.
let lastTitle = ''
let stages = initial()
let isPaneOpen = false
// An open the session wanted, unasked, while no surface that draws the panel
// was there: the first one to attach opens it
let isPaneHeld = false
// How much shows (lib/modes.js).
let mode = DEFAULT_MODE
let isWorking = false
let frame = 0
let spinner = null
let columns = 0
let replies = turnStarted()
// The replies a listener dims as narration, what each reply turned out to be
// (opening, narration, answer or cut), and the kind of turn it came in.
const narrated = new Set()
const replyRoles = new Map()
const replyKinds = new Map()
// The main conversation's turn: chat, task or process (lib/turns.js).
let turn = noTurn()
// The session's calls that declare a row, and what shows between them, in
// order (lib/steps.js), and the steps they make in the current mode.
let entries = []
const calls = new Map()
let steps = null
// The readings of the context and the status: the last one asked for, and the
// newest one answered.
let asked = 0
let answered = 0
// The activity log (metrics.log), the conversation its lines are stored
// under, and the run storing them now.
const log = createLog()
let conversation = ''
let storing = null
let storedAt = 0
// What the session spends (lib/usage.js), and the files the turn changed.
const meter = createMeter()
let changed = new Map()
// The work's facts, what a process spent, and its finish (its fields) once it
// came; the results cards, placed in the transcript by their row's
// id, or drawn under a reply, by the reply's id.
const facts = createFacts()
let spent = { ms: 0, usd: null }
let finish = null
// The banner that opened the process: its skill's closing one finishes the
// work, should the skill never emit its finish.
let opener = null
let cardCount = 0
const placedCards = new Map()
const repliesCards = new Map()
// The runs of bash hey that failed, and whether the organization's managed
// settings keep the mod's settings hook events from it.
const health = createHealth()
let isReserved = false
// The panel's tab, what its lists show opened, and the tip it shows. Work
// brings Task up only as it starts, so a tab picked or a panel closed during it
// stays so until the next piece of work.
let tab = FIRST_TAB
const expanded = new Set()
let tip = 0
let tips = MOD_TIPS
// What the panel reads of the project and the session: bash hey's listing of
// its instructions, context and work, the plugins, the last update check, the
// model, and when the session started.
let contextListing = null
let plugins = null
let update = null
// The instruction files Claude Code confirms it sent, by how they were loaded
// (lib/context.js); and the on-demand ones it reported loading, with the
// attachments sent in the main conversation, which confirm them.
let sent = NO_FILES
const onDemand = new Set()
const nestedTexts = []
let model = ''
let startedAt = 0
const history = createHistory()
// The last finished work's results card, for Task once it's over.
let lastCard = null
// The state last kept for the session, as JSON.
let kept = ''
// The prompt cache about to expire, and the timer that looks at it again.
let expiring = null
let cacheTimer = null
let cacheReading = 0
// The instruction files Claude Code loaded.
const instructions = new Set()
// bash hey's answers for what /hey suggests, by their arguments.
const listed = new Map()

// The settings the interface follows (.hey/hey.json › ui).
const hasToasts = () => mode !== OFF && status?.ui?.toasts === true
const hasPromptLine = () => mode !== OFF && status?.ui?.promptLine === true
const hasAnswerLine = () => showsIn(mode, LINE_FROM) && status?.ui?.answerLine === true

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
  return { tool: props.tool, input: props.input || {}, output: props.output, text, deny: props.isErrored ? text : undefined, isRunning: stateOf(props) !== 'finished', isErrored: props.isErrored, isInterrupted: props.isInterrupted }
}

// Records a call as it starts, after the replies it follows, and returns their
// events. Its row may be drawn before its event comes, or after: the first of
// the two gives it its place and its stage, so it's drawn the same from then on.
function begin(id, call) {
  const events = follow()
  const hasStage = calls.get(id)?.call.hasStage ?? (turn.isProcess && Boolean(stageNow()))
  track(id, { ...call, isRunning: true, hasStage })
  return events
}

// The events of the replies a tool call follows, where no stream told them.
function follow() {
  const before = followed(replies)
  replies = before.replies
  if (before.kind) entries.push({ breaksFrom: REPLIES_FROM[before.kind] })
  for (const id of before.ids) replyRoles.set(id, before.kind)
  return repliesOf(before)
}

const repliesOf = ({ kind, ids }) => (kind ? ids.flatMap((id) => derive(compiled, kind, { id }, SOURCE)) : [])

// A reply's banners, for the process under way: the first opening one names
// it, and the closing one of that name finishes the work, as the skill's
// finish would, so the work closes even when the skill never emits it.
async function followBanners($, text) {
  // A skill that runs as a stage of a plan never finishes it
  if (stages.owner === PLAN) return
  for (const banner of split(compiled, text, SOURCE).events) {
    if (banner.name !== BANNER || !turn.isProcess) continue
    if (banner.payload.phase === OPENING) opener ??= banner.payload.name
    else if (isClosing(banner) && banner.payload.name === opener) await publish($, [envelope(compiled, FINISHED, {}, SOURCE)])
  }
}

// The kind of turn a reply comes in: a process's even before its first call,
// so its skills' banners never show.
const replyKind = () => (turn.isProcess ? PROCESS : turn.kind)

// Takes what a piece of the stream or a new reply <found> about the replies.
async function settle($, found) {
  const hadOpening = replies.hasOpening
  const wasOver = replies.blocks.every(Boolean)
  replies = found.replies
  for (const [id, kind] of decided(replies)) replyRoles.set(id, kind)
  if (found.isFollowed) {
    entries.push({ breaksFrom: REPLIES_FROM[hadOpening ? 'narration' : 'opening'] })
    steps = null
  }
  if (found.kind) await publish($, repliesOf(found))
  else if (!wasOver && replies.blocks.every(Boolean)) $.ui.invalidate('ui.render')
}

// Records the rows of <shown> drawn before their call's event, once the call
// is written.
async function beginDrawn($, shown) {
  for (const [id, props] of shown) {
    if (['waiting', 'running'].includes(stateOf(props)) && !calls.has(id)) await publish($, begin(id, callOf(props)))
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
    const state = stateOf(props)
    if (!known && state !== 'writing') unknown.push({ id, parts: partsOf(compiled, callOf(props), SOURCE) })
    else if (known && state === 'finished' && (known.call.isRunning || Boolean(known.call.isInterrupted) !== Boolean(props.isInterrupted))) track(id, { ...callOf(props), isRunning: false })
  }
  const alone = layout(unknown, mode)
  steps ??= layout(entries, mode)
  return shown.flatMap(([id]) => (calls.has(id) ? steps.get(id) : alone.get(id)) || [])
}

// What the background task that call <id> started is called; nothing for one
// from before the session was resumed.
const taskNameOf = (id) => calls.get(id)?.parts.find((part) => part.view === BACKGROUND_VIEW)?.target || ''

// Whether reply <id> shows in the mode. One that may still turn out to be of a
// kind that doesn't waits, so nothing shows and then goes.
function isReplyShown(id) {
  const from = REPLIES_FROM[replyRoles.get(id) || kindIfFollowed(replies, id)]
  return !from || showsIn(mode, from)
}

// The replies of a turn that ended before anything said what they are.
function settleRest(kind) {
  for (const id of [...replies.arrivals, ...replies.pending]) if (!replyRoles.has(id)) replyRoles.set(id, kind)
}

// The name of the work under way: the stage's, over an ordinary call's; the
// last one's until another is known, and none before the first.
function workName() {
  if (!isTakenOver(turn)) return ''
  const stage = labelOf(compiled.stages, stageNow())
  const name = step.givesWay && stage ? stage : step.text || stage || lastTitle
  return name.charAt(0).toUpperCase() + name.slice(1)
}

// Forgets what an earlier call named, when none of <events> names a step.
function clearStep(events) {
  const isNamed = events.some((event) => {
    const reaction = reactionTo(compiled, event)
    return Boolean(reaction.step || reaction.stepOfRow)
  })
  if (!isNamed && !step.givesWay) step = NO_STEP
}

// Runs bash hey <args> in the project, never through a shell.
async function hey($, args, stdin) {
  return $.process.run(['bash', root + '/hey', ...args], { cwd: root, env: { NO_COLOR: '1' }, stdin, timeoutMs: 20000 })
}

// What bash hey <args> answers as JSON; null when it answers nothing. A run
// that fails is told once (lib/health.js), and is null too.
async function heyJson($, args, stdin) {
  let run
  try {
    run = await hey($, args, stdin)
  } catch (error) {
    return failed($, args, failureOf(null, error))
  }
  if (run.exitCode !== 0) return failed($, args, failureOf(run))
  if (!run.stdout.trim()) return worked(args, null)
  try {
    return worked(args, JSON.parse(run.stdout))
  } catch {
    return failed($, args, failureOf(run))
  }
}

function worked(args, value) {
  health.worked(args)
  return value
}

function failed($, args, reason) {
  const told = health.failed(args, reason)
  if (told) {
    $.ui.log(told)
    $.ui.invalidate('ui.render')
  }
  return null
}

// The stage in progress, empty when there's none.
const stageNow = () => (stages.current === DONE ? '' : stages.current)

// Takes the session's measures as they stand; without them, what's known stays.
async function measure($) {
  try {
    meter.measure(await $.session.usage(), stageNow())
  } catch {
    // This version, or this session, doesn't measure
  }
}

// Closes the stretch of work up to now, done in <stage>, for the log.
async function closeStretch($, stage) {
  meter.tick(await $.clock.now(), stage)
  const spent = meter.flush()
  if (!spent || !log.isWanted()) return
  log.note(SPENT, { feature: stage && turn.isProcess ? status?.feature?.id ?? null : null, stage: stage || null, ...spent })
}

// What the turn that just ended came to: its cost, and its time and cost
// added to the process's while one is under way.
async function closeTurn($, durationMs) {
  await measure($)
  await closeStretch($, stageNow())
  const usd = meter.endTurn()
  if (turn.kind === PROCESS) spent = { ms: spent.ms + durationMs, usd: usd === null ? spent.usd : (spent.usd ?? 0) + usd }
  return usd
}

// The line under a task's answer: its changes, tests, time and cost.
function lineOf(durationMs, usd) {
  const { tests } = facts.read()
  return [changed.size ? changesText(changed) : '', tests ? 'Tests ' + tests : '', duration(durationMs), usd === null ? '' : cost(usd)].filter(Boolean).join(' · ')
}

// Forgets what the work did and spent: another piece of it begins.
function startFacts() {
  facts.reset()
  spent = { ms: 0, usd: null }
}

// The results card of the process its finish closed: a row of its own in the
// transcript where one can be placed, else under the turn's last reply. Its
// title is the plan's when the finish gives none. The facts then start over.
async function showCard($) {
  const card = cardOf(facts.read(), { ...finish, title: finish.title || (stages.owner === PLAN ? stages.title : '') }, spent)
  lastCard = card
  startFacts()
  finish = null
  cardCount += 1
  const id = CARD_ROW + cardCount
  let isPlaced = false
  try {
    isPlaced = (await $.ui.place({ id })).isPlaced
  } catch {
    // Nothing draws placed rows here: the reply carries the card
  }
  if (isPlaced) placedCards.set(id, card)
  else {
    const last = replies.arrivals.at(-1) || [...replies.seen].at(-1)
    if (last) repliesCards.set(last, card)
  }
  $.ui.invalidate('ui.render')
}

// What the mod keeps for the session, so a reload finds it as it was.
async function persist($) {
  const snapshot = { mode, stages, process: turn.isProcess, isPaneOpen, tab }
  const json = JSON.stringify(snapshot)
  if (json === kept) return
  try {
    const answer = await $.state.set(SNAPSHOT, snapshot)
    if (answer?.isSet !== false) kept = json
  } catch {
    // Kept the next time it changes
  }
}

// The state the session kept before a reload, each part only when it's one
// the mod could have written. Gives whether the status panel was open, or
// null when nothing was kept.
async function restore($) {
  let saved
  try {
    saved = (await $.state.get(SNAPSHOT)).value
  } catch {
    return null
  }
  if (!saved || typeof saved !== 'object') return null
  const savedTab = RENAMED_TABS[saved.tab] || saved.tab
  if (TAB_IDS.includes(savedTab)) tab = savedTab
  if (compiled.rules.length) mode = savedMode(saved.mode) ?? mode
  stages = restored(saved.stages) ?? stages
  if (saved.process === true) {
    turn = processStarted(noTurn())
    if (!stages.owner) stages = { ...stages, owner: PROCEDURE }
  }
  return saved.isPaneOpen === true
}

// Whether the organization's managed settings are there: then Claude Code
// runs none of the mod's hooks on its settings hook events. Only whether they
// are is kept, never what they hold.
async function readReserved($) {
  try {
    const policy = await $.settings.read({ source: 'policy' })
    isReserved = Boolean(policy && typeof policy === 'object' && Object.keys(policy).length)
  } catch {
    isReserved = false
  }
}

// bash hey's listing of the project's instructions, context and work, and
// the plugins installed.
async function readListing($) {
  contextListing = (await heyJson($, ['context:list', '--json'])) ?? contextListing
  const installed = await heyJson($, ['plugins:list', '--json'])
  plugins = Array.isArray(installed) ? installed : null
  if (isPaneOpen) $.ui.invalidate('ui.render')
}

// dotHey's tips, read from its folder, then the mod's own; the mod's alone
// when the file can't be read.
async function readTips($) {
  if (!contextListing?.dir) return
  try {
    const text = await $.fs.read(root + '/' + contextListing.dir + TIPS_FILE)
    tips = [...tipsOf(typeof text === 'string' ? text : ''), ...MOD_TIPS]
  } catch {
    tips = MOD_TIPS
  }
}

// Asks bash hey whether a newer dotHey is out, keeping the last answer when
// it can't tell: an offline session is no failure, so it's no notice.
async function checkUpdate($) {
  try {
    const run = await hey($, ['upgrade:check', '--json'])
    if (run.exitCode !== 0) return
    const answer = JSON.parse(run.stdout)
    if (answer && typeof answer === 'object') update = answer
  } catch {
    return
  }
  if (isPaneOpen) $.ui.invalidate('ui.render')
}

// Forgets every confirmed file: the conversation's context is built anew.
function forgetContext($) {
  sent = NO_FILES
  onDemand.clear()
  nestedTexts.length = 0
  if (isPaneOpen) $.ui.invalidate('ui.render')
}

// Takes the files prompt.context's <answer> sends, given <asked>, as the
// conversation's whole context.
function confirmContext($, asked, answer) {
  forgetContext($)
  sent = groupedByLoad(sentFiles(asked, answer))
}

// Keeps <text>, an on-demand file's attachment as sent in the main
// conversation, which confirms the files it holds.
function confirmOnDemand($, text) {
  nestedTexts.push(text)
  if (isPaneOpen) $.ui.invalidate('ui.render')
}

// The on-demand files both reported loaded and held by a sent attachment.
const onDemandSent = () => [...onDemand].filter((path) => nestedTexts.some((text) => holds(text, path)))

// Opens the panel on <id>, as the person picked it; Task when work brings it up.
async function showTab($, id) {
  tab = id
  $.ui.invalidate('ui.render')
  await persist($)
}

// A piece of work began: Task comes up, opening the panel, until the person
// picks another tab or closes it.
async function workStarted($) {
  tab = WORK_TAB
  if (!isPaneOpen) await toggleStatus($, { isAsked: false }).catch(() => {})
}

// <path> from the project's root when inside it, as it is otherwise.
function fromRoot(path) {
  return root && path.startsWith(root + '/') ? path.slice(root.length + 1) : path
}

// Says when the prompt cache is about to expire, while Claude isn't working,
// and looks again when that changes. The last reading asked for wins.
async function watchCache($) {
  cacheReading += 1
  const own = cacheReading
  cacheTimer?.cancel()
  cacheTimer = null
  const cache = meter.latest().promptCache
  const due = isWorking ? null : cacheDue(cache, await $.clock.now())
  if (own !== cacheReading) return
  const before = expiring
  expiring = due?.isDue ? cache : null
  if (due) cacheTimer = $.clock.after(due.wait, () => watchCache($))
  if (expiring?.expiresAt === before?.expiresAt) return
  $.ui.invalidate('ui.render')
  if (expiring && hasToasts()) await $.ui.toast('dotHey: ' + cacheText(expiring, await $.clock.now()))
}

// Notes on call <id> what the hooks' <answer> says was put back after it, and
// gives the answer as it came.
function showRestored($, id, answer) {
  const restored = restoredIn(answer?.additionalContext)
  if (restored && calls.has(id)) {
    track(id, { restored })
    $.ui.invalidate('ui.render')
  }
  return answer
}

// Whether Claude Code loaded dotHey's instructions.
const isLoaded = () => [...instructions].some((file) => file.startsWith(root + '/') && INSTRUCTIONS.test(file.slice(root.length)))

// What the status panel says of the session itself: the cache about to
// expire, and dotHey's instructions not loaded, once Claude Code told of any.
// Nothing is said of what works.
function noticesAt(now) {
  const notices = [...(expiring ? [{ role: 'warning', icon: '!', text: cacheText(expiring, now) }] : []), ...health.notices(), ...(isReserved ? [{ role: 'warning', icon: '!', text: RESERVED }] : [])]
  if (!instructions.size || isLoaded()) return notices
  return [...notices, { role: 'error', icon: '✗', text: "Instructions not loaded: run bash hey link, then start a new session" }]
}

// What the panel's tabs show at <now>, <columns> wide inside (lib/tabs.js).
function viewAt(now, columns) {
  const display = (paths) => [...paths].map(fromRoot)
  const files = (group) => group.map((file) => ({ path: fromRoot(file.path), ...(file.parent ? { parent: fromRoot(file.parent) } : {}) }))
  return {
    tab,
    columns,
    status,
    notices: noticesAt(now),
    project: { isLoaded: isLoaded(), files: { start: files(sent.start), imports: files(sent.imports), memory: files(sent.memory), demand: display(onDemandSent()) }, plugins, update, tips, tip, expanded },
    context: { listing: contextListing, expanded },
    task: { stages: compiled.stages, state: stages, isWorking, mark: spinnerMark(), spent: meter.stages(), step: step.text, files: facts.read().files.size ? facts.read().files : changed, tests: facts.read().tests, lastCard },
    usage: { latest: meter.latest(), now, startedAt, samples: history.samples(), stages: compiled.stages, spent: meter.stages(), total: meter.total(), tokens: meter.tokens(), model },
  }
}

// What the panel's buttons do.
function panelActions($) {
  const redraw = async () => {
    $.ui.invalidate('ui.render')
    await persist($)
  }
  return {
    pick: (id) => showTab($, id),
    expand: (key) => {
      if (expanded.has(key)) expanded.delete(key)
      else expanded.add(key)
      return redraw()
    },
    tip: (step) => {
      tip += step
      return redraw()
    },
    check: () => checkUpdate($),
  }
}

// What bash hey answers to <args>, read once; again when it couldn't be.
async function listing($, args) {
  const key = args.join(' ')
  if (!listed.has(key)) listed.set(key, heyJson($, args))
  const answer = await listed.get(key)
  if (!answer) listed.delete(key)
  return answer
}

// The rows /hey offers for what's <typed>; only a command that's listed is
// asked about.
async function suggestionsFor($, typed) {
  const commands = (await listing($, ['--json']))?.commands || []
  if (!typed.command) return commandRows(commands, typed.token)
  if (!commands.some((one) => one.name === typed.command)) return []
  const source = sourceOf(typed.command, await listing($, ['help', typed.command, '--json']))
  const records = source && (await listing($, source))
  return records ? recordRows(records, typed.token) : []
}

// Takes <current> as dotHey's status, with the settings it carries.
function setStatus(current) {
  status = current
  if (!current) return
  log.set(current.metrics?.log === true)
  const commands = current.tests?.commands || []
  if (JSON.stringify(commands) === JSON.stringify(testCommands)) return
  testCommands = commands
  if (declarations) compiled = compile(declarations, testCommands)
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
  declarations = await heyJson($, ['events:rules', '--json'])
  compiled = compile(declarations, testCommands)
  if (!compiled.rules.length) mode = OFF
  else if (!hadRules) {
    mode = DEFAULT_MODE
    for (const id of calls.keys()) track(id, {})
  }
}

// The session context and the status, read again from bash hey. Both start at
// once: a call started after the hook that asked for it has ended is refused.
// What can't be read stays as it was known, and an older answer never replaces
// a newer one.
async function refresh($) {
  asked += 1
  const own = asked
  const [answer, current] = await Promise.all([
    heyJson($, ['hooks:run', 'SessionStart', '--harness', 'claude'], '{"hook_event_name":"SessionStart","source":"startup"}'),
    heyJson($, ['status:show', '--json']),
  ])
  if (own < answered) return
  answered = own
  if (answer) context = answer.hookSpecificOutput?.additionalContext || ''
  if (current) setStatus(current)
  $.ui.invalidate('ui.render')
}

// The spinner's frame now; undefined while dotHey's declarations, which have
// it, aren't read.
const spinnerMark = () => compiled.spinner?.frames[frame % compiled.spinner.frames.length]

// Starts or stops the spinners' timer as Claude works.
function setWorking($, value) {
  isWorking = value
  spinner?.cancel()
  spinner = value && compiled.spinner
    ? $.clock.every(compiled.spinner.ms, () => {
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
  const before = stages
  const stage = stageNow()
  if (events.some((event) => event.name.startsWith('hey.records.'))) listed.clear()
  const effects = handle(compiled, events, { stages: compiled.stages, state: stages, steps: compiled.steps, isPanelOpen: isPaneOpen }, reactionTo)
  // A plan, or the stage that starts a process, opens the panel, so it's no
  // toast, unless no surface here draws the panel
  const moved = effects.findLast((effect) => effect.type === 'stage')?.state
  const isStarting = Boolean(moved) && isUnderWay(moved) && (!isUnderWay(before) || !before.reached.every((id) => moved.reached.includes(id)))
  const isShownOpening = isStarting && (await canShowPanel($))
  for (const effect of effects) {
    if (isShownOpening && effect.type === 'toast') continue
    if (effect.type === 'stage') stages = effect.state
    else if (effect.type === 'restart') startFacts()
    else if (effect.type === 'toast') {
      if (hasToasts()) await $.ui.toast(effect.text)
    } else if (effect.type === 'log') {
      if (mode !== OFF) $.ui.log(effect.text)
    } else if (effect.type === 'step') step = { text: effect.text, givesWay: Boolean(effect.givesWay) }
    else if (effect.type === 'refresh') needsRefresh = true
    else if (effect.type === 'working') setWorking($, effect.isWorking)
    else if (effect.type === 'hide') narrated.add(effect.id)
    else if (effect.type === 'process') {
      if (!turn.isProcess) opener = null
      turn = processStarted(turn)
    }
    // A finish closes the process; one after it in the same turn (its skill's,
    // once its banner closed it) still gives the card its fields
    else if (effect.type === 'card' && (turn.isProcess || turn.kind === PROCESS)) {
      finish = effect.fields
      opener = null
      turn = processFinished(turn)
    }
  }
  facts.take(events)
  if (stages !== before) {
    await closeStretch($, stage)
    // The first stage, or one reached before and not any more: another piece
    // of work began
    if (!before.reached.length || !before.reached.every((id) => stages.reached.includes(id))) meter.startOver()
  }
  if (isStarting) await workStarted($)
  $.ui.invalidate('ui.render')
  if (!needsRefresh) return
  const reading = refresh($).catch(() => {})
  if (isWaiting) await reading
}

// Whether a surface the session draws on shows the panel (PANEL_SURFACES).
async function canShowPanel($) {
  const surfaces = await $.session.surfaces().catch(() => [])
  return surfaces.some((surface) => PANEL_SURFACES.includes(surface))
}

// Opens or closes the status panel, a third of the window wide. Where no
// surface draws it, it stays closed: asked (<isAsked>), a toast says where it
// shows; unasked, the first surface to attach that draws it opens it.
async function toggleStatus($, { isAsked = true } = {}) {
  if (isPaneOpen) {
    isPaneOpen = false
    await $.ui.close({ id: PANE })
  } else if (!(await canShowPanel($))) {
    if (isAsked) await $.ui.toast(PANEL_ELSEWHERE)
    else isPaneHeld = true
    return
  } else {
    isPaneHeld = false
    isPaneOpen = true
    await $.ui.open({ id: PANE, title: 'dotHey · status', ...(columns ? { columns: Math.max(28, Math.floor(columns / 3)) } : {}) })
  }
  $.ui.invalidate('ui.render')
  await persist($)
}

export function register(on) {
  // Every event there is, named nowhere, for the activity log. First, so it
  // sees each as it came and what all the other hooks made of it; it changes
  // nothing. Its own run of bash hey is the one event left out
  on('*', ($, e, next) => {
    const passed = next(e)
    if (!log.isWanted() || next.event === REQUEST || isStoring(e) || isDraft(next.event)) return passed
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

  // Each request to the model: every piece of the answer (text, thinking, tool
  // calls) goes on as it comes. The main conversation's say what follows each
  // reply, and the activity log stores them together with what the request
  // came to
  on('turn.step', async function* ($, e, next) {
    const started = log.isWanted() ? log.begin(REQUEST, e, next.origin) : null
    const pieces = []
    const cut = ['error', 'cut short']
    let outcome = cut
    const answer = next(e)
    try {
      let piece = await answer.next()
      while (!piece.done) {
        if (started) pieces.push(piece.value)
        // A tool call in the main conversation's stream makes its turn a task
        if (!e.agentId && piece.value?.kind === 'tool') turn = called(turn)
        if (!e.agentId) await settle($, streamed(replies, piece.value))
        yield piece.value
        piece = await answer.next()
      }
      outcome = ['result', piece.value]
      await measure($)
      meter.request(piece.value?.usage, stageNow())
      await closeStretch($, stageNow())
      return piece.value
    } catch (error) {
      outcome = ['error', String(error?.message || error)]
      throw error
    } finally {
      if (started) {
        log.end(started, outcome, pieces)
        store($)
      }
      // Whoever reads the answer stopped before its end, so it stops too
      if (outcome === cut) await answer.return?.()
    }
  })

  // A reply as it joins the conversation, before it's drawn
  on('session.append', async ($, e, next) => {
    const hasText = e.door === 'response' && !e.agentId && Array.isArray(e.message?.content) && e.message.content.some((block) => block.type === 'text' && block.text?.trim())
    if (hasText && !replyKinds.has(e.uuid)) replyKinds.set(e.uuid, replyKind())
    if (hasText) await settle($, arrived(replies, e.uuid))
    if (hasText) await followBanners($, e.message.content.filter((block) => block.type === 'text').map((block) => block.text).join('\n'))
    return next(e)
  })

  on('session.start', async ($, e, next) => {
    root = await $.session.root()
    conversation = await $.session.id()
    // Tells dotHey the mod is loaded for this session, so dotHey's skills load
    // through it instead of links (f013); nothing waits on it
    void heyJson($, MOD_BEAT, JSON.stringify({ hook_event_name: MOD_BEAT[1], session_id: conversation }))
    await measure($)
    await readDeclarations($)
    const wasOpen = await restore($)
    startedAt = await $.clock.now()
    await readReserved($)
    await publish($, derive(compiled, 'session', {}, SOURCE), { isWaiting: true })
    await readListing($)
    await readTips($)
    // Each session starts at a tip of its own
    tip = firstTip(conversation, tips.length)
    checkUpdate($)
    $.clock.every(UPDATE_EVERY, () => checkUpdate($))
    try {
      await $.command.register({ name: 'hey', description: 'Run a dotHey command (bash hey …) without a turn', argumentHint: '<command> [args]', immediate: true })
      await $.command.register({ name: 'hey-status', description: "Show or hide dotHey's status panel", immediate: true })
      await $.command.register({ name: 'hey-mode', description: "Choose how much of the work shows, or say which mode it's in", argumentHint: '[' + MODES.join('|') + ']', immediate: true })
    } catch {
      // A name already taken: dotHey works without it
    }
    // After a reload the panel is as it was; else it opens until dotHey is ready
    const isPaneWanted = wasOpen ?? (Boolean(status?.status) && status.status !== READY)
    if (isPaneWanted && !isPaneOpen) await toggleStatus($, { isAsked: false }).catch(() => {})
    return next(e)
  })

  // A surface that draws the panel attached: an open held back for want of
  // one happens now (a web session, before its tab connects)
  on('session.attach', async ($, e, next) => {
    const attached = await next(e)
    if (isPaneHeld && !isPaneOpen && PANEL_SURFACES.includes(e.surface)) await toggleStatus($, { isAsked: false }).catch(() => {})
    return attached
  })

  // The session's measures, as they change
  on('session.measure', async ($, e, next) => {
    meter.measure(e, stageNow())
    history.add(e, await $.clock.now())
    await watchCache($)
    if (isPaneOpen) $.ui.invalidate('ui.render')
    return next(e)
  })

  on('classic.InstructionsLoaded', async ($, e, next) => {
    instructions.add(e.file_path)
    if (ON_DEMAND.includes(e.load_reason) && typeof e.file_path === 'string') onDemand.add(e.file_path)
    if (isPaneOpen) $.ui.invalidate('ui.render')
    return next(e)
  })

  // Claude Code watches dotHey's folder, so the Project tab follows its files
  on('classic.SessionStart', async ($, e, next) => {
    const answer = (await next(e)) || {}
    if (!root) root = await $.session.root()
    if (!contextListing) await readListing($)
    if (!contextListing?.dir) return answer
    return { ...answer, watchPaths: [...(answer.watchPaths || []), root + '/' + contextListing.dir] }
  })

  // A file of dotHey's folder changed: its listing is read again
  on('classic.FileChanged', async ($, e, next) => {
    const dir = contextListing?.dir ? root + '/' + contextListing.dir + '/' : ''
    if (dir && String(e.file_path || '').startsWith(dir)) await readListing($)
    return next(e)
  })

  // What dotHey's watch put back after a call shows on the call's step
  on('classic.PostToolUse', async ($, e, next) => showRestored($, e.tool_use_id, await next(e)))
  on('classic.PostToolUseFailure', async ($, e, next) => showRestored($, e.tool_use_id, await next(e)))

  // What still runs as the turn ends; said once, though a hook may have Claude
  // go on and stop again
  on('classic.Stop', async ($, e, next) => {
    const count = (e.background_tasks || []).filter((task) => !IS_OVER.test(task.status)).length
    if (count && !e.stop_hook_active && mode !== OFF) $.ui.log(count + (count === 1 ? ' task is' : ' tasks are') + ' still running in the background.')
    return next(e)
  })

  on('prompt.autocomplete', async ($, e, next) => {
    const answer = await next(e)
    const typed = typedIn(e)
    if (!typed) return answer
    return { ...answer, suggestions: [...answer.suggestions, ...(await suggestionsFor($, typed))] }
  })

  // dotHey's session context in the system prompt
  on('prompt.compose', async ($, e, next) => {
    if (typeof e.model === 'string') model = e.model
    const composed = await next(e)
    if (!context) return composed
    return { ...composed, sections: [...composed.sections, { id: 'dothey:session', text: context, scope: 'session' }] }
  })

  // dotHey's status, asked again with every message, goes to Claude with a
  // conversation's first one and whenever it changed: a running conversation
  // keeps the system prompt it started with, which may hold an older status.
  // The interface's settings come with it, so a change shows from then on
  on('prompt.submit', async ($, e, next) => {
    if (expiring) {
      expiring = null
      $.ui.invalidate('ui.render')
    }
    if (!compiled.rules.length) await readDeclarations($)
    const current = await heyJson($, ['status:show', '--json'])
    const previous = status
    if (current) {
      asked += 1
      answered = asked
      setStatus(current)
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
    if (e.agentId) return compacted
    told.delete(await $.session.id())
    forgetContext($)
    return compacted
  })

  // The instruction files the conversation's context sends, as Claude Code
  // confirms them: only these are listed as in the context
  on('prompt.context', async ($, e, next) => {
    const answer = await next(e)
    confirmContext($, e, answer)
    return answer
  })

  // The SessionStart hook's copy, dropped while the system prompt has one
  // (Claude Code frames it as "SessionStart hook additional context: …")
  on('prompt.attachment', async ($, e, next) => {
    const attached = await next(e)
    if (e.type === NESTED_MEMORY && !e.agentId && typeof attached?.text === 'string') confirmOnDemand($, attached.text)
    const fromHook = e.origin?.kind === 'hook' && e.origin?.event === 'SessionStart'
    const isDotHey = fromHook && typeof attached.text === 'string' && attached.text.includes(SESSION_HEADER)
    if (context && isDotHey) return { text: null }
    return attached
  })

  // A subagent's turn is none of the main conversation's
  on('turn.start', async ($, e, next) => {
    if (e.agentId) return next(e)
    replies = turnStarted(replies)
    turn = nextTurn(turn)
    changed = new Map()
    // Work with no process or plan ended with its turn
    if (!turn.isProcess) {
      stages = initial()
      startFacts()
    }
    entries.push({ breaksFrom: 'quiet' })
    meter.startTurn(await $.clock.now())
    await publish($, derive(compiled, 'turn-start', {}, { ...SOURCE, turn: e.turnId }))
    return next(e)
  })

  // The turn's end: a process its skill finished closes with its card, a
  // task's answer gets its line when that's on, and a chat is left as it is
  on('turn.complete', async ($, e, next) => {
    if (e.agentId) return next(e)
    const source = { ...SOURCE, turn: e.turnId }
    settleRest(e.isAborted ? CUT : ANSWER)
    lastTitle = ''
    const usd = await closeTurn($, e.durationMs)
    // A call the turn's end cut short is no longer running
    for (const { id, call } of calls.values()) if (call.isRunning) track(id, { isRunning: false, isInterrupted: true })
    await publish($, derive(compiled, 'turn-end', {}, source))
    await watchCache($)
    const ended = await next(e)
    if (turn.kind === TASK) {
      lastCard = cardOf(facts.read(), {}, { ms: e.durationMs, usd })
      stages = initial()
    }
    const hasCard = mode !== OFF && turn.kind === PROCESS && finish !== null
    if (hasCard) await showCard($)
    if (finish !== null && !hasCard) finish = null
    await persist($)
    if (hasCard || mode === OFF || !isTakenOver(turn) || !hasAnswerLine()) return ended
    // The line alone: a text other than the answer is shown under it, and
    // Claude Code's own result is the answer itself
    return { ...ended, text: lineOf(e.durationMs, usd) }
  })

  // Every tool call: the reply it follows, and its events before the call and
  // after it, go to the listeners; a subagent's calls have no row here, and
  // follow none of the replies
  on('tool.call', async ($, e, next) => {
    const hasRow = !e.agentId && Boolean(e.tool_use_id)
    const events = [...derive(compiled, 'tool', { tool: e.tool, input: e }, SOURCE), ...factOfCall(compiled, e.tool, SOURCE)]
    if (!e.agentId) turn = called(turn)
    let before = []
    if (hasRow) before = begin(e.tool_use_id, { tool: e.tool, input: e })
    else if (!e.agentId) before = follow()
    if (!e.agentId) clearStep(events)
    if (hasRow) lastTitle = calls.get(e.tool_use_id).parts.findLast((part) => part.title)?.title || lastTitle
    await publish($, [...before, ...events])
    const result = await next(e)
    const output = result.result ?? result.output
    const text = result.deny || outputText(output) || result.text || ''
    if (!result.deny && !result.isError) {
      changed = withChanges(changed, output)
      facts.changed(output)
    }
    if (hasRow) track(e.tool_use_id, { output, text, deny: result.deny, isRunning: false, isErrored: Boolean(result.deny || result.isError) })
    await publish($, derive(compiled, 'result', { tool: e.tool, input: e, result, output: text }, SOURCE))
    $.ui.invalidate('ui.render')
    await persist($)
    return result
  })

  on('command.run', { command: 'hey' }, async ($, e) => {
    const { words: args, isOpen } = argumentsOf(e.args || '')
    if (isOpen) return { text: OPEN_QUOTE }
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

  // The chords hey.json binds (keybindings), where their context says: taken.
  // Any other key goes on at once, as every key comes through here. A chord
  // Claude Code binds itself never comes, so a binding of the person's wins
  on('ui.key', ($, e, next) => {
    const action = chordsFrom(status?.keybindings, e.component).get(String(e.key || '').toLowerCase())
    if (action !== PANEL_ACTION) return next(e)
    return toggleStatus($).then(() => ({}))
  })

  on('command.run', { command: 'hey-mode' }, async ($, e) => {
    if (!compiled.rules.length) return { text: "dotHey's events can't be read, so the mode stays " + OFF + '.' }
    const chosen = choose(mode, (e.args || '').trim())
    mode = chosen.mode
    steps = null
    $.ui.invalidate('ui.render')
    await persist($)
    return { text: chosen.text }
  })

  on('ui.close', async ($, e, next) => {
    if (e.id !== PANE) return next(e)
    isPaneOpen = false
    const closed = await next(e)
    await persist($)
    return closed
  })

  on('ui.render', { component: 'Pane' }, async ($, e, next) => {
    if (e.viewport?.columns) columns = e.viewport.columns
    if (e.requestId !== PANE) return next(e)
    const now = await $.clock.now()
    const inside = (e.props?.bodyColumns || 0) - 2 * (PANEL.paddingX || 0)
    return statusTabs($.ui.resolve(e), viewAt(now, inside), panelActions($))
  })

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    if (e.viewport?.columns) columns = e.viewport.columns
    if (!hasPromptLine()) return next(e)
    return indicator($.ui.resolve(e), compiled.stages, stages, status, { isWorking, mark: spinnerMark() })
  })

  // The current step in place of Claude Code's spinner, from the turn's start:
  // one line whose name comes once it's known, never another before it (f015)
  on('ui.render', { component: 'Spinner' }, async ($, e, next) => {
    if (mode === OFF) return next(e)
    return currentStep($.ui.resolve(e), workName(), spinnerMark())
  })

  // What the person typed, on a background, and a background task's end, as an
  // entry of its own; any other message as Claude Code draws it
  on('ui.render', { component: 'UserMessage' }, async ($, e, next) => {
    const ending = mode === OFF || e.props.isExpanded ? null : endingOf(e.props, taskNameOf(e.props.task?.toolUseId))
    if (ending) return taskEnding($.ui.resolve(e), ending)
    const drawnByClaudeCode = await next(e)
    if (mode === OFF || e.props.isExpanded || !TYPED.includes(e.props.origin?.kind)) return drawnByClaudeCode
    return messageBox($.ui.resolve(e), drawnByClaudeCode)
  })

  // A tool call's row: the steps it starts, or nothing. Claude Code's own full
  // view (ctrl+o) stays as it is
  on('ui.render', { component: 'ToolUse' }, async ($, e, next) => {
    if (mode === OFF || e.props.isExpanded) return next(e)
    const shown = [[e.requestId, e.props]]
    await beginDrawn($, shown)
    return stepList($.ui.resolve(e), stepsOf(shown), { root })
  })

  on('ui.render', { component: 'ToolGroup' }, async ($, e, next) => {
    if (mode === OFF || e.props.isExpanded) return next(e)
    const shown = e.props.calls.map((call, index) => [call.tool_use_id || e.requestId + '-' + index, call])
    await beginDrawn($, shown)
    return stepList($.ui.resolve(e), stepsOf(shown), { root })
  })

  on('ui.render', { component: 'ToolResult' }, async ($, e, next) => (mode === OFF || e.props.isExpanded ? next(e) : nothing($.ui.resolve(e))))
  on('ui.render', { component: 'ToolProgress' }, async ($, e, next) => (mode === OFF ? next(e) : nothing($.ui.resolve(e))))

  // A reply: as Claude Code draws it, on a background when it's an answer,
  // whatever it says. In a task or a process, a skill's banner lines are left out and
  // what comes before a call is dimmed, as is Claude Code's summary of it. One the mode hides takes no row, nor one it may yet
  // hide (f015). A reply that carries a results card (where no row could be
  // placed) has it under it
  on('ui.render', { component: 'AssistantMessage' }, async ($, e, next) => {
    if (mode !== OFF && e.props.isSummary) {
      const el = $.ui.resolve(e)
      return showsIn(mode, REPLIES_FROM.narration) ? reply(el, e.props.text, { isNarration: true }) : nothing(el)
    }
    replies = drawn(replies, e.requestId, isWorking)
    if (!replyKinds.has(e.requestId)) replyKinds.set(e.requestId, replyKind())
    if (mode === OFF) return next(e)
    const card = repliesCards.get(e.requestId)
    const el = $.ui.resolve(e)
    const withCard = (body) => (card ? el.Box({ flexDirection: 'column', children: [body, reportCard(el, card, e.viewport?.columns)] }) : body)
    if (!isReplyShown(e.requestId)) return withCard(nothing(el))
    const isAnswer = replyRoles.get(e.requestId) === ANSWER
    const { events, rest } = replyKinds.get(e.requestId) === CHAT ? { events: [], rest: e.props.text } : split(compiled, e.props.text, SOURCE)
    const isNarration = narrated.has(e.requestId)
    const body = events.length || isNarration ? reply(el, rest, { isNarration }) : await next(e)
    return withCard(isAnswer && rest ? answerBox(el, body) : body)
  })

  // The results card, in a row of its own in the transcript
  on('ui.render', { component: 'Placed' }, async ($, e, next) => {
    const card = e.props.plugin === $.plugin.name ? placedCards.get(e.props.id) : undefined
    if (!card) return next(e)
    return reportCard($.ui.resolve(e), card, e.viewport?.columns)
  })
}
