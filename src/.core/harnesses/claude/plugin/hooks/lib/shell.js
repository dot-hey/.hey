// The commands a shell call holds, told apart as the shell would: what's in
// quotes, in a heredoc or after a # is text, never a command. Only to tell
// what to show: no guard decides on it (guarantees/calls/read.awk does).
// Pure, and one pass over the text.

const ENDS = ';&|\n()'
const QUOTES = '\'"`'
// What only leads to a command: a word of the shell's, an assignment, or a
// program that runs the one after it, with its options.
const LEAD = /^(?:(?:if|then|elif|else|while|until|do|time|sudo|command|exec|nohup|env|nice|[!{])(?:\s+-\S+)*|timeout(?:\s+-\S+)*\s+[\d.]+[smhd]?|[A-Za-z_]\w*=(?:"[^"]*"|'[^']*'|[^\s"'])*)(?:\s+|$)/
// What heads or closes a compound command, and runs nothing.
const WORD = /^(?:for|case|select|function)\s|^(?:fi|done|esac|else|then|do|\})$/

// Each command of <text> as { text, pipeline, next, isNegated }: the commands
// joined by pipes share their pipeline's number, next is the sign that ends it
// (empty at the text's end), and isNegated says a ! turns its status around.
export function commandsOf(text) {
  const source = String(text ?? '')
  const commands = []
  const heredocs = []
  let pipeline = 0
  let current = ''
  let isPiped = false
  const end = (next) => {
    let command = current.trim()
    let isNegated = false
    current = ''
    for (let found = LEAD.exec(command); found; found = LEAD.exec(command)) {
      isNegated = isNegated || found[0].startsWith('!')
      command = command.slice(found[0].length)
    }
    if (!command || WORD.test(command)) {
      // What follows a closed group is what follows its last command
      if (!command && commands.length && commands.at(-1).next === ')' && next) commands.at(-1).next = next
      return
    }
    if (commands.length && !isPiped) pipeline += 1
    commands.push({ text: command, pipeline, next, isNegated })
    isPiped = false
  }
  for (let at = 0; at < source.length; at += 1) {
    const sign = source[at]
    if (sign === '\\') {
      // An escaped line end is as if it weren't there
      current += source[at + 1] === '\n' ? '' : source.slice(at, at + 2)
      at += 1
    } else if (QUOTES.includes(sign)) {
      const close = closingOf(source, at, sign)
      current += source.slice(at, close + 1)
      at = close
    } else if (sign === '#' && /(^|\s)$/.test(current.slice(-1))) {
      at = lineEnd(source, at) - 1
    } else if (sign === '<' && source.startsWith('<<', at) && source[at + 2] !== '<') {
      const found = /^<<(-?)\s*(?:'([^'\n]*)'|"([^"\n]*)"|\\?([^\s;&|()<>'"]+))/.exec(source.slice(at, at + 200))
      if (!found) continue
      heredocs.push({ hasTabs: found[1] === '-', name: found[2] ?? found[3] ?? found[4] })
      at += found[0].length - 1
    } else if ('<>'.includes(sign) && source[at + 1] === '&') {
      current += source.slice(at, at + 2)
      at += 1
    } else if (sign === '&' && source[at + 1] === '>') {
      current += '&>'
      at += 1
    } else if (ENDS.includes(sign)) {
      const isPipe = sign === '|' && source[at + 1] !== '|'
      const before = commands.length
      const isDouble = '&|'.includes(sign) && source[at + 1] === sign
      end(isDouble ? sign + sign : sign)
      if (isDouble) at += 1
      if (isPipe) isPiped = isPiped || commands.length > before
      else isPiped = false
      if (sign === '\n' && heredocs.length) at = pastHeredocs(source, at + 1, heredocs) - 1
    } else current += sign
  }
  end('')
  return commands
}

// Whether a call's exit status is surely its command's at <at>: the last one,
// waited for, with none before it that could have ended the call in its place.
export function ownsStatus(commands, at, hasFailed) {
  const { next, isNegated } = commands[at]
  if (at !== commands.length - 1 || isNegated || !['', ';', '\n', ')'].includes(next)) return false
  const before = commands.slice(0, at).map((one) => one.next)
  return before.every((sign) => [';', '\n', '|', ...(hasFailed ? [] : ['&&'])].includes(sign)) && before.at(-1) !== '|'
}

// Where the quote opened at <start> closes; the text's end when it doesn't.
function closingOf(source, start, quote) {
  for (let at = start + 1; at < source.length; at += 1) {
    if (source[at] === '\\' && quote !== "'") at += 1
    else if (source[at] === quote) return at
  }
  return source.length
}

function lineEnd(source, at) {
  const found = source.indexOf('\n', at)
  return found < 0 ? source.length : found
}

// Past the bodies of <heredocs>, in turn, the first starting at <at>.
function pastHeredocs(source, at, heredocs) {
  while (heredocs.length && at < source.length) {
    const { hasTabs, name } = heredocs.shift()
    let isOver = false
    while (!isOver && at < source.length) {
      const stop = lineEnd(source, at)
      const line = source.slice(at, stop)
      isOver = (hasTabs ? line.replace(/^\t+/, '') : line) === name
      at = stop + 1
    }
  }
  heredocs.length = 0
  return at
}

// The words of <text> as a shell would split them, quotes and backslashes
// read and taken away, and nothing expanded: { words, isOpen }, isOpen when a
// quote or a backslash at the end is left open. Only to pass words on as
// arguments: no shell ever reads them.
export function argumentsOf(text) {
  const source = String(text ?? '')
  const words = []
  let word = null
  let quote = ''
  for (let at = 0; at < source.length; at += 1) {
    const sign = source[at]
    if (quote === "'") {
      if (sign === "'") quote = ''
      else word += sign
    } else if (quote === '"') {
      if (sign === '"') quote = ''
      else if (sign === '\\' && '"\\$`'.includes(source[at + 1] ?? '')) word += source[(at += 1)]
      else word += sign
    } else if (sign === "'" || sign === '"') {
      quote = sign
      word ??= ''
    } else if (sign === '\\') {
      if (at + 1 >= source.length) return { words, isOpen: true }
      word = (word ?? '') + source[(at += 1)]
    } else if (/\s/.test(sign)) {
      if (word !== null) words.push(word)
      word = null
    } else word = (word ?? '') + sign
  }
  if (quote) return { words, isOpen: true }
  if (word !== null) words.push(word)
  return { words, isOpen: false }
}
