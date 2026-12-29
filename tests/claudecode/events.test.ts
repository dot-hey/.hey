import { expect, test } from 'claude-code/testing'
import core from './events.fixture.js'
import { catches, compile, derive, fill, isClosing, isDeclared, parseArgs, reactionTo } from '../hooks/lib/events.js'
import { handle } from '../hooks/listeners/index.js'
import { initial } from '../hooks/listeners/progress.js'
import { envelope } from './session.ts'

const compiled = compile({ core, plugins: [] })
const tool = (name, input) => derive(compiled, 'tool', { tool: name, input })
const result = (name, input, res = {}, output = '') => derive(compiled, 'result', { tool: name, input, result: res, output })
const names = (events) => events.map((event) => event.name)
// What bash hey events:emit <args> gives, read from the envelope it printed (f010).
const emitted = (args) => {
  const [name, ...rest] = args.split(' ')
  return result('Bash', { command: 'bash hey events:emit ' + args }, {}, JSON.stringify(envelope(name, rest.join(' '))))
}

const payloadOf = (events, name) => events.find((event) => event.name === name)?.payload
const changed = (...files) => ({ result: { bashEditDiff: { changedFiles: files } } })

// Golden

test('every command of a shell call gives its own fact, as if it had been called alone', () => {
  const command = 'cat .hey/RULES.md && bash hey features:create "X"; bash hey decisions:impact --term x\nphp artisan test --compact'
  expect(names(tool('Bash', { command }))).toEqual(['hey.context.file.read', 'hey.commands.features.create.started', 'hey.commands.decisions.impact.started', 'hey.tests.run.started'])
})

test('context files read through the shell are read, each of them', () => {
  for (const command of ['cat .hey/RULES.md .hey/SECURITY.md', 'head -5 .hey/RULES.md .hey/SECURITY.md', 'sed -n 1,5p .hey/RULES.md .hey/SECURITY.md']) {
    expect(tool('Bash', { command }).map((event) => event.payload.file)).toEqual(['RULES.md', 'SECURITY.md'])
  }
})

test('the known test runners are test runs, in any language', () => {
  const commands = ['npm test', 'npm run test:unit', 'pnpm --filter web test', 'pnpm -w test', 'make -C api test', 'docker compose -f ci.yml exec -u me app pytest', 'yarn e2e', 'node --test', 'npx vitest run a', 'nx test web', 'python3 -m pytest -q', 'uv run pytest', 'python manage.py test', 'tox',
    'php artisan test', 'vendor/bin/phpunit', 'bundle exec rspec spec/a', 'bin/rails test', 'go test ./...', 'go -C api test ./...', 'cargo nextest run', 'ctest --output-on-failure', './gradlew :app:test', './mvnw -q verify', 'sbt testOnly',
    'dotnet test', 'swift test', 'flutter test', 'mix test', 'stack test', 'dune runtest', 'zig build test', 'prove -l', 'bats tests', 'make check', 'just test-all', 'bazel test //...', 'terraform test', 'forge test',
    'docker compose exec -T app pytest', 'docker compose run --rm app npx jest', 'CI=1 npm run test', 'bash tests/run.sh --filter x', 'bash lib/bashunit tests', './scripts/test.sh', 'sh run-tests.sh', 'bin/test']
  for (const command of commands) expect([command, names(tool('Bash', { command }))]).toEqual([command, ['hey.tests.run.started']])
})

test('what only looks like a test runner is none', () => {
  const commands = ['test -f package.json', '[ -d tests ]', 'ls tests', 'cat tests/run.sh', 'npm install jest', 'yarn add vitest', 'pip install pytest', 'git checkout test', 'mkdir -p src/test', 'npm run latest', 'go build ./test', 'make testdata.o', 'pytest --version', 'npx jest --help', 'docker compose up test', 'code tests/run.sh']
  for (const command of commands) expect([command, names(tool('Bash', { command }))]).toEqual([command, []])
})

test("the project's own test commands are test runs, word for word", () => {
  const own = compile({ core, plugins: [] }, ['./check.sh', 'cd api && task verify all', 'a.b*c'])
  const isRun = (command) => derive(own, 'tool', { tool: 'Bash', input: { command } }).some((event) => event.name === 'hey.tests.run.started')
  for (const command of ['./check.sh', './check.sh --fast a', 'cd x && ./check.sh', 'task  verify all', 'a.b*c', 'npm test']) expect([command, isRun(command)]).toEqual([command, true])
  for (const command of ['./check.shx', 'task verify', 'aXb*c', 'cat ./check.sh']) expect([command, isRun(command)]).toEqual([command, false])
})

