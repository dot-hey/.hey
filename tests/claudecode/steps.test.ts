import { expect, test } from 'claude-code/testing'
import core from './events.fixture.js'
import { compile } from '../hooks/lib/events.js'
import { layout, partsOf, stateOf } from '../hooks/lib/steps.js'
import { envelope, session, site, start, toolUse } from './session.ts'

const compiled = compile({ core, plugins: [] })
const entry = (id, tool, input, text = '', extra = {}) => ({ id, parts: partsOf(compiled, { tool, input, text, isRunning: false, isErrored: false, ...extra }, {}) })
const bash = (id, command, text = '', extra = {}) => entry(id, 'Bash', { command }, text, extra)
// A call of bash hey events:emit <args>, with the envelope it printed (f010).
const emitting = (id, args) => {
  const [name, ...rest] = args.split(' ')
  return bash(id, 'bash hey events:emit ' + args, JSON.stringify(envelope(name, rest.join(' '))))
}
const read = (id, file) => entry(id, 'Read', { file_path: '/p/.hey/' + file })
const stepsOf = (one, mode) => layout([one], mode).get(one.id)
const stepOf = (one, mode) => stepsOf(one, mode)[0] ?? null
const failed = { isErrored: true }

// Golden

test('several calls of one step are a single step, on the first call', () => {
  const steps = layout([read('a', 'RULES.md'), read('b', 'SECURITY.md')], 'default')
  expect(steps.get('a')).toMatchObject([{ title: 'Grounding in project facts', items: ['RULES.md', 'SECURITY.md'] }])
  expect(steps.get('b')).toEqual([])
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

test('a test run says whether it passed, and the results the agent tells join it', () => {
  expect(stepOf(bash('a', 'npm test -- users', '42 passed'), 'focus')).toMatchObject({ title: 'Testing', outcome: { text: 'Passed', isError: false } })
  expect(stepOf(bash('a', 'npm test -- users', 'x', failed), 'focus')).toMatchObject({ outcome: { text: 'Failed', isError: true } })
  const steps = layout([bash('a', 'npm test -- users | tail', 'x'), emitting('b', 'hey.tests.run.failed passed=41 failed=1 text="adds a user"')], 'default')
  expect(steps.get('a')).toMatchObject([{ title: 'Testing', outcome: { text: '41 passed · 1 failed', isError: true }, items: ['adds a user'] }])
  expect(steps.get('b')).toEqual([])
})

test('a test run whose result nobody knows tells none', () => {
  expect(stepOf(bash('a', 'npm test -- users | tail', '42 passed'), 'focus')).toMatchObject({ title: 'Testing', outcome: null })
})

test('results told after other steps make a step of their own', () => {
  const steps = layout([bash('a', 'npm test -- users | tail', 'x'), read('b', 'RULES.md'), emitting('c', 'hey.tests.run.passed passed=5 failed=0')], 'focus')
  expect(steps.get('c')).toMatchObject([{ title: 'Testing', outcome: { text: '5 passed · 0 failed' } }])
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
  expect(stepsOf(refused, 'verbose').at(-1).details).toEqual(['HEY-G-GITDIR · Read'])
})

test('a step draws as one line with its items and outcome under it, on every surface', async ($, on) => {
  session(on)
  await start($)
  for (const surface of ['terminal', 'vscode', 'desktop']) {
    const row = await $.ui.mount(site('ToolUse', toolUse('Bash', { command: 'npm test' }, { output: { stdout: 'x' } }), surface, surface))
    expect(await row.find({ type: 'Text', text: '✓' })).toBeDefined()
    expect(await row.find({ type: 'Text', text: 'Testing' })).toMatchObject({ props: { weight: 'semibold' } })
    expect(await row.find({ type: 'Text', text: 'Passed' })).toBeDefined()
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
  expect(layout(reads, 'default').get('c')).toEqual([])
  expect(layout(reads, 'verbose').get('c')).toMatchObject([{ items: ['DESIGN.md'] }])
})

test('a note is an item of the step it follows', () => {
  const steps = layout([bash('a', 'npm test', 'ok'), emitting('b', 'hey.work.note.added text="Wait for review"')], 'focus')
  expect(steps.get('a')[0].items).toEqual(['Wait for review'])
})

test('every call makes a step in verbose, whatever its tool', () => {
  for (const tool of ['Read', 'Bash', 'WebSearch', 'Agent', 'TodoWrite', 'SomethingNew']) {
    expect(stepOf(entry('a', tool, {}), 'verbose').title).toBeTruthy()
  }
})

// Several commands in one call

test('each command of a call shows its own step, in order', () => {
  const call = bash('a', 'cat .hey/RULES.md; bash hey features:create "X"\nphp artisan test --filter users', '✓ Documented\n.hey/Features/f002--x.md\n{"tests":5,"passed":5}')
  expect(stepsOf(call, 'focus').map((step) => step.title)).toEqual(['Grounding in project facts', 'Recording feature', 'Testing'])
  expect(stepsOf(call, 'focus')[1].items).toEqual(['f002 x'])
  expect(stepsOf(call, 'focus')[2].outcome).toMatchObject({ text: 'Passed', isError: false })
})

test("a step goes on over calls, from one's last to the next one's first", () => {
  const steps = layout([bash('a', 'npm test; cat .hey/RULES.md'), bash('b', 'cat .hey/DESIGN.md')], 'default')
  expect(steps.get('a')[1].items).toEqual(['RULES.md', 'DESIGN.md'])
  expect(steps.get('b')).toEqual([])
})

test('what a call is for shows when none of its commands has a step', () => {
  const call = entry('a', 'Bash', { command: 'ls; bash hey tasks:list', description: 'Look around' }, 'x')
  expect(stepsOf(call, 'default').map((step) => step.title)).toEqual(['Look around'])
  expect(stepsOf(entry('a', 'Bash', { command: 'ls; npm test -- users', description: 'Look around' }), 'default').map((step) => step.title)).toEqual(['Testing'])
})

test('a failure nobody can place is told under what the call was for', () => {
  const call = entry('a', 'Bash', { command: 'cat .hey/RULES.md; ls nope', description: 'Look around' }, 'ls: nope: No such file', failed)
  const steps = stepsOf(call, 'default')
  expect(steps.map((step) => step.title)).toEqual(['Grounding in project facts', 'Look around'])
  expect(steps[0].outcome).toBeNull()
  expect(steps[1].outcome).toMatchObject({ isError: true })
})

test('files changed through the shell show as the code they change', () => {
  const output = { bashEditDiff: { changedFiles: ['/p/src/a.js'] } }
  // What showed while it ran stays, so the change comes under it
  expect(stepsOf(bash('a', 'python3 -', '', { output }), 'default')).toMatchObject([{ title: 'Running a command' }, { title: 'Changing code', items: ['/p/src/a.js'] }])
  expect(stepsOf(bash('a', 'python3 -', '', { output }), 'focus').map((step) => step.title)).toEqual(['Changing code'])
  expect(stepsOf(bash('a', 'python3 -', '', { output, hasStage: true }), 'focus')).toEqual([])
})

// A call's state

test('a call is finished only once its output is there', () => {
  const input = { command: 'ls' }
  expect(stateOf({ input: {}, isRunning: false })).toBe('writing')
  expect(stateOf({ input: [], isRunning: false })).toBe('writing')
  expect(stateOf({ input, isRunning: false })).toBe('waiting')
  expect(stateOf({ input, isRunning: true })).toBe('running')
  expect(stateOf({ input: {}, isRunning: true })).toBe('running')
  expect(stateOf({ input, isRunning: false, output: '' })).toBe('finished')
  expect(stateOf({ input, isRunning: false, isErrored: true })).toBe('finished')
  expect(stateOf({ input: {}, isRunning: false, isInterrupted: true })).toBe('finished')
})
