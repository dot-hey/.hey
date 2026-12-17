---
title: Publishing
description: Sharing your plugin with other users.
order: 11
---

# Publishing

When your plugin is ready, you can share it through GitHub:

1. Push the repository to `github.com/<owner>/<name>`, with the plugin in the `dothey/` folder.
2. Create a tag for each version, so that users can install a specific one: `bash hey plugins:add <owner>/<name>@v1.0.0`.
3. Keep the `requires` value in [`plugin.json`](plugin-json.md) up to date with the plugin API that you use.

You can also share a plugin in a private repository. Its users then need [access through GitHub](../configuration/github-access.md).
