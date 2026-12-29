// What a reply is made of, and what follows it: a tool call makes it the turn's
// opening (its first one) or narration, the end of the model's answer makes it
// the answer. Pure: state in, state out.
//
// The stream of a request says it first, as the piece after a reply's text: the
// n-th text of a turn's requests is the n-th reply that arrives, whichever of
// the two comes first. Where there's no stream to follow, the first tool call
// after a reply was drawn says it.

import { derive } from './events.js'

export const ANSWER = 'answer'
// How a report opens, as dotHey's reply format has it.
const REPORT = /^\s*(?:✅|⚠️?|❌)/u
const CALLS_A_TOOL = 'tool_use'

// The state as a turn starts, the replies already seen kept. <blocks> is what
// each text of the stream turned out to be, empty until it's known, and
// <arrivals> the replies in order.
export const turnStarted = (replies) => ({ seen: replies?.seen || new Set(), pending: [], hasOpening: false, isStreamed: false, blocks: [], arrivals: [], request: 0, text: '' })

const told = (replies, ids = [], isFollowed = false) => ({ replies, ids, isFollowed, kind: ids.length ? replies.blocks[replies.arrivals.indexOf(ids[0])] : '' })

// The state after a <piece> of the stream, as { replies, kind, ids,
// isFollowed }: the replies a tool call now follows, if they have arrived, and
// whether one follows any.
export function streamed(replies, piece) {
  const next = { ...replies, isStreamed: true }
  if (piece.kind === 'text') {
    const text = next.request + ':' + piece.index
    if (!String(piece.text ?? '').trim() || text === next.text) return told(next)
    return told({ ...next, text, blocks: [...next.blocks, ''] })
  }
  if (piece.kind === 'stop') {
    const isOver = piece.stopReason !== CALLS_A_TOOL
    return told({ ...next, request: next.request + 1, blocks: isOver ? next.blocks.map((block) => block || ANSWER) : next.blocks })
  }
  if (piece.kind !== 'tool' || next.blocks.every(Boolean)) return told(next)
  const kind = next.hasOpening ? 'narration' : 'opening'
  const ids = next.arrivals.filter((_, index) => next.blocks[index] === '')
  return told({ ...next, hasOpening: true, blocks: next.blocks.map((block) => block || kind) }, ids, true)
}

// The state after reply <id> joins the conversation, as streamed gives it.
export function arrived(replies, id) {
  if (!id || replies.arrivals.includes(id)) return told(replies)
  const next = { ...replies, isStreamed: true, seen: new Set([...replies.seen, id]), arrivals: [...replies.arrivals, id] }
  const kind = next.blocks[next.arrivals.length - 1]
  return told(next, kind && kind !== ANSWER ? [id] : [])
}

// The state after reply <id> is drawn. With no stream, it's one to follow only
// when it's new and drawn while Claude works: replies are drawn again and
// again, so each counts only the first time it's seen.
export function drawn(replies, id, isWorking) {
  if (!id || replies.isStreamed || replies.seen.has(id)) return replies
  return { ...replies, seen: new Set([...replies.seen, id]), pending: isWorking ? [...replies.pending, id] : replies.pending }
}

// The replies a tool call follows with no stream, as { replies, kind, ids }:
// kind is opening, narration, or empty when no new reply came before the call.
export function followed(replies) {
  if (replies.isStreamed || !replies.pending.length) return { replies, kind: '', ids: [] }
  return { replies: { ...replies, pending: [], hasOpening: true }, kind: replies.hasOpening ? 'narration' : 'opening', ids: replies.pending }
}

// What the turn's replies turned out to be so far, as [id, kind] pairs.
export const decided = (replies) => replies.arrivals.map((id, index) => [id, replies.blocks[index]]).filter(([, kind]) => kind)

// What reply <id> is if a tool call follows it, while nothing has said yet
// what does; empty once it's known, or for a reply of another turn.
export function kindIfFollowed(replies, id) {
  if (!isUndecided(replies, id)) return ''
  return replies.hasOpening ? 'narration' : 'opening'
}

// Whether <text> is a report, which has a look of its own.
export const isReport = (text) => REPORT.test(String(text || ''))

// Whether nothing has said yet what follows reply <id> of the turn.
function isUndecided(replies, id) {
  if (!replies.isStreamed) return replies.pending.includes(id)
  const index = replies.arrivals.indexOf(id)
  return index >= 0 && !replies.blocks[index]
}

// A reply's text as { events, rest }: the events its lines are (a skill's
// banner), and the text without those lines.
export function split(compiled, text, source) {
  const events = derive(compiled, 'text', { text }, source)
  const taken = new Set(events.map((event) => event.line))
  const rest = String(text || '').split('\n').filter((_, index) => !taken.has(index)).join('\n').trim()
  return { events, rest }
}
