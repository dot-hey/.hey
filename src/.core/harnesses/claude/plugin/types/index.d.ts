// What dotHey's mod keeps for the session in $.state: what it shows, so a
// reload of its code finds it as it was (f010), the panel's tab too (f011),
// and the record of the work (f014).
declare module 'claude-code' {
  interface PluginState {
    dothey: {
      snapshot: {
        mode: string
        stages: { owner: string; title: string; planned: string[]; current: string; reached: string[] }
        process: boolean
        isPaneOpen: boolean
        tab?: string
      }
    }
  }
}
