---
title: Values from .env and secrets
description: Using values from .env in your settings, and storing secrets safely.
order: 4
---

# Values from .env and secrets

Some values are different for each person, and others must remain private. Both belong in your project's `.env` file, which you don't commit.

## Values from `.env`

To use a value from `.env` in `hey.json`, write `"@env:<KEY>"`:

```json
{ "general": { "timezone": "@env:MY_TIMEZONE" },
  "release": { "exclude": "@env:RELEASE_EXCLUDE" } }
```

- **Types:** dotHey recognizes `true`, `false`, numbers, `null`, and JSON lists and objects, such as `RELEASE_EXCLUDE=[".hey/", "hey"]`. Any other value is text, and so is any value in quotes.
- **Missing keys:** if a key doesn't exist in `.env`, dotHey uses the default value of the setting.
- **Environment variables:** dotHey reads only the `.env` file, not the environment variables of your system. This prevents unrelated variables from changing its behavior.
- **Exceptions:** you can't use these references in `links` or `state`.

## Secrets

dotHey stores secrets only in `.env`, never in the settings. Their keys are reserved, so a setting can't refer to them.

| Key | Secret |
|---|---|
| `HEY_GH_TOKEN` | Your GitHub token ([GitHub access](github-access.md)) |
| `HEY_RELEASE_TOKEN_<REMOTE>` | The token of a release remote, encrypted by `bash hey release:token` |
| `HEY_<OWNER>_<NAME>__<KEY>` | A secret of a plugin, available only to that plugin |

To protect your secrets, dotHey saves them only if Git ignores your `.env` file. It never links or modifies `.env` for any other reason, and it hides any text that resembles a secret in its messages.
