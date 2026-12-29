// dotHey's design tokens for the mod, mirroring framework/ui/theme.sh (the
// CLI's): the same icons and text roles. Color only says what something means:
// a result as a whole, green or red, and a question, yellow; all other text
// keeps Claude Code's own colors, and weight and dimming carry the rest.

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
  removed: '-',
  step: '⏺',
  item: '└',
  command: '•',
  finished: '✅',
  failed: '❌',
  question: '?',
  answer: '›',
}

// The semantic colors, by role, from Claude Code's theme names, so every theme
// keeps them readable: green, red and yellow, and one for information.
export const COLORS = {
  success: 'success',
  done: 'success',
  added: 'success',
  error: 'error',
  removed: 'error',
  warning: 'warning',
  info: 'suggestion',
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
  success: { weight: 'semibold', color: COLORS.success },
  outcome: { color: COLORS.success },
  question: { weight: 'semibold', color: COLORS.warning },
  error: { weight: 'semibold', color: COLORS.error },
  warning: { weight: 'semibold' },
  info: { weight: 'semibold' },
  next: { weight: 'semibold' },
}

// The frames of the spinner on the work in progress.
export const SPINNER = ['◜', '◝', '◞', '◟']

// The background of the panel's open tab and of its buttons (f011), from
// Claude Code's own palette, so every theme keeps it readable.
export const FILL = { backgroundColor: 'userMessageBackground' }

// The backgrounds of the transcript, from the same palette: an integration's
// label, what the person typed, and Claude's answer, on another. SPACED is the
// blank line below a message, to match the one above it.
export const LABEL = { ...FILL, weight: 'semibold' }
export const SPACED = { paddingBottom: 1 }
export const MESSAGE = { ...FILL, ...SPACED, paddingX: 1 }
export const ANSWER = { ...SPACED, backgroundColor: 'bashMessageBackgroundColor', paddingX: 1 }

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
