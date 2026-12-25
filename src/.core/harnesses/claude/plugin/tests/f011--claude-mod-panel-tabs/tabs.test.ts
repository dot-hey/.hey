// Four tabs lead the panel, none of them framed, the notices on each (f011).
import { expect, test } from 'claude-code/testing'
import { session, start } from '../session.ts'
import { READY, TABS, answering, onTab, panel } from './panel.ts'

// The narrowest the panel is opened at.
const NARROWEST = 28

// Golden

test('four tabs lead the panel, each a button with its digit', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await panel($)
  const buttons = await Promise.all(TABS.map((tab) => pane.find({ key: 'tab:' + tab })))
  expect(buttons.map((button) => button?.props.hotkey)).toEqual(['1', '2', '3', '4'])
})

test('pressing a tab shows it', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'context')
  expect(await pane.find({ type: 'Text', text: /RULES/ })).toBeDefined()
  await pane.press({ key: 'tab:project' })
  expect(await pane.find({ type: 'Text', text: /RULES/ })).toBeUndefined()
})

test('a solid line runs under the tabs, as wide as the panel', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await panel($)
  expect(await pane.find({ type: 'Text', text: /^─+$/ })).toBeDefined()
})

test('no tab draws a frame', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const frames = []
  for (const tab of TABS) {
    const pane = await onTab($, tab)
    frames.push((await pane.findAll({ type: 'Box' })).filter((box) => box.props.borderStyle !== undefined).length)
    await pane.unmount()
  }
  expect(frames).toEqual([0, 0, 0, 0])
})

test('a notice shows on every tab', async ($, on) => {
  session(on, { status: () => READY, answers: answering(), failOn: ['plugins:list'] })
  await start($)
  const seen = []
  for (const tab of TABS) {
    const pane = await onTab($, tab)
    seen.push((await pane.find({ type: 'Text', text: /plugins:list/ })) !== undefined)
    await pane.unmount()
  }
  expect(seen).toEqual([true, true, true, true])
})

// Edge

test('the tab row fits the narrowest panel', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await panel($)
  const labels = await Promise.all(TABS.map(async (tab) => String((await pane.find({ key: 'tab:' + tab }))?.props.label ?? '')))
  expect(labels.join(' ').length).toBeLessThanOrEqual(NARROWEST - 2)
})
