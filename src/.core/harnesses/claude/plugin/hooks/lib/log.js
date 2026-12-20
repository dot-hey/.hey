// The activity log's lines from every event the mod sees: one as an event
// starts, with its input, and one as it ends, with its result. Pure: events
// in, lines out; register.js sends them to bash hey. Two things aren't stored
// as they come: what's typed and not sent, which is left out, and the
// conversation each request repeats, stored as what's new (shrink).

const HARNESS = 'claude'
const DRAWING = 'ui.render'
// The command that stores the lines: the one event left out, as storing it
// would make another.
export const STORE = 'metrics:append'
// How much one run of it takes, and how many lines wait when none gets through.
const BATCH_LENGTH = 1000000
const WAITING_LIMIT = 20000
// A request, whose body holds the whole conversation; and how many
// conversations (the main one's, each subagent's) are followed at once.
const FETCH = 'http.fetch'
const FOLLOWED_LIMIT = 4
// The events that carry what's typed before it's sent.
const DRAFTS = new Set(['prompt.edit', 'prompt.change', 'prompt.autocomplete', 'prompt.read', 'prompt.fill', 'prompt.paint'])
export const isDraft = (event) => DRAFTS.has(event)

// A value as JSON, whatever it holds: what JSON has no form for is named.
export function encode(value) {
  const plain = (_, item) => (typeof item === 'function' || typeof item === 'symbol' ? '[' + typeof item + ']' : typeof item === 'bigint' ? String(item) : item)
  try {
    return JSON.stringify(value, plain) ?? 'null'
  } catch {
    return JSON.stringify('[unreadable: ' + Object.prototype.toString.call(value) + ']')
  }
}

export const isStoring = (input) => Array.isArray(input?.argv) && input.argv.includes(STORE)

const isHighSurrogate = (text, at) => (text.charCodeAt(at) & 0xfc00) === 0xd800

// How many characters <one> and <other> share from their start, and then from
// their end; never half of a character written in two.
function sharedBy(one, other) {
  const most = Math.min(one.length, other.length)
  let start = 0
  while (start < most && one.charCodeAt(start) === other.charCodeAt(start)) start += 1
  if (start > 0 && isHighSurrogate(one, start - 1)) start -= 1
  let end = 0
  while (end < most - start && one.charCodeAt(one.length - 1 - end) === other.charCodeAt(other.length - 1 - end)) end += 1
  if (end > 0 && one.length > end && isHighSurrogate(one, one.length - end - 1)) end -= 1
  return { start, end }
}

// A log that keeps what it's given until it's known whether it's on.
export function createLog() {
  let isOn = null
  let lines = []
  let lost = 0
  let sequence = 0
  // The latest drawing of each place, so the same one redrawn isn't kept again
  const drawings = new Map()
  // The last request of each conversation followed, newest first
  let followed = []

  // A request's <input> with its body as what's new since the request it
  // continues: { continues: its call, start, end, text }, the characters kept
  // from the start and the end of that one's body, and the text between them.
  // Claude Code moves its cache marks with every request, so the messages
  // already sent aren't equal, and text goes back together exactly. One that
  // continues none is stored whole.
  const shrink = (call, input) => {
    const body = input?.init?.body
    if (typeof body !== 'string' || !body) return input
    let best = null
    for (const one of followed) {
      if (body.length < one.body.length) continue
      const { start, end } = sharedBy(body, one.body)
      if (start + end >= one.body.length / 2 && start + end > (best ? best.start + best.end : 0)) best = { one, start, end }
    }
    followed = [{ call, body }, ...followed.filter((one) => one !== best?.one)].slice(0, FOLLOWED_LIMIT)
    if (!best) return input
    const { one, start, end } = best
    return { ...input, init: { ...input.init, body: { continues: one.call, start, end, text: body.slice(start, body.length - end) } } }
  }

  // <parts> are [name, JSON] pairs, so nothing is encoded twice
  const add = (event, call, phase, parts) => {
    if (lines.length >= WAITING_LIMIT) {
      lost += 1
      // The request the next ones would continue may be among the lost
      followed = []
      return
    }
    const head = { time: new Date().toISOString(), harness: HARNESS, event, call, phase }
    lines.push(encode(head).slice(0, -1) + parts.map(([name, json]) => ',"' + name + '":' + json).join('') + '}')
  }

  return {
    set(value) {
      isOn = value
      if (isOn) return
      lines = []
      lost = 0
      drawings.clear()
      followed = []
    },
    isWanted: () => isOn !== false,
    isReady: () => isOn === true && lines.length > 0,
    size: () => lines.length,
    // An event as it starts; returns what end needs.
    begin(event, input, origin) {
      sequence += 1
      const started = { event, call: sequence, input, origin }
      if (event !== DRAWING) add(event, sequence, 'started', [['origin', encode(origin)], ['input', encode(event === FETCH ? shrink(sequence, input) : input)]])
      return started
    },
    // The event as it ends, with its <outcome>, ['result' | 'error', value],
    // and the <pieces> it came in when it streamed.
    end({ event, call, input, origin }, [name, value], pieces) {
      const result = [name, encode(value)]
      if (event !== DRAWING) return add(event, call, 'ended', pieces ? [['pieces', encode(pieces)], result] : [result])
      const drawing = encode(input)
      const place = [input?.surface, input?.plugin, input?.component, input?.requestId].join(' ')
      if (drawings.get(place) === drawing + result[1]) return
      drawings.set(place, drawing + result[1])
      add(event, call, 'drawn', [['origin', encode(origin)], ['input', drawing], result])
    },
    // A fact of the mod's own.
    note(event, value) {
      add(event, 0, 'ended', [['result', encode(value)]])
    },
    // The next lines to store, oldest first.
    take() {
      if (lost > 0 && lines.length < WAITING_LIMIT) {
        const count = lost
        lost = 0
        add('hey.metrics.lines.lost', 0, 'ended', [['result', String(count)]])
      }
      let length = 0
      let count = 0
      while (count < lines.length && (count === 0 || length + lines[count].length < BATCH_LENGTH)) {
        length += lines[count].length
        count += 1
      }
      return lines.splice(0, count)
    },
    giveBack(batch) {
      lines = [...batch, ...lines]
    },
  }
}
