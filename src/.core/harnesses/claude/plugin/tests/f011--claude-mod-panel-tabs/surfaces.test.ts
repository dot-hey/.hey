// Where the panel shows: the surfaces that draw it as built, never an editor's own interface (f011).
import { expect, test } from 'claude-code/testing'
import { emit, session, start } from '../session.ts'
import { PANE_ID, READY, SETTING_UP, answering } from './panel.ts'

const toggle = ($) => $.command.run({ command: 'hey-status', args: '' })
const PANEL_ELSEWHERE = /terminal/

// Golden

for (const surface of ['terminal', 'desktop', 'mobile']) {
  test(`on ${surface}, the panel opens by itself until dotHey is ready`, async ($, on) => {
    const opens: any[] = []
    session(on, { surfaces: [surface], opens, status: () => SETTING_UP, answers: answering() })
    await start($, surface)
    expect(opens).toMatchObject([{ id: PANE_ID }])
  })

  test(`on ${surface}, /hey-status opens it`, async ($, on) => {
    const opens: any[] = []
    session(on, { surfaces: [surface], opens, status: () => READY, answers: answering() })
    await start($, surface)
    await toggle($)
    expect(opens).toHaveLength(1)
  })
}

test('a terminal beside VS Code still draws the panel', async ($, on) => {
  const opens: any[] = []
  session(on, { surfaces: ['terminal', 'vscode'], opens, status: () => READY, answers: answering() })
  await start($)
  await toggle($)
  expect(opens).toHaveLength(1)
})

// Edge

test('a surface attaching later opens the panel the start held back', async ($, on) => {
  const opens: any[] = []
  const surfaces: string[] = []
  session(on, { surfaces, opens, status: () => SETTING_UP, answers: answering() })
  await start($)
  expect(opens).toEqual([])
  surfaces.push('desktop')
  await $.session.attach({ surface: 'desktop', clientId: 'desktop:default' })
  expect(opens).toMatchObject([{ id: PANE_ID }])
})

test('a surface attaching opens nothing the session never wanted open', async ($, on) => {
  const opens: any[] = []
  const surfaces: string[] = []
  session(on, { surfaces, opens, status: () => READY, answers: answering() })
  await start($)
  surfaces.push('desktop')
  await $.session.attach({ surface: 'desktop', clientId: 'desktop:default' })
  expect(opens).toEqual([])
})

// Adversarial

for (const surface of ['vscode', 'some-editor']) {
  test(`on ${surface} alone, the panel never opens by itself`, async ($, on) => {
    const opens: any[] = []
    const toasts: string[] = []
    session(on, { surfaces: [surface], opens, toasts, status: () => SETTING_UP, answers: answering() })
    await start($, surface)
    await emit($, 'hey.work.stage.started stage=specifying')
    expect(opens).toEqual([])
    expect(toasts.some((text) => PANEL_ELSEWHERE.test(text))).toBe(false)
  })

  test(`on ${surface} alone, /hey-status says where the panel shows instead of opening it`, async ($, on) => {
    const opens: any[] = []
    const toasts: string[] = []
    session(on, { surfaces: [surface], opens, toasts, status: () => READY, answers: answering() })
    await start($, surface)
    await toggle($)
    expect(opens).toEqual([])
    expect(toasts.some((text) => PANEL_ELSEWHERE.test(text))).toBe(true)
  })
}

test('VS Code attaching opens nothing', async ($, on) => {
  const opens: any[] = []
  const surfaces: string[] = []
  session(on, { surfaces, opens, status: () => SETTING_UP, answers: answering() })
  await start($)
  surfaces.push('vscode')
  await $.session.attach({ surface: 'vscode', clientId: 'vscode:default' })
  expect(opens).toEqual([])
})

test('work that starts in VS Code says so in a toast, as no panel opens', async ($, on) => {
  const toasts: string[] = []
  session(on, { surfaces: ['vscode'], toasts, status: () => READY, answers: answering() })
  await start($, 'vscode')
  await emit($, 'hey.work.stage.started stage=specifying')
  expect(toasts.some((text) => text.startsWith('dotHey: '))).toBe(true)
})