test('lists that make no sense never break the rest', () => {
  for (const own of [[''], ['   '], [null], ['('], ['# nothing'], 'npm', undefined]) {
    const odd = compile({ core, plugins: [{ plugin: 'a/b', events: { runners: { commands: 'x', through: [3], scripts: null } } }] }, own as any)
    expect(names(derive(odd, 'tool', { tool: 'Bash', input: { command: 'npm test' } }))).toEqual(['hey.tests.run.started'])
    expect(names(derive(odd, 'tool', { tool: 'Bash', input: { command: 'ls' } }))).toEqual([])
  }
})

test('a test run passed or failed as its exit status says, when the status is surely its own', () => {
  const told = (command, isError = false, input = {}, res = {}) => names(result('Bash', { command, ...input }, { isError, ...res }, '3 failed')).filter((name) => name.startsWith('hey.tests')).join()
  for (const command of ['npm test', 'cd api && npm test', 'ls; npm test', '(npm test)', 'cat a | wc; npm test']) expect([command, told(command)]).toEqual([command, 'hey.tests.run.passed'])
  for (const command of ['npm test', 'ls; npm test', 'cd api\nnpm test']) expect([command, told(command, true)]).toEqual([command, 'hey.tests.run.failed'])
  // Another command's, turned around, or not waited for
  for (const command of ['npm test | tail -3', 'npm test; ls', 'npm test || true', 'ls || npm test', '! npm test', 'npm test &', 'echo $(npm test)', 'if npm test; then ls; fi', '(npm test) | tail']) expect([command, told(command)]).toEqual([command, ''])
  expect(told('cd api && npm test', true)).toBe('')
  expect(told('npm test', false, { run_in_background: true })).toBe('')
  expect(told('npm test', false, {}, { result: { backgroundTaskId: 'b1' } })).toBe('')
})

test('what a run printed is never read for its results', () => {
  const [event] = result('Bash', { command: 'npm test' }, {}, '12 passed, 3 failed').filter((one) => one.name.startsWith('hey.tests'))
  expect(event.name).toBe('hey.tests.run.passed')
  expect(event.payload).not.toHaveProperty('passed')
})

test("the results are the agent's to tell", () => {
  const [event] = emitted('hey.tests.run.failed passed=12 failed=3 text="login expires"')
  expect(event).toMatchObject({ name: 'hey.tests.run.failed', payload: { passed: '12', failed: '3', text: 'login expires' } })
})

test('files a shell call changed are the same facts as a Write', () => {
  const events = result('Bash', { command: 'python3 -' }, changed('/p/src/a.js', '/p/tests/a.test.js', '/p/.hey/Features/f001--x.md', '/p/.hey/RULES.md'))
  expect(names(events)).toEqual(['hey.code.file.changed', 'hey.code.test-file.changed', 'hey.records.feature.changed', 'hey.context.file.changed'])
})

test("every banner of dotHey's skills is one, opening or closing", () => {
  const lines = ['📌📌📌 BEGIN CREATING TASK', '🧭🧭🧭 PREPARING PROJECT CONTEXT', '⚙️⚙️⚙️ SETTING UP DOTHEY', '✅✅✅ DONE CREATING TASK', '✅✅✅ PROJECT CONTEXT READY', '✅✅✅ DOTHEY IS SET UP']
  const events = lines.map((text) => derive(compiled, 'text', { text })[0])
  expect(names(events)).toEqual(Array(6).fill('hey.replies.banner.shown'))
  expect(events.map(isClosing)).toEqual([false, false, false, true, true, true])
})

test('only a command that changes the context or the status has them read again', () => {
  const refreshes = (command) => result('Bash', { command }).some((event) => handle(compiled, [event], { stages: [], state: initial(), steps: {} }, reactionTo).some((effect) => effect.type === 'refresh'))
  for (const command of ['bash hey setup:done context', 'bash hey link -y', 'bash hey features:create X --description y', 'bash hey plugins:add a/b', 'bash hey upgrade']) expect([command, refreshes(command)]).toEqual([command, true])
  for (const command of ['bash hey tasks:list', 'bash hey', 'bash hey link --help', 'bash hey decisions:impact --term x', 'bash hey frontmatter:show .hey/', 'bash hey status:show']) expect([command, refreshes(command)]).toEqual([command, false])
})

