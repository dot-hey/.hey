// The person's messages, Claude's answers and its narration, by the mode (f015).
import { expect, test } from 'claude-code/testing'
import { session, site, start } from '../session.ts'
import { NATIVE, append, drawn, elementsOf, end, holds, reply, textsOf } from '../f010--claude-mod-turns/turns.ts'

const TEXT = (index: number) => ({ kind: 'text', index, text: 'x' })
const TOOL = { kind: 'tool', index: 1, id: 'c', name: 'Bash' }
const STOP = (stopReason: string) => ({ kind: 'stop', stopReason, usage: null })
const TO_TOOL = [TEXT(0), TOOL, STOP('tool_use')]
const TO_END = [TEXT(0), STOP('end_turn')]
const MODES = ['verbose', 'focused', 'quiet']

const message = (text: string, kind = 'composer') => ({ text, origin: { kind }, isExpanded: false })
const backgrounds = (tree) => elementsOf(tree, 'Box').map((box) => box.props.backgroundColor).filter(Boolean)
const isSpaced = (tree) => elementsOf(tree, 'Box').some((box) => box.props.paddingBottom > 0)
const isShown = async ($, id: string) => textsOf(await drawn($, 'AssistantMessage', reply(id), id)).length > 0

// A turn in <mode> whose requests stream <streams>, a reply m1, m2… in each.
// Gives what <look> saw of each reply before the stream said what follows it.
async function played($, on, mode: string, streams: any[][], look = async (_id: string): Promise<unknown> => null) {
  const left = [...streams]
  const seen: unknown[] = []
  session(on)
  on('turn.step', async function* ($, e) {
    yield* left.shift()
    return { turnId: e.turnId, index: 0, answer: '', toolUses: [], usage: null }
  })
  await start($)
  await $.command.run({ command: 'hey-mode', args: mode })
  await $.turn.start({ turnId: 't' })
  for (const index of streams.keys()) {
    const id = 'm' + (index + 1)
    for await (const piece of $.turn.step({ turnId: 't', index: 0, model: 'm', messageCount: 1 })) {
      if (piece.kind !== 'text') continue
      await append($, id, id)
      seen.push(await look(id))
    }
  }
  return seen
}

// Golden

test("the person's message is on a soft background with space below and no frame, its text as Claude Code draws it", async ($, on) => {
  session(on)
  await start($)
  const tree = await drawn($, 'UserMessage', message('hi'))
  expect(textsOf(tree)).toEqual([NATIVE])
  expect(backgrounds(tree)).toHaveLength(1)
  expect(isSpaced(tree)).toBe(true)
  expect(elementsOf(tree, 'Box').some((box) => box.props.borderStyle)).toBe(false)
})

test('only the reply that ends the turn has the background and space below, whatever it opens with', async ($, on) => {
  await played($, on, 'verbose', [TO_TOOL, TO_TOOL, TO_END])
  for (const id of ['m1', 'm2']) expect(isSpaced(await drawn($, 'AssistantMessage', reply(id), id))).toBe(false)
  for (const text of ['m3', '✅ Built it · Ready', '⚠️ Partly', '❌ Failed']) {
    const answer = await drawn($, 'AssistantMessage', reply(text), 'm3')
    expect(backgrounds(answer)).toHaveLength(1)
    expect(isSpaced(answer)).toBe(true)
  }
})

test("the answer has a background other than the person's, its text as Claude Code draws it", async ($, on) => {
  await played($, on, 'verbose', [TO_TOOL, TO_END])
  const answer = await drawn($, 'AssistantMessage', reply('m2'), 'm2')
  expect(textsOf(answer)).toEqual([NATIVE])
  expect(backgrounds(answer)).toHaveLength(1)
  expect(backgrounds(await drawn($, 'UserMessage', message('hi')))).not.toContain(backgrounds(answer)[0])
})

for (const [mode, shown] of Object.entries({ verbose: [true, true, true], focused: [true, false, true], quiet: [false, false, true] })) {
  test('in ' + mode + ', the opening, narration and the answer show: ' + shown.join(', '), async ($, on) => {
    await played($, on, mode, [TO_TOOL, TO_TOOL, TO_END])
    const found: boolean[] = []
    for (const id of ['m1', 'm2', 'm3']) found.push(await isShown($, id))
    expect(found).toEqual(shown)
  })
}

test('only the answer is not dimmed', async ($, on) => {
  await played($, on, 'verbose', [TO_TOOL, TO_TOOL, TO_END])
  const isDimmed = async (id: string) => elementsOf(await drawn($, 'AssistantMessage', reply(id), id), 'Markdown').some((text) => text.props.dimColor)
  expect([await isDimmed('m1'), await isDimmed('m2'), await isDimmed('m3')]).toEqual([true, true, false])
})

for (const mode of MODES) {
  test("Claude Code's summary of what Claude wrote between calls is narration in " + mode, async ($, on) => {
    await played($, on, mode, [TO_TOOL, TO_END])
    const tree = await drawn($, 'AssistantMessage', { ...reply('In short'), isSummary: true }, 'summary')
    expect(elementsOf(tree, 'Markdown').map((text) => text.props.dimColor)).toEqual(mode === 'verbose' ? [true] : [])
    expect(textsOf(tree)).not.toContain(NATIVE)
  })
}

// Edge

for (const mode of MODES) {
  test('in ' + mode + ', no reply shows and then goes', async ($, on) => {
    const before = await played($, on, mode, [TO_TOOL, TO_TOOL, TO_END], (id) => isShown($, id))
    for (const [index, wasShown] of before.entries()) if (wasShown) expect(await isShown($, 'm' + (index + 1))).toBe(true)
  })
}

test('a reply not known yet takes no row', async ($, on) => {
  const heights = await played($, on, 'quiet', [TO_TOOL], async (id) => (await drawn($, 'AssistantMessage', reply(id), id)).props.height)
  expect(heights).toEqual([0])
})

test('a reply an interruption cut short shows, with no background', async ($, on) => {
  await played($, on, 'quiet', [[TEXT(0)]])
  await end($, '', 't', { reason: 'aborted', isAborted: true })
  expect(await isShown($, 'm1')).toBe(true)
  expect(backgrounds(await drawn($, 'AssistantMessage', reply('m1'), 'm1'))).toEqual([])
})

test('an opening and a reply from before a resume have no background', async ($, on) => {
  await played($, on, 'verbose', [TO_TOOL, TO_END])
  for (const id of ['m1', 'old']) expect(backgrounds(await drawn($, 'AssistantMessage', reply('Hi'), id))).toEqual([])
})

test("a message the person didn't type is left as it comes", async ($, on) => {
  session(on)
  await start($)
  for (const kind of ['task-notification', 'peer', 'plugin']) expect(elementsOf(await drawn($, 'UserMessage', message('hi', kind)), 'Box')).toEqual([])
})

test('off adds nothing to a message', async ($, on) => {
  await played($, on, 'off', [TO_END])
  expect(elementsOf(await drawn($, 'UserMessage', message('hi')), 'Box')).toEqual([])
  expect(await holds($, 'AssistantMessage', reply('m1'), NATIVE, 'm1')).toBe(true)
  expect(backgrounds(await drawn($, 'AssistantMessage', reply('m1'), 'm1'))).toEqual([])
})
