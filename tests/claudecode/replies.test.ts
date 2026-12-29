import { expect, test } from 'claude-code/testing'
import { arrived, drawn, followed, kindIfFollowed, streamed, turnStarted } from '../hooks/lib/replies.js'

// Golden

test("a turn's first reply before a tool call is its opening, the next ones narration", () => {
  let replies = drawn(turnStarted(), 'm1', true)
  const first = followed(replies)
  expect(first).toMatchObject({ kind: 'opening', ids: ['m1'] })
  const second = followed(drawn(drawn(first.replies, 'm2', true), 'm3', true))
  expect(second).toMatchObject({ kind: 'narration', ids: ['m2', 'm3'] })
})

test('a reply is undecided until a tool call follows it: as the opening, or as narration after it', () => {
  const opening = drawn(turnStarted(), 'm1', true)
  expect(kindIfFollowed(opening, 'm1')).toBe('opening')
  const later = drawn(followed(opening).replies, 'm2', true)
  expect(kindIfFollowed(later, 'm2')).toBe('narration')
  expect(kindIfFollowed(followed(later).replies, 'm2')).toBe('')
})

// Edge

test('a tool call with no new reply before it follows nothing', () => {
  const { replies } = followed(drawn(turnStarted(), 'm1', true))
  expect(followed(replies).kind).toBe('')
  expect(followed(drawn(replies, 'm1', true)).kind).toBe('')
})

test('a reply drawn outside a turn, then again in one, is never the one followed', () => {
  const idle = drawn(turnStarted(), 'old', false)
  expect(followed(drawn(turnStarted(idle), 'old', true)).kind).toBe('')
})

// The stream

const text = (index: number, of = 'x') => ({ kind: 'text', index, text: of })
const tool = { kind: 'tool', index: 9, name: 'Bash' }
const stop = (stopReason: string) => ({ kind: 'stop', stopReason })
// What a turn's pieces and replies (their ids) come to: each verdict as it's given.
const play = (...events) => {
  const told: string[] = []
  let replies = turnStarted()
  for (const one of events) {
    const next = typeof one === 'string' ? arrived(replies, one) : streamed(replies, one)
    replies = next.replies
    if (next.kind) told.push(next.kind + ' ' + next.ids.join(','))
  }
  return { replies, told }
}

test('the piece after a reply settles it, whichever of the two comes first', () => {
  expect(play(text(0), 'm1', tool, text(1), 'm2', tool).told).toEqual(['opening m1', 'narration m2'])
  expect(play(text(0), tool, 'm1', text(1), tool, 'm2').told).toEqual(['opening m1', 'narration m2'])
})

test('a turn that starts with a call has no opening: its first reply is narration', () => {
  const before = play(tool, stop('tool_use'), text(0), 'm1')
  expect(kindIfFollowed(before.replies, 'm1')).toBe('narration')
  expect(play(tool, stop('tool_use'), text(0), 'm1', tool).told).toEqual(['narration m1'])
})

test('the answer is settled by its end, before the turn is over', () => {
  const before = play(text(0), 'm1', tool, stop('tool_use'), text(0), 'm2')
  expect(kindIfFollowed(before.replies, 'm2')).toBe('narration')
  expect(kindIfFollowed(streamed(before.replies, stop('end_turn')).replies, 'm2')).toBe('')
  expect(kindIfFollowed(play(text(0), tool, stop('tool_use'), text(0), stop('end_turn'), 'm1', 'm2').replies, 'm2')).toBe('')
})

test('many pieces of one text are one reply; a blank text is none', () => {
  expect(play(text(0, 'a'), text(0, 'b'), text(1, '\n'), 'm1', tool, text(2), 'm2', tool).told).toEqual(['opening m1', 'narration m2'])
})

test('a request that stops for a tool settles nothing as the answer', () => {
  expect(kindIfFollowed(play(text(0), 'm1', tool, stop('tool_use'), text(0), 'm2', stop('tool_use')).replies, 'm2')).toBe('narration')
})

test('while the stream speaks, a tool call or a drawing settles nothing again', () => {
  const { replies } = play(text(0), 'm1', tool)
  expect(followed(replies).kind).toBe('')
  expect(followed(drawn(replies, 'old', true)).kind).toBe('')
  expect(kindIfFollowed(drawn(replies, 'old', true), 'old')).toBe('')
})
