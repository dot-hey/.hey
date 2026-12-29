// dotHey's events, from their declarations (events.json, core's and each
// plugin's, as bash hey events:rules gives them). Pure: declarations and a
// harness's activity in, events out. An event is a fact: an envelope
// ({ name, id, time, version, source }) and its payload.

import { firstLine, sentence, wordsOf } from './format.js'
import { testRunners } from './runners.js'
import { commandsOf, ownsStatus } from './shell.js'

const FENCE = /^\s*```/
// The field of a tool's input that holds a shell call: a rule on it runs on
// each of the call's commands.
const COMMAND = 'command'
// A command of dotHey's own, and the tool the files it didn't write come from.
const OWN_COMMAND = /^(?:bash\s+)?(?:\S*\/)?hey(?:\s|$)/
const WRITE = 'Write'
const CLOSING_ICON = '✅'
// Where a rule's payload comes from: the envelope the command printed.
const ENVELOPE = 'envelope'
// What a bash hey command does, when steps doesn't say.
const ACTIVITY = 'running dotHey'
// What Claude Code puts before the name of a server of claude.ai, or a plugin's.
const HARNESS_PREFIX = /^(?:claude_ai_|plugin_[^_]+_)/

let sequence = 0

// Compiles events:rules' answer: the spinner (its frames, and the <ms> each
// one shows for), as dotHey's theme has it, and the declarations, core first, then each plugin, whose rules
// and listeners come after core's and whose entries never replace core's. <own>
// are the project's test commands (tests.commands).
export function compile(answer, own = []) {
  const sources = [answer?.core, ...((answer?.plugins || []).map((plugin) => plugin.events))].filter(Boolean)
  const compiled = { version: answer?.core?.version || 1, spinner: answer?.spinner || null, stages: [], events: {}, rules: [], listeners: [], calls: [], steps: {}, verbs: {}, services: {}, testRun: testRunners(sources.map((source) => source.runners), own) }
  for (const source of sources) {
    for (const call of source.calls || []) {
      try {
        compiled.calls.push({ row: call.row, event: call.event, tools: new RegExp('^(?:' + call.tool + ')$'), command: call.command ? new RegExp(call.command) : null, every: call.every ? new RegExp(call.every) : null })
      } catch {
        // A row whose pattern doesn't compile is left out
      }
    }
    if (!compiled.stages.length && Array.isArray(source.stages)) compiled.stages = source.stages
    for (const rule of source.rules || []) {
      try {
        compiled.rules.push({ ...rule, tools: rule.tool ? new RegExp('^(?:' + rule.tool + ')$') : null, regex: new RegExp(rule.pattern ?? '', rule.each ? 'g' : ''), whenRegex: rule.when ? new RegExp(rule.when) : null, unlessRegex: rule.unless ? new RegExp(rule.unless) : null, outputRegex: rule.output ? new RegExp(rule.output) : null })
      } catch {
        // A rule whose pattern doesn't compile is left out
      }
    }
    compiled.events = { ...(source.events || {}), ...compiled.events }
    for (const words of ['steps', 'verbs', 'services']) compiled[words] = { ...(source[words] || {}), ...compiled[words] }
    for (const [key, reaction] of Object.entries(source.listeners || {})) {
      if (!compiled.listeners.some((listener) => listener.key === key)) compiled.listeners.push({ key, reaction, rank: rankOf(key) })
    }
  }
  return compiled
}

// How specific a listener's key is: more named segments rank higher.
function rankOf(key) {
  return key.split('.').reduce((rank, segment) => rank + (segment === '*' ? 1 : 2), 0)
}

// Whether a listener's <key> catches event <name>: equal, a prefix, or equal
// with * standing for one segment.
export function catches(key, name) {
  const keys = key.split('.')
  const names = name.split('.')
  if (keys.length > names.length) return false
  return keys.every((segment, index) => segment === '*' || segment === names[index])
}

// {name} in <template>, filled from <fields>; nothing for a missing field.
export function fill(template, fields) {
  return String(template ?? '').replace(/\{([a-zA-Z_.]+)\}/g, (_, name) => {
    const value = name.split('.').reduce((value, key) => value?.[key], fields)
    return value == null ? '' : String(value)
  })
}

// An event's envelope around <payload>.
export function envelope(compiled, name, payload, source) {
  sequence += 1
  return { name, id: 'hey-' + Date.now().toString(36) + '-' + sequence, time: new Date().toISOString(), version: compiled.version, source, payload }
}

// key=value pairs, quoted or not, as a payload.
export function parseArgs(text) {
  const payload = {}
  for (const found of String(text || '').matchAll(/([A-Za-z][\w-]*)=(?:"([^"]*)"|'([^']*)'|(\S+))/g)) {
    payload[found[1]] = found[2] ?? found[3] ?? found[4] ?? ''
  }
  return payload
}

// The moments a harness reports as they are, with nothing to match: a rule
// on one needs no pattern, and <data> is its event's payload.
export const MOMENTS = ['session', 'turn-start', 'turn-end', 'opening', 'narration']

// The events a harness's activity is, in rule order: <on> is tool (before
// a call), result (after it), text (each line of a reply), reply (its first
// line), or one of MOMENTS. <data> holds { tool, input, result, output } or
// { text }. An event of a shell call has the place of its command in <at>.
export function derive(compiled, on, data, source = {}) {
  const events = []
  if (MOMENTS.includes(on)) {
    return compiled.rules.filter((rule) => rule.on === on).map((rule) => make(compiled, rule, { ...data }, { ...source, kind: on }))
  }
  if (on === 'text') {
    let isFenced = false
    for (const [line, text] of String(data.text || '').split('\n').entries()) {
      if (FENCE.test(text)) isFenced = !isFenced
      if (isFenced) continue
      for (const rule of compiled.rules) {
        if (rule.on !== 'text') continue
        const found = rule.regex.exec(text.trim())
        if (found) {
          events.push({ ...make(compiled, rule, { ...(found.groups || {}) }, { ...source, kind: 'text' }), line })
          break
        }
      }
    }
    return events
  }
  if (on === 'reply') {
    const first = String(data.text || '').split('\n').find((text) => text.trim() !== '')
    for (const rule of compiled.rules) {
      const found = first && rule.on === 'reply' ? rule.regex.exec(first.trim()) : null
      if (found) events.push(make(compiled, rule, { ...(found.groups || {}) }, { ...source, kind: 'reply' }))
    }
    return events
  }
  return deriveCall(compiled, on, data, source)
}

// The events of a tool call, before it or after it.
function deriveCall(compiled, on, data, source) {
  const input = data.input || {}
  const result = data.result || {}
  const rules = compiled.rules.filter((rule) => rule.on === on && rule.tools?.test(data.tool || ''))
  const commands = typeof input[COMMAND] === 'string' ? commandsOf(input[COMMAND]) : []
  const call = { ...data, on, input, result, source, commands, isSole: new Set(commands.map((one) => one.pipeline)).size < 2, hasFailed: Boolean(result.deny || result.isError) }
  const events = []
  // A refused call ran none of its commands
  if (on !== 'result' || !result.deny || call.isSole) {
    commands.forEach((command, at) => {
      for (const rule of rules.filter((one) => one.field === COMMAND)) {
        const isOnly = Boolean(rule.outputRegex) && commands.filter((one) => matchesOf(compiled, rule, one.text).length).length === 1
        for (const found of matchesOf(compiled, rule, command.text)) events.push(...eventOf(compiled, rule, found, call, { isOnly, at }).map((event) => ({ ...event, at })))
      }
    })
  }
  for (const rule of rules.filter((one) => one.field !== COMMAND)) {
    // A rule with no field is on every call of its tool
    const value = rule.field === undefined ? '' : rule.field === 'deny' ? result.deny : input[rule.field]
    for (const found of typeof value === 'string' ? matchesOf(compiled, rule, value) : []) events.push(...eventOf(compiled, rule, found, call, { isOnly: true }))
  }
  if (on === 'result') events.push(...changesOf(compiled, commands, events, result, source))
  return events
}

// What <rule> finds in <text>: one match, or each one when it asks for them.
function matchesOf(compiled, rule, text) {
  if (rule.unlessRegex?.test(text) || (rule.whenRegex && !rule.whenRegex.test(text))) return []
  if (rule.isTestRun) {
    const run = compiled.testRun(text)
    return run ? [{ groups: run }] : []
  }
  if (rule.each) return [...text.matchAll(rule.regex)]
  const found = rule.regex.exec(text)
  return found ? [found] : []
}

// The event of <rule> for what it <found> in a call, or none. What a call
// printed and came to is told for a command only when it's surely that
// command's: it ran alone, or the rule reads a pattern of its own, that no
// other command of the call has.
function eventOf(compiled, rule, found, call, { isOnly, at }) {
  const { input, on } = call
  const fields = { tool: call.tool, path: input.file_path || input.path || '', ...(found.groups || {}) }
  if (on !== 'result') return [make(compiled, rule, fields, { ...call.source, kind: on })]
  const output = call.isSole ? call.output || '' : ''
  const read = rule.outputRegex?.exec(call.isSole || isOnly ? call.output || '' : '')
  if (rule.outputRegex && !read && !call.isSole) return []
  Object.assign(fields, read?.groups || {})
  if (rule.needsStatus && !(isOver(call) && ownsStatus(call.commands, at, call.hasFailed))) return []
  if (rule.payloadFrom === ENVELOPE) {
    // What the command printed proves it ran, whatever the call's other
    // commands came to; a refused call ran none of them
    if (call.result.deny) return []
    const sent = envelopeIn(call.output, fields.name ?? rule.event) ?? sentBy(compiled, found, call)
    return sent ? [make(compiled, rule, { name: sent.name, sent: sent.payload }, { ...call.source, kind: on })] : []
  }
  const outcome = call.hasFailed && (call.isSole || rule.needsStatus) ? 'error' : 'ok'
  if (rule.only && rule.only !== outcome) return []
  Object.assign(fields, { outcome: rule.outcomes?.[outcome] || outcome, output, said: firstLine(output) })
  return [make(compiled, rule, fields, { ...call.source, kind: on })]
}

// The event a command printed for <name>, as bash hey events:emit prints it:
// a line of <output> holding a JSON envelope of that name; null when none does.
function envelopeIn(output, name) {
  for (const line of String(output || '').split('\n')) {
    if (!line.trim().startsWith('{')) continue
    try {
      const sent = JSON.parse(line)
      if (sent?.name === name && sent.payload && typeof sent.payload === 'object' && !Array.isArray(sent.payload)) return sent
    } catch {
      // A line that only looks like JSON is no envelope
    }
  }
  return null
}

// The event a command names when what it printed never came back (silenced,
// or lost among a call's other output): its name and key=value fields, as
// events:emit reads them. None when the command alone failed, or names an
// event no one declares.
function sentBy(compiled, found, call) {
  if (call.isSole && call.hasFailed) return null
  const name = found.groups?.name
  if (!name || !isDeclared(compiled, name)) return null
  return { name, payload: parseArgs(found.input.slice(found.index + found[0].length)) }
}

// Whether a call ran to its end: one left in the background returns before it.
const isOver = ({ input, result }) => !input.run_in_background && !result.result?.backgroundTaskId && !result.deny && !result.result?.interrupted

// The files a shell call changed, as the harness reports them, each as if it
// had been written: but those dotHey wrote itself, which its commands tell.
function changesOf(compiled, commands, events, result, source) {
  const files = result.result?.bashEditDiff?.changedFiles
  if (!Array.isArray(files) || (commands.length && commands.every((one) => OWN_COMMAND.test(one.text)))) return []
  const created = events.map((event) => event.payload.path).filter(Boolean)
  return files
    .filter((file) => typeof file === 'string' && !created.some((path) => file === path || file.endsWith('/' + path)))
    .flatMap((file, index) => derive(compiled, 'tool', { tool: WRITE, input: { file_path: file } }, source).map((event) => ({ ...event, at: commands.length + index })))
}

// Whether a banner's event says its skill is over.
export const isClosing = ({ payload }) => payload.phase === 'DONE' || (!payload.phase && payload.icon === CLOSING_ICON)

// The string values of <fields>: an envelope's payload is the command's to say.
function textsOf(fields) {
  return Object.fromEntries(Object.entries(fields || {}).filter(([, value]) => typeof value === 'string'))
}

// An event of <rule> from the fields its match gave.
function make(compiled, rule, fields, source) {
  if (rule.kinds) fields.kind = rule.kinds[fields[rule.kindFrom]] || fields[rule.kindFrom] || ''
  const name = fill(rule.event, fields).replace(/\.{2,}/g, '.').replace(/\.$/, '')
  const payload = rule.payloadFrom === 'args' ? parseArgs(fields.args) : rule.payloadFrom === ENVELOPE ? textsOf(fields.sent) : { ...fields }
  const stage = compiled.stages.find((one) => one.id === payload.stage)
  if (stage) payload.stageLabel = stage.label
  return { ...envelope(compiled, name, payload, source), rule: rule.id }
}

// What the listeners declared for <event>: every matching key's reaction,
// the more specific overriding the less (a row field by field), each value
// filled from the payload.
export function reactionTo(compiled, event) {
  const merged = {}
  for (const listener of compiled.listeners.filter((one) => catches(one.key, event.name)).sort((a, b) => a.rank - b.rank)) {
    const row = merged.row && listener.reaction.row ? { ...merged.row, ...listener.reaction.row } : listener.reaction.row
    Object.assign(merged, listener.reaction, row === undefined ? {} : { row })
  }
  return fillDeep(merged, { ...event.payload, ...wordsFor(compiled, event.payload) })
}

// What a row may say of <payload> in words: label, its slug's; activity, what
// its bash hey namespace does; and stageLabels, its stages'.
function wordsFor(compiled, payload) {
  const labels = String(payload.stages ?? '').split(',').map((id) => compiled.stages.find((stage) => stage.id === id.trim())?.label).filter(Boolean)
  const activity = Object.hasOwn(compiled.steps, payload.namespace ?? '') ? compiled.steps[payload.namespace] : ACTIVITY
  return { label: sentence(wordsOf(payload.slug)), activity: activity.charAt(0).toUpperCase() + activity.slice(1), stageLabels: labels.join(' → ') }
}

// An integration's action and its service, in words: "Creating issue", "Linear".
function wordsOfAction(compiled, { server = '', action = '' }) {
  const service = wordsOf(server.replace(HARNESS_PREFIX, ''))
  const said = wordsOf(action)
  const isNamed = said.toLowerCase().startsWith(service.toLowerCase() + ' ')
  const [verb, ...object] = (isNamed ? said.slice(service.length + 1) : said).toLowerCase().split(' ')
  const known = Object.hasOwn(compiled.verbs, verb) ? compiled.verbs[verb] : sentence(verb)
  const names = service.split(' ').map((word) => (Object.hasOwn(compiled.services, word.toLowerCase()) ? compiled.services[word.toLowerCase()] : word.charAt(0).toUpperCase() + word.slice(1)))
  return { act: [known, ...object].join(' '), serviceName: names.join(' ') }
}

// The fact a call of <tool> is, as calls declares it: one event, or none.
export function factOfCall(compiled, tool, source) {
  const event = compiled.calls.find((call) => call.tools.test(tool || ''))?.event
  return event ? [envelope(compiled, event, { tool }, source)] : []
}

// The row of a call of <tool> with <input> that no listener declares one for:
// the first in calls that names its tool, and its commands when it says which;
// null when none does. Only the input's texts and numbers fill it.
export function rowOfCall(compiled, tool, input) {
  const commands = typeof input?.[COMMAND] === 'string' ? commandsOf(input[COMMAND]).map((one) => one.text) : []
  const values = Object.fromEntries(Object.entries(input || {}).filter(([, value]) => ['string', 'number'].includes(typeof value)))
  for (const call of compiled.calls) {
    const found = call.tools.exec(tool || '')
    if (!found || !isKindOf(call, commands)) continue
    const words = found.groups?.action ? wordsOfAction(compiled, found.groups) : {}
    return fillDeep(call.row, { ...values, ...(found.groups || {}), ...words, tool })
  }
  return null
}

// Whether <commands> are what <call> declares: one matches its command, and
// all of them its every.
const isKindOf = ({ command, every }, commands) => (!command || commands.some((one) => command.test(one))) && (!every || (commands.length > 0 && commands.every((one) => every.test(one))))

// Whether <fields> has every field <template> names.
function isFilled(template, fields) {
  return [...template.matchAll(/\{([a-zA-Z_]+)\}/g)].every((found) => fields[found[1]] != null && fields[found[1]] !== '')
}

// { oneOf: [...] } gives the first template whose fields are all there.
function fillDeep(value, fields) {
  if (typeof value === 'string') return fill(value, fields)
  if (Array.isArray(value)) return value.map((item) => fillDeep(item, fields))
  if (Array.isArray(value?.oneOf)) return fill(value.oneOf.find((template) => isFilled(template, fields)), fields)
  if (value && typeof value === 'object') return Object.fromEntries(Object.entries(value).map(([key, item]) => [key, fillDeep(item, fields)]))
  return value
}

// Whether <name> is declared (core's or a plugin's), * standing for one segment.
export function isDeclared(compiled, name) {
  return Object.keys(compiled.events).some((key) => key.split('.').length === name.split('.').length && catches(key, name))
}
