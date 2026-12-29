// Task: the work under way, laid out as WIP was, or the last one that finished (f011).
import { expect, test } from 'claude-code/testing'
import { emit, ran, session, start } from '../session.ts'
import { skill } from '../f010--claude-mod-turns/turns.ts'
import { READY, answering, onTab, shown } from './panel.ts'

const EDITED = { filePath: '/work/src/a.js', structuredPatch: [{ oldStart: 1, oldLines: 1, newStart: 1, newLines: 2, lines: [' same', '+new', '+new', '-old'] }] }

// Golden

test('Task shows the feature, the stages and where the work is', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  await skill($, 'hey-build-full-feature')
  await emit($, 'hey.work.stage.started stage=coding')
  const pane = await onTab($, 'task')
  for (const text of [READY.feature.id, /Specifying/, /Coding/, /^1\/7$/, /━/, /─ Work/]) expect(await shown(pane, text)).toBe(true)
})

test('Task counts the files the work changed', async ($, on) => {
  session(on, { status: () => READY, answers: answering(), tool: (e) => (e.tool === 'Edit' ? { result: EDITED } : ran(e)) })
  await start($)
  await $.turn.start({ turnId: 't' })
  await emit($, 'hey.work.stage.started stage=coding')
  await $.tool.call({ tool: 'Edit', file_path: '/work/src/a.js', old_string: 'old', new_string: 'new', tool_use_id: 'e' })
  const pane = await onTab($, 'task')
  expect(await shown(pane, /1 file/)).toBe(true)
})

// Edge

test('with nothing run yet, Task says so', async ($, on) => {
  session(on, { status: () => READY, answers: answering() })
  await start($)
  const pane = await onTab($, 'task')
  expect(await shown(pane, /Coding/)).toBe(false)
  expect(await shown(pane, /nothing/i)).toBe(true)
})

test('once the work is done, Task shows what it came to', async ($, on) => {
  const title = 'Panel tabs built'
  session(on, { status: () => READY, answers: answering() })
  await start($)
  await $.turn.start({ turnId: 't' })
  await emit($, 'hey.work.stage.started stage=coding')
  await emit($, `hey.work.finished title="${title}" state="Ready for review"`)
  await $.turn.complete({ turnId: 't', answer: 'done', durationMs: 1, isAborted: false, usage: null })
  const pane = await onTab($, 'task')
  expect(await shown(pane, new RegExp(title))).toBe(true)
  expect(await shown(pane, /Ready for review/)).toBe(true)
})
