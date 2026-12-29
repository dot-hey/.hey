# Install dotHey: instructions for agents

You are an AI coding agent, and the user asked you to install dotHey in their project. Follow these steps in order, to the end. dotHey is a AI engineering distro copied into the project's `.hey/` folder.

**Done means:** `bash hey status:show` prints `READY`.

## Rules

- Run every command from the project's root, never from their home folder.
- Keep `AI_AGENT=1` in front of the commands that show it. It tells dotHey that an agent is running it, so nothing waits for an answer at a terminal.
- Install and set up on your own, without asking. The user takes part only in the project's context (step 4) and the report (step 5).
- Never overwrite, move, or delete the project's files yourself, and never create dotHey's links by hand: its commands do it.
- Don't commit anything unless the user asks.
- If a command fails, read its message, which names the fix. If the fix doesn't work, stop and show the user the output. And suggest a simpler manual install.

## 1. Check the project

```sh
pwd
ls -d .hey .agents/.hey hey 2>/dev/null
for tool in bash curl tar gzip mktemp; do command -v "$tool" >/dev/null || echo "missing: $tool"; done
```

- **A tool is missing:** tell the user which one, and stop. dotHey needs macOS or Linux, with Bash 3.2 or later.
- **`hey` and a dotHey folder exist:** dotHey is already installed. Skip step 2. Don't upgrade it unless the user asks (`bash hey upgrade`).
- **Only one of them exists:** the installer will refuse to run. Stop, and tell the user what is in the way.
- **Nothing is listed:** go on.

## 2. Install

```sh
curl -fsSL https://raw.githubusercontent.com/dot-hey/.hey/main/install.sh | AI_AGENT=1 bash
```

It adds `.hey/` and the `hey` command, links `AGENTS.md`, and overwrites nothing. If your harness doesn't let you run it, give the user the command to run, and go on once they have.

## 3. Link the harnesses

A harness is the tool an agent runs in. See which ones the project uses:

```sh
bash hey adopt --scan --json
```

Link all of these together, without asking:

- **Your own harness**, always, even when it isn't detected. Its id is in the table below.
- **Every id in `detected`.**
- **Every id in `setup.harnesses`**, if any: setup unlinks those left out.

```sh
AI_AGENT=1 bash hey setup --harness <id>,<id> --type <setup.type, or parallel if null> --yes
```

| Harness | Id | Harness | Id |
|---|---|---|---|
| Amp | `amp` | Grok Build | `grok` |
| Antigravity | `antigravity` | Junie | `junie` |
| Claude Code | `claude` | Kiro | `kiro` |
| Codex | `codex` | OpenCode | `opencode` |
| Cursor | `cursor` | Pi | `pi` |
| Factory Droid | `factory` | Zed | `zed` |
| GitHub Copilot | `copilot` | Any other, or not sure | `agents` |

Then check the links. This should say that everything is already linked:

```sh
bash hey link --preview
```

## 4. Finish the setup and prepare the context

1. Read `.hey/.core/DOTHEY.md`, and follow it from now on.
2. Run `bash hey status:show`. A `HEY-*` code means a step is due; `bash hey codes:explain <code>` explains it.
3. Run the skill it names. Your session may not list dotHey's new skills yet: in that case, read the file and follow it.
   - `hey-core-setup`: `.hey/.core/modules/setup/skills/hey-core-setup/SKILL.md`
   - `hey-core-context`: `.hey/.core/modules/ready/skills/hey-core-context/SKILL.md`
4. Repeat from 2 until the status is `READY`.

Don't stop to confirm what `hey-core-setup` has left. If it lists `unsure:` documents, ask about them in the same message as the project's context.

`hey-core-context` needs the user: run it and ask about their project, or shows them a draft to correct. Never invent the answers, and never mark the context as ready without them. If the user prefers to do it later, stop here and say that it's still pending.

## 5. Report

When everything worked, tell the user only this:

- dotHey is installed and ready.
- Next steps: review and commit the new files, then start a new session and say "hey".

Leave out statuses, harnesses, links, and steps. Add something else only if it failed or is still pending: what it is, its output, and how to fix it.
