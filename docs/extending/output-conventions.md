---
title: Output conventions
description: Printing messages that are clear to users and agents.
order: 8
---

# Output conventions

Print all messages with `framework.console.output` instead of `echo`. It hides secrets, adds colors at a terminal, and keeps the text plain for agents.

```bash
framework.console.output::success "Seeded the database."                  # ✓
framework.console.output::error "Couldn't reach the API." "Please check apiUrl in .hey/hey.json."
framework.console.output::fail  "Couldn't reach the API." "Please try again later."   # and exits
framework.console.output::warn  "The API is slow today."                  # !
framework.console.output::info  "Pushing to staging…"                     # i
framework.console.output::next  "Run it again with --fresh."              # →
framework.console.output::entry green "$UI_MARK_ADDED" ".agents/skills/acme-review"    # an item in a list of changes
```

## Writing messages

- **Keep messages short.** Describe what happened in one line, and add one next step if the user needs it.
- **Be friendly and clear.** Write "Couldn't…", "Please…", and "Do you want to…?". Avoid "Invalid", "Error:", and "the user".
- **Write commands, paths, and values as they are,** such as `bash hey link`, `.hey/hey.json`, and `"value"`. dotHey highlights them automatically at a terminal.
- **Ask questions with `framework.console.prompt::confirm`.** It requires a terminal, so provide an option that answers the question for agents and scripts.
- **If an action requires a person,** end the message with `"$OUTPUT_MANUAL_RUN bash hey <command>"`. dotHey adapts the text for users and agents.

## Styling

You can also style text yourself, and combine styles freely:

| Level | Functions |
|---|---|
| Basic styles | `bold`, `italic`, `dim`, `red`, `green`, `yellow`, `blue`, `cyan`, `gray`, `light_blue`, or `style <name> <text>` |
| Types of text | `path`, `command`, `value`, `setting`, `code`, `heading`, `note` |
| Messages | `success`, `error`, `fail`, `warn`, `info`, `next`, `entry`, `change`, `title` |

```bash
framework.console.output::warn "Kept $(framework.console.output::path "$file"); see $(framework.console.output::command "bash hey link -v")."
framework.console.output::line "$(framework.console.output::bold acme/widgets) $(framework.console.output::note "from ./widgets")"
```

Styled text displays correctly only when you print it with the functions in this module. To print it in any other way, such as with `read -p`, convert it first with `framework.console.output::render <descriptor> <text>`.
