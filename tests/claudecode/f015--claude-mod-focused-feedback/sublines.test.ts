// What shows under a step: what was found or produced, not what was run (f015).
import { expect, test } from 'claude-code/testing'
import { bash, el, entry, patched, stepsIn, texts } from './steps.ts'
import { stepBlock } from '../../hooks/lib/components.js'

const PATH = '/p/src/a.js'
const edit = (path: string, lines: string[], id = 'a') => entry('Edit', { file_path: path }, patched(path, lines), id)
const drawnTexts = (step) => texts(stepBlock(el, step, { root: '/p' })).map((one) => one.text)

// Golden

test('a decision a command found shows by its id and its title in words', () => {
  const [step] = stepsIn('focused', bash('bash hey decisions:impact --term x', { text: '  .hey/Decisions/d002--cli-conventions.md\n    matched 1' }))
  expect(step).toMatchObject({ title: 'Checking decisions', items: ['d002 Cli conventions'] })
})

test('a record that is read shows by its id and its title in words, however it is read', () => {
  const path = '.hey/Decisions/d002--cli-conventions.md'
  for (const one of [entry('Read', { file_path: '/p/' + path }), bash('cat ' + path), bash('sed -n 1,20p ' + path)]) {
    expect(stepsIn('focused', one)).toMatchObject([{ title: 'Checking decisions', items: ['d002 Cli conventions'] }])
  }
})

test('a record created shows by its id and its title in words', () => {
  const [step] = stepsIn('focused', bash('bash hey features:create "Log in"', { text: '.hey/Features/f004--log-in.md' }))
  expect(step).toMatchObject({ title: 'Recording feature', items: ['f004 Log in'] })
})

test('a file changed shows from the root, with its lines', () => {
  const [step] = stepsIn('focused', edit(PATH, ['-a', '+b', '+c']))
  expect(drawnTexts(step)).toContain('src/a.js +2 −1')
})

test('the changes of one file in a row are one line, added up', () => {
  const [step, ...others] = stepsIn('focused', edit(PATH, ['+b']), edit(PATH, ['-a', '+c'], 'b'))
  expect(others).toEqual([])
  expect(drawnTexts(step).filter((text) => text.startsWith('src/a.js'))).toEqual(['src/a.js +2 −1'])
})

// Edge

test('a dotHey command that worked says nothing of what it printed', () => {
  const [step] = stepsIn('verbose', bash('bash hey link', { text: 'Linked dotHey to Claude Code.' }))
  expect(step.outcome).toBeNull()
  expect(step.items).toEqual([])
})

test('a dotHey command that failed says why', () => {
  const [step] = stepsIn('focused', bash('bash hey link', { text: "✗ Couldn't link", isErrored: true }))
  expect(step.outcome).toMatchObject({ text: "Couldn't link", isError: true })
})

test('a file whose lines nobody counted shows alone, once its call ends', () => {
  const change = (extra) => stepsIn('focused', entry('Edit', { file_path: PATH }, extra))[0]
  expect(drawnTexts(change({ isRunning: true }))).not.toContain('src/a.js')
  expect(drawnTexts(change({}))).toContain('src/a.js')
})

test('a change that failed lists no file as changed', () => {
  const [step] = stepsIn('focused', entry('Edit', { file_path: PATH }, { isErrored: true, text: 'not found' }))
  expect(drawnTexts(step)).not.toContain('src/a.js')
})

test('a record with no title in its path shows by its id', () => {
  expect(stepsIn('focused', bash('cat .hey/Features/f010*.md'))).toMatchObject([{ title: 'Checking features', items: ['f010'] }])
})

// Adversarial

test('control characters, ANSI codes and line breaks never reach the screen', () => {
  const calls = [entry('Read', { file_path: '/p/\u001b[31mred\u001b[0m\u0007\nfile' }), bash('./x "\u001b[2J\n"', { isErrored: true, text: '\u001b[31mbad\u0007' }), edit('/p/\u001b[31ma\n.js', ['+b'])]
  for (const call of calls) {
    const shown = stepsIn('verbose', call).flatMap(drawnTexts)
    expect(shown.length).toBeGreaterThan(1)
    expect(shown.some((text) => /[\u0000-\u001f\u007f]/.test(text))).toBe(false)
  }
})
