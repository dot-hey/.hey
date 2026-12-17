import { expect, test } from 'claude-code/testing'
import core from './events.fixture.js'
import { compile } from '../hooks/lib/events.js'
import { layout, partsOf } from '../hooks/lib/steps.js'
import { session, site, start, toolUse } from './session.ts'

const compiled = compile({ core, plugins: [] })
const entry = (id, tool, input, text = '', extra = {}) => ({ id, parts: partsOf(compiled, { tool, input, text, isRunning: false, isErrored: false, ...extra }, {}) })
const bash = (id, command, text = '', extra = {}) => entry(id, 'Bash', { command }, text, extra)
const read = (id, file) => entry(id, 'Read', { file_path: '/p/.hey/' + file })
const stepOf = (one, mode) => layout([one], mode).get(one.id)
const failed = { isErrored: true }

// Golden

test('several calls of one step are a single step, on the first call', () => {
  const steps = layout([read('a', 'RULES.md'), read('b', 'SECURITY.md')], 'default')
  expect(steps.get('a')).toMatchObject({ title: 'Grounding in project facts', items: ['RULES.md', 'SECURITY.md'] })
  expect(steps.get('b')).toBeNull()
})

test('each mode adds to the one before: the step, its items, its command', () => {
  const impact = bash('a', 'bash hey decisions:impact --term x', '  .hey/Decisions/d002--cli.md\n    matched 1')
  expect(stepOf(impact, 'focus')).toMatchObject({ title: 'Checking decisions', items: [], details: [] })
  expect(stepOf(impact, 'default')).toMatchObject({ items: ['d002--cli'], details: [] })
  expect(stepOf(impact, 'verbose')).toMatchObject({ items: ['d002--cli'], details: ['bash hey decisions:impact --term x'] })
})

test('a record created is named in every mode, its path only in verbose', () => {
  const created = bash('a', 'bash hey decisions:create X', '{"path":".hey/Decisions/d004--single-use.md"}')
  expect(stepOf(created, 'focus')).toMatchObject({ title: 'Recording decision', items: ['d004 single-use'], details: [] })
  expect(stepOf(created, 'verbose').details).toContain('.hey/Decisions/d004--single-use.md')
})

test('a test run ends with its counts, and its failures in verbose', () => {
  expect(stepOf(bash('a', 'npm test', '42 passed, 0 failed'), 'focus')).toMatchObject({ title: 'Testing', outcome: { text: '42 passed · 0 failed', isError: false } })
  const broken = bash('a', 'npm test', '✗ adds a user\n41 passed, 1 failed', failed)
  expect(stepOf(broken, 'focus')).toMatchObject({ items: [], outcome: { text: '41 passed · 1 failed', isError: true } })
  expect(stepOf(broken, 'verbose').items).toEqual(['adds a user'])
})

test('other dotHey commands, and code changes a stage already says, show in verbose only', () => {
  for (const one of [bash('a', 'bash hey link -y', 'Linked.'), entry('a', 'Edit', { file_path: '/p/src/a.js' }, '', { hasStage: true })]) {
    expect(stepOf(one, 'focus')).toBeNull()
    expect(stepOf(one, 'default')).toBeNull()
    expect(stepOf(one, 'verbose')).not.toBeNull()
  }
})

test('code and test changes show in every mode when no stage says them', () => {
  for (const path of ['/p/src/a.js', '/p/tests/a.test.js']) {
    const change = entry('a', 'Edit', { file_path: path })
    expect(stepOf(change, 'focus')).toMatchObject({ items: [] })
    expect(stepOf(change, 'default')).toMatchObject({ items: [path] })
  }
})

test('ordinary work is hidden in focus, a plain step in default, with its command in verbose', () => {
  const reading = entry('a', 'Read', { file_path: '/p/src/a.js' })
  expect(stepOf(reading, 'focus')).toBeNull()
  expect(stepOf(reading, 'default')).toMatchObject({ title: 'Exploring', items: ['/p/src/a.js'] })
  const listing = entry('a', 'Bash', { command: 'ls', description: 'List the files' })
  expect(stepOf(listing, 'default')).toMatchObject({ title: 'List the files', details: [] })
  expect(stepOf(listing, 'verbose').details).toEqual(['ls'])
})

test('an ordinary call that fails says why, from default on', () => {
  const broken = bash('a', 'ls nope', 'Exit code 2\nls: nope: No such file', failed)
  expect(stepOf(broken, 'focus')).toBeNull()
  expect(stepOf(broken, 'default').outcome).toMatchObject({ text: 'ls: nope: No such file', isError: true })
})

test("a refused call shows the rule's meaning, its code in verbose", () => {
  const refused = entry('a', 'Read', { file_path: '/p/.git/HEAD' }, '', { ...failed, deny: 'HEY-G-GITDIR: Nothing reads or changes .git/.' })
  expect(stepOf(refused, 'focus')).toMatchObject({ title: 'Checking rules', outcome: { text: 'Nothing reads or changes .git/.', isError: true } })
  expect(stepOf(refused, 'verbose').details).toEqual(['HEY-G-GITDIR · Read'])
})

test('a step draws as one line with its items and outcome under it, on every surface', async ($, on) => {
  session(on)
  await start($)
  for (const surface of ['terminal', 'vscode', 'desktop']) {
    const row = await $.ui.mount(site('ToolUse', toolUse('Bash', { command: 'npm test' }, { output: { stdout: '3 passed, 0 failed' } }), surface, surface))
    expect(await row.find({ type: 'Text', text: '⏺' })).toBeDefined()
    expect(await row.find({ type: 'Text', text: 'Testing' })).toMatchObject({ props: { weight: 'semibold' } })
    expect(await row.find({ type: 'Text', text: '3 passed · 0 failed' })).toBeDefined()
    expect((await row.find({ type: 'Box' })).props.borderStyle).toBeUndefined()
    await row.unmount()
  }
})

test("a question shows with the person's answer under it", async ($, on) => {
  session(on)
  await start($)
  const question = 'Single-use?'
  const row = await $.ui.mount(site('ToolUse', toolUse('AskUserQuestion', { questions: [{ question }] }, { output: { answers: { [question]: 'Yes' } } })))
  expect(await row.find({ type: 'Text', text: question })).toBeDefined()
  expect(await row.find({ type: 'Text', text: 'Yes' })).toBeDefined()
})

// Edge

test('a failure shows its step where the step itself would not', () => {
  expect(stepOf(bash('a', 'bash hey link -y', "Exit code 1\n✗ Couldn't link", failed), 'focus')).toMatchObject({ outcome: { text: "Couldn't link", isError: true } })
})

test('another step, or a reply that shows, starts a new step; hidden ones do not', () => {
  const reads = [read('a', 'RULES.md'), bash('b', 'bash hey link'), { breaksFrom: 'verbose' }, read('c', 'DESIGN.md')]
  expect(layout(reads, 'default').get('c')).toBeNull()
  expect(layout(reads, 'verbose').get('c')).toMatchObject({ items: ['DESIGN.md'] })
})

test('a note is an item of the step it follows', () => {
  const steps = layout([bash('a', 'npm test', 'ok'), bash('b', 'bash hey events:emit hey.work.note.added text="Wait for review"')], 'focus')
  expect(steps.get('a').items).toEqual(['Wait for review'])
})

test('every call makes a step in verbose, whatever its tool', () => {
  for (const tool of ['Read', 'Bash', 'WebSearch', 'Agent', 'TodoWrite', 'SomethingNew']) {
    expect(stepOf(entry('a', tool, {}), 'verbose').title).toBeTruthy()
  }
})
