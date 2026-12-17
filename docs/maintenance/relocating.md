---
title: Relocating
description: Moving dotHey to a different folder in your project.
order: 3
---

# Relocating

If your project has an `.agents/` folder, you may prefer to keep dotHey there. To move it, run:

```sh
bash hey relocate .agents/.hey
```

The command shows you the changes and asks for confirmation. It then moves all files, updates the paths in them, and recreates the links. The new folder must be empty or not exist yet. Setup also offers this option if your project uses `.agents/` for more than skills. To install dotHey there from the start, add `--dir .agents/.hey` to the [installation](../getting-started/installation.md) command.
