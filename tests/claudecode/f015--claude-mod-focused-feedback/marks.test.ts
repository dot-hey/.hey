// The mark and the color of each kind of line (f015).
import { expect, test } from 'claude-code/testing'
import { narration, stepBlock } from '../../hooks/lib/components.js'
import { COLORS, ICONS } from '../../hooks/lib/theme.js'
import { el, rowOf, texts } from './steps.ts'

const STEP = { title: 'Testing', service: '', target: '', details: ['npm test'], sources: ['a.js', 'b.js'], items: [], changes: new Map(), outcome: { text: '42 passed', isError: false }, isRunning: false }
const draw = (extra = {}) => stepBlock(el, { ...STEP, ...extra })
const colors = (tree, text: string) => rowOf(tree, text).map((one) => one.props.color)

// Golden

test("a step's dot is plain while it runs, green once done, red when it failed", () => {
  const dot = (extra) => rowOf(draw(extra), 'Testing')[0]
  expect([dot({ isRunning: true }), dot({}), dot({ outcome: { text: 'x', isError: true } })].map((one) => [one.text, one.props.color])).toEqual([[ICONS.step, undefined], [ICONS.step, COLORS.success], [ICONS.step, COLORS.error]])
})

test('a command, what was read and a result each have their own mark', () => {
  const tree = draw()
  expect(['npm test', 'a.js · b.js', '42 passed'].map((text) => rowOf(tree, text)[0].text)).toEqual([ICONS.command, ICONS.item, ICONS.success])
  expect(new Set([ICONS.command, ICONS.item, ICONS.success]).size).toBe(3)
})

test('a result is green as a whole, and a failure red as a whole', () => {
  expect(colors(draw(), '42 passed')).toEqual([COLORS.success, COLORS.success])
  expect(colors(draw({ outcome: { text: 'boom', isError: true } }), 'boom')).toEqual([COLORS.error, COLORS.error])
})

test('a question is yellow as a whole, its answer is not', () => {
  const tree = stepBlock(el, { ...STEP, view: 'question', questions: [{ question: 'Single-use?', answer: 'Yes' }] })
  expect(colors(tree, 'Single-use?')).toEqual([COLORS.warning, COLORS.warning])
  expect(colors(tree, 'Yes')).not.toContain(COLORS.warning)
})

test('narration has a plain dot and dimmed text', () => {
  const [dot, text] = texts(narration(el, 'Looking at it.'))
  expect([dot.text, dot.props.color]).toEqual([ICONS.step, undefined])
  expect(text).toMatchObject({ text: 'Looking at it.', props: { dimColor: true } })
})

// Edge

test('no result shows while a step runs', () => {
  expect(rowOf(draw({ isRunning: true }), '42 passed')).toEqual([])
})

test('files read past what fits are counted', () => {
  const sources = Array.from({ length: 30 }, (_, index) => 'file-' + index + '.js')
  const line = texts(draw({ sources })).find((one) => one.text.startsWith('file-0.js')).text
  const named = line.split(' · ').filter((name) => sources.includes(name)).length
  expect(line).toContain(sources.length - named + ' more')
})
