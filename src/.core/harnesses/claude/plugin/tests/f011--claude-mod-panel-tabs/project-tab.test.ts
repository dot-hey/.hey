// Project: dotHey and the project at a glance (f011).
import { expect, test } from 'claude-code/testing'
import { COMPOSE, session, start } from '../session.ts'
import { DIRS, LISTING, MEMORY, NEWER, PLUGINS, READY, SAME, SETTING_UP, answering, loaded, onTab, shown } from './panel.ts'

const HOUR = 60 * 60000
// A session context as hooks:run gives it, naming one rule and one context file.
const SENT_RULES = ['.hey/RULES.md']
const SENT_INDEX = ['.hey/DESIGN.md']
const SENT = ['# dotHey session context', "## The project's rules: read before your first change", '- ' + SENT_RULES[0] + ': Hard rules.', "## The user's preferences", '- Be brief.', '## Context files: read on demand', '- ' + SENT_INDEX[0] + ': The design.'].join('\n')
const escaped = (text: string) => new RegExp(text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'))

// Golden

test('Project shows the version and its update button, and nothing more while dotHey is ready', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  await loaded($, '/work/AGENTS.md')
  const pane = await onTab($, 'project')
  expect(await shown(pane, escaped(READY.version))).toBe(true)
  expect((await pane.find({ key: 'update:check' }))?.props.label).toBe('↺')
  for (const text of [READY.status, 'setup', 'mod']) expect(await shown(pane, text)).toBe(false)
})

test('while something is missing, Project shows the status and every check', async ($, on) => {
  session(on, { status: () => SETTING_UP, answers: answering() })
  await start($)
  await loaded($, '/work/AGENTS.md')
  const pane = await onTab($, 'project')
  for (const text of [SETTING_UP.status, 'setup', 'context', 'mod', SETTING_UP.next]) expect(await shown(pane, text)).toBe(true)
})

test("dotHey's tips come from its TIPS.md, under their own header", async ($, on) => {
  const first = 'A tip of the project.'
  session(on, { status: () => READY, answers: answering(), files: { '/work/.hey/.core/TIPS.md': '# Tips\n\n- ' + first + '\n- Another.\n' } })
  await start($)
  const pane = await onTab($, 'project')
  expect((await pane.find({ key: 'tip' }))?.text).toBe(first)
  expect(await shown(pane, /─ Tips/)).toBe(true)
})

test('the session context is listed only once it reached Claude, with the files it names', async ($, on) => {
  session(on, { status: () => READY, answers: answering(), context: SENT })
  on('prompt.compose', () => ({ sections: [] }))
  await start($)
  const before = await onTab($, 'project')
  expect(await shown(before, /not sent yet/)).toBe(true)
  expect(await before.find({ key: 'expand:rules' })).toBeUndefined()
  await before.unmount()
  await $.prompt.compose({ ...COMPOSE, sections: [] })
  const pane = await onTab($, 'project')
  expect(await shown(pane, /in the system prompt/)).toBe(true)
  await pane.press({ key: 'expand:rules' })
  await pane.press({ key: 'expand:index' })
  for (const file of [...SENT_RULES, ...SENT_INDEX]) expect(await shown(pane, file)).toBe(true)
  expect(await shown(pane, /preferences, in full/)).toBe(true)
})

test("the session context that came as the SessionStart hook's attachment is listed as such", async ($, on) => {
  session(on, { status: () => READY, answers: answering(), failOn: ['hooks:run'] })
  on('prompt.attachment', ($, e) => ({ text: e.text }))
  await start($)
  await $.prompt.attachment({ text: SENT, origin: { kind: 'hook', event: 'SessionStart' } })
  const pane = await onTab($, 'project')
  expect(await shown(pane, /from the SessionStart hook/)).toBe(true)
  await pane.press({ key: 'expand:rules' })
  expect(await shown(pane, SENT_RULES[0])).toBe(true)
})

test('files on disk that the session context does not name are not listed', async ($, on) => {
  session(on, { status: () => READY, answers: answering(), context: SENT })
  on('prompt.compose', () => ({ sections: [] }))
  await start($)
  await $.prompt.compose({ ...COMPOSE, sections: [] })
  const pane = await onTab($, 'project')
  await pane.press({ key: 'expand:rules' })
  expect(await shown(pane, '.hey/SECURITY.md')).toBe(false)
})

