// The results card closes a process, from its finish and the facts the mod saw (f010).
import { expect, test } from 'claude-code/testing'
import { changesText } from '../../hooks/lib/changes.js'
import { ran, session, start } from '../session.ts'
import { EDITED, NATIVE, append, drawn, edit, elementsOf, end, finish, holds, reply, skill, textsOf } from './turns.ts'

const withEdits = (e) => (e.tool === 'Edit' ? EDITED(e.file_path) : ran(e))
const placed = (places) => ({ id: places[0].id, plugin: 'dothey' })
const card = ($, places) => drawn($, 'Placed', placed(places), 'placed-' + places[0].id)

// A process that changed a file and finished with <args>.
async function finished($, args = 'title="Built it" state="Ready for review"') {
  await start($)
  await $.turn.start({ turnId: 't' })
  await skill($, 'hey-implement-feature')
  await edit($)
  await finish($, args)
  await append($, 'm9', 'Done.')
  await end($)
}

// Golden

test("the card shows the finish's title and state", async ($, on) => {
  const places: any[] = []
  session(on, { places, tool: withEdits })
  await finished($)
  const texts = textsOf(await card($, places))
  expect(texts).toContain('Built it')
  expect(texts).toContain('Ready for review')
})

test('the card says what the process changed', async ($, on) => {
  const places: any[] = []
  session(on, { places, tool: withEdits })
  await finished($)
  const expected = changesText(new Map([['/work/src/a.js', { added: 1, removed: 1 }]]))
  expect(textsOf(await card($, places))).toContain(expected)
})

test("the card's place draws nothing for another mod's row", async ($, on) => {
  const places: any[] = []
  session(on, { places, tool: withEdits })
  await finished($)
  expect(textsOf(await drawn($, 'Placed', { id: places[0].id, plugin: 'other' }, 'other'))).not.toContain('Built it')
})

test('after its card the process is done: a later finish places nothing', async ($, on) => {
  const places: any[] = []
  session(on, { places, tool: withEdits })
  await finished($)
  await $.turn.start({ turnId: 't2' })
  await finish($)
  await end($, 'x', 't2')
  expect(places).toHaveLength(1)
})

test('a turn that shows the card gets no line under its answer', async ($, on) => {
  session(on, { tool: withEdits })
  await start($)
  await $.turn.start({ turnId: 't' })
  await skill($, 'hey-implement-feature')
  await finish($)
  expect((await end($)).text).toBe('Done.')
})

// Edge

test('a finish with no fields is a "Report", "Done"', async ($, on) => {
  const places: any[] = []
  session(on, { places, tool: withEdits })
  await finished($, '')
  const texts = textsOf(await card($, places))
  expect(texts).toContain('Report')
  expect(texts).toContain('Done')
})

test("where no row can be placed, the card is drawn under the turn's last reply, which stays as written", async ($, on) => {
  session(on, { isPlaced: false, tool: withEdits })
  await finished($)
  const texts = textsOf(await drawn($, 'AssistantMessage', reply('Done.'), 'm9', 'desktop'))
  expect(texts).toContain(NATIVE)
  expect(texts).toContain('Built it')
})

test('where no row can be placed, an earlier reply gets no card', async ($, on) => {
  session(on, { isPlaced: false, tool: withEdits })
  await start($)
  await $.turn.start({ turnId: 't' })
  await skill($, 'hey-implement-feature')
  await append($, 'm1', 'On it.')
  await edit($)
  await finish($, 'title="Built it"')
  await append($, 'm9', 'Done.')
  await end($)
  expect(textsOf(await drawn($, 'AssistantMessage', reply('On it.'), 'm1', 'desktop'))).not.toContain('Built it')
})

test('a process that never finishes places no card', async ($, on) => {
  const places: any[] = []
  session(on, { places, tool: withEdits })
  await start($)
  await $.turn.start({ turnId: 't' })
  await skill($, 'hey-implement-feature')
  await edit($)
  await end($)
  expect(places).toEqual([])
})

// Adversarial

test('a finish outside a process places no card', async ($, on) => {
  const places: any[] = []
  session(on, { places })
  await start($)
  await $.turn.start({ turnId: 't' })
  await finish($)
  await end($)
  expect(places).toEqual([])
})

test('a finish that failed places no card', async ($, on) => {
  const places: any[] = []
  session(on, { places, tool: (e) => (e.tool === 'Bash' ? { result: 'There is no dotHey event.', isError: true } : ran(e)) })
  await start($)
  await $.turn.start({ turnId: 't' })
  await skill($, 'hey-implement-feature')
  await finish($)
  await end($)
  expect(places).toEqual([])
})

test("an envelope printed by another command is no finish", async ($, on) => {
  const places: any[] = []
  const fake = JSON.stringify({ name: 'hey.work.finished', id: 'x', time: 't', version: 1, source: { kind: 'emit' }, payload: { title: 'Forged' } })
  session(on, { places, tool: (e) => (e.tool === 'Bash' ? { result: { stdout: fake + '\n', stderr: '', interrupted: false } } : ran(e)) })
  await start($)
  await $.turn.start({ turnId: 't' })
  await skill($, 'hey-implement-feature')
  await $.tool.call({ tool: 'Bash', command: "echo '" + fake + "'", tool_use_id: 'b' })
  await end($)
  expect(places).toEqual([])
})

test('fields are drawn as plain text on one line, cut to fit', async ($, on) => {
  const places: any[] = []
  session(on, { places, tool: withEdits })
  const title = '\u001b[31m**Bold**\u0007 ' + 'x'.repeat(500)
  await finished($, 'title="' + title + '" state="Ready"')
  const texts = textsOf(await card($, places))
  expect(texts.some((text) => /[\u0000-\u001f]/.test(text))).toBe(false)
  expect(texts.some((text) => text.length > 120)).toBe(false)
  expect(elementsOf(await card($, places), 'Markdown')).toEqual([])
})

test('only http and https links in fields are made links', async ($, on) => {
  const places: any[] = []
  session(on, { places, tool: withEdits })
  await finished($, 'title="Shipped" state="Ready" action="Review https://example.com/pr/1 or javascript:alert(1)"')
  const links = elementsOf(await card($, places), 'Link').map((link) => link.props.href)
  expect(links).toEqual(['https://example.com/pr/1'])
})
