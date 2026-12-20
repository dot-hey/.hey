// The files a turn changed and how many lines, from what Claude Code reports of
// each call: the patch of a file tool, or the files a shell call changed. Pure:
// results in, numbers out.

// The lines a patch adds and removes.
function linesOf(hunks) {
  const lines = hunks.flatMap((hunk) => hunk.lines || [])
  return { added: lines.filter((line) => line.startsWith('+')).length, removed: lines.filter((line) => line.startsWith('-')).length }
}

// The changes in a call's <result>, each { file, lines: { added, removed } },
// lines being null where they weren't counted.
function changesIn(result) {
  const diff = result?.bashEditDiff
  if (Array.isArray(diff?.changedFiles)) return diff.changedFiles.map((file, index) => ({ file, lines: diff.changedLines?.[index] ?? null }))
  if (typeof result?.filePath !== 'string' || !Array.isArray(result.structuredPatch)) return []
  // A new file comes with its content, and no patch
  if (result.type === 'create' && !result.structuredPatch.length) return [{ file: result.filePath, lines: { added: countLines(result.content), removed: 0 } }]
  return result.structuredPatch.length ? [{ file: result.filePath, lines: linesOf(result.structuredPatch) }] : []
}

function countLines(content) {
  const text = String(content ?? '')
  return text ? text.replace(/\n$/, '').split('\n').length : 0
}

// <files> (a Map of a file to its lines) with those of a call's <result> too.
export function withChanges(files, result) {
  const all = new Map(files)
  for (const { file, lines } of changesIn(result)) {
    const before = all.get(file)
    all.set(file, before && lines ? { added: before.added + lines.added, removed: before.removed + lines.removed } : before || lines)
  }
  return all
}

// "2 files · +13 −5"; only the files when no line was counted.
export function changesText(files) {
  const counted = [...files.values()].filter(Boolean)
  const sum = (kind) => counted.reduce((total, lines) => total + lines[kind], 0)
  return files.size + (files.size === 1 ? ' file' : ' files') + (counted.length ? ' · +' + sum('added') + ' −' + sum('removed') : '')
}
