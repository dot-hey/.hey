# shellcheck shell=bash

set_up() {
  project::shared
}

# What <code> prints, drawn as at a terminal.
styled() {
  core "hey::use framework.console.output; { $1; } | awk -v styled=1 -f \"\$OUTPUT_RENDERER\""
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

test_commands_paths_and_values_stand_out_at_a_terminal() {
  styled "printf '%s\n' 'Run bash hey link:activate acme/widgets, then edit .hey/hey.json for \"x\".' | framework.console.output::highlight"
  assert_same $'Run \033[1mbash hey link:activate acme/widgets\033[0m, then edit \033[90m.hey/hey.json\033[0m for \033[3m"x"\033[0m.' "$OUTPUT"
}

test_nothing_is_styled_away_from_a_terminal() {
  core 'hey::use framework.console.output
    framework.console.output::line "Run bash hey link."
    framework.console.output::warn "kept $(framework.console.output::command "bash hey link")"'
  assert_same "Run bash hey link." "$OUTPUT"
  assert_same "! kept bash hey link" "$ERRORS"
}

test_a_style_goes_on_after_one_inside_it() {
  styled 'echo "$(framework.console.output::yellow "warn $(framework.console.output::path .hey/x) on")"'
  assert_same $'\033[33mwarn \033[90m.hey/x\033[0m\033[33m on\033[0m' "$OUTPUT"
}

test_a_style_goes_on_over_lines() {
  styled "echo \"\$(framework.console.output::note \$'one\ntwo')\""
  assert_same $'\033[94m\033[3mone\033[0m\n\033[94m\033[3mtwo\033[0m' "$OUTPUT"
}

test_bright_brightens_the_colors_inside_it() {
  styled 'echo "$(framework.console.output::bright "$(framework.console.output::red x) y")"'
  assert_same $'\033[91mx\033[0m y' "$OUTPUT"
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
