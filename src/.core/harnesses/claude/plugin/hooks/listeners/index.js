// dotHey's coded listeners. Each is { name, handle(event, reaction, context) }
// returning effects ({ type: stage | restart | toast | log | step | refresh |
// working | hide | process | card, ... }), which the mod applies; none of them reaches the mods API. To add one,
// write its file here and list it below.

import { declared } from './declared.js'
import { progress } from './progress.js'

export const listeners = [progress, declared]

// Every effect the listeners give for <events>, in order, the stages state
// carried from one to the next.
export function handle(compiled, events, context, reactionTo) {
  const effects = []
  let state = context.state
  for (const event of events) {
    const reaction = reactionTo(compiled, event)
    for (const listener of listeners) {
      for (const effect of listener.handle(event, reaction, { ...context, state })) {
        if (effect.type === 'stage') state = effect.state
        effects.push(effect)
      }
    }
  }
  return effects
}
