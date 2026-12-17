// How much of the work shows, set with /hey-mode. Pure data and functions.

export const OFF = 'off'
export const DEFAULT_MODE = 'default'

// From the least to the most shown; off leaves Claude Code as it comes.
const LEVELS = ['focus', 'default', 'verbose']
export const MODES = [...LEVELS, OFF]

const MEANINGS = {
  focus: 'only the key steps',
  default: 'the steps, with their key details',
  verbose: 'everything dotHey knows about each step',
  off: "Claude Code as it comes, without dotHey's output",
}

// Whether what shows from mode <from> on shows in <mode>.
export function showsIn(mode, from = LEVELS[0]) {
  return mode !== OFF && LEVELS.indexOf(mode) >= LEVELS.indexOf(from)
}

// The mode <wanted> names, as { mode, text }: the current one when it names
// none or one that doesn't exist, with what to tell the person.
export function choose(current, wanted) {
  if (MODES.includes(wanted)) return { mode: wanted, text: 'Mode ' + wanted + ': ' + MEANINGS[wanted] + '.' }
  const list = MODES.map((mode) => '- ' + mode + ': ' + MEANINGS[mode]).join('\n')
  const opening = wanted ? 'There\'s no mode "' + wanted + '". The mode is still ' + current + '.' : 'The mode is ' + current + '.'
  return { mode: current, text: opening + '\n\n' + list }
}
