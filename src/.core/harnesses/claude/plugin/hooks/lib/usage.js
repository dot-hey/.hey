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
      spend(stage, { tokens: { read: usage.cache_read_input_tokens, written: usage.cache_creation_input_tokens, new: usage.input_tokens, output: usage.output_tokens } })
    },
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

// The session's measures as [label, value] lines, those Claude Code gives.
export function measureLines({ context, rateLimits = [], cost: total }, now) {
  const lines = []
  if (typeof total?.usd === 'number') lines.push(['Cost', cost(total.usd)])
  if (typeof context?.percent === 'number') lines.push(['Context', context.percent + '% full'])
  for (const { kind, percentUsed, resetsAt } of rateLimits) {
    const left = Date.parse(resetsAt) - now
    lines.push([LIMITS[kind] || kind, percentUsed + '% used' + (left > 0 ? ' · resets in ' + duration(left, { isLong: true }) : '')])
  }
  return lines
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
