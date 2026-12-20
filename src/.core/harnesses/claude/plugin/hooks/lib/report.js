// A report reply, read into what its card shows. The format is REPLIES.md's:
//
//   ✅ <outcome> · <state>
//   - <Label>: <value>
//   ⚠️ <heads-up>   ❌ <error>   🔷 <action>
//
// 🔷 is an action, apart from the heads-ups. Anything else in the reply stays
// outside the card. Pure.

const STATES = { '✅': 'Done', '⚠': 'Done, with heads-ups', '❌': 'Failed' }
const OPENING = /^(✅|⚠|❌)\uFE0F?\s*(.*)$/u
const HEADS_UP = /^(?:⚠|❌)\uFE0F?\s*(.+)$/u
const ACTION = /^🔷\uFE0F?\s*(.+)$/u
const ROW = /^[-*]\s+(?:\*\*)?([^:*`]{1,24}?)(?:\*\*)?:(?:\*\*)?\s+(.+)$/
const PREFIX = /^report\s*[·:]\s*/i
const SEPARATOR = ' · '
const FENCE = /^\s*```/

// <text> as { title, state, hasFailed, rows: [{ label, value }], headsUp: [], actions: [],
// outside }, outside being the Markdown that isn't the card's.
export function parseReport(text) {
  const lines = String(text || '').split('\n')
  const start = lines.findIndex((line) => line.trim())
  const opening = OPENING.exec(plain(lines[start] || '')) || ['', '✅', '']
  const report = { ...titleOf(opening[2], STATES[opening[1]]), hasFailed: opening[1] === '❌', rows: [], headsUp: [], actions: [] }
  const outside = []
  let isFenced = false
  // Continues the last entry with a line wrapped under it
  let extend = null
  for (const line of lines.slice(start + 1)) {
    const isFence = FENCE.test(line)
    if (isFence) isFenced = !isFenced
    if (isFence || isFenced) {
      outside.push(line)
      extend = null
      continue
    }
    const headsUp = HEADS_UP.exec(line.trim())
    const action = ACTION.exec(line.trim())
    const row = ROW.exec(line)
    if (action) {
      const index = report.actions.push(plain(action[1])) - 1
      extend = (more) => { report.actions[index] += ' ' + more }
    } else if (headsUp) {
      const index = report.headsUp.push(plain(headsUp[1])) - 1
      extend = (more) => { report.headsUp[index] += ' ' + more }
    } else if (row) {
      const entry = { label: row[1].trim(), value: plain(row[2]) }
      report.rows.push(entry)
      extend = (more) => { entry.value += ' ' + more }
    } else if (extend && /^\s+\S/.test(line)) {
      extend(plain(line.trim().replace(/^[-*]\s+/, '')))
    } else {
      outside.push(line)
      extend = null
    }
  }
  return { ...report, outside: outside.join('\n').trim() }
}

// The outcome and its state, split at the last separator.
function titleOf(text, fallback) {
  const outcome = text.replace(PREFIX, '').trim()
  const at = outcome.lastIndexOf(SEPARATOR)
  if (at < 0) return { title: outcome, state: fallback }
  return { title: outcome.slice(0, at).trim(), state: outcome.slice(at + SEPARATOR.length).trim() || fallback }
}

// Text without Markdown's bold and code marks, which a card's cells don't draw.
function plain(text) {
  return text.replace(/\*\*([^*]+)\*\*/g, '$1').replace(/`([^`]+)`/g, '$1').trim()
}

// <value> in pieces, { text, href }: its Markdown and bare links apart.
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
