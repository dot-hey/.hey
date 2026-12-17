// dotHey's design tokens for the mod, mirroring framework/ui/theme.sh (the
// CLI's): the same icons, tones and text roles, so both interfaces read as
// one. Colors are names every surface knows.

export const ICONS = {
  success: '✓',
  error: '✗',
  warning: '!',
  info: 'i',
  next: '→',
  bullet: '•',
  separator: '•',
  current: '●',
  pending: '○',
  done: '✓',
  brand: '◆',
  added: '+',
}

// Text roles: what a piece of text is, and how it's drawn.
export const ROLES = {
  title: { weight: 'semibold' },
  heading: { color: 'blue', weight: 'semibold' },
  text: {},
  secondary: { dimColor: true },
  muted: { dimColor: true },
  command: { weight: 'semibold' },
  path: { color: 'gray' },
  code: { color: 'cyan' },
  value: { italic: true },
  note: { color: 'blueBright', italic: true },
  brand: { color: 'magenta', weight: 'semibold' },
  success: { color: 'green', weight: 'semibold' },
  error: { color: 'red', weight: 'semibold' },
  warning: { color: 'yellow', weight: 'semibold' },
  info: { color: 'blueBright', weight: 'semibold' },
  next: { color: 'magenta', weight: 'semibold' },
  // Claude Code's own activity, marked apart from dotHey's
  native: { dimColor: true },
  nativeBadge: { inverse: true, dimColor: true },
}

// The border and accent of dotHey's cards.
// The frames of the spinner on the stage in progress.
export const SPINNER = ['⠋', '⠙', '⠹', '⠸', '⠼', '⠴', '⠦', '⠧', '⠇', '⠏']

export const CARD = { borderStyle: 'round', borderColor: 'magenta', paddingX: 1 }
export const PANEL = { borderStyle: 'single', borderColor: 'magenta', paddingX: 1 }
