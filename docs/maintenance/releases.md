---
title: Releases
description: Publishing signed releases of your project in a separate repository.
order: 4
---

# Releases

With releases, you can publish your project without sharing its complete history. Each release is a single signed commit in a separate repository, with all committed files except those you exclude. Your `.env` file is never included.

Releases are an optional feature. To enable them, set the `featureFlags.release` [flag](../configuration/feature-flags.md) to `true`.

```sh
bash hey release:token github                       # saves the access token for a remote
bash hey release:create 1.2.0                       # creates the release, without publishing it
bash hey release:create 1.2.0 --push --keep-tokens 15   # creates and publishes the release
bash hey release:push github                        # publishes the release, or tries again
bash hey release:token:delete github                # deletes a saved token
```

## Before you create a release

dotHey doesn't build or test your project, so complete those steps first. It stops the release if it finds one of these problems:

- Uncommitted changes in the files to publish
- A signing key that doesn't match the configuration
- Text that resembles a secret
- A remote to publish to without a token

## Settings

| Setting | Purpose |
|---|---|
| `release.destination` | The folder of the release repository, relative to your project's root |
| `release.exclude` | The paths to exclude. To include a path that Git ignores, such as a build, write `"!<path>"` |
| `release.versionFiles` | The files in which to write the version number, as `{"<file>": "<JSON path>"}`. Your source files don't change |
| `release.branch` | The branch of the release repository |
| `release.remotes` | The remotes to publish to, as `{"<name>": "<https url>"}`. Each remote has its own token |
| `release.signingKey` | The file name of your private SSH key in `~/.ssh/`. Its `.pub` file must be in the same folder |
| `release.authorName`, `release.authorEmail` | The author of the release commits |

## Tokens and passphrases

On macOS, tokens are stored in the keychain. On Linux, they're stored in the system's keyring, if available. Otherwise, they're encrypted with GPG and saved in your `.env` file. Your system asks for tokens and passphrases through its own secure prompts, not dotHey.

## Replacing the published history

The `--force` option replaces the history of a remote. Since you can't undo this action, dotHey asks you to type the name of the remote at a terminal first.

> [!IMPORTANT]
> To display your releases as **Verified** on GitHub, add the `.pub` file of your signing key to your account as a **signing key**, and use an email address that's verified in that account.
