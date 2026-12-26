// Five tabs lead the panel, none of them framed, the notices on each (f011).
import { expect, test } from 'claude-code/testing'
import { session, start } from '../session.ts'
import { TAB } from '../../hooks/lib/theme.js'
import { TABS as LABELS } from '../../hooks/lib/tabs.js'
import { READY, TABS, answering, onTab, panel } from './panel.ts'

// Golden

test('five tabs lead the panel, in order, each a button named by its label alone', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await panel($)
  const buttons = await Promise.all(TABS.map((tab) => pane.find({ key: 'tab:' + tab })))
  expect(buttons.map((button) => button?.text)).toEqual(LABELS.map((tab) => ' ' + tab.label + ' '))
  expect(buttons.map((button) => button?.props.hotkey)).toEqual(TABS.map(() => undefined))
  expect(LABELS.map((tab) => tab.label)).toEqual(['Task', 'Instructions', 'Context', 'Work', 'Status'])
})

test('pressing a tab shows it', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'context')
  expect(await pane.find({ type: 'Text', text: /PRODUCT/ })).toBeDefined()
  await pane.press({ key: 'tab:status' })
  expect(await pane.find({ type: 'Text', text: /PRODUCT/ })).toBeUndefined()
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
  expect(frames).toEqual(TABS.map(() => 0))
})

test('a notice shows on every tab', async ($, on) => {
  session(on, { status: () => READY, answers: answering(), failOn: ['context:list'] })
  await start($)
  const seen = []
  for (const tab of TABS) {
    const pane = await onTab($, tab)
    seen.push((await pane.find({ type: 'Text', text: /context:list/ })) !== undefined)
    await pane.unmount()
  }
  expect(seen).toEqual(TABS.map(() => true))
})

test('the open tab reads white and bold on black, the others gray on dark gray', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await panel($)
  const label = async (tab) => (await pane.find({ type: 'Text', text: ' ' + tab + ' ' }))?.props
  expect(await label('Status')).toMatchObject({ color: TAB.active.color, weight: 'bold' })
  expect(await label('Work')).toMatchObject({ color: TAB.idle.color })
  const fills = (await pane.findAll({ type: 'Box' })).map((box) => box.props.backgroundColor)
  expect(fills).toEqual(expect.arrayContaining([TAB.active.backgroundColor, TAB.idle.backgroundColor]))
})

test('the tabs stay at the top: only the open tab scrolls', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await panel($)
  const scrolling = (await pane.findAll({ type: 'Box' })).filter((box) => box.props.overflowY === 'scroll')
  expect(scrolling).toHaveLength(1)
  expect(scrolling[0].text).not.toMatch(/ Instructions /)
  expect(scrolling[0].text).toMatch(/─ Tips/)
})

test('a button of one character has a column of room on each side', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'status')
  for (const key of ['update:check', 'tip:prev', 'tip:next']) expect((await pane.find({ key }))?.text).toMatch(/^ \S $/)
})

// Edge

test('on a narrow panel the tabs wrap onto another row, none cut', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await panel($)
  const row = (await pane.findAll({ type: 'Box' })).find((box) => TABS.every((tab) => box.text.includes(' ' + LABELS.find((one) => one.id === tab).label + ' ')) && box.props.flexWrap !== undefined)
  expect(row?.props.flexWrap).toBe('wrap')
})
