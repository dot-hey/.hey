// Text helpers for dotHey's interface. Pure functions.

// A tool result's text, whatever shape the tool gives it.
export function outputText(output) {
  if (typeof output === 'string') return output
  if (!output || typeof output !== 'object') return ''
  if (typeof output.stdout === 'string') return output.stdout + (output.stderr ? '\n' + output.stderr : '')
  if (Array.isArray(output.content)) return output.content.map((part) => (typeof part === 'string' ? part : part?.text || '')).join('\n')
  return ''
}

// <path> from the project root, for display.
export function shortPath(path, root) {
  return root && path && path.startsWith(root + '/') ? path.slice(root.length + 1) : path || ''
}

// The first line of a command's output that says something.
export function firstLine(text) {
  return (text || '').split('\n').map((line) => line.replace(/\u001b\[[0-9;]*m/g, '').trim()).find((line) => line && !/^[{[]/.test(line)) || ''
}

// <text> on one line, cut to <max> characters.
export function clip(text, max) {
  const flat = String(text ?? '').replace(/\s+/g, ' ').trim()
  return flat.length > max ? flat.slice(0, max - 1) + '…' : flat
}
