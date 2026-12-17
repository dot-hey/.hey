---
title: Who owns what
description: Which files belong to your project, and which belong to dotHey.
order: 3
---

# Who owns what

dotHey is a starting point, not a dependency. The installer copies it into your project as `.hey/`, and from that moment the files belong to your project. You can edit, extend, or remove any of them, and commit them with your code.

The only exception is `.hey/.core/`, which contains dotHey's own code. `bash hey upgrade` replaces it with every new version, so avoid making changes there. Your context, records, and plugins aren't affected by upgrades.
