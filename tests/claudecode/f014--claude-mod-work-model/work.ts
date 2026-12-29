// What f014's tests share: the calls work is made of, and the record of it the
// mod keeps for the session.
import { emit, plan, ran, session, start } from '../session.ts'
import { EDITED, edit, end, skill } from '../f010--claude-mod-turns/turns.ts'

export const TEST_COMMAND = 'npm test'
// A Bash call that runs the tests, failing while <isRed> says so.
const answering = (isRed) => (e) => {
  if (e.tool === 'Edit') return EDITED(e.file_path)
  if (e.command === TEST_COMMAND && isRed()) return { result: 'exit 1', isError: true }
  return ran(e)
}

// Each call a kind of work is made of, by a short name.
const CALLS = {
  read: ($, id) => $.tool.call({ tool: 'Read', file_path: '/work/src/a.js', tool_use_id: id }),
  search: ($, id) => $.tool.call({ tool: 'WebSearch', query: 'cookies', tool_use_id: id }),
  code: ($, id) => edit($, '/work/src/a.js', id),
  test: ($, id) => edit($, '/work/tests/a.test.js', id),
  docs: ($, id) => edit($, '/work/docs/a.md', id),
  spec: ($, id) => edit($, '/work/.hey/Features/f001--login.md', id),
  run: ($, id) => $.tool.call({ tool: 'Bash', command: TEST_COMMAND, tool_use_id: id }),
  unknown: ($, id) => $.tool.call({ tool: 'Bash', command: './deploy --dry', tool_use_id: id }),
  subagentCode: ($, id) => $.tool.call({ tool: 'Edit', file_path: '/work/src/b.js', old_string: 'a', new_string: 'b', tool_use_id: id, agentId: 'one' }),
  finish: ($) => emit($, 'hey.work.finished'),
}

// A session ready to work: <written> is what the mod keeps of it, and tests
// fail while <red.is>.
export async function working($, on, options = {}) {
  const written: any[] = []
  const red = { is: false }
  session(on, { written, tool: answering(() => red.is), ...options })
  await start($)
  await $.turn.start({ turnId: 't' })
  return { written, red, work: () => written.at(-1).stages }
}

let count = 0
// Plays <names> in turn: a name of CALLS, a skill's (hey-…), or a plan
// ("<title>: <stages>").
export async function play($, ...names: string[]) {
  for (const name of names) {
    count += 1
    const [title, stages] = name.split(': ')
    if (stages) await plan($, title, stages, 'c' + count)
    else if (name.startsWith('hey-')) await skill($, name, 'c' + count)
    else await CALLS[name]($, 'c' + count)
  }
}

export { edit, end }
