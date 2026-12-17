import { expect, test } from 'claude-code/testing'
import { drawn, followed, turnStarted } from '../hooks/lib/replies.js'

// Golden

test("a turn's first reply before a tool call is its opening, the next ones narration", () => {
  let replies = drawn(turnStarted(), 'm1', true)
  const first = followed(replies)
  expect(first).toMatchObject({ kind: 'opening', id: 'm1' })
  const second = followed(drawn(first.replies, 'm2', true))
  expect(second).toMatchObject({ kind: 'narration', id: 'm2' })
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
