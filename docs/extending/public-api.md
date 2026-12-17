---
title: The public API
description: The functions and modules available to plugins.
order: 7
---

# The public API

Your plugin can use all the functions and modules on this page. The rest of dotHey's code is private and can change at any time, so plugins can't load it.

## Functions

| Function | Purpose |
|---|---|
| `hey::use <module>...` | Loads modules |
| `hey::path project\|dothey\|plugin` | Returns the folder of the project, dotHey, or the plugin |
| `hey::relative <path>` | Returns a path relative to the project, for use in messages |
| `hey::setting <path> [default]` | Reads one of dotHey's settings |
| `hey::state <path> [default]` | Reads one of the values that dotHey maintains for its own use, such as `isReady` |
| `hey::version` | Returns the version of dotHey, for display |
| `hey::plugin_setting <key> [default]`, `hey::save_plugin_setting <key> <json>` | Read and save the plugin's settings |
| `hey::secret`, `hey::save_secret`, `hey::remove_secret` | Read, save, and remove the plugin's secrets |
| `hey::plugin_key <name>`, `hey::plugin_name <key>` | Convert between the [name and the folder](#plugin-names) of a plugin |
| `hey::call <command> [args]` | Runs another `bash hey` command |
| `hey::raise <message> [next step]...` | Reports an error |
| `hey::abort <message> [next step]...` | Reports an error and stops the command |
| `hey::on_exit <command> [<argument>...]` | Runs a command when the current one ends, such as to delete temporary files |

## Modules

| Module | Content |
|---|---|
| `framework.helpers.*` | `fs`, `text`, `kv`, `date`, `frontmatter`, `template`, `record`, `json`, `net`, `emoji`, `secrets` |
| `framework.console.*` | `output`, `prompt`, `terminal`, `args` ([Output conventions](output-conventions.md)) |
| `framework.ui.*` | `theme`, `screen`, and the [UI components](ui-components.md) |
| `framework.integrations.<name>.service` | `github` |
| `plugins.<owner>.<folder>.<path>` | The plugin's own code |

The name of a function starts with the name of its module, such as `framework.console.output::success` or `plugins.acme.widgets.db::seed`. [Framework](../core/framework.md) describes the purpose of each module.

## Plugin names

The name of a plugin is the name of its GitHub repository in lowercase, `<owner>/<name>`. Commands, settings, and links use this name.

dotHey installs the plugin in a folder with the same name, in `.hey/.plugins/<owner>/`. Folder names can contain only letters, digits, and hyphens. If the name of your plugin contains other characters, or is reserved by Windows, dotHey uses a similar folder name with a random word at the end, and displays it during the installation. For example, the folder of `acme/my.plg` could be `my-plg---otter`.

The modules and secrets of a plugin use the name of its folder, as in `plugins.acme.my-plg---otter.db`.
