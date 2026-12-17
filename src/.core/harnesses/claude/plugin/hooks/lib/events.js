// dotHey's events, from their declarations (events.json, core's and each
// plugin's, as bash hey events:rules gives them). Pure: declarations and a
// harness's activity in, events out. An event is a fact: an envelope
// ({ name, id, time, version, source }) and its payload.

import { firstLine } from './format.js'

const FENCE = /^\s*```/

let sequence = 0

// Compiles events:rules' answer: core first, then each plugin, whose rules
// and listeners come after core's and whose entries never replace core's.
export function compile(answer) {
  const sources = [answer?.core, ...((answer?.plugins || []).map((plugin) => plugin.events))].filter(Boolean)
  const compiled = { version: answer?.core?.version || 1, stages: [], events: {}, rules: [], listeners: [], calls: [], steps: {} }
  for (const source of sources) {
    for (const call of source.calls || []) {
      try {
        compiled.calls.push({ row: call.row, tools: new RegExp('^(?:' + call.tool + ')$') })
      } catch {
        // A row whose pattern doesn't compile is left out
      }
    }
    if (!compiled.stages.length && Array.isArray(source.stages)) compiled.stages = source.stages
    for (const rule of source.rules || []) {
      try {
        compiled.rules.push({ ...rule, tools: rule.tool ? new RegExp('^(?:' + rule.tool + ')$') : null, regex: new RegExp(rule.pattern ?? ''), outputRegex: rule.output ? new RegExp(rule.output) : null })
      } catch {
        // A rule whose pattern doesn't compile is left out
      }
    }
    compiled.events = { ...(source.events || {}), ...compiled.events }
    compiled.steps = { ...(source.steps || {}), ...compiled.steps }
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
// line), or one of MOMENTS. <data> holds { tool, input, result } or { text }.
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
  const input = data.input || {}
  const result = data.result || {}
  const outcome = result.deny || result.isError ? 'error' : 'ok'
  for (const rule of compiled.rules) {
    if (rule.on !== on || !rule.tools?.test(data.tool || '')) continue
    if (rule.only && rule.only !== outcome) continue
    // A rule with no field is on every call of its tool
    const value = rule.field === undefined ? '' : rule.field === 'deny' ? result.deny : input[rule.field]
    const found = typeof value === 'string' ? rule.regex.exec(value) : null
    if (!found) continue
    const output = data.output || ''
    const extra = rule.outputRegex ? rule.outputRegex.exec(output)?.groups : {}
    const fields = { tool: data.tool, path: input.file_path || input.path || '', ...(found.groups || {}), ...(extra || {}) }
    if (on === 'result') {
      fields.outcome = rule.outcomes?.[outcome] || outcome
      fields.output = output
      fields.said = firstLine(output)
    }
    events.push(make(compiled, rule, fields, { ...source, kind: on }))
  }
  return events
}

// An event of <rule> from the fields its match gave.
function make(compiled, rule, fields, source) {
  if (rule.kinds) fields.kind = rule.kinds[fields[rule.kindFrom]] || fields[rule.kindFrom] || ''
  const name = fill(rule.event, fields).replace(/\.{2,}/g, '.').replace(/\.$/, '')
  const payload = rule.payloadFrom === 'args' ? parseArgs(fields.args) : { ...fields }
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
  return fillDeep(merged, event.payload)
}

// The row of a call of <tool> with <input> that no listener declares one for:
// the first in calls that names its tool; null when none does.
export function rowOfCall(compiled, tool, input) {
  for (const call of compiled.calls) {
    const found = call.tools.exec(tool || '')
    if (found) return fillDeep(call.row, { ...input, ...(found.groups || {}), tool })
  }
  return null
}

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
