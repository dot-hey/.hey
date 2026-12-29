---
title: Contributing
description: Reporting issues, proposing changes, and running the tests.
order: 4
---

# Contributing

Thank you for helping to improve dotHey! Here's how to get started:

- **Issues and ideas:** open an issue on [GitHub](https://github.com/dot-hey/.hey/issues). For a problem, describe what you did, what you expected, and what happened instead.
- **Code:** fork the repository, make your changes in `src/`, and open a pull request that explains the reason for them. [The core](../core/architecture.md) describes each part of dotHey, with important notes for contributors.
- **Documentation:** follow the [docs style guide](docs-style-guide.md).

## Running the tests

The tests run on [bashunit](https://bashunit.com), included in `lib/`. They also need `jq`, `git`, and `shellcheck`. While you work, run the tests that cover your change. Before you open a pull request, run the complete suite once:

```sh
bash tests/core/run.sh tests/core/unit/json.test.sh      # one test file
bash tests/core/run.sh --filter help                # the tests whose name contains "help"
bash tests/core/run.sh --tag f004                   # the tests of one feature
bash tests/core/run.sh --tag guards                 # the tests of one area
bash tests/core/run.sh --suite unit                 # one suite
bash tests/core/lint.sh                             # shellcheck, on the scripts that changed
bash tests/core/run.sh --run-full-test-suite        # all of the core's tests
```

Each harness's tests are a suite apart, with a runner of their own, and no part of the full suite: `bash tests/claudecode/run.sh` runs the Claude Code mod's.

`tests/core/run.sh` accepts every bashunit option. With no arguments it runs nothing: the complete suite takes `--run-full-test-suite`, alone. Always use it instead of calling bashunit directly, which would load the project's `.env` into the tests. Tests that change a project work on a temporary copy: they can't change your repository with Git, and their Git can't access the network.

| Suite | What it tests |
|---|---|
| `unit` | One module at a time. Anything outside dotHey, such as GitHub, is replaced by a double |
| `integration` | One command at a time, on a real project |
| `e2e` | Several commands in a row, as a person runs them: the installation, the relocation, and a first session |

Add each test to the lowest suite that can prove the behavior. The helpers in `tests/core/support/` create a project for each test. The suite runs from a copy of the repository, so your own files and settings never change. Where `setup`, `link`, or a plugin's install isn't what you test, use a double from `tests/core/support/doubles.sh`. When several tests check the result of the same slow command, define it once as a scenario: it runs once, and each test reads its result. Tag each file with its features and its area (`# @tags f004 guards`); `bash tests/core/run.sh --list-tags` prints the tags.

## Releasing

The command reference in `docs/reference/` is generated from the help page of each command. Before every release, regenerate it and commit the changes:

```sh
bash tools/reference.sh                        # updates docs/reference/
bash hey release:create <version>              # includes only committed files
```
