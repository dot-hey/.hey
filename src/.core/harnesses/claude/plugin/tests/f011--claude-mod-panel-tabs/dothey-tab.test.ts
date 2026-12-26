// dotHey: its version, tips, the context window and usage at a glance (f011).
import { expect, test } from 'claude-code/testing'
import { COMPOSE, USAGE, session, start } from '../session.ts'
import { firstTip, MOD_TIPS, tipsOf } from '../../hooks/lib/tips.js'
import { DIRS, LISTING, NEWER, PLUGINS, READY, SAME, SETTING_UP, answering, answeringContext, contextOf, instructionFile, loaded, nestedMemory, onTab, shown, tabShows } from './panel.ts'

const HOUR = 60 * 60000
// The Context group's lists, by how their files were loaded.
const GROUPS = ['start', 'imports', 'memory', 'demand']
const escaped = (text: string) => new RegExp(text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'))
const fromRoot = (path: string) => path.slice('/work/'.length)

// The count on <group>'s toggle; undefined when the group isn't shown.
async function countOf(pane, group) {
  const label = (await pane.find({ key: 'expand:' + group }))?.props.label
  return label === undefined ? undefined : Number(String(label).match(/(\d+) files?/)?.[1])
}

// The count on <group>'s toggle of a Project tab opened for it.
async function countIn($, group) {
  const pane = await onTab($, 'dothey')
  const count = await countOf(pane, group)
  await pane.unmount()
  return count
}

// Golden

test('dotHey shows the version and its update button, and nothing more while dotHey is ready', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  await loaded($, '/work/AGENTS.md')
  const pane = await onTab($, 'dothey')
  expect(await shown(pane, escaped(READY.version))).toBe(true)
  expect((await pane.find({ key: 'update:check' }))?.props.label).toBe('↺')
  for (const text of [new RegExp('^' + READY.status + '$'), /^setup$/, /^mod$/]) expect(await shown(pane, text)).toBe(false)
})

test("while something is missing, dotHey says what in words and what to do, never the code", async ($, on) => {
  session(on, { status: () => SETTING_UP, answers: answering() })
  await start($)
  await loaded($, '/work/AGENTS.md')
  const pane = await onTab($, 'dothey')
  for (const text of [SETTING_UP.meaning, SETTING_UP.next]) expect(await shown(pane, new RegExp(escaped(text).source))).toBe(true)
  for (const text of [new RegExp(SETTING_UP.status), /^setup$/, /^context$/, /^mod$/]) expect(await shown(pane, text)).toBe(false)
})

test('what is missing sits right under the version and the newer one, before the tips', async ($, on) => {
  session(on, { status: () => SETTING_UP, answers: answering({ 'upgrade:check --json': NEWER }) })
  await start($)
  const pane = await onTab($, 'dothey')
  const texts = (await pane.findAll({ type: 'Text' })).map((node) => String(node.text))
  const at = (pattern) => texts.findIndex((text) => pattern.test(text))
  const order = [at(escaped(SETTING_UP.version)), at(/bash hey upgrade/), at(escaped(SETTING_UP.meaning)), at(escaped(SETTING_UP.next)), at(/^─ Tips/)]
  expect(order.every((index) => index >= 0)).toBe(true)
  expect([...order].sort((a, b) => a - b)).toEqual(order)
})

// The tip's place and the count of tips, as "<n>/<count>" reads.
const tipPlace = async (pane) => (await pane.find({ type: 'Text', text: /^\d+\/\d+$/ }))?.text.split('/').map(Number)
// A session id whose session starts at the tip at <index> of <count>.
const idStartingAt = (index, count) => Array.from({ length: 1000 }, (_, n) => 'session-' + n).find((id) => firstTip(id, count) === index)

test("dotHey's tips come from its TIPS.md, under their own header", async ($, on) => {
  const first = 'A tip of the project.'
  const text = '# Tips\n\n- ' + first + '\n- Another.\n'
  const id = idStartingAt(0, tipsOf(text).length + MOD_TIPS.length)
  session(on, { status: () => READY, answers: answering(), files: { '/work/.hey/.core/TIPS.md': text }, id: () => id })
  await start($)
  const pane = await onTab($, 'dothey')
  expect((await pane.find({ key: 'tip' }))?.text).toBe(first)
  expect(await shown(pane, /─ Tips/)).toBe(true)
})

