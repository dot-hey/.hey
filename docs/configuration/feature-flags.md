---
title: Feature flags
description: Enabling optional features.
order: 2
---

# Feature flags

Some features are disabled by default because not every project needs them. To enable a feature, set its flag to `true` in `.hey/hey.json`:

```json
{ "featureFlags": { "release": true } }
```

| Flag | Feature |
|---|---|
| `featureFlags.release` | [Releases](../maintenance/releases.md) |

While a feature is disabled, its commands and skills aren't available. If you run one of its commands, dotHey explains how to enable the feature. Plugins can't use the names of its commands or skills, so you can enable it at any time without conflicts.
