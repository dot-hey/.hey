// What the session spends, from what Claude Code measures: its cost, context,
// limits and prompt cache as they stand, and the time, cost and tokens of the
// turn and of each stage. What isn't measured stays null, never zero. Pure:
// measures in, numbers out.

import { amount, cost, duration } from './format.js'

const MINUTE = 60000
// How long before the prompt cache expires it's told, by how long it lasts.
const CACHE_NOTICE = { '1h': 5 * MINUTE, '5m': MINUTE }
const LIMITS = { five_hour: '5-hour limit', seven_day: '7-day limit', spend_limit: 'Spend limit' }

const blank = () => ({ ms: 0, usd: null, tokens: { read: 0, written: 0, new: 0, output: 0 } })
const sumOf = (tokens) => Object.values(tokens).reduce((sum, count) => sum + count, 0)
const isEmpty = (spent) => !spent.ms && !spent.usd && !sumOf(spent.tokens)

function add(total, { ms = 0, usd = null, tokens = {} }) {
  total.ms += ms
  if (usd !== null) total.usd = (total.usd ?? 0) + usd
  for (const kind of Object.keys(total.tokens)) total.tokens[kind] += tokens[kind] || 0
  return total
}

// Adds up what the session spends. Each number goes to <stage>, the one in
// progress, or to none when it's empty.
export function createMeter() {
  let latest = {}
  let usd = null
  let turn = blank()
  const session = blank()
  let stages = new Map()
  // What was spent since the last flush, and since when time counts (null
  // while Claude doesn't work)
  let open = blank()
  let since = null

  const spend = (stage, spent) => {
    add(turn, spent)
    add(open, spent)
    if (stage) stages.set(stage, add(stages.get(stage) || blank(), spent))
  }

  return {
    latest: () => latest,
    // What Claude Code measured: the first cost is where counting starts, as a
    // resumed session already had one.
    measure({ context, rateLimits, cost: total, promptCache }, stage) {
      latest = { context, rateLimits, cost: total, promptCache }
      if (typeof total?.usd !== 'number') return
      if (usd !== null) spend(stage, { usd: Math.max(0, total.usd - usd) })
      usd = total.usd
    },
    request(usage, stage) {
      if (!usage) return
      const tokens = { read: usage.cache_read_input_tokens, written: usage.cache_creation_input_tokens, new: usage.input_tokens, output: usage.output_tokens }
      add(session, { tokens })
      spend(stage, { tokens })
    },
    // Every token the session's requests counted, whatever the stage.
    tokens: () => session.tokens,
    startTurn(now) {
      turn = blank()
      since = now
    },
    // The time up to <now> goes to <stage>.
    tick(now, stage) {
      if (since === null) return
      spend(stage, { ms: Math.max(0, now - since) })
      since = now
    },
    // The turn's cost; time stops counting.
    endTurn() {
      since = null
      return turn.usd
    },
    // What was spent since the last time this was asked, null when nothing.
    flush() {
      const spent = open
      open = blank()
      return isEmpty(spent) ? null : spent
    },
    // Another piece of work begins: its stages count from nothing.
    startOver() {
      stages = new Map()
    },
    stages: () => stages,
    total: () => [...stages.values()].reduce(add, blank()),
  }
}

// <spent> in words: "2 min · 0.50 USD · 1,200 tokens", what's unknown left out.
export function spentText({ ms, usd, tokens }) {
  const count = sumOf(tokens)
  return [duration(ms), usd === null ? '' : cost(usd), count ? amount(count) + ' tokens' : ''].filter(Boolean).join(' · ')
}

// When the prompt cache needs looking at again, in milliseconds from <now>,
// and whether it's about to expire: { isDue, wait }; null with no warm cache.
export function cacheDue(cache, now) {
  const left = cache?.isWarm && typeof cache.expiresAt === 'number' ? cache.expiresAt - now : 0
  if (left <= 0) return null
  const notice = CACHE_NOTICE[cache.ttl] ?? MINUTE
  return left > notice ? { isDue: false, wait: left - notice } : { isDue: true, wait: left }
}

export function cacheText(cache, now) {
  const tokens = cache.recacheTokens ? ': ' + amount(cache.recacheTokens) + ' tokens would be sent again at full price' : ''
  return 'The prompt cache expires in ' + duration(Math.max(0, cache.expiresAt - now)) + tokens
}

// How many measures the forecasts keep, and the percent from which a meter
// says what to do.
const HISTORY = 20
export const THRESHOLD = 80
const FULL = 100
const HOUR = 60 * MINUTE

// The session's measures over time, for the Usage tab's rates and forecasts
// (f011): each { at, usd, context, limits } as measured.
export function createHistory() {
  let samples = []
  return {
    add({ context, rateLimits = [], cost: total }, at) {
      const limits = Object.fromEntries(rateLimits.filter((limit) => typeof limit.percentUsed === 'number').map((limit) => [limit.kind, limit]))
      samples = [...samples, { at, usd: typeof total?.usd === 'number' ? total.usd : null, context: typeof context?.percent === 'number' ? context.percent : null, limits }].slice(-HISTORY)
    },
    samples: () => samples,
  }
}

// The first and last of <samples> that know <read>'s value, with the value.
function span(samples, read) {
  const known = samples.filter((sample) => read(sample) !== null && read(sample) !== undefined)
  if (known.length < 2) return null
  const first = known[0]
  const last = known.at(-1)
  const hours = (last.at - first.at) / HOUR
  return hours > 0 ? { first: read(first), last: read(last), hours, at: last.at } : null
}

// When a percent rising as it did from <first> to <last> reaches full, in ms
// from the last sample; null when it doesn't rise.
function untilFull({ first, last, hours }) {
  const perHour = (last - first) / hours
  return perHour > 0 ? ((FULL - last) / perHour) * HOUR : null
}

// The rates and forecasts <samples> allow, at <now>: the spend per hour, when
// the context and each limit run out at this pace (a limit only when that's
// before its reset). What can't be told is left out.
export function forecasts(samples, now) {
  const spend = span(samples, (sample) => sample.usd)
  const result = { perHour: spend ? Math.max(0, spend.last - spend.first) / spend.hours : null, context: null, limits: [] }
  const context = span(samples, (sample) => sample.context)
  if (context) result.context = untilFull(context)
  const kinds = new Set(samples.flatMap((sample) => Object.keys(sample.limits)))
  for (const kind of kinds) {
    const limit = span(samples, (sample) => sample.limits[kind]?.percentUsed ?? null)
    const left = limit ? untilFull(limit) : null
    if (left === null) continue
    const resetsAt = Date.parse(samples.at(-1).limits[kind]?.resetsAt)
    if (Number.isFinite(resetsAt) && limit.at + left >= resetsAt) continue
    result.limits.push({ kind, label: limitLabel(kind), left: Math.max(0, left - (now - limit.at)) })
  }
  return result
}

// The share of the input read from the cache, in whole percent; null with no
// input counted.
export function cacheShare({ read = 0, written = 0, new: fresh = 0 } = {}) {
  const input = read + written + fresh
  return input > 0 ? Math.round((read / input) * FULL) : null
}

export const limitLabel = (kind) => LIMITS[kind] || kind