test('an emitted event is the fact it names, with its payload and envelope', () => {
  const [event] = emitted('hey.work.stage.started stage=coding')
  expect(event).toMatchObject({ name: 'hey.work.stage.started', version: 1, source: { kind: 'result' }, payload: { stage: 'coding', stageLabel: 'Coding' } })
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

test("replies: a skill's banner lines are facts, and a reply's opening icon is none (f010)", () => {
  expect(derive(compiled, 'reply', { text: '✅ Built f006:\n- **Focus:** hides it,\n  wrapped.\n🔷 Try it.' })).toEqual([])
  expect(derive(compiled, 'text', { text: 'Go.\n💻💻💻 BEGIN IMPLEMENTING' })[0]).toMatchObject({ name: 'hey.replies.banner.shown', line: 1, payload: { phase: 'BEGIN', name: 'IMPLEMENTING' } })
})

test('listeners match by name, prefix or * and the more specific wins', () => {
  expect(catches('hey.work', 'hey.work.stage.started')).toBe(true)
  expect(catches('hey.commands.*.*.ran', 'hey.commands.link.ran')).toBe(false)
  expect(catches('hey.commands.*.*.ran', 'hey.commands.decisions.create.ran')).toBe(true)
  const emit = emitted('hey.work.note.added text=hi')
  expect(emit.map((event) => reactionTo(compiled, event).row)).toEqual([{ item: 'hi' }, null])
  expect(reactionTo(compiled, tool('Bash', { command: 'bash hey link' })[0]).row).toMatchObject({ title: 'Linking dotHey', detail: 'bash hey link' })
  expect(reactionTo(compiled, tool('Bash', { command: 'bash hey link:list' })[0]).row).toMatchObject({ title: 'Linking dotHey', detail: 'bash hey link:list' })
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
  expect(emitted('evil.thing x=1')[0]?.name).not.toBe('evil.thing')
})

// Several commands in one call

test("an output that may be another command's is told for none", () => {
  const ran = result('Bash', { command: 'cat a.txt; bash hey link -y' }, {}, 'the first line of a.txt')
  expect(payloadOf(ran, 'hey.commands.link.ran').said).toBe('')
  const alone = result('Bash', { command: 'bash hey link -y | tail -1' }, {}, 'Linked.')
  expect(payloadOf(alone, 'hey.commands.link.ran').said).toBe('Linked.')
})

test('a call that failed blames none of its several commands', () => {
  const events = names(result('Bash', { command: 'bash hey link -y; ls nope' }, { isError: true }, 'ls: nope'))
  expect(events).toContain('hey.commands.link.ran')
  expect(events).not.toContain('hey.commands.link.failed')
})

test('a record bash hey wrote is created, not changed too', () => {
  const events = result('Bash', { command: 'bash hey features:create "X"; ls' }, changed('/p/.hey/Features/f002--x.md'), '.hey/Features/f002--x.md')
  expect(names(events)).toContain('hey.records.feature.created')
  expect(names(events)).not.toContain('hey.records.feature.changed')
})

test('no files reported, none guessed', () => {
  const command = 'sed -i s/a/b/ src/a.js'
  for (const res of [{}, { result: null }, { result: { bashEditDiff: null } }, { result: { bashEditDiff: { changedFiles: 'x' } } }]) expect(result('Bash', { command }, res)).toEqual([])
})

test("a plugin's runners are test runs too, by a list or a rule of its own", () => {
  const rules = [{ id: 'mine', on: 'tool', tool: 'Bash', field: 'command', pattern: '^zzrule\\b', event: 'hey.tests.run.started' }]
  const extended = compile({ core, plugins: [{ plugin: 'acme/zz', events: { rules, runners: { commands: ['zztest all'], through: ['zzwrap'] } } }] })
  for (const command of ['cd a && zztest all', 'zzrule', 'zzwrap npm test', 'npm test']) expect([command, names(derive(extended, 'tool', { tool: 'Bash', input: { command } }))]).toEqual([command, ['hey.tests.run.started']])
  expect(names(tool('Bash', { command: 'zztest all' }))).toEqual([])
})

test('a command named in a text gives no fact', () => {
  for (const command of ['echo "bash hey link; npm test"', "cat > a <<'E'\nnpm test\nbash hey link\nE", 'ls # npm test', 'git commit -m "npm test"']) expect(tool('Bash', { command })).toEqual([])
})

test('no command takes long to tell, however odd', () => {
  const odd = ['docker exec a '.repeat(5000), 'npm ' + '--filter x '.repeat(5000), 'npm ' + '-C '.repeat(5000), 'a'.repeat(100000), 'python '.repeat(5000), '/'.repeat(50000), 'npx ' + '-p '.repeat(40)]
  const started = Date.now()
  for (const command of odd) tool('Bash', { command })
  expect(Date.now() - started).toBeLessThan(1000)
})
