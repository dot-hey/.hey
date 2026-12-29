// The words of a step are dotHey's: one title for each fact, a neutral one for
// what no fact tells, and never the model's own (f015).
import { expect, test } from 'claude-code/testing'
import { partsOf } from '../../hooks/lib/steps.js'
import { MODEL_TEXT, bash, compiled, entry, stepsIn, titles } from './steps.ts'

const CATEGORIES = [
  { commands: ['ls -la src', 'cat a.js | head -5', 'cd api && grep -rn "x > y" . 2>/dev/null', 'sed -n 1,9p a.js', 'find . -name "*.js"'], title: 'Exploring' },
  { commands: ['git status', 'git diff --stat', 'cd api && git log --oneline | head', 'git -C api --no-pager diff'], title: 'Reviewing changes' },
  { commands: ['npm ci', 'npm install left-pad', 'composer require x/y', 'pip install -r r.txt'], title: 'Installing dependencies' },
  { commands: ['npx eslint src', 'npm run lint', 'shellcheck a.sh', 'tsc --noEmit'], title: 'Checking code' },
  { commands: ['npm run build', 'cargo build --release'], title: 'Building' },
  { commands: ['git commit -m "x"', 'git add . && git commit -m "x"'], title: 'Committing changes' },
  { commands: ['git push origin main'], title: 'Pushing changes' },
  { commands: ['./deploy --dry', 'python3 -', 'docker ps'], title: 'Running a command' },
]

// Golden

for (const { commands, title } of CATEGORIES) {
  test('shell calls of one kind have one title: ' + title, () => {
    for (const command of commands) expect(titles('verbose', bash(command))).toEqual([title])
  })
}

test('a title is the same while its call runs and after it', () => {
  const during = (one) => partsOf(compiled, { ...one, text: '', isRunning: true, isErrored: false }, {}).map((part) => part.title)
  const after = (one) => partsOf(compiled, { ...one, text: 'x', isRunning: false, isErrored: false, output: 'x' }, {}).map((part) => part.title)
  for (const one of [{ tool: 'Bash', input: { command: 'git diff' } }, { tool: 'Agent', input: { subagent_type: 'Explore' } }, { tool: 'mcp__linear__create_issue', input: { title: 'x' } }, { tool: 'Read', input: { file_path: '/p/.hey/Decisions/d001--a-b.md' } }]) expect(after(one)).toEqual(during(one))
})

test('a dotHey command is titled by what it does, not by its name', () => {
  const [step] = stepsIn('verbose', bash('bash hey notes:list'))
  expect(step.title).toBe('Working on notes')
})

test("a plan's step lists its stages by their labels", () => {
  const printed = JSON.stringify({ name: 'hey.work.started', payload: { title: 'Fix login', stages: 'writing-tests,coding' } })
  const [step] = stepsIn('focused', bash('bash hey work:start "Fix login" --stages writing-tests,coding', { text: printed, output: { stdout: printed } }))
  expect(step).toMatchObject({ title: 'Fix login', items: ['Writing tests → Coding'] })
})

// Edge

test('what the model wrote of a call shows in no step', () => {
  const calls = [bash('./deploy'), bash('ls'), entry('Agent', { description: MODEL_TEXT, subagent_type: 'Explore' }), entry('Skill', { skill: 'other', args: MODEL_TEXT }), entry('Skill', { skill: 'hey-learn', args: MODEL_TEXT })]
  for (const one of calls) expect(JSON.stringify(stepsIn('verbose', one))).not.toContain(MODEL_TEXT)
})

test('a call that only reads is one step, whatever it reads with', () => {
  expect(titles('verbose', bash('ls src'), bash('cat a.js', {}, 'b'), entry('Read', { file_path: '/p/a.js' }, {}, 'c'))).toEqual(['Exploring'])
})

test('a command that acts names a call that also reads', () => {
  expect(titles('verbose', bash('ls && npm install'))).toEqual(['Installing dependencies'])
  expect(titles('verbose', bash('git diff && ./deploy'))).toEqual(['Running a command'])
})

test('a reader that writes a file is no exploring', () => {
  for (const command of ['cat a > b', 'sed -i s/a/b/ a.js', 'find . -name x -delete', 'echo x >> a']) expect(titles('verbose', bash(command))).toEqual(['Running a command'])
})

test('a tool nobody declared has a title', () => {
  for (const tool of ['TodoWrite', 'SomethingNew']) expect(titles('verbose', entry(tool, {}))[0]).toContain(tool)
})

// Adversarial

const HOSTILE = ['git ' + '-c '.repeat(4000), 'git ' + '-c x '.repeat(4000) + 'zz', 'cat ' + '&>/dev/null '.repeat(4000), 'sed ' + '-n '.repeat(8000), 'find ' + '- '.repeat(8000), 'cat ' + "'a' ".repeat(8000) + '>', 'npx ' + 'npx '.repeat(8000)]
for (const command of HOSTILE) {
  test('a command made to be slow to tell is told: ' + command.slice(0, 12), { timeoutMs: 5000 }, () => {
    expect(titles('verbose', bash(command))).toHaveLength(1)
  })
}
