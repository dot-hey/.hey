// The mod tells dotHey it's loaded for the session, and its skills count by
// their bare names (f013).
import { expect, test } from 'claude-code/testing'
import core from '../events.fixture.js'
import { compile, derive } from '../../hooks/lib/events.js'
import { session, start } from '../session.ts'

const BEAT = ['hooks:run', 'ModStart', '--harness', 'claude']
const compiled = compile({ core, plugins: [] })
const skillCalled = (skill: string) => derive(compiled, 'tool', { tool: 'Skill', input: { skill } })

// The stdin of each run of bash hey that beats for the session.
async function beats($, on, id = () => 'one') {
  const runs: string[][] = []
  const inputs: unknown[] = []
  session(on, { runs, inputs, id })
  await start($)
  return runs.flatMap((run, index) => (run.slice(2).join(' ') === BEAT.join(' ') ? [JSON.parse(String(inputs[index]))] : []))
}

// Golden

test('the mod beats once when the session starts', async ($, on) => {
  expect((await beats($, on)).length).toBe(1)
})

test("the beat carries the session's id", async ($, on) => {
  const [beat] = await beats($, on, () => 'session-42')
  expect(beat.session_id).toBe('session-42')
})

test('a skill called by its namespaced name is the same skill', () => {
  expect(skillCalled('dothey:hey-xray')[0]).toMatchObject({ name: 'hey.skills.hey-xray.started', payload: { skill: 'hey-xray' } })
})

test('a skill called by its bare name is still that skill', () => {
  expect(skillCalled('hey-xray')[0]).toMatchObject({ name: 'hey.skills.hey-xray.started' })
})

// Edge

test('a session reloaded beats again, for its own id', async ($, on) => {
  let id = 'one'
  const runs: string[][] = []
  const inputs: unknown[] = []
  session(on, { runs, inputs, id: () => id })
  await start($)
  id = 'two'
  await start($)
  const ids = runs.flatMap((run, index) => (run.slice(2).join(' ') === BEAT.join(' ') ? [JSON.parse(String(inputs[index])).session_id] : []))
  expect(ids).toEqual(['one', 'two'])
})

// Adversarial

test("another tool's namespaced skill that isn't dotHey's isn't one", () => {
  expect(skillCalled('acme:deploy')).toEqual([])
})

test('a name that only ends like a dotHey skill is no dotHey skill', () => {
  expect(skillCalled('dothey:hey-xray; rm -rf ~')).toEqual([])
})
