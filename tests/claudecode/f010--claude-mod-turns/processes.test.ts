// A workflow is a process: started by a skill that declares it or by a stage, it lasts until its end (f010).
import { expect, test } from 'claude-code/testing'
import { emit, session, start } from '../session.ts'
import { ANY_STAGE, BAND, end, finish, holds, reply, skill } from './turns.ts'

const onBand = ($, text) => holds($, 'AbovePrompt', BAND, text, 'band')

// Golden

test('a skill that declares a process makes its finish place the card', async ($, on) => {
  const places: unknown[] = []
  session(on, { places })
  await start($)
  await $.turn.start({ turnId: 't' })
  await skill($, 'hey-document-feature')
  await finish($)
  await end($)
  expect(places).toHaveLength(1)
})

test('a stage emitted starts a process', async ($, on) => {
  const places: unknown[] = []
  session(on, { places })
  await start($)
  await $.turn.start({ turnId: 't' })
  await emit($, 'hey.work.stage.started stage=coding')
  await finish($)
  await end($)
  expect(places).toHaveLength(1)
})

test("a process's stage shows on the band", async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  await emit($, 'hey.work.stage.started stage=coding')
  expect(await onBand($, /^Coding$/)).toBe(true)
})

// Edge

test('a skill that declares no process is a task: its finish places nothing', async ($, on) => {
  const places: unknown[] = []
  session(on, { places })
  await start($)
  await $.turn.start({ turnId: 't' })
  await skill($, 'hey-core-codes')
  await finish($)
  await end($)
  expect(places).toEqual([])
})

test('a process that stops to ask goes on in the next turn, with one card at its end', async ($, on) => {
  const places: unknown[] = []
  session(on, { places })
  await start($)
  await $.turn.start({ turnId: 't1' })
  await skill($, 'hey-document-feature')
  await end($, 'Should invite links be single-use?', 't1')
  expect(places).toEqual([])
  await $.turn.start({ turnId: 't2' })
  await $.tool.call({ tool: 'Read', file_path: '/work/a', tool_use_id: 'r' })
  await finish($)
  await end($, 'Done.', 't2')
  expect(places).toHaveLength(1)
})

test('a process turn without its finish gets the line under its answer', async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  await skill($, 'hey-document-feature')
  expect((await end($)).text).not.toBe('Done.')
})

test('a stage events.json does not declare moves nothing', async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  await emit($, 'hey.work.stage.started stage=dancing')
  expect(await onBand($, ANY_STAGE)).toBe(false)
})

// Adversarial

test('stage words in a reply start no process', async ($, on) => {
  const places: unknown[] = []
  session(on, { places })
  await start($)
  await $.turn.start({ turnId: 't' })
  await holds($, 'AssistantMessage', reply('Specifying the feature, then Coding.'), 'x', 'm1')
  await $.tool.call({ tool: 'Read', file_path: '/work/a', tool_use_id: 'r' })
  await finish($)
  await end($)
  expect(places).toEqual([])
})
