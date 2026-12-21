// The declared reactions (events.json listeners) that aren't drawings:
// toast, log, step (empty clears it), stepOfRow (the row's title), refresh, working (the spinners turn),
// hide (the event's reply, in focus), process (the work is a process) and
// card (the process is done, with the fields its results card shows). Pure:
// effects out.

export const declared = {
  name: 'declared',
  handle(event, reaction, context) {
    const effects = []
    if (reaction.toast) effects.push({ type: 'toast', text: reaction.toast })
    if (reaction.log) effects.push({ type: 'log', text: reaction.log })
    if (reaction.step != null) effects.push({ type: 'step', text: context.steps[reaction.step] || reaction.step })
    // A skill's: what it does, which gives way to the stage in progress
    if (reaction.stepOfRow && reaction.row?.title) effects.push({ type: 'step', text: reaction.row.title, givesWay: true })
    if (reaction.refresh) effects.push({ type: 'refresh' })
    if (reaction.working != null) effects.push({ type: 'working', isWorking: reaction.working })
    if (reaction.hide && event.payload.id) effects.push({ type: 'hide', id: event.payload.id })
    if (reaction.process) effects.push({ type: 'process' })
    if (reaction.card) effects.push({ type: 'card', fields: { ...event.payload } })
    return effects
  },
}
