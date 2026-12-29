// An integration's call: its service, what it does and on what, in words (f015).
import { expect, test } from 'claude-code/testing'
import { stepBlock } from '../../hooks/lib/components.js'
import { el, entry, rowOf, stepsIn } from './steps.ts'

const NAMES = [
  { tool: 'mcp__claude_ai_Linear__create_issue', service: 'Linear', title: 'Creating issue' },
  { tool: 'mcp__linear__list_issues', service: 'Linear', title: 'Reading issues' },
  { tool: 'mcp__github__createPullRequest', service: 'GitHub', title: 'Creating pull request' },
  { tool: 'mcp__slack__slack_send_message', service: 'Slack', title: 'Sending message' },
  { tool: 'mcp__notion__notion-fetch', service: 'Notion', title: 'Reading' },
  { tool: 'mcp__plugin_design_figma__get_file', service: 'Figma', title: 'Reading file' },
]

// Golden

for (const { tool, service, title } of NAMES) {
  test(tool + ' is ' + service + ': ' + title, () => {
    expect(stepsIn('focused', entry(tool, {}))).toMatchObject([{ service, title }])
  })
}

test('the service is a label on a background, the action bold, and what it acts on gray, in one line', () => {
  const [step] = stepsIn('focused', entry('mcp__linear__create_issue', { title: 'Team invites' }))
  const row = rowOf(stepBlock(el, step), '[Linear]')
  const [label, action, target] = ['[Linear]', 'Creating issue', 'Team invites'].map((text) => row.find((one) => one.text === text))
  expect(label.props.backgroundColor).toBeTruthy()
  expect(action.props.weight).toBe('semibold')
  expect(target.props.dimColor).toBe(true)
})

// Edge

test('an action with a verb nobody declared shows in words', () => {
  expect(stepsIn('focused', entry('mcp__acme__frobnicate_big_thing', {}))).toMatchObject([{ service: 'Acme', title: 'Frobnicate big thing' }])
})

test('an action that acts on nothing named has no target', () => {
  expect(stepsIn('focused', entry('mcp__linear__list_issues', { limit: 5 }))[0].target).toBe('')
})

test('calls on different things are steps of their own', () => {
  const create = (title: string, id: string) => entry('mcp__linear__create_issue', { title }, {}, id)
  expect(stepsIn('focused', create('One', 'a'), create('Two', 'b')).map((step) => step.target)).toEqual(['One', 'Two'])
})

// Adversarial

test("a target that isn't text, or tries to draw, is plain or left out", () => {
  expect(stepsIn('focused', entry('mcp__linear__create_issue', { title: { a: 1 } }))[0].target).toBe('')
  expect(stepsIn('focused', entry('mcp__linear__create_issue', { title: '\u001b[31mred\n\u0007x' }))[0].target).toBe('red x')
})
