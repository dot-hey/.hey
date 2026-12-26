// The tips the panel's dotHey tab goes through, one at a time: dotHey's own,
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

// FNV-1a's offset basis and prime, for a 32-bit hash of a text.
const HASH_START = 0x811c9dc5
const HASH_PRIME = 0x01000193

// Where a session starts among <count> tips: picked from its <seed> (the
// session's id, a random UUID), so each session starts at a tip of its own,
// and the same session at the same one again after a reload.
export function firstTip(seed, count) {
  if (!(count > 0)) return 0
  let hash = HASH_START
  for (const character of String(seed || '')) {
    hash ^= character.codePointAt(0)
    hash = Math.imul(hash, HASH_PRIME) >>> 0
  }
  return hash % count
}
