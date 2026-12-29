// The work shows whatever the agent does with its emits: silenced, chained,
// or never sent, its stages still move and its process still closes with
// its card (f010).
import { expect, test } from 'claude-code/testing'
import { ran, session, start } from '../session.ts'
import { ANY_STAGE, BAND, append, drawn, end, holds, skill, textsOf } from './turns.ts'

const onBand = ($, text) => holds($, 'AbovePrompt', BAND, text, 'band')
const card = ($, places) => drawn($, 'Placed', { id: places[0].id, plugin: 'dothey' }, 'placed-' + places[0].id)
// A call whose output goes nowhere prints nothing, as Claude Code gives it back.
const SILENCED = /(?:^|\s)(?:\d?>|&>)\s*\/dev\/null/
const silencing = (e) => (e.tool === 'Bash' && SILENCED.test(e.command || '') ? { result: { stdout: '', stderr: '', interrupted: false } } : ran(e))
const bash = ($, command: string, id = 'b') => $.tool.call({ tool: 'Bash', command, tool_use_id: id })

async function working($) {
  await start($)
  await $.turn.start({ turnId: 't' })
}

// Golden

test('a stage emitted with its output silenced still moves the work', async ($, on) => {
  session(on, { tool: silencing })
  await working($)
  await bash($, 'bash hey events:emit hey.work.stage.started stage=planning >/dev/null')
  expect(await onBand($, /^Planning$/)).toBe(true)
})

test('a stage emitted among other commands still moves the work', async ($, on) => {
  session(on, { tool: silencing })
  await working($)
  await bash($, 'bash hey events:emit hey.work.stage.started stage=coding >/dev/null; bash hey decisions:citers 003')
  expect(await onBand($, /^Coding$/)).toBe(true)
})

test('a finish emitted with its output silenced still gives the card its title', async ($, on) => {
  const places: any[] = []
  session(on, { places, tool: silencing })
  await working($)
  await skill($, 'hey-implement-feature')
  await bash($, 'bash hey events:emit hey.work.finished title="Built it" state="Ready for review" >/dev/null; echo ok')
  await end($)
  expect(textsOf(await card($, places))).toContain('Built it')
})

test("a skill's call moves the work to its stage, with no emit", async ($, on) => {
  session(on)
  await working($)
  await skill($, 'hey-draft-feature-plan')
  expect(await onBand($, /^Planning$/)).toBe(true)
})

test("each skill of the feature chain moves the work to its own stage", async ($, on) => {
  session(on)
  await working($)
  await skill($, 'hey-document-feature', 's1')
  await skill($, 'hey-draft-feature-plan', 's2')
  await skill($, 'hey-write-feature-tests', 's3')
  await skill($, 'hey-implement-feature', 's4')
  expect(await onBand($, /^Coding$/)).toBe(true)
})

test("the opening skill's closing banner places the card, with no finish emitted", async ($, on) => {
  const places: any[] = []
  session(on, { places })
  await working($)
  await skill($, 'hey-build-full-feature')
  await append($, 'm1', '🚀🚀🚀 BEGIN BUILDING FEATURE')
  await append($, 'm2', '✅✅✅ DONE BUILDING FEATURE')
  await end($)
  expect(places).toHaveLength(1)
})

test("the opening skill's closing banner ends the stage in progress", async ($, on) => {
  session(on)
  await working($)
  await skill($, 'hey-build-full-feature')
  await append($, 'm1', '🚀🚀🚀 BEGIN BUILDING FEATURE')
  await skill($, 'hey-document-feature', 's2')
  await append($, 'm2', '✅✅✅ DONE BUILDING FEATURE')
  expect(await onBand($, /Specifying/)).toBe(false)
})

test('a finish after the closing banner still gives the card its title', async ($, on) => {
  const places: any[] = []
  session(on, { places, tool: silencing })
  await working($)
  await skill($, 'hey-build-full-feature')
  await append($, 'm1', '🚀🚀🚀 BEGIN BUILDING FEATURE')
  await append($, 'm2', '✅✅✅ DONE BUILDING FEATURE')
  await bash($, 'bash hey events:emit hey.work.finished title="Built it" state="Ready for review" >/dev/null')
  await end($)
  expect(textsOf(await card($, places))).toContain('Built it')
})

// Edge

test("a skill's closing banner inside the chain doesn't close the work", async ($, on) => {
  const places: any[] = []
  session(on, { places })
  await working($)
  await skill($, 'hey-build-full-feature')
  await append($, 'm1', '🚀🚀🚀 BEGIN BUILDING FEATURE')
  await skill($, 'hey-document-feature', 's2')
  await append($, 'm2', '🧮🧮🧮 BEGIN DOCUMENTING FEATURE')
  await append($, 'm3', '✅✅✅ DONE DOCUMENTING FEATURE')
  await end($)
  expect(places).toEqual([])
})

test('a refused emit moves nothing', async ($, on) => {
  session(on, { tool: (e) => (e.tool === 'Bash' ? { deny: 'refused' } : ran(e)) })
  await working($)
  await bash($, 'bash hey events:emit hey.work.stage.started stage=coding >/dev/null')
  expect(await onBand($, ANY_STAGE)).toBe(false)
})

test('an emit of an event no one declares moves nothing', async ($, on) => {
  session(on, { tool: silencing })
  await working($)
  await bash($, 'bash hey events:emit hey.work.dancing stage=coding >/dev/null')
  expect(await onBand($, ANY_STAGE)).toBe(false)
})

// Adversarial

test('a closing banner outside any process places nothing', async ($, on) => {
  const places: any[] = []
  session(on, { places })
  await working($)
  await append($, 'm1', '✅✅✅ DONE BUILDING FEATURE')
  await end($)
  expect(places).toEqual([])
})

test('an emit only quoted in another command is none', async ($, on) => {
  const places: any[] = []
  session(on, { places, tool: silencing })
  await working($)
  await skill($, 'hey-implement-feature')
  await bash($, 'echo "bash hey events:emit hey.work.finished title=Fake" >/dev/null')
  await end($)
  expect(places).toEqual([])
})