test('the files Claude Code imported are counted apart from those it loaded at the start', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  await loaded($, '/work/CLAUDE.md')
  await loaded($, '/work/AGENTS.md', 'include')
  await loaded($, '/work/src/CLAUDE.md', 'nested_traversal')
  const pane = await onTab($, 'project')
  await pane.press({ key: 'expand:imports' })
  expect(await shown(pane, 'AGENTS.md')).toBe(true)
  expect(await shown(pane, 'src/CLAUDE.md')).toBe(true)
  expect(await shown(pane, /^CLAUDE\.md$/)).toBe(false)
})

test("the memory folder's files open in place from their count", async ($, on) => {
  session(on, { status: () => READY, answers: answering(), settings: () => MEMORY, dirs: DIRS })
  await start($)
  const pane = await onTab($, 'project')
  await pane.press({ key: 'expand:memory' })
  for (const entry of DIRS['/work/.hey/AI/Claude/Memory']) expect(await shown(pane, escaped(entry.name))).toBe(true)
})

test("the project's records, skills, agents and plugins are counted", async ($, on) => {
  session(on, { status: () => READY, answers: answering(), dirs: DIRS })
  await start($)
  const pane = await onTab($, 'project')
  const counts = { decisions: LISTING.counts.decisions, features: LISTING.counts.features, skills: DIRS['/work/.claude/skills'].length, agents: DIRS['/work/.claude/agents'].length, plugins: PLUGINS.length }
  const drawn = {}
  for (const kind of Object.keys(counts)) drawn[kind] = Number(String((await pane.find({ key: 'count:' + kind }))?.text ?? '').match(/\d+/)?.[0])
  expect(drawn).toEqual(counts)
})

test('a tip shows, and › and ‹ move through them', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'project')
  const first = (await pane.find({ key: 'tip' }))?.text
  await pane.press({ key: 'tip:next' })
  const second = (await pane.find({ key: 'tip' }))?.text
  await pane.press({ key: 'tip:prev' })
  expect(first).toBeTruthy()
  expect(second).not.toBe(first)
  expect((await pane.find({ key: 'tip' }))?.text).toBe(first)
})

test('a newer dotHey shows with the command that installs it', async ($, on) => {
  session(on, { status: () => READY, answers: answering({ 'upgrade:check --json': NEWER }) })
  await start($)
  const pane = await onTab($, 'project')
  expect(await shown(pane, escaped(NEWER.latest.version))).toBe(true)
  expect(await shown(pane, /bash hey upgrade/)).toBe(true)
})

test('the update check runs at the start, every hour, and from its button', async ($, on) => {
  const runs: string[][] = []
  const clock = session(on, { runs, status: () => READY, answers: answering() })
  await start($)
  const checks = () => runs.filter((argv) => argv.includes('upgrade:check')).length
  const atStart = checks()
  await clock.advance(HOUR)
  const afterAnHour = checks()
  const pane = await onTab($, 'project')
  await pane.press({ key: 'update:check' })
  expect([atStart, afterAnHour, checks()]).toEqual([1, 2, 3])
})

// Edge

test('what cannot be counted is left out, never shown as zero', async ($, on) => {
  session(on, { status: () => READY, answers: answering(), failOn: ['plugins:list'] })
  await start($)
  const pane = await onTab($, 'project')
  for (const key of ['count:tasks', 'count:plugins', 'expand:memory']) expect(await pane.find({ key })).toBeUndefined()
})

test('a check that fails keeps the last answer', async ($, on) => {
  let isDown = false
  const clock = session(on, { status: () => READY, answers: answering({ 'upgrade:check --json': NEWER }), fail: () => isDown })
  await start($)
  isDown = true
  await clock.advance(HOUR)
  const pane = await onTab($, 'project')
  expect(await shown(pane, escaped(NEWER.latest.version))).toBe(true)
})

test('no newer dotHey, no update line', async ($, on) => {
  session(on, { status: () => READY, answers: answering({ 'upgrade:check --json': SAME }) })
  await start($)
  const pane = await onTab($, 'project')
  expect(await shown(pane, /bash hey upgrade/)).toBe(false)
})

// Adversarial

test('a latest version that is not a release is not shown', async ($, on) => {
  const crafted = { ...NEWER, latest: { version: '\u001b[2Jrm -rf', commit: 'b'.repeat(40) } }
  session(on, { status: () => READY, answers: answering({ 'upgrade:check --json': crafted }) })
  await start($)
  const pane = await onTab($, 'project')
  expect(await shown(pane, /rm -rf/)).toBe(false)
  expect(await shown(pane, /bash hey upgrade/)).toBe(false)
})
