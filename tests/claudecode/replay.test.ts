import { expect, test } from 'claude-code/testing'
import recording from './recording.fixture.js'
import { faults, play, replayStubs, titlesLeft } from './replay.ts'
import { session } from './session.ts'

const drawing = (at, text, titles = text ? [text] : [], rows = 1) => ({ at, id: 'a', kind: 'calls' as const, text, titles, rows })

// A real session, played again in <mode>.
async function replayed($, on, mode, places: unknown[] = []) {
  const stubs = replayStubs(on)
  const clock = session(on, { tool: stubs.tool, places })
  await $.session.start({ surface: 'terminal', isInteractive: true, cwd: '/work' })
  await $.command.run({ command: 'hey-mode', args: mode })
  return play($, clock, stubs, recording)
}

// Golden

for (const mode of ['quiet', 'focused', 'verbose']) {
  test('nothing in a real session goes, changes its title or stays blank, in ' + mode, { timeoutMs: 60000 }, async ($, on) => {
    expect(faults(await replayed($, on, mode))).toEqual([])
  })
}

test('every step of a real session is there at its end', { timeoutMs: 60000 }, async ($, on) => {
  const titles = titlesLeft(await replayed($, on, 'focused'))
  for (const title of ["Preparing the project's context", 'Grounding in project facts', 'Building feature', 'Documenting feature', 'Specifying', 'Recording feature', 'Checking decisions', 'Planning', 'Writing tests', 'Testing', 'Coding']) expect(titles).toContain(title)
})

test("the real session's finish closes it with one card (f010)", { timeoutMs: 60000 }, async ($, on) => {
  const places: unknown[] = []
  await replayed($, on, 'focused', places)
  expect(places).toHaveLength(1)
})

// Edge: the check itself

test('content that goes, a title that changes and a blank that lasts are faults', () => {
  expect(faults([drawing(0, 'Testing'), drawing(10, '', [], 0)])).toHaveLength(1)
  expect(faults([drawing(0, 'Running a command'), drawing(10, 'List the files')])).toHaveLength(1)
  expect(faults([drawing(0, ''), drawing(301, '')])).toHaveLength(1)
})

test('items, an outcome, another step under it, and a short blank are none', () => {
  expect(faults([drawing(0, 'Testing'), drawing(10, 'Testing\n✓ 5 passed', ['Testing']), drawing(20, 'Testing\nPlanning', ['Testing', 'Planning'])])).toEqual([])
  expect(faults([drawing(0, ''), drawing(200, ''), drawing(290, 'Testing')])).toEqual([])
})
