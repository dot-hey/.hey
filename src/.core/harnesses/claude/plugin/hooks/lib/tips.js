// The tips the panel's Project tab goes through, one at a time, to learn
// dotHey by. Short: each fits a line or two of the narrowest panel.

export const TIPS = [
  '/hey runs a bash hey command without a turn.',
  '/hey-mode picks how much of the work shows.',
  'Add --x to a message to discuss it in an xray.',
  'Add --s to a message for the shortest reply.',
  'bash hey decisions:impact <d> lists what a decision touches.',
  'bash hey frontmatter:show Features surveys the features cheaply.',
  'Describe a feature to have it specified, planned, tested and built.',
  'Correct the agent once: hey-learn keeps it for every session.',
  'bash hey tasks:create tracks work for later.',
  'bash hey upgrade:check says whether a newer dotHey is out.',
]

// The tip at <index>, wrapping either way, with its number: { number, text }.
export function tipAt(index) {
  const at = ((index % TIPS.length) + TIPS.length) % TIPS.length
  return { number: at + 1, text: TIPS[at] }
}
