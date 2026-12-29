// The results card: a table for several results, a box otherwise (f015).
import { expect, test } from 'claude-code/testing'
import { cardOf } from '../../hooks/lib/card.js'
import { reportCard } from '../../hooks/lib/components.js'
import { COLORS, ICONS } from '../../hooks/lib/theme.js'
import { el, rowOf, rows, texts } from './steps.ts'

const NO_FACTS = { files: new Map(), tests: '', records: [], failed: [], refused: [] }
const CHANGED = new Map([['/p/a.js', { added: 1, removed: 0 }]])
const SPENT = { ms: 60000, usd: 1.5 }
const draw = (facts, fields = { title: 'Login fixed', state: 'Ready' }, columns = 100) => reportCard(el, cardOf({ ...NO_FACTS, ...facts }, fields, SPENT), columns)
const says = (tree, text: string) => texts(tree).some((one) => one.text.includes(text))
const isBox = (tree) => texts(tree).some((one) => [ICONS.finished, ICONS.failed].includes(one.text))

// Golden

test('two results or more make the table, one or none the box', () => {
  expect(isBox(draw({ files: CHANGED, tests: 'passed' }))).toBe(false)
  expect([draw({ files: CHANGED }), draw({})].map(isBox)).toEqual([true, true])
})

test('the box has its icon, outcome and state on one line', () => {
  const row = rowOf(draw({}), 'Login fixed').map((one) => one.text)
  expect(row[0]).toBe(ICONS.finished)
  expect(row).toContain('Ready')
})

test('the box shows the one result, the heads-up and the action there are', () => {
  const tree = draw({ files: CHANGED }, { title: 'x', state: 'y', headsUp: 'Mind the cache', action: 'Review it' } as any)
  expect(['1 file', 'Mind the cache', 'Review it'].map((text) => says(tree, text))).toEqual([true, true, true])
  expect(rows(draw({})).length).toBeLessThan(rows(tree).length)
})

// Edge

test('a box for work whose tests failed has the failed icon and a red state', () => {
  const tree = draw({ tests: 'failed' })
  expect(rowOf(tree, 'Login fixed')[0].text).toBe(ICONS.failed)
  expect(rowOf(tree, 'Ready').find((one) => one.text === 'Ready').props.color).toBe(COLORS.error)
})

test('in the table, tests passed are green', () => {
  expect(rowOf(draw({ files: CHANGED, tests: 'passed' }), 'Passed').find((one) => one.text === 'Passed').props.color).toBe(COLORS.success)
})

// Adversarial

test('an outcome of any length stays on the one line of the box', () => {
  const columns = 60
  const row = rowOf(draw({}, { title: 'x'.repeat(500), state: 'y'.repeat(500) }, columns), ICONS.finished)
  expect(row.map((one) => one.text).join(' ').length).toBeLessThan(columns)
})
