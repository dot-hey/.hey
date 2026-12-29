---
title: Settings
description: All settings in .hey/hey.json, with their purpose.
order: 1
---

# Settings

You can configure dotHey in `.hey/hey.json`. Include only the settings that you want to change. For all others, dotHey uses the default values in `.hey/.core/hey.defaults.json`.

```json
{
  "featureFlags": { "release": true },
  "general": { "timezone": "Europe/Madrid" },
  "guards":  { "gitDir": true, "remoteExec": true, "http": true },
  "ui":      { "toasts": false, "promptLine": false, "answerLine": false },
  "keybindings": [{ "context": "Global", "bindings": { "ctrl+x s": "command:hey-status" } }],
  "metrics": { "log": false, "path": ".core/metrics" },
  "tests":   { "commands": ["./check.sh"] },
  "tasks":   { "service": "file", "githubRepo": "" },
  "plugins": { "unprefixedCommandOwners": ["acme"], "acme/widgets": { "apiUrl": "https://…" } },
  "links":   { "@hey:AGENTS.md": ["AGENTS.md"], "append": {}, "skip": {}, "inactive": {} },
  "release": { "destination": ".ignore/release", "branch": "main", "remotes": { "github": "https://github.com/<owner>/<repo>.git" } }
}
```

| Setting | Purpose |
|---|---|
| `featureFlags.*` | Enables optional features ([Feature flags](feature-flags.md)) |
| `general.timezone` | The time zone for all dates, as an IANA name or a fixed offset, such as `UTC+2` |
| `guards.gitDir`, `guards.remoteExec`, `guards.http` | Enable or disable the [guards](../concepts/guarantees.md#guards), which are enabled by default. Agents can't change them |
| `ui.toasts` | Displays short notices, such as a new stage or a new record, in the [Claude Code interface](../concepts/guarantees.md#claude-code-interface). Disabled by default |
| `ui.promptLine` | Displays a line above the prompt with the status, the current stage, and the feature. Disabled by default |
| `ui.answerLine` | Displays a line under the answer of a task with the turn's changes, tests, time and cost, in `focused` and `verbose`. Disabled by default |
| `keybindings` | The keys of the [Claude Code interface](../concepts/guarantees.md#claude-code-interface), in the syntax of the `bindings` list of Claude Code's `keybindings.json`: blocks of `context` (`Global` everywhere, `Chat` at the prompt only) and `bindings`, each chord mapped to an action, or to `null` to remove it. The action `command:hey-status` shows or hides the status panel; by default `ctrl+x s` everywhere. In the terminal only. A chord that Claude Code binds itself, or that you bind in `~/.claude/keybindings.json`, keeps its own action |
| `metrics.log` | Records all activity of Claude Code, unfiltered, in the [activity log](../concepts/guarantees.md#activity-log). Disabled by default. Run `bash hey link` after you change it |
| `metrics.path` | The folder of the activity log, as an absolute path or relative to `.hey/`. The default is `.core/metrics` |
| `tests.commands` | The commands that run the tests of your project, without files or filters. The interfaces use them to recognize a test run. `bash hey setup:tests` sets them, and agents fill them in when they prepare the context of the project. Common test runners are recognized without this setting |
| `tasks.service`, `tasks.githubRepo` | The location of your tasks. `bash hey tasks:initialize` sets these values for you |
| `plugins.unprefixedCommandOwners` | The plugin owners whose commands don't require the `<owner>:` prefix |
| `plugins.denyLinkOrigin`, `plugins.denyLinkDestination` | The files that plugins can't link from or to |
| `plugins["<owner>/<name>"]` | The settings of a plugin. dotHey adds them with their default values when you add the plugin |
| `links` | The files that dotHey links into your project ([Linking](linking.md)) |
| `release.*` | The configuration of your [releases](../maintenance/releases.md) |
| `state.*` | Values that dotHey maintains for its own use, such as the installed version. They aren't settings, so please don't edit them |