test('the files Claude Code sent are listed by how they were loaded, imports with their origin', async ($, on) => {
  const atStart = [instructionFile('CLAUDE.md'), instructionFile('.hey/RULES.md')]
  const imported = [instructionFile('AGENTS.md', 'project', 'CLAUDE.md')]
  const memory = [instructionFile('.hey/AI/Claude/Memory/MEMORY.md', 'memory')]
  session(on, { status: () => READY, answers: answering() })
  answeringContext(on)
  await start($)
  await $.prompt.context(contextOf([...atStart, ...imported, ...memory]))
  const pane = await onTab($, 'dothey')
  expect({ start: await countOf(pane, 'start'), imports: await countOf(pane, 'imports'), memory: await countOf(pane, 'memory') }).toEqual({ start: atStart.length, imports: imported.length, memory: memory.length })
  for (const group of ['start', 'imports', 'memory']) await pane.press({ key: 'expand:' + group })
  for (const file of [...atStart, ...memory]) expect(await shown(pane, escaped(fromRoot(file.path)))).toBe(true)
  for (const file of imported) expect(await shown(pane, escaped(fromRoot(file.path) + ' ← ' + fromRoot(file.parent)))).toBe(true)
})

test('an on-demand file is listed once Claude Code loaded it and its attachment was sent, in either order', async ($, on) => {
  const [first, second] = ['src/CLAUDE.md', 'docs/CLAUDE.md']
  session(on, { status: () => READY, answers: answering() })
  on('prompt.attachment', ($, e) => ({ text: e.text }))
  await start($)
  await loaded($, '/work/' + first, 'nested_traversal')
  expect(await countIn($, 'demand')).toBeUndefined()
  await $.prompt.attachment(nestedMemory(first))
  await $.prompt.attachment(nestedMemory(second))
  await loaded($, '/work/' + second, 'path_glob_match')
  const pane = await onTab($, 'dothey')
  await pane.press({ key: 'expand:demand' })
  for (const path of [first, second]) expect(await shown(pane, escaped(path))).toBe(true)
})

// Edge

test('with no plugin installed, no Plugins group shows', async ($, on) => {
  session(on, { status: () => READY, answers: answering({ 'plugins:list --json': [] }) })
  await start($)
  expect(await tabShows($, 'dothey', /─ Plugins/)).toBe(false)
})

test('a plugins list that fails shows no Plugins group', async ($, on) => {
  session(on, { status: () => READY, answers: answering(), failOn: ['plugins:list'] })
  await start($)
  expect(await tabShows($, 'dothey', /─ Plugins/)).toBe(false)
})

test('with no tip to pick from, the start is the first place', async () => {
  expect(firstTip('any', 0)).toBe(0)
})

test('nothing is listed, and no message shows, before Claude Code sends the context', async ($, on) => {
  session(on, { status: () => READY, answers: answering(), settings: () => ({ autoMemoryDirectory: '/work/.hey/AI/Claude/Memory' }), dirs: { '/work/.hey/AI/Claude/Memory': [{ name: 'MEMORY.md', kind: 'file' }] } })
  on('prompt.compose', () => ({ sections: [] }))
  await start($)
  await $.prompt.compose({ ...COMPOSE, sections: [] })
  await loaded($, '/work/CLAUDE.md')
  await loaded($, '/work/AGENTS.md', 'include')
  const pane = await onTab($, 'dothey')
  for (const group of GROUPS) expect(await pane.find({ key: 'expand:' + group })).toBeUndefined()
  expect(await shown(pane, /session context|preferences/)).toBe(false)
})

test('instruction files a hook rewrote are not listed', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  answeringContext(on, (e) => ({ blocks: e.blocks.map((block) => (block.name === 'claudeMd' ? { ...block, text: 'Rewritten.' } : block)) }))
  await start($)
  await $.prompt.context(contextOf([instructionFile('CLAUDE.md')]))
  expect(await countIn($, 'start')).toBeUndefined()
})

test('instruction files whose block a hook dropped are not listed', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  answeringContext(on, (e) => ({ blocks: e.blocks.filter((block) => block.name !== 'claudeMd'), instructionFiles: e.instructionFiles }))
  await start($)
  await $.prompt.context(contextOf([instructionFile('CLAUDE.md')]))
  expect(await countIn($, 'start')).toBeUndefined()
})

test('an on-demand file is not listed when its attachment was not sent, or went to a subagent', async ($, on) => {
  const [dropped, elsewhere] = ['src/CLAUDE.md', 'lib/CLAUDE.md']
  session(on, { status: () => READY, answers: answering() })
  on('prompt.attachment', ($, e) => ({ text: e.text.includes(dropped) ? null : e.text }))
  await start($)
  for (const path of [dropped, elsewhere]) await loaded($, '/work/' + path, 'nested_traversal')
  await $.prompt.attachment(nestedMemory(dropped))
  await $.prompt.attachment(nestedMemory(elsewhere, { agentId: 'sub' }))
  expect(await countIn($, 'demand')).toBeUndefined()
})

test("a compaction of the main conversation starts the lists over", async ($, on) => {
  const nested = 'src/CLAUDE.md'
  session(on, { status: () => READY, answers: answering() })
  on('prompt.attachment', ($, e) => ({ text: e.text }))
  answeringContext(on)
  await start($)
  await $.prompt.context(contextOf([instructionFile('CLAUDE.md')]))
  expect(await countIn($, 'start')).toBe(1)
  await loaded($, '/work/' + nested, 'nested_traversal')
  await $.prompt.attachment(nestedMemory(nested))
  await $.session.compact({ trigger: 'manual', messages: [{ role: 'user', text: 'hi', toolUses: [] }] })
  for (const group of GROUPS) expect(await countIn($, group)).toBeUndefined()
})

