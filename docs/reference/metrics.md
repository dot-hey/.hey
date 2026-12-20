---
title: bash hey metrics:*
description: Every metrics command, with its usage, options, and examples.
order: 7
---

# bash hey metrics:*

## `metrics:show`

Show what a recorded session took and cost.

```text
Shows the numbers of a session stored in the activity log: its turns, time,
cost and tokens, its tools and permissions, and dotHey's part in it.

Usage:
  bash hey metrics:show [<session>] [--json]

Arguments:
  <session>    The session's id (default: the latest one stored).

Options:
  --json       Optional. Print {"session", "harness", "turns", "durationMs",
               "cost": {"usd"}, "tokens": {"read", "written", "new", "output"},
               "tools", "permissions": {"asked", "allowed"}, "features",
               "skills", "refusals", "reminders", "addedMs", "overlaps",
               "missing"}; what the log doesn't have is null.
  -h, --help   Show this help.

Examples:
  bash hey metrics:show
  bash hey metrics:show --json

Notes:
  - Sessions are stored while metrics.log is on, after bash hey link.
  - The cost is Claude Code's own estimate, not a bill.
  - Overlapping instructions are named for you to compare, never judged.
```
