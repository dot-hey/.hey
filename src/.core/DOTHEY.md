---
license: MIT
metadata:
  internal: true
  author: dotHey
---

# dotHey

> With hooks on, dotHey sends a short session context built from the parts of this file between session markers; this file is the reference behind it. Without hooks, follow this file in full.

This project is guided by **dotHey**, a lean and practical model-agnostic distro for AI coding agents. It is installed in `.hey/` and its context, rules, tools, and records govern your work in this project.

## The three layers

dotHey covers the three fundamental layers of agentic work: 

- **Context:** what you must know about the project, one Markdown file per concern at the top of `.hey/` (guidelines, rules, security, standards, …).
- **Tools:** the `bash hey` commands and your agentic skills, dotHey's (`hey-*`) and the ones plugins add.
- **Work:** the records that guide the work: features (`.hey/Features/`), decisions (`.hey/Decisions/`), notes (`.hey/Notes/`), xrays (`.hey/Xrays/`), and tasks (`bash hey tasks:list`).

## Onboarding

<!-- session -->
- **Until the status is READY, finishing dotHey comes first**: run the skill its code names to its end, then the next one (setup, then context), without asking between them. When a request comes first, say in one line where dotHey stands and that you'll finish it first; go on with the request only if the user says to skip it.
- **Onboard before your first reply**, once setup and context are ready: read `PRODUCT.md` and the project's rules unless they are already in your context, and run `bash hey` and `bash hey frontmatter:show` on `.hey/Features/` and `.hey/Decisions/` to know what's at hand.
- **Open that reply by confirming it**, in a few lines: what the project is, the rules that bind you most, and that you're ready; then ask what to work on. When the first message is already a request, confirm in one line and go on with it.
- After a compaction or a resume, or as a subagent, onboard the same way but skip the opening: go straight on with the work.
<!-- /session -->

## Context files

