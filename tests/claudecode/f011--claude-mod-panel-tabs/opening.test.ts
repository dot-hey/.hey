// When the panel opens by itself, and on which tab (f011).
import { expect, test } from 'claude-code/testing'
import { emit, session, start } from '../session.ts'
import { PANE_ID, READY, SETTING_UP, answering, panel } from './panel.ts'

const toggle = ($) => $.command.run({ command: 'hey-status', args: '' })
const selected = async ($) => {
  const pane = await panel($)
  const tabs = await pane.findAll({ type: 'Button' })
  await pane.unmount()
  return tabs.find((tab) => String(tab.key).startsWith('tab:') && tab.props.variant === 'primary')?.key
}

// Golden

test('until dotHey is ready, the panel opens with the session, on dotHey', async ($, on) => {
  const opens: any[] = []
  session(on, { opens, status: () => SETTING_UP, answers: answering() })
  await start($)
  expect(opens).toMatchObject([{ id: PANE_ID }])
  expect(await selected($)).toBe('tab:dothey')
})

test('once dotHey is ready, a session starts with the panel closed', async ($, on) => {
  const opens: any[] = []
  session(on, { opens, status: () => READY, answers: answering() })
  await start($)
  expect(opens).toEqual([])
})

test('work that starts opens the panel on Task', async ($, on) => {
  const opens: any[] = []
  session(on, { opens, status: () => READY, answers: answering() })
  await start($)
  await emit($, 'hey.work.stage.started stage=specifying')
  expect(opens).toHaveLength(1)
  expect(await selected($)).toBe('tab:task')
})

test('/hey-status opens it whatever dotHey says', async ($, on) => {
  const opens: any[] = []
  session(on, { opens, status: () => READY, answers: answering() })
  await start($)
  await toggle($)
  expect(opens).toHaveLength(1)
})

// Edge

test('a tab picked during the work stays until that work ends', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  await emit($, 'hey.work.stage.started stage=specifying')
  const pane = await panel($)
  await pane.press({ key: 'tab:project' })
  await pane.unmount()
  await emit($, 'hey.work.stage.started stage=planning')
  expect(await selected($)).toBe('tab:project')
})

test('the next piece of work brings Task up again', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  await emit($, 'hey.work.stage.started stage=specifying')
  const pane = await panel($)
  await pane.press({ key: 'tab:project' })
  await pane.unmount()
  await emit($, 'hey.work.finished')
  await emit($, 'hey.work.stage.started stage=specifying')
  expect(await selected($)).toBe('tab:task')
})

test('a panel closed during the work stays closed until that work ends', async ($, on) => {
  const opens: any[] = []
  session(on, { opens, status: () => READY, answers: answering() })
  await start($)
  await emit($, 'hey.work.stage.started stage=specifying')
  await toggle($)
  await emit($, 'hey.work.stage.started stage=planning')
  expect(opens).toHaveLength(1)
  await emit($, 'hey.work.finished')
  await emit($, 'hey.work.stage.started stage=specifying')
  expect(opens).toHaveLength(2)
})

// The tab a session opens on when <old> is the tab its state saved.
async function openedFrom($, on, old) {
  session(on, { status: () => READY, answers: answering(), saved: { mode: 'verbose', stages: { current: '', reached: [] }, process: false, isPaneOpen: true, tab: old } })
  await start($)
  return selected($)
}

test('a Usage tab saved before opens as dotHey', async ($, on) => {
  expect(await openedFrom($, on, 'usage')).toBe('tab:dothey')
})

test('a Status tab saved before opens as dotHey', async ($, on) => {
  expect(await openedFrom($, on, 'status')).toBe('tab:dothey')
})

test('a Work tab saved before opens as Project', async ($, on) => {
  expect(await openedFrom($, on, 'work')).toBe('tab:project')
})

test('a Context tab saved before opens as Project', async ($, on) => {
  expect(await openedFrom($, on, 'context')).toBe('tab:project')
})

test('a WIP tab saved before opens as Task', async ($, on) => {
  expect(await openedFrom($, on, 'wip')).toBe('tab:task')
})
