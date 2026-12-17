// What a reply is made of, and which reply a tool call follows: a turn's
// first one (its opening) or a later one (narration). Pure: state in, state
// out. Replies are drawn again and again, so each counts only the first time
// it's seen.

import { derive } from './events.js'

// The state as a turn starts, the replies already seen kept.
export const turnStarted = (replies) => ({ seen: replies?.seen || new Set(), latest: '', hasOpening: false })

// The state after reply <id> is drawn; it's one to follow only when it's new
// and drawn while Claude works.
export function drawn(replies, id, isWorking) {
  if (!id || replies.seen.has(id)) return replies
  return { ...replies, seen: new Set([...replies.seen, id]), latest: isWorking ? id : replies.latest }
}

// The reply a tool call follows, as { replies, kind, id }: kind is opening,
// narration, or empty when no new reply came before the call.
export function followed(replies) {
  if (!replies.latest) return { replies, kind: '', id: '' }
  return { replies: { ...replies, latest: '', hasOpening: true }, kind: replies.hasOpening ? 'narration' : 'opening', id: replies.latest }
}

// A reply's text as { events, rest }: the events its lines are (a skill's
// banner), and the text without those lines.
export function split(compiled, text, source) {
  const events = derive(compiled, 'text', { text }, source)
  const taken = new Set(events.map((event) => event.line))
  const rest = String(text || '').split('\n').filter((_, index) => !taken.has(index)).join('\n').trim()
  return { events, rest }
}
