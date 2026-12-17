---
title: Docs style guide
description: How dotHey's documentation is written and organized.
order: 5
---

# Docs style guide

dotHey's docs follow the [Google developer documentation style guide](https://developers.google.com/style), with the additions on this page.

## Voice

Write as a helpful colleague would explain something in person: friendly, clear, and specific.

- **Talk to the reader as "you",** in the present tense and the active voice. Contractions are welcome.
- **Use the exact word for each thing.** Say "the installer", "the links", or "your harness's settings", not "it all", "what you have", or "where things live".
- **Use the exact verb for each action.** A command "creates", "updates", or "removes" a file. It doesn't "take", "hand over", or "know" anything.
- **Write complete sentences.** Avoid fragments, wordplay, and long chains of clauses joined with commas or colons.
- **Explain why** when a rule or a limit isn't obvious. A short reason is friendlier than an order.

| Instead of | Write |
|---|---|
| This holds the code everything else shares. | This folder contains the code shared by all other parts of dotHey. |
| It's yours from then on. | You can change it at any time, and dotHey keeps your choice. |
| Off a terminal, nothing asks. | Without a terminal, the command doesn't prompt for input. |

## Pages

- Cover one topic per page, in `docs/<section>/<page>.md`, and list the page in `docs/nav.json`.
- Start every page with frontmatter (`title`, `description`, `order`), followed by a `# Title` that matches `title`.
- In a page about a task, present the goal first, then the steps, then the result.
- Use relative paths for links, such as `../configuration/linking.md#the-links`, so they work both on GitHub and on a website.
- Describe dotHey's internals only in `docs/core/`. Other pages mention them briefly, when readers need them, and link to the corresponding page.
- In `docs/core/`, describe the purpose of each part, not its implementation. The code is the reference for how it works.
- Explain each topic on one page only, and link to it from the others.

## Examples

- Make sure every command and code example runs as written.
- Use comments in examples to explain what a line does, and align them when they form a column.
- Use `acme` as the plugin owner and `widgets` as the plugin name.
