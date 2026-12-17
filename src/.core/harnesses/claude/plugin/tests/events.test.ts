import { expect, test } from 'claude-code/testing'
import core from './events.fixture.js'
import { catches, compile, derive, fill, isDeclared, parseArgs, reactionTo } from '../hooks/lib/events.js'

const compiled = compile({ core, plugins: [] })
const tool = (name, input) => derive(compiled, 'tool', { tool: name, input })
const result = (name, input, res = {}, output = '') => derive(compiled, 'result', { tool: name, input, result: res, output })
const names = (events) => events.map((event) => event.name)

// Golden

test('an emitted event is the fact it names, with its payload and envelope', () => {
  const [event] = tool('Bash', { command: 'bash hey events:emit hey.work.stage.started stage=coding' })
  expect(event).toMatchObject({ name: 'hey.work.stage.started', version: 1, source: { kind: 'tool' }, payload: { stage: 'coding', stageLabel: 'Coding' } })
  expect(event.id).toMatch(/^hey-/)
  expect(event.time).toMatch(/^\d{4}-\d\d-\d\dT/)
})

test('a dotHey skill is a hey.skills.<name>.started fact', () => {
  expect(tool('Skill', { skill: 'hey-draft-feature-plan', args: 'f006' })[0]).toMatchObject({ name: 'hey.skills.hey-draft-feature-plan.started', payload: { skill: 'hey-draft-feature-plan' } })
})

test('a bash hey command is a started fact, then ran or failed', () => {
  expect(names(tool('Bash', { command: 'bash hey decisions:impact --term hooks' }))).toEqual(['hey.commands.decisions.impact.started'])
  expect(names(result('Bash', { command: 'bash hey link -y' }))).toEqual(['hey.commands.link.ran'])
  expect(names(result('Bash', { command: 'bash hey link -y' }, { isError: true }))).toEqual(['hey.commands.link.failed'])
})

test('a test run is started, then passed or failed', () => {
  expect(names(tool('Bash', { command: 'bash tests/run.sh --file link' }))).toEqual(['hey.tests.run.started'])
  expect(names(result('Bash', { command: 'npm test' }, { isError: true }))).toEqual(['hey.tests.run.failed'])
})

test('a create command that succeeds is a record created, with its path', () => {
  const events = result('Bash', { command: 'bash hey features:create "X" --json' }, {}, '{"path":".hey/Features/f007--x.md"}')
  expect(events.find((event) => event.name === 'hey.records.feature.created').payload).toMatchObject({ kind: 'feature', path: '.hey/Features/f007--x.md' })
})

test('writes are precise facts: records, context, tests, code', () => {
  expect(names(tool('Write', { file_path: '/p/.hey/Features/f006--claude-mod.md' }))).toEqual(['hey.records.feature.changed'])
  expect(names(tool('Edit', { file_path: '/p/.hey/STANDARDS.md' }))).toEqual(['hey.context.file.changed'])
  expect(names(tool('Edit', { file_path: '/p/tests/a.test.sh' }))).toEqual(['hey.code.test-file.changed'])
  expect(names(tool('Edit', { file_path: '/p/src/a.js' }))).toEqual(['hey.code.file.changed'])
  expect(names(tool('Read', { file_path: '/p/.hey/RULES.md' }))).toEqual(['hey.context.file.read'])
})

test("a guard's refusal is a fact with its code", () => {
  expect(result('Read', { file_path: '/p/.git/HEAD' }, { deny: 'HEY-G-GITDIR: …' })[0]).toMatchObject({ name: 'hey.guards.call.refused', payload: { code: 'HEY-G-GITDIR', tool: 'Read' } })
})

test("replies: a report, and a skill's banner lines", () => {
  expect(derive(compiled, 'reply', { text: '✅ Built f006:\n- **Focus:** hides it,\n  wrapped.\n🔷 Try it.' })[0].name).toBe('hey.replies.report.sent')
  expect(derive(compiled, 'text', { text: 'Go.\n💻💻💻 BEGIN IMPLEMENTING' })[0]).toMatchObject({ name: 'hey.replies.banner.shown', line: 1, payload: { phase: 'BEGIN', name: 'IMPLEMENTING' } })
})

