// What a reply is made of, and which reply a tool call follows: a turn's
// first one (its opening) or a later one (narration). Pure: state in, state
// out. Replies are drawn again and again, so each counts only the first time
// it's seen.

import { derive } from './events.js'

// The state as a turn starts, the replies already seen kept.
export const turnStarted = (replies) => ({ seen: replies?.seen || new Set(), pending: [], hasOpening: false })

// The state after reply <id> is drawn; it's one to follow only when it's new
// and drawn while Claude works.
export function drawn(replies, id, isWorking) {
  if (!id || replies.seen.has(id)) return replies
  return { ...replies, seen: new Set([...replies.seen, id]), pending: isWorking ? [...replies.pending, id] : replies.pending }
}

// The replies a tool call follows, as { replies, kind, ids }: kind is opening,
// narration, or empty when no new reply came before the call.
export function followed(replies) {
  if (!replies.pending.length) return { replies, kind: '', ids: [] }
  return { replies: { ...replies, pending: [], hasOpening: true }, kind: replies.hasOpening ? 'narration' : 'opening', ids: replies.pending }
}

// Whether reply <id> may still turn out to be narration: it comes after the
// turn's opening, and neither a tool call nor the turn's end has followed it.
export const isUndecided = (replies, id) => replies.hasOpening && replies.pending.includes(id)

// A reply's text as { events, rest }: the events its lines are (a skill's
// banner), and the text without those lines.
export function split(compiled, text, source) {
  const events = derive(compiled, 'text', { text }, source)
  const taken = new Set(events.map((event) => event.line))
  const rest = String(text || '').split('\n').filter((_, index) => !taken.has(index)).join('\n').trim()
  return { events, rest }
}
