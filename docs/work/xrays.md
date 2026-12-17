---
title: Xrays
description: Detailed discussions in a file, where you can answer each point separately.
order: 5
---

# Xrays

Some topics are too complex for a chat. An xray moves the discussion to a file, with numbered topics, questions, and proposals. Each point has its own line, so you can answer it directly below.

Agents create an xray when a discussion has several questions or options. To request one, add `--x` to your message.

```markdown
## I. ⚠️ Caching

### 1. Where should we cache rendered pages?

**Propositions:**

- [ ] A — At the edge (recommended)
- [ ] B — In the app

**Discussion:**

1. 🤖 The edge keeps origin load flat during spikes.
2. 🤖 🛎️ Do we need per-user pages cached too?
   1. Only for logged-out users.

**Outcome:** A, logged-out pages only → [d012](../Decisions/d012--edge-cache.md)
```

| Symbol | Meaning |
|---|---|
| 🤖 | A point written by the agent. Your points don't need a symbol |
| 🛎️ | A point that needs a reply |
| `[ ]` and `[x]` | A pending action and a completed one |

To mention a specific point, use its number, such as `I1--2.1`. From another file or the chat, include the xray as well: `x004 I1--2.1`.

The agent answers in the file and sends you its path in the chat. If you can't open the file, add `--chat` to your message to see the open questions in the chat.
