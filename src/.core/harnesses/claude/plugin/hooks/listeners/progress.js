// The stages listener, which holds the record of the work: what it is, the
// stages planned, and those it reached. Events move it as their reactions
// declare ({ stage, plan, process }), and all the interface shows of progress
// is drawn from it (f014). Pure: state in, effects out.

import { plainText } from '../lib/card.js'

// Who sets the stages: a dotHey skill, or the agent's plan; empty for work
// with neither, which ends with its turn.
export const PROCEDURE = 'procedure'
export const PLAN = 'plan'
export const DONE = 'done'

export const initial = () => ({ owner: '', title: '', planned: [], current: '', reached: [] })
export const indexOf = (stages, id) => stages.findIndex((stage) => stage.id === id)
export const labelOf = (stages, id) => stages.find((stage) => stage.id === id)?.label || ''

// Whether a procedure or a plan is under way, and whether it has a stage to show.
export const isOpen = (state) => Boolean(state.owner) && state.current !== DONE
export const isUnderWay = (state) => isOpen(state) && Boolean(state.current || state.planned.length)

// <saved> as a record of the work, or null when it's none the mod would write.
export function restored(saved) {
  const state = { ...initial(), ...saved }
  const isIds = (value) => Array.isArray(value) && value.every((id) => typeof id === 'string')
  const isRecord = ['', PROCEDURE, PLAN].includes(state.owner) && typeof state.title === 'string' && typeof state.current === 'string' && isIds(state.planned) && isIds(state.reached)
  return isRecord ? { owner: state.owner, title: state.title, planned: [...state.planned], current: state.current, reached: [...state.reached] } : null
}

function moveTo(state, id) {
  if (!id || state.current === id) return state
  return { ...state, current: id, reached: state.reached.includes(id) ? state.reached : [...state.reached, id] }
}

// The state after a { to, via, after, outside } reaction. Where no procedure
// sets the stages, "outside" says where the work goes. Otherwise a stage with
// "after" (inferred from activity, such as a changed file) never starts the
// work and moves it only once it has got that far; any other starts it when
// nothing is in progress. "via" passes through a stage on the way.
function next(stages, state, stage) {
  if (stage.outside && state.owner !== PROCEDURE) return outside(stages, state, stage.outside)
  if (indexOf(stages, stage.to) < 0) return state
  const isIdle = !state.current || state.current === DONE
  if (stage.after && (isIdle || indexOf(stages, state.current) < indexOf(stages, stage.after))) return state
  const isOver = state.current === DONE || (state.owner === PROCEDURE && stages[indexOf(stages, stage.to)].startsOver)
  const from = isOver ? { ...state, current: '', reached: [] } : state
  return moveTo(stage.via ? moveTo(from, stage.via) : from, stage.to)
}

// The state after a fact, where the facts alone move the work.
function outside(stages, state, { to, then = {}, isFirst = false }) {
  if (state.current === DONE || (isFirst && state.current)) return state
  const passed = Object.keys(then).find((id) => state.reached.includes(id))
  const target = passed ? then[passed] : to
  return indexOf(stages, target) < 0 ? state : moveTo(state, target)
}

// The state with <plan> ({ owner, title, stages }) in it. The same title
// changes the plan under way: the stages reached stay, and the new ones take
// the place of those still to come. Another one starts from nothing.
function withPlan(stages, state, plan) {
  const wanted = String(plan.stages || '').split(',').map((id) => id.trim())
  const planned = [...new Set(wanted)].filter((id) => stages.some((stage) => stage.id === id && (stage.guide || plan.owner === PROCEDURE)))
  if (!planned.length) return state
  const title = plainText(plan.title)
  const isSame = isOpen(state) && state.title === title
  if (isSame) return { ...state, planned: [...new Set([...state.planned.filter((id) => state.reached.includes(id)), ...planned])] }
  // What a turn did before its plan is part of the work
  const from = state.owner ? initial() : state
  return { ...from, owner: plan.owner, title, planned }
}

// The state with a procedure under way, called <title>: a stage of the plan
// or of the procedure it runs in, when there's one with a plan.
function withProcedure(state, title) {
  if (isOpen(state)) return state.planned.length || !title ? state : { ...state, title }
  return { ...(state.owner ? initial() : state), owner: PROCEDURE, title }
}

// The stages to show, in dotHey's order: those reached, and those planned.
export const shown = (stages, state) => stages.filter((stage) => state.planned.includes(stage.id) || state.reached.includes(stage.id))

// How much of the plan is reached, { done, total }; null with no plan, as
// nothing else gives a total.
export function progressOf(state) {
  if (!state.planned.length) return null
  return { done: state.planned.filter((id) => state.reached.includes(id)).length, total: state.planned.length }
}

// The work in a few words: "2/3 Coding", its count only with a plan.
export function summary(stages, state) {
  const count = state.current === DONE ? null : progressOf(state)
  return [count ? count.done + '/' + count.total : '', labelOf(stages, state.current) || state.title].filter(Boolean).join(' ')
}

export const progress = {
  name: 'progress',
  handle(event, reaction, context) {
    const { stages, state: before } = context
    let state = before
    if (reaction.plan) state = withPlan(stages, state, reaction.plan)
    // A skill's row says what its work is; a stage's says only the stage
    else if (reaction.process) state = withProcedure(state, reaction.stepOfRow ? plainText(reaction.row?.title) : '')
    if (reaction.stage) state = next(stages, state, reaction.stage)
    if (state === before) return []
    const effects = [{ type: 'stage', state }]
    // The plan took the place of other work, whose facts aren't its own
    if (reaction.plan && isOpen(before) && state.title !== before.title) effects.unshift({ type: 'restart' })
    const isNews = state.owner && state.current && !before.reached.includes(state.current)
    if (isNews && !context.isPanelOpen) effects.push({ type: 'toast', text: 'dotHey: ' + summary(stages, state) })
    return effects
  },
}
