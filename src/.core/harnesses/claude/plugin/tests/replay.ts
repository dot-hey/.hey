// Plays a recording (tools/recording.mjs) on the mod: its events in order and
// in time, each call waiting for its result as it did, and every drawing kept.
// faults() then says what no one should see in them.
import { envelope, site, start } from './session.ts'

// How long a reply or a row may stay blank before it shows, in milliseconds.
const BLANK_MS = 300
const SPINNER = /[⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏]/g

type Drawing = { at: number; id: string; kind: 'reply' | 'calls'; calls?: string[]; titles: string[]; text: string; rows: number }

// What the emits of a recorded <command> printed: the recording keeps no
// output, and bash hey events:emit always prints its event's envelope.
const EMIT = /(?:^|[\n;&|])\s*bash hey events:emit (hey(?:\.[a-z][a-z0-9-]*)+)([^\n;&|]*)/g
const emitted = (command) => [...String(command ?? '').matchAll(EMIT)].map((found) => JSON.stringify(envelope(found[1], found[2])) + '\n').join('')

// A promise, and what settles it.
const pending = () => {
  let settle = (_: unknown) => {}
  const promise = new Promise((resolve) => { settle = resolve })
  return { promise, settle }
}

// The stubs a replay needs beside the session's: register them before start.
export function replayStubs(on) {
  const calls = new Map<string, { input: any; result?: any; isRunning: boolean; ended: ReturnType<typeof pending> }>()
  let pieces: any[] = []
  let wake = pending()
  on('turn.step', async function* ($, e) {
    while (true) {
      while (pieces.length) {
        const piece = pieces.shift()
        yield piece
        if (piece.kind === 'stop') return { turnId: e.turnId, index: e.index, answer: '', toolUses: [], stopReason: piece.stopReason, usage: null }
      }
      await wake.promise
    }
  })
  return {
    calls,
    tool: async (e) => calls.get(e.tool_use_id)?.ended.promise,
    push(piece) {
      pieces.push(piece)
      wake.settle(null)
      wake = pending()
    },
  }
}

const textsOf = (node): string[] => (typeof node === 'string' ? [node] : [...(node?.props?.text ? [node.props.text] : []), ...(node?.children || []).flatMap(textsOf)])
const titlesOf = (node): string[] => (typeof node === 'object' && node ? [...(node.type === 'Text' && node.props?.weight === 'semibold' ? textsOf(node) : []), ...(node.children || []).flatMap(titlesOf)] : [])
const isEmpty = (node) => node?.props?.height === 0

