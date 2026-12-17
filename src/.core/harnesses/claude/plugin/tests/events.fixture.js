export default {
  "description": "dotHey's events, declared once. events: each fact dotHey knows, named hey.<domain>.<entity>[...].<pastTenseVerb>, with its payload fields. rules: how facts are derived from a harness's activity (on: tool, before a call; result, after it; text, each line of a reply; reply, a reply's first line; or a moment, which needs no pattern: session, turn-start, turn-end, opening, a turn's first reply once a tool call follows it, and narration, a later one); other facts are emitted where they happen (bash hey events:emit). listeners: what dotHey's interfaces do with each fact, keyed by name, prefix (hey.work catches hey.work.stage.started) or * for one segment. Patterns are regular expressions; {name} fills in a payload field. Plugins add their own in an events.json at their root, after these and never replacing them.",
  "version": 1,
  "stages": [
    { "id": "specifying", "label": "Specifying" },
    { "id": "planning", "label": "Planning" },
    { "id": "writing-tests", "label": "Writing tests" },
    { "id": "coding", "label": "Coding" },
    { "id": "running-tests", "label": "Running tests" },
    { "id": "documenting", "label": "Updating docs" },
    { "id": "reporting", "label": "Reporting" },
    { "id": "done", "label": "Done" }
  ],
  "events": {
    "hey.session.started": { "description": "A session started.", "payload": [] },
    "hey.turns.turn.started": { "description": "The agent started working on a message.", "payload": [] },
    "hey.turns.turn.finished": { "description": "The agent finished working on a message.", "payload": [] },
    "hey.work.stage.started": { "description": "The work moved to a stage.", "payload": ["stage"] },
    "hey.work.finished": { "description": "The work is done.", "payload": [] },
    "hey.work.note.added": { "description": "A note on the work, for the person.", "payload": ["text"] },
    "hey.skills.*.started": { "description": "A dotHey skill was invoked.", "payload": ["skill", "args"] },
    "hey.commands.*.started": { "description": "A bash hey command without a verb (e.g. link) started.", "payload": ["namespace", "args"] },
    "hey.commands.*.ran": { "description": "A bash hey command without a verb finished.", "payload": ["namespace", "args", "output"] },
    "hey.commands.*.failed": { "description": "A bash hey command without a verb failed.", "payload": ["namespace", "args", "output"] },
    "hey.commands.*.*.started": { "description": "A bash hey command started.", "payload": ["namespace", "verb", "args"] },
    "hey.commands.*.*.ran": { "description": "A bash hey command finished.", "payload": ["namespace", "verb", "args", "output"] },
    "hey.commands.*.*.failed": { "description": "A bash hey command failed.", "payload": ["namespace", "verb", "args", "output"] },
    "hey.records.*.created": { "description": "A record was created by bash hey.", "payload": ["kind", "path"] },
    "hey.records.*.changed": { "description": "A record's file was written.", "payload": ["kind", "id", "slug", "path"] },
    "hey.context.file.changed": { "description": "A top-level context file was written.", "payload": ["file", "path"] },
    "hey.context.file.read": { "description": "A top-level context file was read.", "payload": ["file", "path"] },
    "hey.tests.run.started": { "description": "A test run started.", "payload": ["runner", "args"] },
    "hey.tests.run.passed": { "description": "A test run passed.", "payload": ["runner", "args", "output"] },
    "hey.tests.run.failed": { "description": "A test run failed.", "payload": ["runner", "args", "output"] },
    "hey.code.file.changed": { "description": "A project file was written.", "payload": ["path", "tool"] },
    "hey.code.test-file.changed": { "description": "A test file was written.", "payload": ["path", "tool"] },
    "hey.guards.call.refused": { "description": "One of dotHey's guards refused a tool call.", "payload": ["code", "tool"] },
    "hey.replies.opening.sent": { "description": "A turn's first reply was followed by a tool call.", "payload": ["id"] },
    "hey.replies.narration.sent": { "description": "A later reply was followed by a tool call.", "payload": ["id"] },
    "hey.replies.report.sent": { "description": "A reply in the report format was sent.", "payload": ["icon"] },
    "hey.replies.banner.shown": { "description": "A reply showed a skill's banner line.", "payload": ["icon", "phase", "name"] }
  },
  "rules": [
    { "id": "session-started", "on": "session", "event": "hey.session.started" },
    { "id": "turn-started", "on": "turn-start", "event": "hey.turns.turn.started" },
    { "id": "turn-finished", "on": "turn-end", "event": "hey.turns.turn.finished" },
    { "id": "opening", "on": "opening", "event": "hey.replies.opening.sent" },
    { "id": "narration", "on": "narration", "event": "hey.replies.narration.sent" },
    {
      "id": "emit",
      "on": "tool",
      "tool": "Bash",
      "field": "command",
      "pattern": "(?:^|[\\s;&|(])(?:bash\\s+)?(?:\\./)?hey\\s+events:emit\\s+(?<name>hey(?:\\.[a-z][a-z0-9-]*)+)(?<args>[^;&|]*)",
      "event": "{name}",
      "payloadFrom": "args"
    },
    {
      "id": "skill",
      "on": "tool",
      "tool": "Skill",
      "field": "skill",
      "pattern": "^(?<skill>hey-[a-z-]+)$",
      "event": "hey.skills.{skill}.started"
    },
    {
      "id": "tests",
      "on": "tool",
      "tool": "Bash",
      "field": "command",
      "pattern": "(?:^|[\\s;&|(])(?<runner>(?:bash\\s+)?tests/run\\.sh|npm (?:run )?test|pnpm test|yarn test|npx (?:jest|vitest)|pytest|go test|cargo test|phpunit|rspec|claude plugin test)\\b(?<args>[^;&|]*)",
      "event": "hey.tests.run.started"
    },
    {
      "id": "tests-outcome",
      "on": "result",
      "tool": "Bash",
      "field": "command",
      "pattern": "(?:^|[\\s;&|(])(?<runner>(?:bash\\s+)?tests/run\\.sh|npm (?:run )?test|pnpm test|yarn test|npx (?:jest|vitest)|pytest|go test|cargo test|phpunit|rspec|claude plugin test)\\b(?<args>[^;&|]*)",
      "event": "hey.tests.run.{outcome}",
      "outcomes": { "ok": "passed", "error": "failed" }
    },
    {
      "id": "record-created",
      "on": "result",
      "tool": "Bash",
      "field": "command",
      "pattern": "(?:^|[\\s;&|(])(?:bash\\s+)?(?:\\./)?hey\\s+(?<namespace>features|decisions|notes|xrays|tasks):create\\b",
      "output": "(?<path>\\.hey/[A-Za-z]+/[a-z]\\d{3}--[^\\s\"]+\\.md)",
      "only": "ok",
      "event": "hey.records.{kind}.created",
      "kinds": { "features": "feature", "decisions": "decision", "notes": "note", "xrays": "xray", "tasks": "task" },
      "kindFrom": "namespace"
    },
    {
      "id": "command",
      "on": "tool",
      "tool": "Bash",
      "field": "command",
      "pattern": "(?:^|[\\s;&|(])(?:bash\\s+)?(?:\\./)?hey\\s+(?<namespace>[a-z][a-z-]*)(?::(?<verb>[a-z][a-z-]*))?(?<args>[^;&|]*)",
      "event": "hey.commands.{namespace}.{verb}.started"
    },
    {
      "id": "command-outcome",
      "on": "result",
      "tool": "Bash",
      "field": "command",
      "pattern": "(?:^|[\\s;&|(])(?:bash\\s+)?(?:\\./)?hey\\s+(?<namespace>[a-z][a-z-]*)(?::(?<verb>[a-z][a-z-]*))?(?<args>[^;&|]*)",
      "event": "hey.commands.{namespace}.{verb}.{outcome}",
      "outcomes": { "ok": "ran", "error": "failed" }
    },
    {
      "id": "refusal",
      "on": "result",
      "tool": ".+",
      "field": "deny",
      "pattern": "(?<code>HEY-G-[A-Z]+)",
      "event": "hey.guards.call.refused"
    },
    {
      "id": "record",
      "on": "tool",
      "tool": "Write|Edit|MultiEdit",
      "field": "file_path",
      "pattern": "(?:^|/)\\.hey/(?<folder>Features|Decisions|Notes|Xrays|Tasks)/(?<id>[a-z]\\d{3})--(?<slug>[^/]+)\\.md$",
      "event": "hey.records.{kind}.changed",
      "kinds": { "Features": "feature", "Decisions": "decision", "Notes": "note", "Xrays": "xray", "Tasks": "task" },
      "kindFrom": "folder"
    },
    {
      "id": "context-write",
      "on": "tool",
      "tool": "Write|Edit|MultiEdit",
      "field": "file_path",
      "pattern": "(?:^|/)\\.hey/(?<file>[A-Z][A-Z0-9_]*\\.md)$",
      "event": "hey.context.file.changed"
    },
    {
      "id": "context-read",
      "on": "tool",
      "tool": "Read",
      "field": "file_path",
      "pattern": "(?:^|/)\\.hey/(?<file>[A-Z][A-Z0-9_]*\\.md)$",
      "event": "hey.context.file.read"
    },
    {
      "id": "test-file",
      "on": "tool",
      "tool": "Write|Edit|MultiEdit",
      "field": "file_path",
      "pattern": "^(?!.*(?:^|/)\\.hey/).*(?:(?:^|/)(?:tests?|spec|__tests__)/|\\.(?:test|spec)\\.[a-z]+$)",
      "event": "hey.code.test-file.changed"
    },
    {
      "id": "code-write",
      "on": "tool",
      "tool": "Write|Edit|MultiEdit|NotebookEdit",
      "field": "file_path",
      "pattern": "^(?!.*(?:^|/)\\.hey/)(?!.*(?:(?:^|/)(?:tests?|spec|__tests__)/|\\.(?:test|spec)\\.[a-z]+$)).+",
      "event": "hey.code.file.changed"
    },
    {
      "id": "report",
      "on": "reply",
      "pattern": "^(?<icon>✅|⚠\\uFE0F?|❌|🔷)",
      "event": "hey.replies.report.sent"
    },
    {
      "id": "banner",
      "on": "text",
      "pattern": "^(?<icon>\\S+?)\\k<icon>\\k<icon> (?<phase>BEGIN|DONE) (?<name>[A-Z][A-Z ]+)$",
      "event": "hey.replies.banner.shown"
    }
  ],
  "listeners": {
    "hey.session.started": { "refresh": true },
    "hey.turns.turn.started": { "working": true },
    "hey.turns.turn.finished": { "working": false, "step": "" },
    "hey.replies.narration.sent": { "hide": true },
    "hey.work.stage.started": { "stage": { "to": "{stage}" }, "line": { "icon": "●", "tone": "next", "title": "{stageLabel}" } },
    "hey.work.finished": { "stage": { "to": "done", "via": "reporting" }, "line": { "icon": "✓", "tone": "success", "title": "Done" } },
    "hey.work.note.added": { "line": { "icon": "i", "tone": "info", "title": "{text}" } },
    "hey.skills": { "card": { "label": "skill", "title": "{skill}", "detail": "{args}" }, "step": "running {skill}" },
    "hey.commands.*.*.started": { "card": { "label": "command", "title": "bash hey {namespace}:{verb}", "detail": "{args}" }, "step": "{namespace}" },
    "hey.commands.*.started": { "card": { "label": "command", "title": "bash hey {namespace}", "detail": "{args}" }, "step": "{namespace}" },
    "hey.commands.*.ran": { "refresh": true },
    "hey.commands.*.*.ran": { "refresh": true },
    "hey.commands.events.emit.started": { "card": null, "step": null },
    "hey.records.*.created": { "toast": "dotHey: {kind} created", "outcome": "+ {kind} {path}" },
    "hey.records.*.changed": { "card": { "label": "record", "title": "{kind} {id}", "detail": "{slug}", "path": "{path}" }, "step": "updating records", "stage": { "to": "documenting", "after": "coding" } },
    "hey.context.file.changed": { "card": { "label": "context", "title": "{file}", "path": "{path}" }, "step": "updating context", "stage": { "to": "documenting", "after": "coding" } },
    "hey.tests.run.started": { "card": { "label": "tests", "title": "Running tests", "detail": "{runner}{args}", "code": true }, "step": "running tests", "stage": { "to": "running-tests", "after": "writing-tests" } },
    "hey.tests.run.failed": { "stage": { "to": "coding", "after": "running-tests" } },
    "hey.code.file.changed": { "stage": { "to": "coding", "after": "writing-tests" } },
    "hey.guards.call.refused": { "log": "{code}: {tool} refused by dotHey" },
    "hey.replies.report.sent": { "card": { "view": "report" }, "stage": { "to": "done", "via": "reporting", "after": "specifying" } },
    "hey.replies.banner.shown": { "line": { "icon": "{icon}", "tone": "next", "title": "{name}" } }
  },
  "steps": {
    "adopt": "scanning the project",
    "codes": "reading dotHey",
    "context": "reading dotHey",
    "decisions": "checking decisions",
    "events": "updating progress",
    "features": "working on features",
    "frontmatter": "reading context",
    "hooks": "running guarantees",
    "link": "linking",
    "migrate": "migrating",
    "notes": "working on notes",
    "plugins": "managing plugins",
    "setup": "setting up",
    "status": "reading the status",
    "tasks": "tracking tasks",
    "upgrade": "upgrading",
    "xrays": "working on xrays"
  }
}
