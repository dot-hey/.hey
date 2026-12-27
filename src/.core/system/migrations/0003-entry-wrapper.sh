#!/usr/bin/env bash

DESCRIPTION="Turn the hey at the project's root from a link into dotHey's core into a small script that runs it, so nothing of the core shows outside dotHey."

# The hey entry, rewritten as dotHey's wrapper (bin/entry) when it's a link to
# dotHey's hey as earlier releases made it; any other is left as it is.
migrate() {
  [ -L "$ENTRY_FILE" ] && [ "$ENTRY_FILE" -ef "$HEY_BIN" ] || return 0
  rm -f -- "$ENTRY_FILE" && cp -- "$ENTRY_SOURCE" "$ENTRY_FILE" && chmod +x -- "$ENTRY_FILE"
}
