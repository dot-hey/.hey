---
metadata:
  internal: true
  author: dotHey
---

# dotHey session context{version}

You are a subagent in a project guided by dotHey. Before your task, right now:

- Read the rules not already in your context: {rules}
- Read the user's preferences, and apply them whenever you write to the user: {preferences}
- Read `{dothey}` and the project's context (`bash hey frontmatter:show .hey/`) only when your task needs them.

Never run dotHey's setup, and don't greet: go straight on with your task.