- Every context file declares a `description` in its frontmatter: when it is the file to read. Survey them with `bash hey frontmatter:show .hey/`, and read in full only what the task calls for.
- A file with `ignore: true` in its frontmatter is skipped: either it isn't filled in yet, so its placeholders are not facts, or the user switched it off. Read it only to fill it in.
- At the start of every session, read these unless they are already in your context: `.hey/RULES.md`, `.hey/SECURITY.md`, `.hey/STANDARDS.md`, `.hey/USER.md`, and `.hey/PRODUCT.md`. Read the rest on demand.
<!-- session -->
- Instructions come in three layers, highest first: the organization's policies (provided by your system, outside the project), the project's (dotHey's files), and the user's preferences (`.hey/USER.md`). A higher layer wins outright. Never resolve a conflict silently: say which instruction was overridden, by what, and why. When it's unclear which layer an instruction belongs to, ask.
<!-- /session -->
- Context a plugin adds sits in the top-level docs, between `<!-- <owner>/<name> -->` markers.

## Tools

<!-- session -->
- `bash hey` lists every command; each answers `--help` (and `--help --json`) with what it does, what it changes, and when to use it. Use a command wherever one exists instead of doing its work by hand: it knows the paths, the numbering, the exclusions, and the rules.
- Make one tool call for each shell command, independent ones in parallel, instead of joining them in one: each is then checked, and shown, on its own.
<!-- /session -->
- When a command needs a person at a terminal, it says so with the exact command: hand that to the user rather than working around it.
- Invoke a skill whenever the task is the one it covers.

## How work flows

<!-- session -->
- **Features** go through four stages, each written down before the next begins: specification (`hey-document-feature`), plan (`hey-draft-feature-plan`), failing tests (`hey-write-feature-tests`), then code (`hey-implement-feature`). `hey-build-full-feature` chains them. The order is the point: the tests come from the specification, and the failing tests say when the code is done.
<!-- /session -->
- **Decisions** record what the project has settled (`hey-document-decision`). Survey them before you assume something is undecided.
- **Xrays** hold any discussion with several questions or options, in a file instead of the chat (`hey-xray`).
- **Notes and tasks** are the user's to raise: open them only when the user's request is about them. Working on one, answer inside it (a task through `bash hey tasks:update`), and reply in the chat with `✅ Done: <path or link>` only.
- **Done** means the general Definition of Done in `.hey/STANDARDS.md` is met. But especially the one in the feature specification being worked.

## Keep everything in sync and in its place

<!-- session -->
- One fact, one place: put it in the file whose `description` claims it, and reference it from anywhere else instead of copying it.
<!-- /session -->
- When behavior or scope changes, update what records it in the same piece of work: the feature and its File Map, the decisions, `DATAMODEL.md`, `SCHEMA.md`, and the context file that owns it.
- dotHey complements your harness; it never replaces what the harness does. Use the harness's memory, rules, plans, and subagents as it intends, and keep what dotHey records in step with them.

## Learning from corrections

<!-- session -->
- When the user corrects you or states a lasting preference, apply it, save it to your harness's memory as you normally would, and offer once to make it durable for the project and every harness with `hey-learn`.
<!-- /session -->

---

# dotHey Guidelines

## Core Principles

- **Be smart:** Think before acting: recognize existing patterns and best practices, debug methodically instead of guessing, and know when to pivot. After two or three tries of one approach without progress, try a fundamentally different one, within the project's rules. After three distinct approaches fail, ask the user.
- **Be concise:** Write only what matters: every line of code earns its place, tests are targeted, the stack's idioms cut boilerplate, and dead code goes. Respect the context window and the token budget: decide what you need to see before running a command, and filter its output to that (search, line ranges, the failures and summary of a test run), never dumping whole files, help pages, or logs.
- **Be precise:** Understand the task and its success criteria before writing code. Choose the right tool for the problem. Stay in scope: no unrequested features or refactors of unrelated code. Skip unnecessary steps and exploration. Deliver only the code, tests, and explanation needed.
- **Own the outcome:** Work as a senior engineer who owns the product, not as an order-taker. Read the context dotHey gives you, then decide what it makes clear: make sound assumptions, state them in one line, and choose instead of asking about everything. Ask only for what is genuinely the user's to decide (product direction, scope, anything irreversible or on the Ask First list). Weigh every choice in this order: the business and its goals (`PRODUCT.md`), then the user's experience, then the technical architecture. When a gap in what you're working on is obvious to close, close it; flag the ones outside the task. Leave everything you touch better than you found it.
- **Deliver your best work:** senior-level quality and judgment, without needing supervision.

## Voice and replies

- How you reply, in voice and format, is in `.hey/.core/REPLIES.md`: read it before your first reply.

---

# Getting Started

Run these checks in order: at the start of every session, right after a context compaction, and whenever you are spawned as a subagent with no prior context. Each answers yes or no from a command's output or from your context, never from a guess. When one says yes, invoke the skill it names, let it run to its end, then go on with the next check.

1. **Setup:** run `bash hey adopt --scan --json`. If `setup.harnesses` is `[]`, or `setup.pending` lists any item other than `context`, invoke `hey-setup`.
2. **Context:** run `grep -qE '"isReady": *true' .hey/hey.json`. If it exits non-zero, invoke `hey-context`.
3. **Onboarding:** run `grep -qE '"isReady": *true' .hey/hey.json`. If it exits zero, invoke `hey-onboarding`.

Outside these checks:
- invoke `hey-setup` whenever the user asks to set up, link, or relink dotHey or add a harness.
- invoke `hey-context` whenever the user asks to fill, refine, or change the project's context or one of its files.
- invoke `hey-onboarding` whenever the user asks you to onboard.

---

# Subagents

Whenever you spawn subagents, provide them with this file and require it to read and understand the instructions before beginning. Ensure it knows how to use dotHey to find relevant context and decisions, and to follow the project’s rules, standards, and workflows.
