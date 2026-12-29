// The tasks Claude leaves in the background: an entry as one starts, from its
// call's own result, and another as it ends, from the notification Claude Code
// draws. Only their fields say so, never a text. Pure functions.

import { plainText } from './card.js'

// The view of the step that tells a task started, drawn apart from the others.
export const BACKGROUND_VIEW = 'background'
export const STARTED = 'Background task started'

const LAUNCHED = ['async_launched', 'remote_launched']
// How a task ended, by the status its notification gives.
const ENDINGS = new Map([
  ['completed', { title: 'Background task done', role: 'success', icon: 'success' }],
  ['failed', { title: 'Background task failed', role: 'error', icon: 'error', isError: true }],
  ['killed', { title: 'Background task stopped', role: 'muted', icon: 'background' }],
])

// Whether a call's <output> says its work goes on in the background.
export const isLaunched = (output) => Boolean(output?.backgroundTaskId) || LAUNCHED.includes(output?.status)

// What a task is called: <known>, dotHey's title for its work, else the
// description Claude gave its call, else its command.
export const taskName = (input, known) => plainText(known || input?.description || input?.command)

// The entry of the task a message's <props> say ended, <name> being what its
// start was called; null when they tell of no end.
export function endingOf({ origin, task, text }, name) {
  const ending = origin?.kind === 'task-notification' ? ENDINGS.get(task?.status) : undefined
  if (!ending) return null
  // Claude Code's words carry the exit code, and the name when it isn't known
  return { ...ending, name, ms: task.durationMs, note: ending.isError || !name ? plainText(text) : '' }
}
