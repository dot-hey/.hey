---
title: UI components
description: Ready-made components for interactive commands, with plain text for agents and scripts.
order: 9
---

# UI components

`framework.ui.*` provides ready-made components for interactive commands, such as menus, confirmations, and progress bars. Agents, CI, and scripts receive the same content as plain text, without any additional work on your part.

Load only the components that you need: `hey::use framework.ui.select framework.ui.progress`.

- **Questions:** `select` and `checkbox` print the answer, and `confirm` returns it as an exit status. Without a person to answer, all three return 1, so provide an option in your command as an alternative.
- **Canceling:** Esc, `q`, or Ctrl-C stops the command with status 130. To suggest next steps when this happens, call `framework.ui.screen::on_cancel <step>...` beforehand.
- **Appearance:** all icons, colors, and sizes come from dotHey's theme. To change a value for a single call, set its variable, as in `UI_PROGRESS_STYLE=fat framework.ui.progress::show 3 6`. To use plain text everywhere, set `HEY_UI=plain`.
- **Preview:** `bash hey tui:view` displays all components, `bash hey tui:view select,progress` runs specific ones, and `bash hey tui:view all` runs them all.

## banner

Displays a title and a subtitle in a box.

```bash
framework.ui.banner::show "dotHey setup" "Let's link your harnesses."
```

```text
╭──────────────────────────────╮
│  dotHey setup                │
│  Let's link your harnesses.  │
╰──────────────────────────────╯
```

## box

`box::show <title> <line>...` displays lines in a box. For a box without a title, use `""`. `box::wrap <title> <input> [argument...]` displays a question in a box.

```bash
framework.ui.box::show "WHAT'S LINKED" "Claude Code: 12 skills" "Cursor: 12 skills"
picked=$(framework.ui.box::wrap "SELECT ANY" framework.ui.checkbox::ask "Which skills?" review deploy)
```

```text
╭──────────────────────────╮
│  WHAT'S LINKED           │
│                          │
│  Claude Code: 12 skills  │
│  Cursor: 12 skills       │
╰──────────────────────────╯
```

## message

Displays a message with up to two additional lines. For `error`, the additional lines are the next steps.

```bash
framework.ui.message::success "Linked dotHey to Claude Code." "Your skills show up there now."
framework.ui.message::info "Cursor reads the same skills."
framework.ui.message::warning "Codex has no agents folder yet."
framework.ui.message::error "Couldn't read .hey/hey.json." "Check that the file is valid JSON."
```

```text
✓ Linked dotHey to Claude Code.
   Your skills show up there now.
i Cursor reads the same skills.
! Codex has no agents folder yet.
✗ Couldn't read .hey/hey.json.
   → Check that the file is valid JSON.
```

## list

Displays items in a list. `list::item` displays a single item with an optional note.

```bash
framework.ui.list::item "Claude Code" "detected"
framework.ui.list::show Cursor Codex
```

```text
  • Claude Code  (detected)
  • Cursor
  • Codex
```

## rule

Displays a horizontal line, as wide as the terminal or with the width that you specify.

```bash
framework.ui.rule::show 20
```

```text
────────────────────
```

## select

Asks the user to choose one option, and prints it.

```bash
harness=$(framework.ui.select::ask "Which harness do you use most?" "Claude Code" Cursor Codex) || exit
```

```text
Which harness do you use most?
› ◉ Claude Code
  ○ Cursor
  ○ Codex
↑/↓ move · Enter selects
```

After the answer, only one line remains: `Which harness do you use most? › Claude Code`.

## checkbox

Asks the user to choose any number of options, and prints one per line.

```bash
skills=$(framework.ui.checkbox::ask "Which skills should we link?" review deploy release) || exit
```

```text
Which skills should we link?
  ☑ review
› ☐ deploy
  ☑ release
↑/↓ move · Space toggles · Enter confirms
```

## confirm

Asks a yes or no question, with `y` or `n` as the default answer. Returns 0 for yes.

```bash
framework.ui.confirm::ask "Link Cursor too?" y && link_cursor
```

```text
Link Cursor too?  ›  Yes   No
```

The selected answer is highlighted in green or red, or with brackets if colors aren't available. After the answer, only one line remains: `Link Cursor too? › Yes`.

## progress

`progress::show <done> <total> [label]` displays the progress of an operation. Call it after each step to update the display. `UI_PROGRESS_STYLE` can be `thin` (the default), `fat`, or `count`.

```bash
for ((done = 1; done <= total; done++)); do
  link_one "$done"
  framework.ui.progress::show "$done" "$total" "Linking"
done
```

```text
Linking  ━━━━━━━━━━──────────   50%      thin
Linking  ██████████░░░░░░░░░░   50%      fat
Linking  10/20                           count
```

## steps

`steps::run <label> <function> <item>...` calls a function for each item and highlights the current one. If a call fails, it stops and returns the exit status of that call. With an empty label, it displays only the steps. To control the process yourself, use `steps::show <current> <label> <item>...`.

With `UI_STEPS_CURRENT=loader`, `steps::run` displays an animated icon next to the current item.

```bash
link() { link_one "$1"; }
UI_STEPS_CURRENT=loader framework.ui.steps::run "Linking" link skills agents rules
```

```text
Linking:
  ✓ skills
  ◐ agents
  • rules
```

## spinner

Displays an animated icon next to a label while a command runs. Any errors from the command are printed at the end. With `UI_SPINNER_PLACE=before`, the icon is before the label, and a check replaces it when the command succeeds.

```bash
framework.ui.spinner::run "Downloading dotHey…" download "$version"
```

```text
Downloading dotHey… ◐
```
