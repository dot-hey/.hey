// What /hey offers as it's typed: dotHey's commands, then the records the
// command takes. Pure: what's typed and what bash hey answered in, rows out.

const TYPED = /^\/hey\s+/
const LIMIT = 10
// What bash hey lists the records a command takes with, by its namespace and
// the argument its help names.
const SOURCES = {
  'decisions <decision>': ['frontmatter:show', 'Decisions', '--json'],
  'tasks <id>': ['tasks:list', '--limit', '0', '--json'],
}
const RECORD = /([^/]+?)--([^/]+)\.md$/

// What's being typed after /hey: { command, token }, command being empty while
// that's the word typed; null for any other text.
export function typedIn({ text, token, start }) {
  const opening = TYPED.exec(text)
  if (!opening || start < opening[0].length) return null
  return { command: text.slice(opening[0].length, start).trim().split(/\s+/)[0], token }
}

// The rows of <all> ({ text, description, also }) that match <token>, those
// that start with it first.
function matching(all, token) {
  const starts = all.filter((row) => row.text.startsWith(token))
  const holds = all.filter((row) => !starts.includes(row) && (row.text + ' ' + (row.also || '')).includes(token))
  return [...starts, ...holds].slice(0, LIMIT).map(({ text, description }) => ({ text, description }))
}

export const commandRows = (commands, token) => matching(commands.map(({ name, description }) => ({ text: name, description })), token)

// What lists the records <command> takes, from its <help>; null for none.
export const sourceOf = (command, help) => (help?.arguments || []).map((argument) => SOURCES[command.split(':')[0] + ' ' + argument.name]).find(Boolean) || null

// The rows of <answer>, the tasks or the frontmatter a source gives.
export function recordRows(answer, token) {
  const tasks = (answer.tasks || []).map(({ id, title }) => ({ text: String(id), also: title, description: title }))
  const files = (Array.isArray(answer) ? answer : []).map(({ file, frontmatter }) => {
    const [, id, slug] = RECORD.exec(file) || []
    return id ? { text: id, also: slug, description: frontmatter?.description || slug } : null
  })
  return matching([...tasks, ...files.filter(Boolean)], token)
}
