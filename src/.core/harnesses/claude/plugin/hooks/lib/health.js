// What the mod knows of its own health: the runs of bash hey it depends on
// that failed, each told once until it works again, and whether the
// organization's settings keep some of its hooks from running. Pure: runs in,
// notices out.

// What the panel says where an organization's managed settings are there:
// Claude Code then runs none of the mod's hooks on its settings hook events,
// which these notices come from.
export const RESERVED = "Your organization's settings keep the put-back files, background tasks and instructions notices off here"

// A run's failure, in a few words: <run> as $.process.run answered it, or the
// <error> it rejected with.
export function failureOf(run, error) {
  if (error) return String(error?.message || error).split('\n')[0]
  if (run.exitCode !== 0) return 'exit status ' + run.exitCode
  return 'its output is no JSON'
}

// The failures known, by command, and what to say of each.
export function createHealth() {
  const failing = new Map()
  return {
    // A run of <args> failed with <reason>: what to tell, or null when it's
    // already been told.
    failed(args, reason) {
      const command = args[0] || ''
      if (failing.has(command)) return null
      failing.set(command, { args, reason })
      return "dotHey couldn't run bash hey " + args.join(' ') + ' (' + reason + '). To see why, run it in a terminal.'
    },
    // A run of <args> worked: its failure, if any, is over.
    worked(args) {
      failing.delete(args[0] || '')
    },
    // The panel's notices, one per failing command.
    notices: () => [...failing.values()].map(({ args, reason }) => ({ role: 'error', icon: '✗', text: 'bash hey ' + args[0] + ' failed (' + reason + '): run bash hey ' + args.join(' ') })),
  }
}
