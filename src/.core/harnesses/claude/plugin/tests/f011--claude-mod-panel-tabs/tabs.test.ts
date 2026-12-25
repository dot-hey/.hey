// Four tabs lead the panel, none of them framed, the notices on each (f011).
import { expect, test } from 'claude-code/testing'
import { session, start } from '../session.ts'
import { TAB } from '../../hooks/lib/theme.js'
import { TABS as LABELS } from '../../hooks/lib/tabs.js'
import { READY, TABS, answering, onTab, panel } from './panel.ts'

// The narrowest the panel is opened at.
const NARROWEST = 28

// Golden

test('four tabs lead the panel, each a button named by its label alone', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await panel($)
  const buttons = await Promise.all(TABS.map((tab) => pane.find({ key: 'tab:' + tab })))
  expect(buttons.map((button) => button?.text)).toEqual(LABELS.map((tab) => ' ' + tab.label + ' '))
  expect(buttons.map((button) => button?.props.hotkey)).toEqual([undefined, undefined, undefined, undefined])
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

test('the open tab reads white and bold on black, the others gray on dark gray', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await panel($)
  const label = async (tab) => (await pane.find({ type: 'Text', text: ' ' + tab + ' ' }))?.props
  expect(await label('Project')).toMatchObject({ color: TAB.active.color, weight: 'bold' })
  expect(await label('Usage')).toMatchObject({ color: TAB.idle.color })
  const fills = (await pane.findAll({ type: 'Box' })).map((box) => box.props.backgroundColor)
  expect(fills).toEqual(expect.arrayContaining([TAB.active.backgroundColor, TAB.idle.backgroundColor]))
})

test('the tabs stay at the top: only the open tab scrolls', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await panel($)
  const scrolling = (await pane.findAll({ type: 'Box' })).filter((box) => box.props.overflowY === 'scroll')
  expect(scrolling).toHaveLength(1)
  expect(scrolling[0].text).not.toMatch(/ Usage /)
  expect(scrolling[0].text).toMatch(/─ Tips/)
})

test('a button of one character has a column of room on each side', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'project')
  for (const key of ['update:check', 'tip:prev', 'tip:next']) expect((await pane.find({ key }))?.text).toMatch(/^ \S $/)
})

// Edge

test('the tab row fits the narrowest panel', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await panel($)
  const labels = await Promise.all(TABS.map(async (tab) => String((await pane.find({ key: 'tab:' + tab }))?.props.label ?? '')))
  expect(labels.join(' ').length).toBeLessThanOrEqual(NARROWEST - 2)
})
