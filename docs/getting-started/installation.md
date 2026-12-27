---
title: Installation
description: Installing dotHey into a project.
order: 1
---

# Installation

dotHey requires Bash 3.2 or later and standard Unix tools, so it runs on macOS and Linux without additional software. From your project's root, run the installer:

```sh
curl -fsSL https://raw.githubusercontent.com/dot-hey/.hey/main/install.sh | bash
```

If you prefer to review the script first, download `install.sh`, read it, and then run `bash install.sh`.

The installer creates the `.hey/` folder and the `hey` command in your project's root: a small script that runs dotHey from `.hey/`. It then starts [setup](setup.md), which asks you a few questions and makes dotHey available to your harnesses.

To install dotHey in a different folder, use the `--dir` option, such as `--dir .agents/.hey`. You can also [move it later](../maintenance/relocating.md).

Next: [set up your harnesses](setup.md).
