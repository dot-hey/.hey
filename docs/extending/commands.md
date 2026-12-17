---
title: Commands
description: Creating a command for your plugin.
order: 4
---

# Commands

Each file in `dothey/commands/` is a command, and its path determines the name. For the owner `acme`, `commands/seed.sh` runs as `bash hey acme:seed`, and `commands/db/seed.sh` runs as `bash hey acme:db:seed`. You can use one level of subfolders.

A command has three parts: a `DESCRIPTION`, a `usage` function with its help page, and a `handle` function that performs the work.

```bash
# shellcheck shell=bash

DESCRIPTION="Seed the database with sample data."

hey::use framework.console.args framework.console.output

usage() {
  cat <<USAGE
Seeds the database with the plugin's sample data.

Usage:
  bash hey $HEY_COMMAND [--fresh]

Options:
  --fresh      Empty the database first.
  -h, --help   Show this help.

Examples:
  bash hey $HEY_COMMAND --fresh
USAGE
}

handle() {
  local fresh=false
  while [ $# -gt 0 ]; do
    case "$1" in
      --fresh) fresh=true ;;
      *) framework.console.args::unexpected "$1" ;;
    esac
    shift
  done
  framework.console.output::success "Seeded the database."
}
```

- **File header:** start the file with `# shellcheck shell=bash` instead of a shebang. The file doesn't need to be executable, because dotHey loads it for you.
- **Description:** write one short line, which appears in the list of commands. To exclude a command from the list, add `HIDDEN=true`. Users can still run it.
- **Help page:** use plain text with the sections `Usage:`, `Arguments:`, `Options:`, `Examples:`, and `Notes:`, as necessary. dotHey adds the colors.
- **Option values:** `handle` receives `--flag=value` as two separate arguments, `--flag value`.
- **Incorrect arguments:** report them with `framework.console.args::invalid` or `::unexpected`. Both show the user an example and the help command.

## Command names

Choose an owner and command names that aren't in use. dotHey doesn't install a plugin if its owner has the same name as one of dotHey's commands, or if another plugin already provides the same command.

Users can omit your owner name from the commands with the `plugins.unprefixedCommandOwners` setting. Even then, a plugin can't replace one of dotHey's own commands.
