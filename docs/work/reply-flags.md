---
title: Reply flags
description: Options that change the length or the location of a reply.
order: 3
---

# Reply flags

Agents end every turn as with `--short` by default: dotHey adds it to each message unless it holds a verbose level, and points out a report followed by more text. Flags shape only that final reply. To change a single reply, add one of these flags to your message:

| Flag | Result |
|---|---|
| `--short` or `--s` | Only the result and any obstacles |
| `--verbose` or `--v` | A reply with more detail, and text after a report |
| `--vv` | The work explained: its reasons and key details |
| `--vvv` | The full detail of the work |
| `--xray` or `--x` | A reply in an [xray](xrays.md), which is a file for longer discussions. You can also use it to move the current conversation to one |
| `--chat` | The open questions of an xray, in the chat |
