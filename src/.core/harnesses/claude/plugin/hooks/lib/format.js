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

// <text> with only its first letter in uppercase.
export function sentence(text) {
  const lower = String(text ?? '').toLowerCase()
  return lower.charAt(0).toUpperCase() + lower.slice(1)
}
