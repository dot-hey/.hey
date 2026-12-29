// What f010's tests share: a turn played on the mod, and what its sites draw.
import { emit, site } from '../session.ts'

// What the session's ui.render stub draws for Claude Code's own drawing.
export const NATIVE = 'drawn by Claude Code'
export const SPIN = { word: 'Thinking', message: null, suffix: '…', mode: 'thinking' }
export const PANE = { title: 'dotHey · status', isFocused: false, bodyColumns: 40, placement: 'dock', scroll: { offset: 0, bodyRows: 20 }, view: {} }
export const BAND = { hasSurvey: false, isWorking: false, maxRows: 3, bodyColumns: 120 }

// A stage's label alone or after a plan's count, as the band shows one.
export const ANY_STAGE = /^(?:\d+\/\d+ )?(?:Exploring|Specifying|Planning|Writing tests|Coding|Verifying|Updating docs|Reporting)$/

// Whether <component>, drawn with <props> as <id> on <surface>, holds <text>.
export async function holds($, component: string, props: Record<string, unknown>, text: string | RegExp, id = 'id-1', surface = 'terminal') {
  const mounted = await $.ui.mount(site(component, props, id, surface))
  const found = (await mounted.find({ type: 'Text', text })) !== undefined
  await mounted.unmount()
  return found
}

// The tree <component> draws.
export async function drawn($, component: string, props: Record<string, unknown>, id = 'id-1', surface = 'terminal') {
  const mounted = await $.ui.mount(site(component, props, id, surface))
  const tree = await mounted.drawn()
  await mounted.unmount()
  return tree
}

export const reply = (text: string) => ({ text, isFirstOfReply: true })

// A reply as it joins the conversation, so the mod knows it arrived.
export const append = ($, uuid: string, text: string) => $.session.append({ door: 'response', uuid, origin: { kind: 'model', model: 'm' }, message: { type: 'assistant', role: 'assistant', content: [{ type: 'text', text }] } })

export const end = ($, answer = 'Done.', turnId = 't', extra: Record<string, unknown> = {}) => $.turn.complete({ turnId, reason: 'answer', answer, durationMs: 1500, isAborted: false, usage: null, ...extra })

// A file changed through the Edit tool, as Claude Code gives its result.
export const edit = ($, path = '/work/src/a.js', id = 'e') => $.tool.call({ tool: 'Edit', file_path: path, old_string: 'a', new_string: 'b', tool_use_id: id })
export const EDITED = (path = '/work/src/a.js') => ({ result: { filePath: path, structuredPatch: [{ oldStart: 1, oldLines: 1, newStart: 1, newLines: 1, lines: ['-a', '+b'] }] } })

export const skill = ($, name: string, id = 's') => $.tool.call({ tool: 'Skill', skill: name, tool_use_id: id })
export const finish = ($, args = '') => emit($, 'hey.work.finished' + (args ? ' ' + args : ''))

// Every text in <tree>, in order.
export const textsOf = (node): string[] => (typeof node === 'string' ? [node] : [...(node?.props?.text ? [node.props.text] : []), ...(node?.children || []).flatMap(textsOf)])
// Every element of <type> in <tree>.
export const elementsOf = (node, type: string): any[] => (node && typeof node === 'object' ? [...(node.type === type ? [node] : []), ...(node.children || []).flatMap((child) => elementsOf(child, type))] : [])
