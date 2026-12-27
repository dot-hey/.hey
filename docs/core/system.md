---
title: System
description: The runtime in .core/system/, with the purpose of each part and important notes for contributors.
order: 2
---

# System

`src/.core/system/` contains the runtime required by all other parts of dotHey. It starts every command, provides access to the configuration, enforces dotHey's policies, and manages links, plugins, upgrades, and migrations.

> [!IMPORTANT]
> Errors in the system can affect every command. Changes to the runtime or to the policies require tests for both the permitted and the refused cases.

## Runtime

| Script | Purpose |
|---|---|
| `bin/hey` | The entry point of the `hey` command |
| `bin/entry` | The `hey` script at your project's root, copied there by the installer, setup, and relocation: it only runs `bin/hey` with the arguments you give it |
| `boot.sh` | Initializes each run and provides the `hey::` functions: module loading, settings, state, secrets, and error reporting |
| `kernel.sh` | Finds, lists, and runs commands |
| `paths.sh` | Defines the locations of dotHey's files and the list of core modules |
| `guards.sh` | Defines the policies for dotHey's own actions, such as the permitted link destinations |
| `help.awk` | Converts help pages into structured data for `--json` |

- **Public functions:** the documented `hey::` functions are part of [the public API](../extending/public-api.md). Changes to them can break plugins.
- **Settings, state, and secrets:** these are separate. Settings belong to the user, state belongs to dotHey, and secrets are stored only in the project's `.env` file.
- **Policies:** every policy is defined once, in `guards.sh`. These policies apply to dotHey's own actions. The restrictions on agents are part of the [guarantees](guarantees.md#guards).
- **New core modules:** a module must be registered in `paths.sh` to be available.

## Hooks

`system/hooks/` contains the command through which harnesses run dotHey's [guarantees](guarantees.md). It is intended for harnesses only, not for users.

## Link

`system/link/` makes dotHey's files available in the locations read by each harness. It is the only part of dotHey that creates, updates, or removes links in a project.

| Script | Purpose |
|---|---|
| `service.sh` | Determines and applies the required changes |
| `console.sh` | Presents the planned changes and the results |
| `commands/` | The `link`, `plugins:link`, and `plugins:unlink` commands |

- **Source of truth:** the `links` setting defines all links. Other parts of dotHey modify this setting and never the links themselves.
- **User files:** existing files must never be replaced or deleted without explicit approval. Every change to this part must preserve this behavior.

The configuration is described in [Linking](../configuration/linking.md).

## Plugins

`system/plugins/` manages the installation, update, and removal of plugins, and the creation of new ones.

| Script | Purpose |
|---|---|
| `manifest.sh` | Validates plugins and maintains the record of installed plugins |
| `service.sh` | Downloads, installs, updates, and removes plugins |
| `console.sh` | Presents plugins and their changes for review |
| `commands/` | The `plugins:*` commands |
| `stubs/` | The initial files of a new plugin |

- **Security boundary:** plugins contain third-party code that dotHey does not verify. The installation and update of a plugin always require review and approval by a person.
- **Isolation:** a plugin must not override dotHey or conflict with another plugin.

Related pages: [The security model](../extending/security-model.md) and [Plugins](../extending/plugins.md).

## Update

`system/update/` upgrades dotHey's core to the latest version with the `upgrade` command.

- **Scope:** an upgrade modifies only the core. Context files, records, and plugins remain unchanged.
- **Local changes:** an upgrade replaces the core files, including those modified in the project. Files that are no longer part of dotHey are removed, unless they were modified in the project.

## Migrations

`system/migrations/` contains the migrations and the `migrate` command. A migration converts the project's existing files when a new version of dotHey changes their format.

- **When to add one:** every change to the format of a file that dotHey maintains in the project requires a migration. Conversion code does not belong in the modules that read the file.
- **User values:** a migration must preserve the values set by the user.
- **Released migrations:** a migration must not be modified after its release. Corrections require a new migration.
