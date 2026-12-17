// The declared reactions (events.json listeners) that aren't drawings:
// toast, log, step (empty clears it), refresh, working (the spinners turn),
// hide (the event's reply, in focus). Pure: effects out.

export const declared = {
  name: 'declared',
  handle(event, reaction, context) {
    const effects = []
    if (reaction.toast) effects.push({ type: 'toast', text: reaction.toast })
    if (reaction.log) effects.push({ type: 'log', text: reaction.log })
    if (reaction.step != null) effects.push({ type: 'step', text: context.steps[reaction.step] || reaction.step })
    if (reaction.refresh) effects.push({ type: 'refresh' })
    if (reaction.working != null) effects.push({ type: 'working', isWorking: reaction.working })
    if (reaction.hide && event.payload.id) effects.push({ type: 'hide', id: event.payload.id })
    return effects
  },
}