test('listeners match by name, prefix or * and the more specific wins', () => {
  expect(catches('hey.work', 'hey.work.stage.started')).toBe(true)
  expect(catches('hey.commands.*.*.ran', 'hey.commands.link.ran')).toBe(false)
  expect(catches('hey.commands.*.*.ran', 'hey.commands.decisions.create.ran')).toBe(true)
  const emit = tool('Bash', { command: 'bash hey events:emit hey.work.note.added text=hi' })
  expect(emit.map((event) => reactionTo(compiled, event).row)).toEqual([{ item: 'hi', itemFrom: 'focus' }, null])
  expect(reactionTo(compiled, tool('Bash', { command: 'bash hey link' })[0]).row).toMatchObject({ title: 'bash hey link' })
  expect(reactionTo(compiled, tool('Bash', { command: 'bash hey link:list' })[0]).row).toMatchObject({ title: 'bash hey link:list' })
})

test('a plugin adds events, rules and listeners after core, never replacing them', () => {
  const plugin = { events: { 'hey.plugins.acme.ship.deployed': { payload: ['env'] } }, rules: [{ id: 'deploy', on: 'result', tool: 'Bash', field: 'command', pattern: '^deploy (?<env>\\w+)', event: 'hey.plugins.acme.ship.deployed', only: 'ok' }], listeners: { 'hey.plugins.acme': { toast: 'Deployed {env}' }, 'hey.skills': { row: null } } }
  const both = compile({ core, plugins: [{ plugin: 'acme/ship', events: plugin }] })
  const [deployed] = derive(both, 'result', { tool: 'Bash', input: { command: 'deploy prod' }, result: {} })
  expect(reactionTo(both, deployed).toast).toBe('Deployed prod')
  expect(reactionTo(both, derive(both, 'tool', { tool: 'Skill', input: { skill: 'hey-xray' } })[0]).row).toBeDefined()
  expect(isDeclared(both, 'hey.plugins.acme.ship.deployed')).toBe(true)
})

test("the harness's moments are facts: session, turns, and replies before a tool call", () => {
  const moments = { session: 'hey.session.started', 'turn-start': 'hey.turns.turn.started', 'turn-end': 'hey.turns.turn.finished', opening: 'hey.replies.opening.sent', narration: 'hey.replies.narration.sent' }
  for (const [on, name] of Object.entries(moments)) {
    expect(derive(compiled, on, { id: 'm1' })).toMatchObject([{ name, source: { kind: on }, payload: { id: 'm1' } }])
    expect(isDeclared(compiled, name)).toBe(true)
  }
})

// Edge

test("Claude Code's other activity is no dotHey fact", () => {
  expect(tool('Read', { file_path: '/p/src/a.js' })).toEqual([])
  expect(tool('Bash', { command: 'ls -la' })).toEqual([])
  expect(tool('Skill', { skill: 'cli-style' })).toEqual([])
  expect(derive(compiled, 'reply', { text: 'The answer is 42.\n✅ means success.' })).toEqual([])
})

test('a failed create is no record created', () => {
  expect(names(result('Bash', { command: 'bash hey notes:create x' }, { isError: true }))).toEqual(['hey.commands.notes.create.failed'])
})

test('a rule whose pattern does not compile is left out', () => {
  expect(compile({ core: { rules: [{ id: 'x', on: 'tool', tool: 'Bash', field: 'command', pattern: '(', event: 'x' }] }, plugins: [] }).rules).toEqual([])
})

test('payloads parse quoted values; templates leave missing fields empty', () => {
  expect(parseArgs('stage=coding text="two words" x=\'y z\'')).toEqual({ stage: 'coding', text: 'two words', x: 'y z' })
  expect(fill('{a} {b.c} {missing}', { a: 1, b: { c: 'x' } })).toBe('1 x ')
})

test('declared names match with * for one segment', () => {
  expect(isDeclared(compiled, 'hey.skills.hey-xray.started')).toBe(true)
  expect(isDeclared(compiled, 'hey.skills.started')).toBe(false)
  expect(isDeclared(compiled, 'hey.nothing.here')).toBe(false)
})

// Adversarial

test('an emit cannot name an event outside hey.', () => {
  expect(tool('Bash', { command: 'bash hey events:emit evil.thing x=1' })[0]?.name).not.toBe('evil.thing')
})
