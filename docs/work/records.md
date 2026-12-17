---
title: Records
description: The numbered documents for your features, decisions, notes, and tasks.
order: 4
---

# Records

Records preserve the knowledge that would otherwise disappear with a chat: what you're building, what you've decided, and what remains to be done. Each record is a numbered Markdown file in `.hey/`. The commands assign the number and the file name for you.

| Record | File | Command |
|---|---|---|
| Feature | `Features/fNNN--slug.md` | `bash hey features:create` |
| Decision | `Decisions/dNNN--slug.md` | `bash hey decisions:create` |
| Note | `Notes/nNNN--slug.md` | `bash hey notes:create` |
| [Xray](xrays.md) | `Xrays/xNNN--slug.md` | `bash hey xrays:create` |
| Task | `Tasks/tNNN--slug.md`, or a GitHub issue | `bash hey tasks:create` |

You rarely need to run these commands yourself. Describe what you need, and your agent creates the record.

## Features

A feature record contains the specification: the expected behavior, the constraints, and the related decisions. Later, it also includes the implementation plan. Each section of the template has its own option:

```sh
bash hey features:create "Password reset" \
  --description "Lets a user reset a forgotten password by email." \
  --specification "Given a registered user… When… Then…" \
  --related-features 7
```

## Decisions

A decision record contains a rule that your project has agreed on, in one clear sentence: *"We keep the session JWT in an httpOnly cookie."* It also links to the decisions that influenced it and the features it affects.

```sh
bash hey decisions:create "JWT in httpOnly cookie" \
  --statement "We keep the session JWT in an httpOnly cookie." \
  --explanation "Every authenticated response sets it as one." \
  --status accepted --influenced-by 002 --impacts 7

bash hey decisions:impact 002,005                  # the features that cite these decisions
bash hey decisions:impact --term session,jwt       # the documents that mention these terms
bash hey decisions:citers 004                      # the decisions that refer to 004
bash hey decisions:update 002 --status superseded --by 007
bash hey decisions:check                           # checks the links between decisions
```

## Notes

A note saves an idea for later, without any commitment. If you don't provide a name, dotHey assigns a random one, such as `swift-otter`.

```sh
bash hey notes:create "Cache idea"
```

## Tasks

You can keep your tasks as files in `.hey/Tasks/` or as GitHub issues with the `task` label. Choose the option you prefer with `bash hey tasks:initialize`. The commands work the same way with both.

```sh
bash hey tasks:create "Throttle failed logins" --description "Brute-force attempts aren't throttled."
bash hey tasks:list --status todo,doing --sort updated --order desc
bash hey tasks:doing t004
bash hey tasks:update t004 --done-when "- [x] lock after 5" --status done
```
