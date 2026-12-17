---
title: Migrations
description: Updating your project's files when a new version changes their format.
order: 2
---

# Migrations

Occasionally, a new version of dotHey changes the format of a file in your project, such as `hey.json`. A migration updates the file to the new format and preserves your content.

After an upgrade, dotHey starts any required migration. If one is still pending, other commands ask you to complete it first:

```sh
bash hey migrate               # runs the pending migrations, after your confirmation
bash hey migrate -y            # runs them without asking, at a terminal
```

Each migration runs only once.
