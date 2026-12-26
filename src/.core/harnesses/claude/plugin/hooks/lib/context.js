// The instruction files Claude Code confirms it sent to the model: read from
// its own reports alone (prompt.context's answer, the attachments it sends),
// never from the disk or from the names a text gives. Pure: reports in, lists
// out.

const CLAUDE_MD = 'claudeMd'
const MEMORY_KIND = 'memory'
// What may follow a path where an attachment frames it ("Contents of <path>:").
const PATH_END = '(?=[\\s:)]|$)'

const textOf = (blocks, name) => (Array.isArray(blocks) ? blocks.find((block) => block?.name === name)?.text : undefined)

// The instruction files sent with a conversation's context: <answer> is what
// prompt.context resolved to, <asked> what it was given. The answer's own list
// when it has one; the given list while the claudeMd text is the one built on
// it; none when that block isn't sent, is empty, or was rewritten, as the
// files behind it are then unknown.
export function sentFiles(asked, answer) {
  const text = textOf(answer?.blocks, CLAUDE_MD)
  if (typeof text !== 'string' || !text) return []
  if (Array.isArray(answer.instructionFiles)) return answer.instructionFiles
  if (text !== textOf(asked?.blocks, CLAUDE_MD)) return []
  return Array.isArray(asked?.instructionFiles) ? asked.instructionFiles : []
}

// The groups before any file is confirmed.
export const NO_FILES = Object.freeze({ start: [], imports: [], memory: [] })

// The groups of the files sent, by how they were loaded, each a list of
// { path, parent? }: memory, imports (an @ import, with the file it came
// from), and the rest, at the session's start.
export function groupedByLoad(files) {
  const groups = { start: [], imports: [], memory: [] }
  for (const file of files) {
    if (typeof file?.path !== 'string' || !file.path) continue
    if (file.kind === MEMORY_KIND) {
      groups.memory.push({ path: file.path })
      continue
    }
    if (typeof file.parent === 'string' && file.parent) {
      groups.imports.push({ path: file.path, parent: file.parent })
      continue
    }
    groups.start.push({ path: file.path })
  }
  return groups
}

const escaped = (text) => text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')

// Whether an attachment's <text>, as sent, holds the file at <path>: the whole
// path, never one that merely ends or starts with it.
export function holds(text, path) {
  if (typeof text !== 'string' || typeof path !== 'string' || !path) return false
  return new RegExp('(^|\\s)' + escaped(path) + PATH_END).test(text)
}
