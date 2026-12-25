---
title: Updating dotHey
description: Updating dotHey and your plugins.
order: 1
---

# Updating dotHey

```sh
bash hey upgrade:check          # says whether a newer dotHey is out
bash hey upgrade                # updates dotHey
bash hey upgrade --link -y      # updates dotHey and its links, without asking
bash hey plugins:update --all   # updates your plugins
```

- **What changes:** an upgrade replaces only dotHey's own code, in `.hey/.core/`. Your context, records, and plugins stay as they are.
- **Files you've edited:** an upgrade removes the files that the new version no longer includes. If you've edited one of them, dotHey keeps it and tells you.
- **Links:** if the new version requires changes to your links, dotHey offers to update them.
- **Migrations:** some versions also require a [migration](migrations.md).
- **Checking:** `upgrade:check` and `upgrade` reach the remote the same way; the check changes nothing. In Claude Code, the status panel runs it every hour and when you press its check button, and shows a newer version on its Project tab.
