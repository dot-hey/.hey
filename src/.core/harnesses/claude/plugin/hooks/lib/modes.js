// How much of the work shows, set with /hey-mode. Pure data and functions.

export const OFF = 'off'
export const DEFAULT_MODE = 'verbose'
// Where what shows starts, unless it says otherwise.
export const FOCUSED = 'focused'

// From the least to the most shown; off leaves Claude Code as it comes.
const LEVELS = ['quiet', FOCUSED, 'verbose']
export const MODES = [...LEVELS, OFF]
// The modes a session was saved with before these, and what replaced them.
const RENAMED = { focus: FOCUSED, default: FOCUSED }

const MEANINGS = {
  quiet: 'only the current step, the answers and the results card',
  focused: 'the steps, with the results that matter',
  verbose: "the steps with all their details, and Claude's narration",
  off: "Claude Code as it comes, without dotHey's output",
}

// Whether what shows from mode <from> on shows in <mode>. A name nobody knows,
// as in a plugin made for older modes, is as focused.
export function showsIn(mode, from = FOCUSED) {
  return mode !== OFF && LEVELS.indexOf(mode) >= LEVELS.indexOf(LEVELS.includes(from) ? from : FOCUSED)
}

// The mode a session <saved>, by today's names; null when it's none.
export function savedMode(saved) {
  const mode = Object.hasOwn(RENAMED, saved ?? '') ? RENAMED[saved] : saved
  return MODES.includes(mode) ? mode : null
}

// The mode <wanted> names, as { mode, text }: the current one when it names
// none or one that doesn't exist, with what to tell the person.
export function choose(current, wanted) {
  if (MODES.includes(wanted)) return { mode: wanted, text: 'Mode ' + wanted + ': ' + MEANINGS[wanted] + '.' }
  const list = MODES.map((mode) => '- ' + mode + ': ' + MEANINGS[mode]).join('\n')
  const opening = wanted ? 'There\'s no mode "' + wanted + '". The mode is still ' + current + '.' : 'The mode is ' + current + '.'
  return { mode: current, text: opening + '\n\n' + list }
}
