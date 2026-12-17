import { expect, test } from 'claude-code/testing'
import core from './events.fixture.js'
import { compile, derive, reactionTo } from '../hooks/lib/events.js'
import { handle } from '../hooks/listeners/index.js'
import { initial, summary } from '../hooks/listeners/progress.js'

const compiled = compile({ core, plugins: [] })
const stages = compiled.stages
const run = (state, events, isPanelOpen = false) => {
  const effects = handle(compiled, events, { stages, state, steps: compiled.steps, isPanelOpen }, reactionTo)
  return { state: effects.filter((effect) => effect.type === 'stage').reduce((_, effect) => effect.state, state), effects }
}
const emit = (state, args) => run(state, derive(compiled, 'tool', { tool: 'Bash', input: { command: 'bash hey events:emit ' + args } }))
const tool = (state, name, input) => run(state, derive(compiled, 'tool', { tool: name, input }))
const after = (state, name, input, res = {}, output = '') => run(state, derive(compiled, 'result', { tool: name, input, result: res, output }))

// Golden

test('the work emits its stages; the progress listener follows', () => {
  let { state } = emit(initial(), 'hey.work.stage.started stage=specifying')
  state = emit(state, 'hey.work.stage.started stage=planning').state
  state = emit(state, 'hey.work.stage.started stage=writing-tests').state
  state = emit(state, 'hey.work.stage.started stage=coding').state
  expect(state).toEqual({ current: 'coding', reached: ['specifying', 'planning', 'writing-tests', 'coding'] })
})

test('tests, failures, docs and the report follow coding', () => {
  let { state } = emit(initial(), 'hey.work.stage.started stage=coding')
  state = tool(state, 'Bash', { command: 'npm test' }).state
  expect(state.current).toBe('running-tests')
  state = after(state, 'Bash', { command: 'npm test' }, { isError: true }).state
  expect(state.current).toBe('coding')
  state = tool(state, 'Edit', { file_path: '/p/.hey/Features/f006--x.md' }).state
  expect(state.current).toBe('documenting')
  state = run(state, derive(compiled, 'reply', { text: '✅ Done' })).state
  expect(state.current).toBe('done')
  expect(state.reached).toContain('reporting')
})

test('the declared listener gives steps, toasts, logs and refreshes', () => {
  expect(tool(initial(), 'Bash', { command: 'bash hey decisions:impact x' }).effects).toContainEqual({ type: 'step', text: 'checking decisions' })
  const created = after(initial(), 'Bash', { command: 'bash hey decisions:create X' }, {}, '{"path":".hey/Decisions/d004--x.md"}').effects
  expect(created).toContainEqual({ type: 'toast', text: 'dotHey: decision created' })
  expect(created).toContainEqual({ type: 'refresh' })
  expect(after(initial(), 'Read', { file_path: '/p/.git/HEAD' }, { deny: 'HEY-G-GITDIR: x' }).effects).toContainEqual({ type: 'log', text: 'HEY-G-GITDIR: Read refused by dotHey' })
})

test('the progress listener toasts a stage change only while the panel is closed', () => {
  const started = derive(compiled, 'tool', { tool: 'Bash', input: { command: 'bash hey events:emit hey.work.stage.started stage=coding' } })
  const toast = { type: 'toast', text: 'dotHey: 4/8 Coding' }
  expect(run(initial(), started).effects).toContainEqual(toast)
  expect(run(initial(), started, true).effects).not.toContainEqual(toast)
})

test('a session started refreshes; a turn starts and stops the work, clearing the step', () => {
  expect(run(initial(), derive(compiled, 'session', {})).effects).toEqual([{ type: 'refresh' }])
  expect(run(initial(), derive(compiled, 'turn-start', {})).effects).toEqual([{ type: 'working', isWorking: true }])
  const finished = run(initial(), derive(compiled, 'turn-end', {})).effects
  expect(finished).toContainEqual({ type: 'working', isWorking: false })
  expect(finished).toContainEqual({ type: 'step', text: '' })
})

test('narration is hidden by its listener; the opening reply is not', () => {
  expect(run(initial(), derive(compiled, 'narration', { id: 'm2' })).effects).toEqual([{ type: 'hide', id: 'm2' }])
  expect(run(initial(), derive(compiled, 'opening', { id: 'm1' })).effects).toEqual([])
})

test('a summary counts the stages', () => {
  expect(summary(stages, emit(initial(), 'hey.work.stage.started stage=planning').state)).toBe('2/8 Planning')
  expect(summary(stages, initial())).toBe('')
})

// Edge

test('inferred stages never start the work', () => {
  expect(tool(initial(), 'Bash', { command: 'npm test' }).state).toEqual(initial())
  expect(tool(initial(), 'Edit', { file_path: '/p/src/a.js' }).state).toEqual(initial())
  expect(run(initial(), derive(compiled, 'reply', { text: '✅ Done' })).state).toEqual(initial())
})

test('a record edit before coding moves nothing', () => {
  const state = tool(emit(initial(), 'hey.work.stage.started stage=specifying').state, 'Write', { file_path: '/p/.hey/Features/f006--x.md' }).state
  expect(state.current).toBe('specifying')
})

test('a test file while writing tests stays there; code moves to coding', () => {
  const writing = emit(initial(), 'hey.work.stage.started stage=writing-tests').state
  expect(tool(writing, 'Write', { file_path: '/p/tests/a.test.sh' }).state.current).toBe('writing-tests')
  expect(tool(writing, 'Edit', { file_path: '/p/src/a.js' }).state.current).toBe('coding')
})

test('the first stage starts the work over; an unknown stage moves nothing', () => {
  const coding = emit(initial(), 'hey.work.stage.started stage=coding').state
  expect(emit(coding, 'hey.work.stage.started stage=specifying').state).toEqual({ current: 'specifying', reached: ['specifying'] })
  expect(emit(coding, 'hey.work.stage.started stage=nowhere').state).toEqual(coding)
})

test('the work finished goes through reporting to done', () => {
  const coding = emit(initial(), 'hey.work.stage.started stage=coding').state
  expect(emit(coding, 'hey.work.finished').state).toEqual({ current: 'done', reached: ['coding', 'reporting', 'done'] })
})
