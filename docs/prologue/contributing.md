---
title: Contributing
description: Reporting issues, proposing changes, and running the tests.
order: 4
---

# Contributing

Thank you for helping to improve dotHey! Here's how to get started:

- **Issues and ideas:** open an issue on [GitHub](https://github.com/dotHeydev/dotHey/issues). For a problem, describe what you did, what you expected, and what happened instead.
- **Code:** fork the repository, make your changes in `src/`, and open a pull request that explains the reason for them. [The core](../core/architecture.md) describes each part of dotHey, with important notes for contributors.
- **Documentation:** follow the [docs style guide](docs-style-guide.md).

## Running the tests

The tests require only Bash and standard Unix tools. While you work, run the tests that cover your change. Before you open a pull request, run the complete suite once:

```sh
bash tests/run.sh --file kernel                # one test file
bash tests/run.sh --case help                  # the tests whose name contains "help"
bash tests/run.sh                              # all tests, with shellcheck
```

## Releasing

The command reference in `docs/reference/` is generated from the help page of each command. Before every release, regenerate it and commit the changes:

```sh
bash tools/reference.sh                        # updates docs/reference/
bash hey release:create <version>              # includes only committed files
```
