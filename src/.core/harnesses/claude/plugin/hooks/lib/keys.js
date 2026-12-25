// The chords the mod answers, from hey.json's "keybindings" (f011): blocks
// laid out as Claude Code's keybindings.json lays its "bindings", each
// { context, bindings: { <chord>: <action> | null } }. Pure: settings in,
// chords out.

// The contexts the mod hears keys in: Global everywhere it can, Chat at the
// prompt alone.
const CONTEXTS = { Global: ['Prompt', 'Pane', 'AbovePrompt'], Chat: ['Prompt'] }
// The actions the mod can run on a chord.
export const ACTIONS = ['command:hey-status']

// The chords bound in <component> (Prompt, Pane or AbovePrompt): a Map of
// each chord, as Claude Code spells a key (`ctrl+x s`), to its action. A later
// block wins over an earlier one, and null takes a chord away; what isn't a
// block, a context the mod hears, a chord or an action it runs is left out.
export function chordsFrom(blocks, component) {
  const chords = new Map()
  if (!Array.isArray(blocks)) return chords
  for (const block of blocks) {
    if (!CONTEXTS[block?.context]?.includes(component)) continue
    if (!block.bindings || typeof block.bindings !== 'object') continue
    for (const [chord, action] of Object.entries(block.bindings)) {
      const key = chord.trim().toLowerCase()
      if (!key) continue
      if (action === null) chords.delete(key)
      else if (ACTIONS.includes(action)) chords.set(key, action)
    }
  }
  return chords
}
