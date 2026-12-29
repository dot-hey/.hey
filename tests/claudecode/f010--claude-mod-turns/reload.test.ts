// What the mod shows lasts the session, through a reload of its code (f010).
import { expect, test } from 'claude-code/testing'
import { emit, session, start } from '../session.ts'
import { ANY_STAGE, BAND, holds } from './turns.ts'

// What the session kept from the mod before it reloaded.
const SAVED = { mode: 'focused', stages: { current: 'coding', reached: ['specifying', 'coding'] }, process: true, isPaneOpen: false }

// Golden

test('the mode chosen is saved for the session', async ($, on) => {
  const written: any[] = []
  session(on, { written })
  await start($)
  await $.command.run({ command: 'hey-mode', args: 'focused' })
  expect(written.at(-1)).toMatchObject({ mode: 'focused' })
})

test('a stage reached is saved for the session', async ($, on) => {
  const written: any[] = []
  session(on, { written })
  await start($)
  await emit($, 'hey.work.stage.started stage=coding')
  expect(written.at(-1)).toMatchObject({ stages: { current: 'coding' }, process: true })
})

test('the panel closed is saved for the session', async ($, on) => {
  const written: any[] = []
  session(on, { written })
  await start($)
  await $.command.run({ command: 'hey-status', args: '' })
  await $.command.run({ command: 'hey-status', args: '' })
  expect(written.at(-1)).toMatchObject({ isPaneOpen: false })
})

test('after a reload the mode is the one saved', async ($, on) => {
  session(on, { saved: SAVED })
  await start($)
  expect((await $.command.run({ command: 'hey-mode', args: '' })).text).toMatch(/^The mode is focused\./)
})

test('after a reload the process and its stage are the ones saved', async ($, on) => {
  session(on, { saved: SAVED })
  await start($)
  expect(await holds($, 'AbovePrompt', BAND, /^Coding$/, 'band')).toBe(true)
})

test('after a reload a panel that was closed stays closed', async ($, on) => {
  const opens: unknown[] = []
  session(on, { saved: SAVED, opens })
  await start($)
  expect(opens).toEqual([])
})

// Edge

test('with nothing saved, as after /clear, the session starts over: verbose, no work', async ($, on) => {
  session(on)
  await start($)
  expect(await holds($, 'AbovePrompt', BAND, ANY_STAGE, 'band')).toBe(false)
  expect((await $.command.run({ command: 'hey-mode', args: '' })).text).toMatch(/^The mode is verbose\./)
})

test('a saved mode that does not exist is not taken', async ($, on) => {
  session(on, { saved: { ...SAVED, mode: 'shouting' } })
  await start($)
  expect((await $.command.run({ command: 'hey-mode', args: '' })).text).toMatch(/^The mode is verbose\./)
})

test('a saved snapshot of the wrong shape is ignored', async ($, on) => {
  const opens: unknown[] = []
  session(on, { saved: 'not a snapshot', opens })
  await start($)
  expect(opens).toEqual([])
  expect(await holds($, 'AbovePrompt', BAND, ANY_STAGE, 'band')).toBe(false)
})