export async function play($, clock, stubs, recording): Promise<Drawing[]> {
  const drawings: Drawing[] = []
  const running: Promise<unknown>[] = []
  const texts = new Map<string, string>()
  let turn = 0
  let request: Promise<unknown> | null = null
  const settle = async () => { for (let tick = 0; tick < 4; tick += 1) await clock.settle() }
  const draw = async (at, kind, id, component, props, calls: string[] = []) => {
    const mounted = await $.ui.mount(site(component, props, id))
    const tree = await mounted.drawn()
    await mounted.unmount()
    const all = textsOf(tree).map((text) => text.replace(SPINNER, '⏺').replace(/^[✓✗]$/, '⏺'))
    drawings.push({ at, id, kind, calls, titles: titlesOf(tree).map((text) => text.replace(SPINNER, '⏺').replace(/^[✓✗]$/, '⏺')).filter((text) => text !== '⏺'), text: all.join('\n').trim(), rows: isEmpty(tree) ? 0 : 1 })
  }
  const propsOf = ({ id, hasInput, hasOutput, isRunning }) => {
    const call = stubs.calls.get(id)
    const { tool, tool_use_id, ...input } = call?.input || recording.find((one) => one.kind === 'call-start' && one.input.tool_use_id === id).input
    return { tool_use_id: id, tool, input: hasInput ? input : {}, ...(hasOutput ? { output: call?.result?.result ?? 'ok' } : {}), isRunning, isErrored: hasOutput && Boolean(call?.result?.isError), isInterrupted: false, isExpanded: false }
  }
  await start($)
  for (const one of recording) {
    await clock.set(one.at + 1)
    if (one.kind === 'turn-start') {
      turn += 1
      await $.turn.start({ turnId: 't' + turn, text: 'x' })
    } else if (one.kind === 'request-start') {
      await request
      request = (async () => { for await (const _ of $.turn.step({ turnId: 't' + turn, index: 0, model: 'claude-test', messageCount: 1 })); })()
    } else if (one.kind === 'piece') stubs.push({ index: recording.indexOf(one), ...one.piece, ...(one.piece.kind === 'stop' ? { usage: null } : {}) })
    else if (one.kind === 'reply') {
      texts.set(one.id, one.text)
      await $.session.append({ door: 'response', uuid: one.id, origin: { kind: 'model', model: 'claude-test' }, message: { type: 'assistant', role: 'assistant', content: [{ type: 'text', text: one.text }] } })
    } else if (one.kind === 'call-start') {
      const { tool, tool_use_id, ...input } = one.input
      stubs.calls.set(tool_use_id, { input: one.input, isRunning: true, ended: pending() })
      running.push($.tool.call({ tool, tool_use_id, ...input }))
    } else if (one.kind === 'call-end') {
      const call = stubs.calls.get(one.id)
      const { stdout, changedFiles, isError } = one.result
      const printed = emitted(call.input.command) + stdout
      call.result = { result: { stdout: printed, stderr: '', ...(changedFiles ? { bashEditDiff: { changedFiles } } : {}) }, ...(isError ? { isError: true } : {}) }
      call.ended.settle(call.result)
    } else if (one.kind === 'turn-end') await $.turn.complete({ turnId: 't' + turn, answer: one.answer, reason: 'answer', durationMs: 1, isAborted: false, usage: null })
    await settle()
    if (one.kind === 'draw-reply') await draw(one.at, 'reply', one.id, 'AssistantMessage', { text: texts.get(one.id), isFirstOfReply: true })
    if (one.kind === 'draw-calls') {
      const calls = one.calls.map(propsOf)
      await draw(one.at, 'calls', one.id, one.isGroup ? 'ToolGroup' : 'ToolUse', one.isGroup ? { calls, isActive: true, isExpanded: false } : calls[0], one.calls.map((call) => call.id))
    }
  }
  await Promise.all(running)
  return drawings
}

// What's wrong in <drawings>, each as "<id>: <what>": content that was there
// and went, a title that changed, and a blank that lasted. A row Claude Code
// took a call from, to draw it in another, is a new one.
export function faults(drawings: Drawing[]): string[] {
  const found: string[] = []
  for (const id of new Set(drawings.map((one) => one.id))) {
    const own = drawings.filter((one) => one.id === id)
    let blankSince = -1
    own.forEach((one, index) => {
      const isSame = (own[index - 1]?.calls || []).every((call) => one.calls?.includes(call))
      const before = isSame ? own[index - 1] : undefined
      const isBlank = one.rows > 0 && !one.text
      if (before?.text && !one.text) found.push(id + ': lost its content at ' + one.at)
      const changed = before?.titles.find((title, place) => one.titles[place] !== title)
      if (one.text && changed !== undefined) found.push(id + ': "' + changed + '" became "' + one.titles[before.titles.indexOf(changed)] + '" at ' + one.at)
      if (isBlank && blankSince < 0) blankSince = one.at
      if (blankSince >= 0 && one.at - blankSince > BLANK_MS) found.push(id + ': blank for ' + (one.at - blankSince) + ' ms')
      if (!isBlank) blankSince = -1
    })
  }
  return found
}

// The titles there are once everything is drawn: each row as it was last.
export const titlesLeft = (drawings: Drawing[]): string[] => [...new Map(drawings.map((one) => [one.id, one])).values()].flatMap((one) => one.titles)
