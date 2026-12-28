// Tells the commands that run tests: the project's own (tests.commands), and
// the known ones each events.json lists under runners: commands, through (what
// runs another command) and scripts (file names). In a list, * stands for any
// part of a word. A run is the full suite when nothing narrows it (no
// argument but where its output goes) or when it has an argument listed under
// fullSuite. It goes word by word, each word once for each thing listed,
// so no command takes long to tell. Pure.

import { commandsOf } from './shell.js'

// Options may come between a command's words. The ones that say where, or on
// what, have a value of their own (make -C api test).
const OPTION = /^[-+]./
const WITH_VALUE = /^(?:-[CFefpuw]|--(?:filter|prefix|workspace|dir|directory|cwd|cd|project|package|file|manifest-path|user|env|profile))$/
const SHELL = /^(?:\S*\/)?(?:ba|z|da|k)?sh$/
// A command may run through a few others (docker compose exec app npx jest).
const MOST_THROUGH = 3
// What runs tests is said at a command's start, in words of some length.
const MOST_WORDS = 40
const LONGEST_WORD = 300
// The commands whose answer is remembered, as each is asked about many times.
const MOST_KNOWN = 500
// Where a run's output goes, which narrows nothing: > file, 2>&1, &> file.
const REDIRECTION = /(?:^|\s)\d*(?:&>>?|>>?&?|<)\s*(?:&?\d+|\S+)?/g
const FULL_SUITE = 'full suite'

const texts = (list) => (Array.isArray(list) ? list.filter((one) => typeof one === 'string' && one.trim()) : [])
const wordsOf = (text) => (text.match(/[^\s<>&]+|[<>&]+/g) || []).slice(0, MOST_WORDS)
const glob = (text, before = '', after = '') => new RegExp('^' + before + text.replace(/[.+?^${}()|[\]\\]/g, '\\$&').replace(/\*/g, '.*') + after + '$')

// A listed command as one pattern for each word, its program wherever it is.
const patternsOf = (command) => command.trim().split(/\s+/).map((word, index) => (index ? glob(word) : glob(word, '(?:.*/)?', '(?:\\.(?:exe|cmd|bat|ps1))?')))

// The places in <words> a word may be at, from any of <places> on, past the
// options there.
function pastOptions(words, places) {
  const reached = new Set(places)
  for (const at of reached) {
    if (!OPTION.test(words[at] || '')) continue
    reached.add(at + 1)
    if (WITH_VALUE.test(words[at])) reached.add(at + 2)
  }
  return reached
}

// The places after <patterns>, met one by one from any of <places> on.
function after(words, places, patterns) {
  let reached = places
  for (const [index, pattern] of patterns.entries()) {
    const from = index ? pastOptions(words, reached) : reached
    reached = new Set([...from].filter((at) => at < words.length && pattern.test(words[at])).map((at) => at + 1))
    if (!reached.size) break
  }
  return reached
}

// What tells test runs, from each source's <runners> and the project's <own>
// commands: a function of a command's text, giving { runner, args }, or null.
export function testRunners(runners, own) {
  const all = (key) => runners.flatMap((one) => texts(one?.[key]))
  const commands = all('commands').map(patternsOf)
  const through = all('through').map(patternsOf)
  const scripts = all('scripts').map((name) => glob(name, '(?:.*/)?'))
  const fullSuite = new Set(all('fullSuite'))
  // A run's scope from its <args>: the full suite, or nothing to say
  const suiteOf = (args) => {
    const narrowing = args.replace(REDIRECTION, ' ').trim()
    if (!narrowing || narrowing.split(/\s+/).some((word) => fullSuite.has(word))) return FULL_SUITE
    return undefined
  }
  // One of the project's, word for word: what leads to it (cd api &&, CI=1) is
  // left out, as it is from the commands it's compared with
  const ours = texts(own).map((command) => wordsOf(commandsOf(command).at(-1)?.text || '')).filter((words) => words.length)

  // The place after a script that runs tests at one of <places>: by its path,
  // or by the shell that runs it, as test alone is the shell's own command
  const afterScript = (words, places) => {
    for (const at of places) {
      if (words[at]?.includes('/') && scripts.some((one) => one.test(words[at]))) return at + 1
      if (!SHELL.test(words[at] || '')) continue
      for (const next of pastOptions(words, [at + 1])) if (scripts.some((one) => one.test(words[next] || ''))) return next + 1
    }
    return 0
  }

  const tell = (text) => {
    const words = wordsOf(text).map((word) => word.slice(0, LONGEST_WORD))
    const found = (end) => {
      const runner = words.slice(0, end).join(' ')
      const args = text.split(/\s+/).join(' ').slice(runner.length)
      const suite = suiteOf(args)
      return suite ? { runner, args, suite } : { runner, args }
    }
    const mine = ours.find((one) => one.every((word, index) => word === words[index]))
    if (mine) return found(mine.length)
    let places = new Set([0])
    for (let depth = 0; depth <= MOST_THROUGH && places.size; depth += 1) {
      for (const patterns of commands) {
        const [end] = after(words, places, patterns)
        if (end) return found(end)
      }
      const end = afterScript(words, places)
      if (end) return found(end)
      places = pastOptions(words, through.flatMap((patterns) => [...after(words, places, patterns)]))
    }
    return null
  }

  const known = new Map()
  return (text) => {
    if (known.has(text)) return known.get(text)
    if (known.size >= MOST_KNOWN) known.clear()
    const told = tell(text)
    known.set(text, told)
    return told
  }
}
