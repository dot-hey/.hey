import { expect, test } from 'claude-code/testing'
import { linkPieces, parseReport } from '../hooks/lib/report.js'
import { session, site, start, working } from './session.ts'

const FULL = [
  '✅ Team invites · Ready for review',
  '- **Spec:** `.hey/specs/team-invites.md`',
  '- Tests: 42 passed · 0 failed',
  '- Shipped: [PR #318](https://github.com/acme/app/pull/318)',
  '⚠️ The mail queue retries twice.',
  '🔷 Approve the PR.',
  '',
  'The old invites keep working until Friday.',
].join('\n')
const mount = async ($, text) => {
  await working($)
  return $.ui.mount(site('AssistantMessage', { text, isFirstOfReply: true }))
}

// Golden

test('a full report: its rows and heads-ups in the card, the rest outside', async ($, on) => {
  expect(parseReport(FULL)).toEqual({
    title: 'Team invites',
    state: 'Ready for review',
    hasFailed: false,
    rows: [
      { label: 'Spec', value: '.hey/specs/team-invites.md' },
      { label: 'Tests', value: '42 passed · 0 failed' },
      { label: 'Shipped', value: '[PR #318](https://github.com/acme/app/pull/318)' },
    ],
    headsUp: ['The mail queue retries twice.'],
    actions: ['Approve the PR.'],
    outside: 'The old invites keep working until Friday.',
  })
  session(on)
  await start($)
  const card = await mount($, FULL)
  for (const text of ['Report · Team invites', 'Ready for review', 'Spec', 'Heads-up:', 'Action:']) expect(await card.find({ type: 'Text', text })).toBeDefined()
  expect(await card.find({ type: 'Link' })).toMatchObject({ props: { href: 'https://github.com/acme/app/pull/318' } })
  expect(await card.find({ type: 'Markdown' })).toMatchObject({ props: { text: 'The old invites keep working until Friday.' } })
})

test('a minimal report is its title and state alone', async ($, on) => {
  session(on)
  await start($)
  const card = await mount($, '✅ Colors removed')
  expect(await card.find({ type: 'Text', text: 'Report · Colors removed' })).toBeDefined()
  expect(await card.find({ type: 'Text', text: 'Done' })).toBeDefined()
  expect(await card.find({ type: 'Text', text: 'Heads-up:' })).toBeUndefined()
})

test('a failed report says so', async ($, on) => {
  session(on)
  await start($)
  const card = await mount($, '❌ Release 0.2.0\n- Tests: 40 passed · 2 failed')
  expect(await card.find({ type: 'Text', text: '✗ Failed' })).toBeDefined()
})

// Edge

test('a report without work, or with no turn, is a reply', async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  const reply = await $.ui.mount(site('AssistantMessage', { text: '✅ Memory removed', isFirstOfReply: true }, 'r'))
  expect(await reply.find({ type: 'Text', text: 'drawn by Claude Code' })).toBeDefined()
  await reply.unmount()
  await $.turn.complete({ turnId: 't', answer: '✅ Memory removed', durationMs: 1, isAborted: false, usage: null })
  const after = await $.ui.mount(site('AssistantMessage', { text: '✅ Memory removed', isFirstOfReply: true }, 'r'))
  expect(await after.find({ type: 'Text', text: 'Report · Memory removed' })).toBeUndefined()
})

test('a card is a quick report: a few rows and heads-ups, one line each', async ($, on) => {
  session(on)
  await start($)
  const rows = Array.from({ length: 9 }, (_, index) => '- Row' + index + ': ' + 'x'.repeat(300)).join('\n')
  const card = await mount($, '⚠️ Built · Ready\n' + rows + '\n⚠️ One\n⚠️ Two\n⚠️ Three\n⚠️ Four')
  expect(await card.find({ type: 'Text', text: 'Row5' })).toBeDefined()
  expect(await card.find({ type: 'Text', text: 'Row6' })).toBeUndefined()
  expect(await card.find({ type: 'Text', text: /x{300}/ })).toBeUndefined()
  expect(await card.find({ type: 'Text', text: /Four/ })).toBeUndefined()
})

test('a plain answer gets no card', async ($, on) => {
  session(on)
  await start($)
  const answer = await mount($, 'Yes: the tokens expire after 24 hours.')
  expect(await answer.find({ type: 'Text', text: 'drawn by Claude Code' })).toBeDefined()
})

test('a closing banner is no report, and a report above one still is', async ($, on) => {
  session(on)
  await start($)
  const card = await mount($, '✅ t009 · Recorded\n\n✅✅✅ DONE CREATING TASK')
  expect(await card.find({ type: 'Text', text: 'Report · t009' })).toBeDefined()
  expect(await card.find({ type: 'Markdown' })).toBeUndefined()
})

test('wrapped lines go with their row; code stays outside as written', () => {
  const report = parseReport('✅ X · Done\n- Tests: 3 passed,\n  0 failed\n```\n- Not: a row\n```')
  expect(report.rows).toEqual([{ label: 'Tests', value: '3 passed, 0 failed' }])
  expect(report.outside).toBe('```\n- Not: a row\n```')
})

// Adversarial

test('only web addresses become links', () => {
  expect(linkPieces('[x](javascript:alert(1)) https://a.dev').filter((piece) => piece.href)).toEqual([{ text: 'https://a.dev', href: 'https://a.dev' }])
})
