// A bash hey the mod depends on that fails is told once, and the notice goes once it works (f010).
import { expect, test } from 'claude-code/testing'
import { session, start } from '../session.ts'
import { PANE, holds } from './turns.ts'

const onPanel = ($, text) => holds($, 'Pane', PANE, text, 'dothey-status')
const message = ($) => $.prompt.submit({ text: 'hi', wait: false })

// Golden

test('a failing status:show is said once in the transcript', async ($, on) => {
  const logs: string[] = []
  session(on, { logs, failOn: ['status:show'] })
  await start($)
  await message($)
  await message($)
  expect(logs.filter((text) => text.includes('status:show'))).toHaveLength(1)
})

test('a failing status:show is named in the panel', async ($, on) => {
  session(on, { failOn: ['status:show'] })
  await start($)
  expect(await onPanel($, /status:show/)).toBe(true)
})

// Edge

test('the notice goes once the command works again, and a later failure is told again', async ($, on) => {
  const logs: string[] = []
  let isFailing = true
  session(on, { logs, fail: () => isFailing })
  await start($)
  await message($)
  isFailing = false
  await message($)
  expect(await onPanel($, /status:show/)).toBe(false)
  isFailing = true
  await message($)
  expect(logs.filter((text) => text.includes('status:show')).length).toBeGreaterThan(1)
})

test('output that is not JSON is a failure', async ($, on) => {
  const logs: string[] = []
  session(on, { logs, raw: { 'status:show --json': 'not json' } })
  await start($)
  expect(logs.some((text) => text.includes('status:show'))).toBe(true)
})

test('a run that times out is a failure', async ($, on) => {
  const logs: string[] = []
  session(on, { logs, rejectOn: ['status:show'] })
  await start($)
  expect(logs.some((text) => text.includes('status:show'))).toBe(true)
})
