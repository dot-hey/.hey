import { expect, test } from 'claude-code/testing'
import core from './events.fixture.js'
import { compile, derive, reactionTo } from '../hooks/lib/events.js'
import { handle } from '../hooks/listeners/index.js'
import { PROCEDURE, initial, summary } from '../hooks/listeners/progress.js'
import { envelope } from './session.ts'

const compiled = compile({ core, plugins: [] })
const stages = compiled.stages
// Work a dotHey skill runs, with no stage yet.
const procedure = { ...initial(), owner: PROCEDURE }
const run = (state, events, isPanelOpen = false) => {
  const effects = handle(compiled, events, { stages, state, steps: compiled.steps, isPanelOpen }, reactionTo)
  return { state: effects.filter((effect) => effect.type === 'stage').reduce((_, effect) => effect.state, state), effects }
}
// What bash hey events:emit <args> gives, read from the envelope it printed (f010).
const emitted = (args) => {
  const [name, ...rest] = args.split(' ')
  return derive(compiled, 'result', { tool: 'Bash', input: { command: 'bash hey events:emit ' + args }, result: {}, output: JSON.stringify(envelope(name, rest.join(' '))) })
}
const emit = (state, args) => run(state, emitted(args))
const tool = (state, name, input) => run(state, derive(compiled, 'tool', { tool: name, input }))
const after = (state, name, input, res = {}, output = '') => run(state, derive(compiled, 'result', { tool: name, input, result: res, output }))

// Golden

test('the work emits its stages; the progress listener follows', () => {
  let { state } = emit(initial(), 'hey.work.stage.started stage=specifying')
  state = emit(state, 'hey.work.stage.started stage=planning').state
  state = emit(state, 'hey.work.stage.started stage=writing-tests').state
  state = emit(state, 'hey.work.stage.started stage=coding').state
  expect(state).toEqual({ ...procedure, current: 'coding', reached: ['specifying', 'planning', 'writing-tests', 'coding'] })
})

test('a TDD loop goes back and forth between writing tests and coding', () => {
  let { state } = emit(initial(), 'hey.work.stage.started stage=writing-tests')
  for (const name of ['a', 'b']) {
    state = tool(state, 'Write', { file_path: '/p/tests/' + name + '.test.sh' }).state
    expect(state.current).toBe('writing-tests')
    state = tool(state, 'Edit', { file_path: '/p/src/' + name + '.js' }).state
    expect(state.current).toBe('coding')
  }
})

test('docs and the finish follow verifying', () => {
  for (const path of ['/p/.hey/Features/f006--x.md', '/p/.hey/TECHSTACK.md', '/p/docs/guide/login.md', '/p/README.md']) {
    let { state } = emit(initial(), 'hey.work.stage.started stage=verifying')
    state = tool(state, 'Edit', { file_path: path }).state
    expect(state.current).toBe('documenting')
    state = emit(state, 'hey.work.finished').state
    expect(state.current).toBe('done')
    expect(state.reached).toContain('reporting')
  }
})

test('the declared listener gives steps, toasts and refreshes', () => {
  expect(tool(initial(), 'Bash', { command: 'bash hey decisions:impact x' }).effects).toContainEqual({ type: 'step', text: 'checking decisions' })
  const created = after(initial(), 'Bash', { command: 'bash hey features:create X' }, {}, '{"path":".hey/Features/f004--x.md"}').effects
  expect(created).toContainEqual({ type: 'toast', text: 'dotHey: feature created' })
  expect(created).toContainEqual({ type: 'refresh' })
})

