---
name: hey-create-task
description: Turns a description of a piece of work into a documented task, following the bundled task template, and creates it with bash hey tasks:create in whichever service the project uses (plain files or GitHub issues). Use whenever the user wants something tracked as a task — "add a task for X", "make that a task", "track this", "put it on the list", "we need to do Y later" — or asks to break a feature or note into tasks. Documents only; never starts the work.
license: MIT
metadata:
  internal: true
  author: dotHey
---

# Create a Task

## Goal
Given a description of work, in any level of detail, create one complete task that follows `task-template.md` (bundled with this skill), without making the user write it.

**This skill documents the task. It does not do the work.** Stop once the task is created and reported.

## Before Start

Inform the user of your invocation of this skill by outputting exactly: 📌📌📌 BEGIN CREATING TASK

## Process
1. **Know it's a task.** When the user asked to track the work, break something into tasks, or named this skill, go on. Ask only when they may want the work done now rather than tracked; if so, stop.
2. **Duplicate check.** Run `bash hey tasks:list --status todo,doing,paused`. If an open task already covers the same work, update it instead (`bash hey tasks:update <id> --<section> "..."`) and say so in the report; otherwise create a new one.
3. **Gather context.** Use the context already in your window. For related records, survey with `bash hey frontmatter:show .hey/Features/` (and `Decisions/`, `Notes/`) rather than reading files.
4. **Draft** the title and every template section from the request and that context. Ask only what you can't reasonably infer, in **one** Interview Tool round (your harness's tool for asking the user structured questions, or plain chat when it has none), proposing your best guess in each question. Usually nothing needs asking.
5. **Create** it with `bash hey tasks:create "<title>" --<section> "..."` (run `bash hey tasks:create --help` for the template-derived flags). Never write a task file or call the service yourself.
6. **Report.** Check it with `bash hey tasks:get <id>` rather than pasting it, then report per the reply format in `.hey/.core/REPLIES.md`: ✅ the task id, and the assumptions you made, one line each.

## Template
The task's shape lives in `task-template.md`, in this skill's directory; `bash hey tasks:create` builds the body from it.

- **Title:** one short imperative sentence ("Throttle failed logins on the login route"), never a topic.
- **Done When:** checkable outcomes as a `- [ ]` list, not steps.
- **Related sections:** filenames (`f012--auth-login.md`, `d003--jwt-cookie.md`, `n004--cache-idea.md`) or project paths only, one per line, no descriptions.
- **Empty sections:** exactly `None` (the default when a flag is left out). Never pad them with prose.
- **Status:** new tasks start as `todo`. Pass `--status` only when the user says the work is already under way.

## Finishing

Your very last step is to respond with exactly: ✅✅✅ DONE CREATING TASK

Then, unless other work is under way (a skill's, or a plan you made with `bash hey work:start`), run `bash hey events:emit hey.work.finished title="<the outcome, in a few words>" state="<its state, such as Ready for review>"`, in a call of its own, so dotHey's interfaces close the work with its results card.

Then stop. Do not start the task.
