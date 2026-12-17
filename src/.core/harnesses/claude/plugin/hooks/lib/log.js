// The activity log's lines from every event the mod sees: one as an event
// starts, with its input, and one as it ends, with its result. Pure: events
// in, lines out; register.js sends them to bash hey.

const HARNESS = 'claude'
const DRAWING = 'ui.render'
// The command that stores the lines: the one event left out, as storing it
// would make another.
export const STORE = 'metrics:append'
// How much one run of it takes, and how many lines wait when none gets through.
const BATCH_LENGTH = 1000000
const WAITING_LIMIT = 20000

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

// A log that keeps what it's given until it's known whether it's on.
export function createLog() {
  let isOn = null
  let lines = []
  let lost = 0
  let sequence = 0
  // The latest drawing of each place, so the same one redrawn isn't kept again
  const drawings = new Map()

  // <parts> are [name, JSON] pairs, so nothing is encoded twice
  const add = (event, call, phase, parts) => {
    if (lines.length >= WAITING_LIMIT) {
      lost += 1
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
    },
    isWanted: () => isOn !== false,
    isReady: () => isOn === true && lines.length > 0,
    size: () => lines.length,
    // An event as it starts; returns what end needs.
    begin(event, input, origin) {
      sequence += 1
      const started = { event, call: sequence, input, origin }
      if (event !== DRAWING) add(event, sequence, 'started', [['origin', encode(origin)], ['input', encode(input)]])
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