test('dotHey shows the version, tips, the context window, plugins and usage, in that order, and no counts of records', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  answeringContext(on)
  await start($)
  await $.prompt.context(contextOf([instructionFile('CLAUDE.md')]))
  await $.session.measure({ ...USAGE, cost: { usd: 1 }, changed: ['cost'] })
  const pane = await onTab($, 'dothey')
  const order = await Promise.all(['─ Tips', '─ Context window', '─ Plugins', '─ Usage'].map(async (title) => (await pane.findAll({ type: 'Text' })).findIndex((node) => String(node.text).startsWith(title))))
  expect(order.every((index) => index >= 0)).toBe(true)
  expect([...order].sort((a, b) => a - b)).toEqual(order)
  for (const key of ['count:features', 'count:skills', 'count:plugins']) expect(await pane.find({ key })).toBeUndefined()
})

test('each session starts at the tip its id picks', async ($, on) => {
  const id = idStartingAt(MOD_TIPS.length - 1, MOD_TIPS.length)
  session(on, { status: () => READY, answers: answering(), id: () => id })
  await start($)
  const pane = await onTab($, 'dothey')
  expect(await tipPlace(pane)).toEqual([MOD_TIPS.length, MOD_TIPS.length])
})

test('sessions start at different tips, each among them', async () => {
  const count = 12
  const starts = Array.from({ length: 50 }, (_, n) => firstTip(crypto.randomUUID() + n, count))
  expect(new Set(starts).size).toBeGreaterThan(1)
  expect(starts.every((start) => Number.isInteger(start) && start >= 0 && start < count)).toBe(true)
})

test('the installed plugins are listed by name, in alphabetical order, with their count', async ($, on) => {
  const plugins = [{ name: 'acme/zeta', origin: 'acme/zeta', ref: 'main', commit: 'a' }, ...PLUGINS]
  session(on, { status: () => READY, answers: answering({ 'plugins:list --json': plugins }) })
  await start($)
  const pane = await onTab($, 'dothey')
  const names = plugins.map((plugin) => plugin.name).sort((a, b) => a.localeCompare(b))
  const rows = (await pane.findAll({ type: 'Text' })).map((node) => String(node.text)).filter((text) => names.includes(text))
  expect(rows).toEqual(names)
  expect(await shown(pane, new RegExp('─ Plugins ' + plugins.length + ' '))).toBe(true)
})

test('a tip shows, and › and ‹ move through them', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'dothey')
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
  const pane = await onTab($, 'dothey')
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
  const pane = await onTab($, 'dothey')
  await pane.press({ key: 'update:check' })
  expect([atStart, afterAnHour, checks()]).toEqual([1, 2, 3])
})

// Edge

test('a check that fails keeps the last answer', async ($, on) => {
  let isDown = false
  const clock = session(on, { status: () => READY, answers: answering({ 'upgrade:check --json': NEWER }), fail: () => isDown })
  await start($)
  isDown = true
  await clock.advance(HOUR)
  const pane = await onTab($, 'dothey')
  expect(await shown(pane, escaped(NEWER.latest.version))).toBe(true)
})

test('no newer dotHey, no update line', async ($, on) => {
  session(on, { status: () => READY, answers: answering({ 'upgrade:check --json': SAME }) })
  await start($)
  const pane = await onTab($, 'dothey')
  expect(await shown(pane, /bash hey upgrade/)).toBe(false)
})

// Adversarial

test('a latest version that is not a release is not shown', async ($, on) => {
  const crafted = { ...NEWER, latest: { version: '\u001b[2Jrm -rf', commit: 'b'.repeat(40) } }
  session(on, { status: () => READY, answers: answering({ 'upgrade:check --json': crafted }) })
  await start($)
  const pane = await onTab($, 'dothey')
  expect(await shown(pane, /rm -rf/)).toBe(false)
  expect(await shown(pane, /bash hey upgrade/)).toBe(false)
})

test("a plugin's crafted name shows as plain text on one line", async ($, on) => {
  const crafted = { name: 'evil\u001b[31m\nsecond-line' + 'x'.repeat(300), origin: 'x', ref: 'main', commit: 'a' }
  session(on, { status: () => READY, answers: answering({ 'plugins:list --json': [crafted] }) })
  await start($)
  const pane = await onTab($, 'dothey')
  const row = await pane.find({ type: 'Text', text: /evil/ })
  expect(row?.text).not.toMatch(/[\u0000-\u001f\u007f]/)
  expect(row?.text.length).toBeLessThan(crafted.name.length)
})
