// The tips the panel's Project tab goes through, one at a time: dotHey's own,
// from .core/TIPS.md (one "- " line each), then those only this mod's
// commands make true.

export const MOD_TIPS = ['/hey runs a bash hey command without a turn.', '/hey-mode picks how much of the work shows.']
const ITEM = /^- (.+)$/

// The tips of TIPS.md's <text>, its list items in order.
export function tipsOf(text) {
  return String(text || '').split('\n').map((row) => ITEM.exec(row.trim())?.[1]).filter(Boolean)
}

// The tip of <tips> at <index>, wrapping either way, with its number:
// { number, text }.
export function tipAt(tips, index) {
  const at = ((index % tips.length) + tips.length) % tips.length
  return { number: at + 1, text: tips[at] }
}
