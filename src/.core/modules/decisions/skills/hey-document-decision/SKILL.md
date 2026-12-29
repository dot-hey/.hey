---
name: hey-document-decision
description: Turns a project decision the user has made into a documented decision in .hey/Decisions/, following the bundled decision template — after establishing what they actually mean, which existing decisions bear on it, and which built features it disturbs. Use whenever the user settles a question about how the project works and wants it written down: "we've decided to X", "from now on we always Y", "let's standardise on Z", "document this decision", "record an ADR", or when they state a rule or a tradeoff as though it is now settled. Reach for it even when they don't use the word "decision" — a sentence in the shape of "we should always/never ..." is one.
license: MIT
metadata:
  internal: true
  author: dotHey
---

# Document a Decision

## Goal
Produce `.hey/Decisions/dNNN--<slug>.md` from a decision the user has made, following `decision-template.md` (bundled alongside this skill).

**This skill documents the decision. It does not implement it.** Stop once the file is written and reported. Features the decision contradicts get reported, never edited.

## Before Start

Output exactly: 🔏🔏🔏 BEGIN DOCUMENTING DECISION

## Process

### 1. Know it's settled
A decision is the user's to make; recording it is yours. When they asked to document it, or stated a rule as settled ("from now on we always…"), go on. Ask only when it's unclear whether they settled it or are thinking aloud; if they're not settling it, stop and go on as a normal conversation.

### 2. Establish the decision
A decision is a rule that constrains future work, plus the reason it exists. You need three things:

- **Rule** — what must now always or never happen, and to whom.
- **Reason** — what it buys and what it costs. No cost recorded usually means a preference, not a decision, and the first person to hit the cost will overturn it.
- **Boundary** — where it stops applying.

Never invent the reason. A missing rationale is better than a plausible one the user never gave, which will be cited later as though they did.

### 3. Find related decisions
```sh
bash hey frontmatter:show .hey/Decisions/
```
Sort every hit into one case:

- **Duplicate** — already recorded. Update it instead of creating one, and say so in the report. Updating prose has no tool: edit the file, keep its number, bump `modified`.
- **Influence** — shaped this one → `## Influenced By`.
- **Replacement** — this one takes over, as the user's new rule says → retire it with `bash hey decisions:update <NNN> --status superseded --by <new NNN>` once the new decision has a number, and name it in the report.
- **Partial change** — narrows it, adds an exception, makes it conditional → edit that decision in place when the user's words only bound it, or supersede and rewrite it when its rule itself changed, and name which in the report. Ask only when the user's words fit both. Never record this as a link; the old decision would go on reading `accepted` while being wrong, in the file people actually read.

Only open a decision in full to corroborate your findings, or when the index cannot settle which case applies.

### 4. Find impacted features
Both passes, in this order — declared links first, guesses second (when in doubt run command with `--help` flag for usage):

```sh
bash hey decisions:impact "<the influences from step 3>"
bash hey decisions:impact --term "<nouns the decision constrains>"
```
The first finds features that cite those decisions, so they were built on ground this decision is moving — the likeliest contradictions. Skip it only if step 3 found no influences. The second catches what nobody declared; precise nouns beat broad ones.

Sort every hit:

- **Contradicted** — the feature now violates the decision → `## Impacts`, and name it in step 7.
- **Constrained** — compatible, but now bound by it → `## Impacts`.
- **Coincidental** — omit. A section padded with unjudged hits is worth less than an empty one.

No hits is an answer, not a failed search.

### 5. Fill the gaps
Draft every part of the template from the user's words and the context, as `DOTHEY.md` → Autonomy says. Ask only what only the user can give: the reason and its cost when they gave none, and a boundary their words leave open. Ask in one Interview Tool round (your harness's tool for asking the user structured questions, or plain chat when it has none). A second round only if an answer opens a genuinely new question.

### 6. Write
```sh
bash hey decisions:create --help
```
Run it rather than writing the file yourself; never construct the filename or number.

### 7. Verify, then report
```sh
bash hey decisions:check
```
Then `cat` the file, print its path, and state which decisions shaped it, which it supersedes, and which features it **contradicts** — named, with the specific conflict.

The contradictions are the only part needing the user's judgment; the rest is filing. Name each one as a 🔷 action for the user, and nothing else.

## Criteria
- **References** — pass numbers (`002`, `7`) and let the scripts resolve and link them. Never hand-write a link.
- **Reverse lookups** — every relation is stored once, on the decision that declares it. Run `bash hey decisions:citers <NNN>` before leaning on or changing an existing decision.
- **Length** — a decision needing three screens is two decisions, or an essay. Say so and offer to split it.

## Interviewing
- Never ask what the user already told you.
- Put your best guess in the question, grounded in something real, and say why briefly. Usually one question is enough, in one batch.
- The tradeoff is the question most worth asking: users skip it, and it is what makes the decision defensible later.
- If your guess is the only plausible answer, state it as an assumption instead of asking.
- The user's answer always overrides your guess.

## Finishing

Output exactly: ✅✅✅ DONE DOCUMENTING DECISION

Then, unless another skill's work is under way (such as a feature being built, or a plan you made with `bash hey work:start`), run `bash hey events:emit hey.work.finished title="<the outcome, in a few words>" state="<its state, such as Ready for review>"`, in a call of its own, so dotHey's interfaces close the work with its results card. That work closes it once, at its own end.

Then stop, or go on with the work under way. Implementing the decision, refactoring to comply with it, or editing the features it affects are separate, explicit asks.
