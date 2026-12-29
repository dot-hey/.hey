// What kind of turn the main conversation is in, from what Claude Code reports
// alone: a chat (no tool call yet), a task (a tool call came), or a process (one
// came with a workflow under way, which lasts across turns until it finishes).
// Never read from what a reply says. Pure: state in, state out.

export const CHAT = 'chat'
export const TASK = 'task'
export const PROCESS = 'process'

// The state before any turn: no process under way.
export const initial = () => ({ kind: CHAT, isProcess: false, hasCalls: false })

// A turn starts as a chat, a process under way or not.
export function turnStarted(state) {
  return { ...state, kind: CHAT, hasCalls: false }
}

// The main conversation made a tool call: a chat goes on with the process
// under way, or becomes a task.
export function called(state) {
  return { ...state, kind: state.kind !== CHAT ? state.kind : state.isProcess ? PROCESS : TASK, hasCalls: true }
}

// A workflow started: the turn, and those after it, are a process.
export function processStarted(state) {
  return { ...state, kind: PROCESS, isProcess: true }
}

// The process finished: the turn stays one until it ends, the next ones don't.
export function processFinished(state) {
  return { ...state, kind: PROCESS, isProcess: false }
}

// Whether <state> is drawn by dotHey: a task or a process.
export const isTakenOver = (state) => state.kind !== CHAT
