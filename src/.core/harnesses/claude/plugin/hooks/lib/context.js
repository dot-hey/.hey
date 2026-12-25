// What dotHey's session context, as it actually reached Claude, names: read
// from its text alone, never from the files on disk. Its sections are
// SESSION.md's, matched by how their headings start. Pure: text in, lists out.

const RULES = "## The project's rules"
const INDEX = '## Context files'
const PREFERENCES = "## The user's preferences"
// An index line of the context: "- <path>: <description>", or the path alone.
const ENTRY = /^- (\S+\.md)(?::|$)/

// The files the context's <text> names, by section: { rules, index }, each a
// list of paths as it gives them, and whether the user's preferences came in
// it, in full. Empty lists for a text that holds none.
export function namedIn(text) {
  const named = { rules: [], index: [], hasPreferences: false }
  let section = null
  for (const row of String(text || '').split('\n')) {
    if (row.startsWith('## ')) {
      section = row.startsWith(RULES) ? 'rules' : row.startsWith(INDEX) ? 'index' : null
      if (row.startsWith(PREFERENCES)) named.hasPreferences = true
      continue
    }
    const path = section ? ENTRY.exec(row.trim())?.[1] : null
    if (path) named[section].push(path)
  }
  return named
}
