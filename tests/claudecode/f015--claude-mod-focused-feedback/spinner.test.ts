// One line turns while Claude works, its name the current step's (f015).
import { expect, test } from 'claude-code/testing'
import { SPINNER } from '../../hooks/lib/theme.js'
import { emit, plan, ran, session, start } from '../session.ts'
import { NATIVE, SPIN, drawn, holds, skill, textsOf } from '../f010--claude-mod-turns/turns.ts'

// What the line says beside its turning mark.
const nameOf = async ($) => textsOf(await drawn($, 'Spinner', SPIN)).filter((text) => !SPINNER.includes(text)).join(' ')
const isTurning = async ($) => textsOf(await drawn($, 'Spinner', SPIN)).some((text) => SPINNER.includes(text))
const call = ($, command: string, id = command) => $.tool.call({ tool: 'Bash', command, tool_use_id: id })

// Golden

test('it turns from the start of a turn, with no word until a step is known', async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  expect([await isTurning($), await nameOf($)]).toEqual([true, ''])
})

test('it names the step, in quiet too', async ($, on) => {
  session(on)
  await start($)
  await $.command.run({ command: 'hey-mode', args: 'quiet' })
  await $.turn.start({ turnId: 't' })
  await call($, 'npm install')
  expect(await nameOf($)).toBe('Installing dependencies')
})

test('it goes on turning while a step runs', async ($, on) => {
  const seen: unknown[] = []
  session(on, { tool: async (e) => { seen.push(await isTurning($), await nameOf($)); return ran(e) } })
  await start($)
  await $.turn.start({ turnId: 't' })
  await call($, 'npm install')
  expect(seen).toEqual([true, 'Installing dependencies'])
})

test("a stage in progress names it over an ordinary call's", async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  await plan($, 'Fix login', 'coding')
  await emit($, 'hey.work.stage.started stage=coding')
  await call($, 'npm install')
  expect(await nameOf($)).toBe('Coding')
})

// Edge

test('it keeps the name of a step that ended until another is known', async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  await call($, 'npm install')
  const after = await nameOf($)
  await call($, 'git push')
  expect([after, await nameOf($)]).toEqual(['Installing dependencies', 'Pushing changes'])
})

test("a dotHey command's name gives way to the stage once another call runs", async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  await skill($, 'hey-implement-feature')
  await call($, 'bash hey decisions:impact --term x')
  const during = await nameOf($)
  await call($, 'npm install')
  expect([during, await nameOf($)]).toEqual(['Checking decisions', 'Coding'])
})

test('a new turn starts with no name', async ($, on) => {
  session(on)
  await start($)
  await $.turn.start({ turnId: 't' })
  await call($, 'npm install')
  await $.turn.complete({ turnId: 't', answer: 'ok', durationMs: 1, isAborted: false, usage: null })
  await $.turn.start({ turnId: 't2' })
  expect(await nameOf($)).toBe('')
})

test("off leaves Claude Code's own", async ($, on) => {
  session(on)
  await start($)
  await $.command.run({ command: 'hey-mode', args: 'off' })
  await $.turn.start({ turnId: 't' })
  expect(await holds($, 'Spinner', SPIN, NATIVE)).toBe(true)
})
