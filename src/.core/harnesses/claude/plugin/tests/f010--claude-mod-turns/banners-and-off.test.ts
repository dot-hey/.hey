// Skills' banners give way to the steps, and off leaves Claude Code as it comes (f010).
import { expect, test } from 'claude-code/testing'
import { session, start } from '../session.ts'
import { NATIVE, SPIN, drawn, end, finish, holds, reply, skill, textsOf } from './turns.ts'

const BANNER = '🧮🧮🧮 BEGIN DOCUMENTING FEATURE'

async function inTask($) {
  await start($)
  await $.turn.start({ turnId: 't' })
  await skill($, 'hey-document-feature')
}

// Golden

test("a banner line is left out of a task's reply, and the rest stays", async ($, on) => {
  session(on)
  await inTask($)
  const texts = textsOf(await drawn($, 'AssistantMessage', reply(BANNER + '\nOn it.'), 'm1'))
  expect(texts).toContain('On it.')
  expect(texts.some((text) => text.includes('DOCUMENTING'))).toBe(false)
})

test('a banner draws no step of its own', async ($, on) => {
  session(on)
  await inTask($)
  expect(await holds($, 'AssistantMessage', reply(BANNER + '\nOn it.'), /^Documenting feature$/i, 'm1')).toBe(false)
})

test('off draws a process as Claude Code does', async ($, on) => {
  session(on)
  await inTask($)
  await $.command.run({ command: 'hey-mode', args: 'off' })
  expect(await holds($, 'AssistantMessage', reply(BANNER + '\nOn it.'), NATIVE, 'm1')).toBe(true)
  expect(await holds($, 'Spinner', SPIN, NATIVE)).toBe(true)
})

// Edge

test('a reply of banners only draws nothing', async ($, on) => {
  session(on)
  await inTask($)
  const texts = textsOf(await drawn($, 'AssistantMessage', reply(BANNER), 'm1'))
  expect(texts.filter((text) => text.trim())).toEqual([])
})

test('off places no card', async ($, on) => {
  const places: unknown[] = []
  session(on, { places })
  await inTask($)
  await $.command.run({ command: 'hey-mode', args: 'off' })
  await finish($)
  await end($)
  expect(places).toEqual([])
})

test('off adds no line under the answer', async ($, on) => {
  session(on)
  await inTask($)
  await $.command.run({ command: 'hey-mode', args: 'off' })
  expect((await end($)).text).toBe('Done.')
})
