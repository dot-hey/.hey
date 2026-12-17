---
title: The hey command
description: The command that you and your agents use for every dotHey operation, and its conventions.
order: 5
---

# The hey command

You and your agents use the same command for every dotHey operation: `hey`, in your project's root. Run `bash hey` to list all commands, or add `--help` to any command to see its usage, options, and examples. You can also browse them in the [reference](../reference/hey.md).

## Conventions

All commands follow the same conventions, so once you've learned one, the others feel familiar.

- **Arguments and options:** the target of a command is an argument, such as `<id>` or `<version>`. Everything else is an option.
- **Option values:** you can separate the value with a space or an equals sign: `--status done` or `--status=done`.
- **Short options:** `-y` (`--yes`), `-v` (`--verbose`), `-s` (`--status`), `-l` (`--limit`), `-p` (`--page`), and `-h` (`--help`). `bash hey -v` displays the installed version.
- **Preview:** use `--preview` or `--dry-run` to see the changes before applying them.
- **Replacing files:** use `--overwrite` or `--force` to replace existing files.
- **Missing values:** at a terminal, the command asks for any required value that's missing, and then shows you the complete command for next time. Without a terminal, it returns an error with the name of the option.
- **Typing errors:** if you mistype a command, dotHey suggests the closest one.

## Using the command in scripts

Commands that return data accept `--json`. The result is printed to stdout. Errors, warnings, and other messages are printed to stderr, as one JSON object per line:

| Object | Content |
|---|---|
| `error` | `code`, `exitCode`, `message`, `run`, and `next` |
| `warning`, `notice`, `next` | `message` and `run` |

`run` contains the dotHey command mentioned in the message, or `null`. To get the description of the commands themselves as JSON, use `bash hey --json` or `bash hey help <command> --json`.

| Exit status | Meaning |
|---|---|
| `0` | Success, including an empty result |
| `1` | Failure, or problems found by `decisions:check` |
| `2` | Incorrect usage |
| `4` | Not found |
| `5` | A requirement is missing, such as a person at a terminal or a clean working tree |
| `130` | Interrupted |
