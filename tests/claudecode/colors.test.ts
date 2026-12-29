// The mod's semantic colors: icons colored by what they mean, Claude Code's
// own palette names, and a result in one color as a whole, its text too.
import { expect, test } from 'claude-code/testing'
import { COLORS, ICONS } from '../hooks/lib/theme.js'
import { reportCard, stepBlock, stepper } from '../hooks/lib/components.js'

// Elements as plain objects: a Text keeps its props and its one text.
const el = {
  Text: (props) => ({ type: 'Text', props, text: props.children.join('') }),
  Box: (props) => ({ type: 'Box', props, children: props.children.filter(Boolean) }),
}
const texts = (node): any[] => (node?.type === 'Text' ? [node] : (node?.children || []).flatMap(texts))
const colorOf = (tree, text: string) => texts(tree).find((one) => one.text === text)?.props.color
const step = (outcome?: { isError: boolean; text: string }) => ({ title: 'Ran tests', details: [], sources: [], items: [], changes: new Map(), isRunning: false, outcome })
const STAGES = [{ id: 'coding', label: 'Coding' }, { id: 'done', label: 'Done' }]

// Golden

test("a step done shows its dot in the success color", () => {
  expect(colorOf(stepBlock(el, step()), ICONS.step)).toBe(COLORS.success)
})

test("a step done keeps its title in the text's own color", () => {
  expect(colorOf(stepBlock(el, step()), 'Ran tests')).toBeUndefined()
})

test('a step that failed shows its dot in the error color', () => {
  expect(colorOf(stepBlock(el, step({ isError: true, text: 'exit 1' })), ICONS.step)).toBe(COLORS.error)
})

test('a step that failed shows its title in the error color too', () => {
  expect(colorOf(stepBlock(el, step({ isError: true, text: 'exit 1' })), 'Ran tests')).toBe(COLORS.error)
})

test("a failure's outcome line is red as a whole", () => {
  expect(colorOf(stepBlock(el, step({ isError: true, text: 'exit 1' })), 'exit 1')).toBe(COLORS.error)
})

test("a success's outcome line is green as a whole", () => {
  expect(colorOf(stepBlock(el, step({ isError: false, text: '42 passed' })), '42 passed')).toBe(COLORS.success)
})

test('a stage reached shows its mark in the success color', () => {
  expect(colorOf(stepper(el, STAGES, { planned: [], current: 'done', reached: ['coding', 'done'] }), ICONS.done)).toBe(COLORS.success)
})

test("a failed card's state is red", () => {
  const card = reportCard(el, { title: 'Built', state: 'Failed', hasFailed: true, rows: [{ label: 'Changes', value: '1 file' }, { label: 'Tests', value: 'Failed' }], headsUp: [], actions: [] })
  expect(colorOf(card, ICONS.error + ' Failed')).toBe(COLORS.error)
})

// Edge

test('a running step has no semantic color yet', () => {
  expect(texts(stepBlock(el, { ...step(), isRunning: true })).some((one) => Object.values(COLORS).includes(one.props.color))).toBe(false)
})

test('a stage still to come stays uncolored', () => {
  const tree = stepper(el, [...STAGES, { id: 'verifying', label: 'Verifying' }], { planned: ['verifying'], current: 'coding', reached: ['coding'] })
  expect(texts(tree).some((one) => one.text === ICONS.pending)).toBe(true)
  expect(colorOf(tree, ICONS.pending)).toBeUndefined()
})

test("a card's error row is red, and its other rows aren't", () => {
  const card = reportCard(el, { title: 'Built', state: 'Done', hasFailed: false, rows: [{ label: 'Failed', value: 'link', role: 'error' }, { label: 'Changes', value: '+3 −1' }], headsUp: [], actions: [] })
  expect([colorOf(card, 'link'), colorOf(card, '+3 −1')]).toEqual([COLORS.error, undefined])
})

// Adversarial

test("every color is one of Claude Code's theme names, so every theme keeps it readable", () => {
  const themeKeys = ['success', 'error', 'warning', 'suggestion']
  expect(Object.values(COLORS).every((color) => themeKeys.includes(color))).toBe(true)
})

test('the colors stay to green, red, yellow and one for information: no rainbow', () => {
  expect(new Set(Object.values(COLORS)).size).toBeLessThanOrEqual(4)
})
