// What f015's tests share: the steps calls make, with dotHey's own
// declarations, and elements as plain objects to see how they're drawn.
import core from '../events.fixture.js'
import { compile } from '../../hooks/lib/events.js'
import { layout, partsOf } from '../../hooks/lib/steps.js'

export const compiled = compile({ core, plugins: [] })

// A finished call of <tool>, whatever <extra> says of it.
export const entry = (tool: string, input: Record<string, unknown>, extra: Record<string, unknown> = {}, id = 'a') => ({ id, parts: partsOf(compiled, { tool, input, text: '', isRunning: false, isErrored: false, ...extra }, {}) })
export const bash = (command: string, extra: Record<string, unknown> = {}, id = 'a') => entry('Bash', { command, description: MODEL_TEXT }, extra, id)
// What the model says a call is for, which no step may show.
export const MODEL_TEXT = 'Let me take a quick look around'

export const stepsIn = (mode: string, ...entries: any[]) => [...layout(entries, mode).values()].flat() as any[]
export const titles = (mode: string, ...entries: any[]) => stepsIn(mode, ...entries).map((step) => step.title)

// The patch Claude Code reports of a file changed.
export const patched = (filePath: string, lines: string[]) => ({ output: { filePath, structuredPatch: [{ lines }] } })

export const el = {
  Text: (props) => ({ type: 'Text', props, text: props.children.join('') }),
  Box: (props) => ({ type: 'Box', props, children: props.children.filter(Boolean) }),
  Markdown: (props) => ({ type: 'Text', props, text: props.text }),
}
export const texts = (node): any[] => (node?.type === 'Text' ? [node] : (node?.children || []).flatMap(texts))
// The texts of each line of <tree>, a line being a row of texts.
export const rows = (node): any[][] => (node?.type === 'Text' ? [[node]] : node?.props?.flexDirection === 'row' ? [texts(node)] : (node?.children || []).flatMap(rows))
export const rowOf = (tree, text: string) => rows(tree).find((row) => row.some((one) => one.text === text)) || []
