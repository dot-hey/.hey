---
title: Project layout
description: The files and folders that dotHey adds to your project.
order: 6
---

# Project layout

After installation, your project contains these files and folders:

```text
your-project/
├── hey                     # the command: bash hey <command>
├── AGENTS.md               # a link to .hey/AGENTS.md
└── .hey/
    ├── AGENTS.md           # the first file that agents read
    ├── RULES.md  SECURITY.md  STANDARDS.md  TESTING.md
    ├── PRODUCT.md  TECHSTACK.md  DATAMODEL.md  …
    ├── USER.md             # your personal preferences
    ├── hey.json            # the settings, including the links
    ├── Features/  Decisions/  Notes/  Xrays/  Tasks/
    ├── .plugins/           # the installed plugins
    └── .core/              # dotHey's own code, replaced with every upgrade
```

If you'd like to know more about `.hey/.core/`, see [Architecture](../core/architecture.md).
