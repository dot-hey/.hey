// The results card of a piece of work, from facts alone: what the mod saw while
// it ran (files changed, test runs, records created, commands that
// failed, calls refused), what it spent, and the fields its skill's finish
// gave (hey.work.finished: title, state, headsUp, action). No reply's text is
// read. Pure: facts in, the card's model out.

import { withChanges, changesText } from './changes.js'
import { cost, duration } from './format.js'

const TITLE = 'Report'
const STATE = 'Done'
const ANSI = /\u001b\[[0-9;?]*[ -\/]*[@-~]/g
const CONTROL = /[\u0000-\u001f\u007f-\u009f]/g
// The most characters a field keeps before it's cut to the card's width.
const FIELD_LIMIT = 300
// The most items a row names before it counts the rest.
const ROW_ITEMS = 3

// What the facts' events say, by their name.
const IS_PASSED = /^hey\.tests\.run\.passed$/
const IS_FAILED_RUN = /^hey\.tests\.run\.failed$/
const IS_CODE_CHANGED = /^hey\.code\./
const IS_CREATED = /^hey\.records\.[^.]+\.created$/
const IS_FAILED_COMMAND = /^hey\.commands\.(?:[^.]+\.)?[^.]+\.failed$/
const IS_REFUSED = /^hey\.guards\.call\.refused$/

// What the tests came to, by the last run after the last change to the code.
export const PASSED = 'passed'
export const FAILED = 'failed'
export const NOT_RUN = 'not run'
const TEST_ROLES = { [PASSED]: 'success', [FAILED]: 'error' }

// The facts of one piece of work, as they come.
export function createFacts() {
  let files = new Map()
  let tests = ''
  let isCodeChanged = false
  let records = []
  let failed = []
  let refused = []
  return {
    // The events of one moment of the activity, in order: the files a call
    // changed and the tests it ran come together, its run being the later.
    take(events) {
      if (events.some(({ name }) => IS_CODE_CHANGED.test(name))) {
        tests = ''
        isCodeChanged = true
      }
      for (const { name, payload } of events) {
        if (IS_PASSED.test(name)) tests = PASSED
        else if (IS_FAILED_RUN.test(name)) tests = FAILED
        else if (IS_CREATED.test(name)) records = [...records, [payload.id, payload.slug].filter(Boolean).join(' ') || payload.kind]
        else if (IS_FAILED_COMMAND.test(name)) failed = [...failed, [payload.namespace, payload.verb].filter(Boolean).join(':')]
        else if (IS_REFUSED.test(name)) refused = [...refused, payload.code || payload.tool]
      }
    },
    // A tool call's result, with the files it changed.
    changed(result) {
      files = withChanges(files, result)
    },
    reset() {
      files = new Map()
      tests = ''
      isCodeChanged = false
      records = []
      failed = []
      refused = []
    },
    read: () => ({ files, tests: tests || (isCodeChanged && files.size ? NOT_RUN : ''), records, failed, refused }),
  }
}

// <value> as plain text on one line: no control characters or ANSI codes,
// spaces folded, and no longer than FIELD_LIMIT.
export function plainText(value) {
  const text = String(value ?? '').replace(ANSI, '').replace(CONTROL, ' ').replace(/\s+/g, ' ').trim()
  return text.length > FIELD_LIMIT ? text.slice(0, FIELD_LIMIT - 1) + '…' : text
}

// <items> named, the first few, the rest counted.
function named(items) {
  const unique = [...new Set(items.filter(Boolean))]
  const rest = unique.length - ROW_ITEMS
  return unique.slice(0, ROW_ITEMS).join(' · ') + (rest > 0 ? ' · ' + rest + ' more' : '')
}

// The card of a process: <facts> as read, the finish's <fields>, and what the
// process <spent> ({ ms, usd }), which is no result (isSpent). Rows only for
// what happened.
export function cardOf(facts, fields = {}, spent = null) {
  const rows = []
  if (facts.files.size) rows.push({ label: 'Changes', value: changesText(facts.files) })
  if (facts.tests) rows.push({ label: 'Tests', value: facts.tests.charAt(0).toUpperCase() + facts.tests.slice(1), role: TEST_ROLES[facts.tests] })
  if (facts.records.length) rows.push({ label: 'Records', value: named(facts.records) })
  if (facts.failed.length) rows.push({ label: 'Failed', value: named(facts.failed), role: 'error' })
  if (facts.refused.length) rows.push({ label: 'Refused', value: named(facts.refused), role: 'error' })
  if (spent?.ms) rows.push({ label: spent.usd == null ? 'Time' : 'Cost', value: [spent.usd == null ? '' : cost(spent.usd), duration(spent.ms)].filter(Boolean).join(' · '), isSpent: true })
  const headsUp = plainText(fields.headsUp)
  const action = plainText(fields.action)
  return {
    title: plainText(fields.title) || '',
    state: plainText(fields.state) || STATE,
    hasFailed: facts.tests === FAILED,
    rows,
    headsUp: headsUp ? [headsUp] : [],
    actions: action ? [action] : [],
  }
}

export const DEFAULT_TITLE = TITLE

// <value> in pieces, { text, href }: its Markdown and bare links apart, only
// http and https ones made links.
export function linkPieces(value) {
  const pieces = []
  let last = 0
  for (const found of value.matchAll(/\[([^\]]+)\]\((https?:\/\/[^\s)]+)\)|https?:\/\/[^\s)]+/g)) {
    if (found.index > last) pieces.push({ text: value.slice(last, found.index), href: '' })
    pieces.push({ text: found[1] || found[0], href: found[2] || found[0] })
    last = found.index + found[0].length
  }
  if (last < value.length) pieces.push({ text: value.slice(last), href: '' })
  return pieces
}
