---
name: hey-core-codes
description: What dotHey's HEY-* codes mean and the next step for each. Use when dotHey's session context, a refused tool call, or a command names a HEY-* code.
user-invocable: false
---

# dotHey codes

dotHey names its states and refusals with a code, so a short line can say a lot: the session context's `status:` line, a guard's refusal, a command's output. `bash hey codes:explain <code>` prints one row of this table.

| Code | Meaning | Next step |
|---|---|---|
| READY | dotHey is set up and the project's context is ready. | Work as usual. |
| HEY-SETUP | dotHey's setup isn't finished. | Run the hey-core-setup skill, then hey-core-context, before any other work, without asking between them. |
| HEY-CONTEXT | The project's context isn't ready yet. | Run the hey-core-context skill before any other work. |
| HEY-PROJECT | hey.json has no name or no description for the project. | Write project.name and project.description into .hey/hey.json, as hey-core-context's step 4 says, then work as usual. |
| HEY-MIGRATE | dotHey's files need a quick upgrade. | Ask the user to run bash hey migrate at a terminal. |
| HEY-G-CORE | dotHey's core and its entries in the harness's settings change only through bash hey. | Use the bash hey command for the change (e.g. bash hey upgrade, bash hey setup). |
| HEY-G-GUARDS | Only the user changes dotHey's guards in hey.json. | Tell the user which guard is in the way and why; they decide. |
| HEY-G-GITDIR | No call is given a path into .git/. | Use git commands instead. |
| HEY-G-REMOTEEXEC | What a call downloads or decodes never runs in that same call. | Download it, show the user what it does, and ask first. |
| HEY-G-HTTP | Requests use https://, never plain http://. | Write the https:// address in the command. |
| HEY-G-RESTORED | A call changed what only dotHey or the user changes, so it was put back. | Don't repeat the change; tell the user what you were doing and what was put back. |
| HEY-G-UNWATCHED | dotHey can't watch over its core, so calls it can't check beforehand are refused. | Tell the user: its folder under ~/.cache/dothey/ must be writable; if it was deleted, start a new session. |
| HEY-R-REPORT | A report's line was too long, its label more than one word, or text followed the report without --verbose (REPLIES.md). | Keep the next reports to their lines and limits; this one needs no resending. |
| HEY-R-FILLER | A reply carried filler dotHey's reply format leaves out (REPLIES.md). | Leave it out of the next replies; this one needs no resending. |
| HEY-G-UNREADABLE | dotHey couldn't read the tool call, so its guards refused it. | Retry the call; if it keeps failing, tell the user. |
