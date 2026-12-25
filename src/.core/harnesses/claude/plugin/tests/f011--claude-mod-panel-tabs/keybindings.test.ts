// The chords hey.json binds for the panel, in Claude Code's own syntax (f011).
import { expect, test } from 'claude-code/testing'
import { ACTIONS, chordsFrom } from '../../hooks/lib/keys.js'

const ACTION = ACTIONS[0]
const CHORD = 'ctrl+x s'
const block = (context, bindings) => ({ context, bindings })

// Golden

test('a Global chord is heard at the prompt, in the panel and in the band', () => {
  const blocks = [block('Global', { [CHORD]: ACTION })]
  expect(['Prompt', 'Pane', 'AbovePrompt'].map((component) => chordsFrom(blocks, component).get(CHORD))).toEqual([ACTION, ACTION, ACTION])
})

test('a Chat chord is heard at the prompt alone', () => {
  const blocks = [block('Chat', { [CHORD]: ACTION })]
  expect([chordsFrom(blocks, 'Prompt').get(CHORD), chordsFrom(blocks, 'Pane').get(CHORD)]).toEqual([ACTION, undefined])
})

test('a later block wins, and null takes a chord away', () => {
  const other = 'ctrl+x p'
  const blocks = [block('Global', { [CHORD]: ACTION }), block('Global', { [CHORD]: null, [other]: ACTION })]
  const chords = chordsFrom(blocks, 'Prompt')
  expect([chords.has(CHORD), chords.get(other)]).toEqual([false, ACTION])
})

test('a chord is matched whatever its case', () => {
  expect(chordsFrom([block('Global', { 'Ctrl+X S': ACTION })], 'Prompt').get(CHORD)).toBe(ACTION)
})

// Edge

test('what is no block, no known context or no action the mod runs is left out', () => {
  const blocks = [null, 'ctrl+x s', block('Autocomplete', { [CHORD]: ACTION }), block('Global', null), block('Global', { [CHORD]: 'chat:submit', ' ': ACTION })]
  expect(chordsFrom(blocks, 'Prompt').size).toBe(0)
})

test('keybindings that are no list bind nothing', () => {
  expect(chordsFrom({ [CHORD]: ACTION }, 'Prompt').size).toBe(0)
})
