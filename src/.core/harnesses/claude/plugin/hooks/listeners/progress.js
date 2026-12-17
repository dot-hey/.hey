// The stages listener: an event whose reaction names a stage ({ to, via,
// after }) moves the work there, with a toast while the status panel is
// closed. Pure: state in, effects out.

export const initial = () => ({ current: '', reached: [] })
export const indexOf = (stages, id) => stages.findIndex((stage) => stage.id === id)
export const labelOf = (stages, id) => stages.find((stage) => stage.id === id)?.label || ''

function moveTo(state, id) {
  if (!id || state.current === id) return state
  return { current: id, reached: state.reached.includes(id) ? state.reached : [...state.reached, id] }
}

// The state after a { to, via, after } reaction. A stage with "after"
// (inferred from activity, such as a test run) never starts the work and
// moves only once it has got that far; any other starts it when nothing is
// in progress, and the first stage starts it over. "via" passes through a
// stage on the way.
export function next(stages, state, stage) {
  if (!stage?.to || indexOf(stages, stage.to) < 0) return state
  const idle = !state.current || state.current === 'done'
  if (stage.after) {
    if (idle || indexOf(stages, state.current) < indexOf(stages, stage.after)) return state
    return moveTo(stage.via ? moveTo(state, stage.via) : state, stage.to)
  }
  if (idle || indexOf(stages, stage.to) === 0) return moveTo(stage.via ? moveTo(initial(), stage.via) : initial(), stage.to)
  return moveTo(stage.via ? moveTo(state, stage.via) : state, stage.to)
}

export function summary(stages, state) {
  return state.current ? indexOf(stages, state.current) + 1 + '/' + stages.length + ' ' + labelOf(stages, state.current) : ''
}

export const progress = {
  name: 'progress',
  handle(event, reaction, context) {
    if (!reaction.stage) return []
    const state = next(context.stages, context.state, reaction.stage)
    if (state === context.state) return []
    const moved = [{ type: 'stage', state }]
    return context.isPanelOpen ? moved : [...moved, { type: 'toast', text: 'dotHey: ' + summary(context.stages, state) }]
  },
}
