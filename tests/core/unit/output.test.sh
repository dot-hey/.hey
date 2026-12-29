# shellcheck shell=bash

# @tags framework

set_up() {
  project::shared
}

test_every_printed_line_masks_what_looks_like_a_secret() {
  local secret
  secret=$(fake_secret 9)
  core 'hey::use framework.console.output
    framework.console.output::line "clone with ghp_$1"
    framework.console.output::error "push failed: API_KEY=$1"
    hey::raise "request sent \"client_secret\": \"$1\""; exit 1' "$secret"
  assert_status 1
  assert_not_contains "$secret" "$OUTPUT$ERRORS"
  assert_contains "clone with ghp_F4******" "$OUTPUT"
  assert_contains "push failed: API_KEY=F4k3******" "$ERRORS"
  assert_contains '"client_secret": "F4k3******"' "$ERRORS"
}

test_nothing_is_styled_away_from_a_terminal() {
  core 'hey::use framework.console.output
    framework.console.output::line "Run bash hey link."
    framework.console.output::warn "kept $(framework.console.output::command "bash hey link")"'
  assert_same "Run bash hey link." "$OUTPUT"
  assert_same "! kept bash hey link" "$ERRORS"
}

test_pinentry_text_cannot_end_its_command() {
  core "hey::use framework.console.prompt; framework.console.prompt::assuan \$'100% sure\nBYE'"
  assert_same "100%25 sure%0ABYE" "$OUTPUT"
}

test_pinentry_asks_nothing_for_an_agent() {
  core 'hey::use framework.console.prompt; AI_AGENT=1 framework.console.prompt::pinentry "The token."'
  assert_status 1
  assert_empty "$OUTPUT"
}
