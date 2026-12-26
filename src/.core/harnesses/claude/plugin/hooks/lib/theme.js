// dotHey's design tokens for the mod, mirroring framework/ui/theme.sh (the
// CLI's): the same icons and text roles. No role sets a color: Claude Code's
// defaults keep it readable in every theme, and weight, dimming and icons
// carry the meaning.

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
  step: '⏺',
  item: '└',
  question: '?',
  answer: '›',
}

// Text roles: what a piece of text is, and how it's drawn.
export const ROLES = {
  title: { weight: 'semibold' },
  heading: { weight: 'semibold' },
  text: {},
  secondary: { dimColor: true },
  muted: { dimColor: true },
  command: { weight: 'semibold' },
  path: { dimColor: true },
  code: {},
  value: { italic: true },
  note: { italic: true },
  brand: { weight: 'semibold' },
  success: { weight: 'semibold' },
  error: { weight: 'semibold' },
  warning: { weight: 'semibold' },
  info: { weight: 'semibold' },
  next: { weight: 'semibold' },
}

// The frames of the spinner on the stage in progress.
export const SPINNER = ['⠋', '⠙', '⠹', '⠸', '⠼', '⠴', '⠦', '⠧', '⠇', '⠏']

// The background of the panel's open tab and of its buttons (f011), from
// Claude Code's own palette, so every theme keeps it readable.
export const FILL = { backgroundColor: 'userMessageBackground' }

// The panel's tabs, as a web page's: a closed one gray on dark gray, the open
// one and the one under the pointer white on black, the open one bold.
export const TAB = {
  idle: { backgroundColor: '#3a3a3a', color: '#b0b0b0' },
  active: { backgroundColor: '#000000', color: '#ffffff' },
}

// The results card's border, and the panel's spacing: the panel is never
// framed.
export const CARD = { borderStyle: 'round', paddingX: 1 }
export const PANEL = { paddingX: 1 }

// The surfaces that draw the panel as built (f011): a terminal, wherever it
// runs, and the Claude apps. An editor's own interface (vscode) and any surface
// added later stay without it until listed here.
export const PANEL_SURFACES = ['terminal', 'desktop', 'mobile']
export const PANEL_ELSEWHERE = "dotHey: the status panel shows in a terminal or the Claude apps, not here."