test('the progress listener toasts a stage change only while the panel is closed', () => {
  const started = emitted('hey.work.stage.started stage=coding')
  const toast = { type: 'toast', text: 'dotHey: Coding' }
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

test('the opening and narration are dimmed by their listeners', () => {
  expect(run(initial(), derive(compiled, 'narration', { id: 'm2' })).effects).toEqual([{ type: 'hide', id: 'm2' }])
  expect(run(initial(), derive(compiled, 'opening', { id: 'm1' })).effects).toEqual([{ type: 'hide', id: 'm1' }])
})

test('a summary names the stage, with no count where none is planned', () => {
  expect(summary(stages, emit(initial(), 'hey.work.stage.started stage=planning').state)).toBe('Planning')
  expect(summary(stages, initial())).toBe('')
})

// Edge

test('inferred stages never start a procedure', () => {
  expect(tool(procedure, 'Bash', { command: 'npm test' }).state).toEqual(procedure)
  for (const path of ['/p/src/a.js', '/p/tests/a.test.sh', '/p/docs/guide/login.md', '/p/.hey/Features/f006--x.md']) expect(tool(procedure, 'Edit', { file_path: path }).state).toEqual(procedure)
  expect(run(procedure, derive(compiled, 'reply', { text: '✅ Done' })).state).toEqual(procedure)
})

test('a record edit before coding moves nothing', () => {
  const state = tool(emit(initial(), 'hey.work.stage.started stage=specifying').state, 'Write', { file_path: '/p/.hey/Features/f006--x.md' }).state
  expect(state.current).toBe('specifying')
})

test('a test run moves nothing, passed or failed, before verifying', () => {
  for (const stage of ['writing-tests', 'coding']) {
    let { state } = emit(initial(), 'hey.work.stage.started stage=' + stage)
    state = tool(state, 'Bash', { command: 'npm test' }).state
    state = after(state, 'Bash', { command: 'npm test' }, { isError: true }).state
    expect(state.current).toBe(stage)
  }
})

test('verifying lasts while the tests run and pass, and goes back to coding when they fail', () => {
  const verifying = emit(initial(), 'hey.work.stage.started stage=verifying').state
  const running = tool(verifying, 'Bash', { command: 'npm test' }).state
  expect(running.current).toBe('verifying')
  expect(after(running, 'Bash', { command: 'npm test' }).state.current).toBe('verifying')
  expect(after(running, 'Bash', { command: 'npm test' }, { isError: true }).state.current).toBe('coding')
})

test('a bug found while verifying goes back to its test, then to its code', () => {
  const verifying = emit(initial(), 'hey.work.stage.started stage=verifying').state
  const testing = tool(verifying, 'Write', { file_path: '/p/tests/a.test.sh' }).state
  expect(testing.current).toBe('writing-tests')
  expect(tool(testing, 'Edit', { file_path: '/p/src/a.js' }).state.current).toBe('coding')
})

test("the feature's doc or a docs page changed before verifying moves nothing", () => {
  for (const stage of ['writing-tests', 'coding']) {
    const { state } = emit(initial(), 'hey.work.stage.started stage=' + stage)
    for (const path of ['/p/.hey/Features/f006--x.md', '/p/.hey/TECHSTACK.md', '/p/docs/guide/login.md', '/p/README.md']) {
      expect(tool(state, 'Edit', { file_path: path }).state.current).toBe(stage)
    }
  }
})

test('code in a folder named docs is code', () => {
  const verifying = emit(initial(), 'hey.work.stage.started stage=verifying').state
  expect(tool(verifying, 'Edit', { file_path: '/home/me/docs/app/src/a.js' }).state.current).toBe('coding')
})

test('the first stage starts the work over; an unknown stage moves nothing', () => {
  const coding = emit(initial(), 'hey.work.stage.started stage=coding').state
  expect(emit(coding, 'hey.work.stage.started stage=specifying').state).toEqual({ ...procedure, current: 'specifying', reached: ['specifying'] })
  expect(emit(coding, 'hey.work.stage.started stage=nowhere').state).toEqual(coding)
})

test('the work finished goes through reporting to done', () => {
  const coding = emit(initial(), 'hey.work.stage.started stage=coding').state
  expect(emit(coding, 'hey.work.finished').state).toEqual({ ...procedure, current: 'done', reached: ['coding', 'reporting', 'done'] })
})
