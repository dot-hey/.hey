---
title: Creating a plugin
description: Creating, installing, and testing a plugin on your computer.
order: 2
---

# Creating a plugin

These commands create a plugin with an example of each component, install it in your project, and run its first command:

```sh
bash hey plugins:new acme/widgets               # creates the plugin in ./widgets
bash hey plugins:add acme/widgets --from ./widgets
bash hey acme:hello dotHey                      # → ✓ Hello, dotHey!
```

The new plugin has this structure:

```text
widgets/
└── dothey/
    ├── plugin.json      # the description and settings of the plugin
    ├── commands/        # the commands, as <owner>:<command>
    ├── context/         # content to add to dotHey's files
    ├── skills/          # skills for agents
    ├── agents/          # agents
    └── stubs/           # content to add to the project's files
```

The `--from` option installs the plugin from a folder in your project, which is convenient during development. After each change, run `bash hey plugins:update acme/widgets`. If the plugin is its own Git repository, commit your changes first, because dotHey then installs only committed files.
