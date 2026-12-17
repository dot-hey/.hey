---
title: Settings and secrets
description: Storing the settings and secrets of your plugin.
order: 6
---

# Settings and secrets

## Settings

Declare the settings of your plugin in [`plugin.json`](plugin-json.md). When a user adds or updates the plugin, dotHey adds the new settings to `.hey/hey.json` with their default values, and preserves the existing ones.

```bash
url=$(hey::plugin_setting apiUrl)                         # a setting of your plugin
strict=$(hey::plugin_setting strict false)                # with a default value
hey::save_plugin_setting lastRun '"2026-10-27"'           # saves a JSON value
timezone=$(hey::setting general.timezone "")              # a setting of dotHey, read only
```

Text values are returned as plain text, and all other values as JSON. To read a list, use `framework.helpers.json::values "$value" '.[]'`, which prints one item per line. If a setting has no value and you don't provide a default, the command stops and explains how to set it.

## Secrets

Store secrets, such as access tokens, in the project's `.env` file. Their names follow the format `HEY_<OWNER>_<FOLDER>__<KEY>`, where `<FOLDER>` is the [folder of your plugin](public-api.md#plugin-names). Through these functions, each plugin can access only its own secrets:

```bash
token=$(hey::secret HEY_ACME_WIDGETS__TOKEN)
hey::save_secret HEY_ACME_WIDGETS__TOKEN "$token"
hey::remove_secret HEY_ACME_WIDGETS__TOKEN
```

## Asking for a secret

- **Passwords and passphrases:** let the system ask for them, through `ssh-add`, `gpg`, or the keychain. Never ask for them in your plugin.
- **Other secrets:** use `framework.console.prompt::pinentry "<description>" ["<label>"]`, which displays a secure prompt and prints the answer to stdout. It requires a terminal and either `pinentry-curses` or `pinentry-tty`.

Pass a secret to other programs only through a pipe, because arguments, environment variables, and files can expose it.
