// The modes of /hey-mode, and what each shows (f015).
import { expect, test } from 'claude-code/testing'
import { DEFAULT_MODE, MODES, showsIn } from '../../hooks/lib/modes.js'
import { session, start } from '../session.ts'
import { bash, entry, stepsIn, titles } from './steps.ts'

const modeOf = async ($) => (await $.command.run({ command: 'hey-mode', args: '' })).text
const read = entry('Read', { file_path: '/p/.hey/RULES.md' })

// Golden

test('the modes are verbose, focused, quiet and off, and a session starts in verbose', () => {
  expect(new Set(MODES)).toEqual(new Set(['verbose', 'focused', 'quiet', 'off']))
  expect(DEFAULT_MODE).toBe('verbose')
})

test('quiet shows no step, whatever the call came to', () => {
  const failed = { isErrored: true, text: 'boom' }
  for (const one of [read, bash('npm test'), bash('npm test', failed), bash('ls nope', failed), entry('Edit', { file_path: '/p/a.js' })]) expect(titles('quiet', one)).toEqual([])
})

test('focused shows the step alone, verbose what it read too', () => {
  const [focused] = stepsIn('focused', read)
  const [verbose] = stepsIn('verbose', read)
  expect(focused.title).toBe(verbose.title)
  expect([focused.sources, verbose.sources]).toEqual([[], ['RULES.md']])
})

test('focused shows a result that matters, never the command behind it', () => {
  const [focused] = stepsIn('focused', bash('npm test -- users'))
  expect(focused.outcome).toMatchObject({ isError: false })
  expect(focused.details).toEqual([])
})

test('a question reaches the person in every mode, and its answer Claude', async ($, on) => {
  const asked: unknown[] = []
  const questions = [{ question: 'Single-use?', header: 'Links', options: [{ label: 'Yes', description: '' }, { label: 'No', description: '' }], multiSelect: false }]
  const result = { questions, answers: { 'Single-use?': 'Yes' } }
  session(on, { tool: (e) => { asked.push(e.questions); return { result } } })
  await start($)
  await $.turn.start({ turnId: 't' })
  for (const mode of MODES) {
    await $.command.run({ command: 'hey-mode', args: mode })
    expect((await $.tool.call({ tool: 'AskUserQuestion', questions, tool_use_id: mode })).result).toEqual(result)
  }
  expect(asked).toEqual(MODES.map(() => questions))
})

// Edge

for (const old of ['focus', 'default']) {
  test('a session kept in ' + old + ' goes on in focused', async ($, on) => {
    session(on, { saved: { mode: old, stages: {}, process: false, isPaneOpen: false } })
    await start($)
    expect(await modeOf($)).toContain('The mode is focused.')
  })
}

test("a plugin's declaration from an older mode shows from focused on", () => {
  for (const old of ['focus', 'default']) expect(['quiet', 'focused', 'verbose', 'off'].map((mode) => showsIn(mode, old))).toEqual([false, true, true, false])
})

test('an ordinary command that fails shows in focused, though it would not have', () => {
  expect(titles('focused', bash('./deploy --dry'))).toEqual([])
  const [step] = stepsIn('focused', bash('./deploy --dry', { isErrored: true, text: 'no such host' }))
  expect(step.outcome).toMatchObject({ text: 'no such host', isError: true })
})
