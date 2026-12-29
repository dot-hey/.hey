// Text helpers for dotHey's interface. Pure functions.

const ANSI = /\u001b\[[0-9;]*m/g
// What a command's output opens with but says nothing: JSON, rules, exit codes.
const SILENT = /^[{[]|^(?:Error: )?Exit code \d+$/
const LEADING_ICON = /^[✓✗!→•]\s+/

// A tool result's text, whatever shape the tool gives it.
export function outputText(output) {
  if (typeof output === 'string') return output
  if (!output || typeof output !== 'object') return ''
  if (typeof output.stdout === 'string') return output.stdout + (output.stderr ? '\n' + output.stderr : '')
  if (Array.isArray(output.content)) return output.content.map((part) => (typeof part === 'string' ? part : part?.text || '')).join('\n')
  return ''
}

// The first line of a command's output that says something, without its icon.
export function firstLine(text) {
  const lines = (text || '').split('\n').map((line) => line.replace(ANSI, '').trim())
  return (lines.find((line) => /[\p{L}\p{N}]/u.test(line) && !SILENT.test(line)) || '').replace(LEADING_ICON, '')
}

// <text> on one line, cut to <max> characters.
export function clip(text, max) {
  const flat = String(text ?? '').replace(/\s+/g, ' ').trim()
  return flat.length > max ? flat.slice(0, max - 1) + '…' : flat
}

// A number with its thousands apart: 108,882.
export function amount(value) {
  return String(Math.round(value)).replace(/\B(?=(\d{3})+$)/g, ',')
}

export function cost(usd) {
  return (usd > 0 && usd < 0.01 ? '<0.01' : usd.toFixed(2)) + ' USD'
}

// <ms> in its two largest units: "1 min 52 s", "2 h 10 min"; with <isLong>,
// days too and no seconds.
export function duration(ms, { isLong = false } = {}) {
  if (ms < 1000) return '<1 s'
  const seconds = Math.round(ms / 1000)
  const units = [['d', 86400], ['h', 3600], ['min', 60], ['s', 1]].filter(([unit]) => (isLong ? unit !== 's' : unit !== 'd'))
  const parts = []
  let left = seconds
  for (const [unit, size] of units) {
    const count = Math.floor(left / size)
    left -= count * size
    if (count || parts.length) parts.push([count, unit])
  }
  return parts.slice(0, 2).filter(([count]) => count).map(([count, unit]) => count + ' ' + unit).join(' ') || '<1 min'
}

// A name of code in words: "createPull_request-now" is "create Pull request now".
export function wordsOf(name) {
  return String(name ?? '').replace(/([a-z\d])([A-Z])/g, '$1 $2').replace(/[\s_-]+/g, ' ').trim()
}

// <text> with only its first letter in uppercase.
export function sentence(text) {
  const lower = String(text ?? '').toLowerCase()
  return lower.charAt(0).toUpperCase() + lower.slice(1)
}
