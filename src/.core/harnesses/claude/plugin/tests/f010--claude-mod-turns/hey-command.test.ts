// /hey reads its arguments as a shell would, and never through one (f010).
import { expect, test } from 'claude-code/testing'
import { session, start } from '../session.ts'

async function ran($, on, args: string) {
  const runs: string[][] = []
  session(on, { runs })
  await start($)
  const before = runs.length
  const answer = await $.command.run({ command: 'hey', args })
  return { answer, runs: runs.slice(before) }
}

// Golden

test('quoted arguments reach bash hey whole, without their quotes', async ($, on) => {
  const { runs } = await ran($, on, 'features:create "Cache idea" --description "Keeps the cache warm"')
  expect(runs).toEqual([['bash', '/work/hey', 'features:create', 'Cache idea', '--description', 'Keeps the cache warm']])
})

test('single quotes keep what they hold as it is', async ($, on) => {
  const { runs } = await ran($, on, "notes:create 'a \\ \"b\"'")
  expect(runs).toEqual([['bash', '/work/hey', 'notes:create', 'a \\ "b"']])
})

test('a backslash outside quotes keeps the next character', async ($, on) => {
  const { runs } = await ran($, on, 'notes:create Cache\\ idea')
  expect(runs).toEqual([['bash', '/work/hey', 'notes:create', 'Cache idea']])
})

test('an empty quoted argument is passed as one', async ($, on) => {
  const { runs } = await ran($, on, 'notes:create ""')
  expect(runs).toEqual([['bash', '/work/hey', 'notes:create', '']])
})

// Edge

test('a quote left open runs nothing', async ($, on) => {
  const { runs } = await ran($, on, 'notes:create "Cache idea')
  expect(runs).toEqual([])
})

test('a quote left open is answered', async ($, on) => {
  const { answer } = await ran($, on, 'notes:create "Cache idea')
  expect(answer.text).not.toBe('')
})

// Adversarial

test('what a shell would run stays plain arguments', async ($, on) => {
  const { runs } = await ran($, on, 'tasks:get "$(rm -rf ~)" ; ls `id` && echo $HOME')
  expect(runs).toEqual([['bash', '/work/hey', 'tasks:get', '$(rm -rf ~)', ';', 'ls', '`id`', '&&', 'echo', '$HOME']])
})
