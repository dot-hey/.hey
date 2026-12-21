// The band in VS Code, and sessions whose organization reserves the mod's hooks (f010).
import { expect, test } from 'claude-code/testing'
import { RESERVED } from '../../hooks/lib/health.js'
import { STATUS, ran, session, start } from '../session.ts'
import { BAND, EDITED, PANE, edit, end, finish, holds, skill } from './turns.ts'

const onPanel = ($, text) => holds($, 'Pane', PANE, text, 'dothey-status')
// Managed settings whose values must never be shown: a rule and a setting.
const POLICY = { permissions: { deny: ['WebFetch'] }, env: { REGION: 'policy-only-value' } }

// Golden

test('VS Code draws the band above the prompt', async ($, on) => {
  session(on, { surfaces: ['vscode'] })
  await start($, 'vscode')
  expect(await holds($, 'AbovePrompt', BAND, /dotHey/, 'band', 'vscode')).toBe(true)
})

test('VS Code gets no warning line in place of the band', async ($, on) => {
  const statuses: string[] = []
  session(on, { surfaces: ['vscode'], statuses })
  await start($, 'vscode')
  await $.prompt.submit({ text: 'hi', wait: false })
  expect(statuses.filter(Boolean)).toEqual([])
})

test('with managed settings, the panel says which notices are not available', async ($, on) => {
  session(on, { policy: () => POLICY })
  await start($)
  expect(await onPanel($, RESERVED)).toBe(true)
})

test('without managed settings, the panel says nothing of it', async ($, on) => {
  session(on)
  await start($)
  expect(await onPanel($, RESERVED)).toBe(false)
})

test("where the mod's prompt and settings hooks never run, the status still goes with the first message", async ($, on) => {
  session(on, { policy: () => POLICY })
  await start($)
  const sent = await $.prompt.submit({ text: 'hi', wait: false })
  expect(sent.context).toContain("dotHey's status now: " + STATUS.message)
})

test("where the mod's prompt and settings hooks never run, a process still closes with its card", async ($, on) => {
  const places: unknown[] = []
  session(on, { policy: () => POLICY, places, tool: (e) => (e.tool === 'Edit' ? EDITED(e.file_path) : ran(e)) })
  await start($)
  await $.turn.start({ turnId: 't' })
  await skill($, 'hey-implement-feature')
  await edit($)
  await finish($)
  await end($)
  expect(places).toHaveLength(1)
})

// Edge

test('settings that cannot be read leave the session as it is, with no notice', async ($, on) => {
  session(on, { policy: () => { throw new Error('refused') } })
  await start($)
  expect(await onPanel($, RESERVED)).toBe(false)
  expect(await onPanel($, /dotHey/)).toBe(true)
})

// Adversarial

test('nothing of the managed settings is shown or logged', async ($, on) => {
  const logs: string[] = []
  const toasts: string[] = []
  session(on, { policy: () => POLICY, logs, toasts })
  await start($)
  expect(await onPanel($, /policy-only-value|WebFetch/)).toBe(false)
  expect([...logs, ...toasts].some((text) => /policy-only-value|WebFetch/.test(text))).toBe(false)
})
