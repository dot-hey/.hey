# shellcheck shell=bash

set_up() {
  project::shared
}

# Runs <code> with the inputs loaded, drawn as at a terminal.
rich() {
  core "export HEY_UI=rich; hey::use framework.ui.select framework.ui.checkbox framework.ui.confirm; $1"
}

# The choice made by sending <keys> to a list of one, two, and three.
select_with() {
  rich "printf '$1' | framework.ui.select::ask 'Which?' one two three"
}

UP='\033[A' DOWN='\033[B' LEFT='\033[D' ENTER='\n' ESCAPE='\033'

test_select_moves_with_the_arrows() {
  select_with "$DOWN$DOWN$UP$ENTER"
  assert_same two "$OUTPUT"
}

test_select_wraps_around() {
  select_with "$UP$ENTER"
  assert_same three "$OUTPUT"
}

test_select_jumps_by_number() {
  select_with "2$ENTER"
  assert_same two "$OUTPUT"
}

test_checkbox_gives_every_option_left_checked() {
  rich "printf ' $DOWN$DOWN $UP  $ENTER' | framework.ui.checkbox::ask 'Which?' one two three"
  assert_same $'one\nthree' "$OUTPUT"
}

test_checkbox_starts_with_the_options_given_checked() {
  rich "printf '$DOWN $ENTER' | framework.ui.checkbox::ask --checked 1,3 'Which?' one two three"
  assert_same $'one\ntwo\nthree' "$OUTPUT"
}

test_confirm_answers_with_a_key_or_its_default() {
  local keys default expected
  while IFS='|' read -r keys default expected; do
    rich "printf '$keys' | framework.ui.confirm::ask 'Sure?' $default && echo yes || echo no"
    assert_same "$expected" "$OUTPUT" "[$keys] with the default [$default]"
  done <<CASES
y||yes
$ENTER||no
$ENTER|y|yes
$LEFT$ENTER||yes
CASES
}

test_escape_cancels_and_says_how_to_go_on() {
  rich "framework.ui.screen::on_cancel 'Run bash hey setup'; printf '$ESCAPE' | framework.ui.select::ask 'Which?' one two"
  assert_status 130
  assert_contains "bash hey setup" "$ERRORS"
  assert_empty "$OUTPUT"
}

test_inputs_ask_nothing_without_a_person() {
  core 'hey::use framework.ui.select framework.ui.checkbox framework.ui.confirm
    framework.ui.checkbox::ask "Which?" one two && echo answered
    framework.ui.confirm::ask "Sure?" y && echo answered
    AI_AGENT=1; printf "\n" | framework.ui.select::ask "Which?" one two && echo answered
    exit 0'
  assert_succeeded
  assert_empty "$OUTPUT"
}

test_plain_output_keeps_the_content_without_drawing() {
  core 'hey::use framework.ui.box framework.ui.banner framework.ui.progress framework.ui.steps framework.ui.rule
    framework.ui.banner::show Title Subtitle
    framework.ui.box::show Header one two
    framework.ui.rule::show 5
    framework.ui.progress::show 1 3 Linking
    framework.ui.progress::show 3 3 Linking
    for step in 1 2 3; do framework.ui.steps::show "$step" Linking foo bar; done'
  assert_same $'Title\nSubtitle\nHeader\none\ntwo\n-----' "$OUTPUT"
  assert_not_contains $'\033' "$ERRORS"
  assert_not_contains 1/3 "$ERRORS"
  assert_contains 3/3 "$ERRORS"
  assert_contains foo "$ERRORS"
  assert_contains bar "$ERRORS"
}

test_rich_output_draws_boxes_and_bars() {
  core 'export HEY_UI=rich; hey::use framework.ui.box framework.ui.progress
    printf "%s\n" "$UI_GLYPH_BOX_TOP_LEFT"
    framework.ui.box::show Header one
    UI_PROGRESS_STYLE=count framework.ui.progress::show 2 4'
  assert_contains "$(head -n 1 <<< "$OUTPUT")" "$(tail -n +2 <<< "$OUTPUT")"
  assert_contains 2/4 "$ERRORS"
}

test_terminals_without_unicode_get_ascii_glyphs() {
  core 'hey::use framework.ui.screen; echo "$UI_GLYPHS"; echo "$UI_GLYPH_POINTER"; echo "$UI_GLYPH_POINTER_ASCII"'
  assert_same ascii "$(sed -n 1p <<< "$OUTPUT")"
  assert_same "$(sed -n 3p <<< "$OUTPUT")" "$(sed -n 2p <<< "$OUTPUT")"
}

test_steps_stop_at_the_first_failure() {
  core 'hey::use framework.ui.steps
    work() { echo "did $1"; [ "$1" != bad ]; }
    framework.ui.steps::run Working work one bad three'
  assert_status 1
  assert_contains "did one" "$ERRORS"
  assert_contains "did bad" "$ERRORS"
  assert_not_contains "did three" "$ERRORS"
}

test_steps_draw_a_loader_beside_the_one_at_work() {
  core 'export HEY_UI=rich; hey::use framework.ui.steps
    work() { sleep 0.2; }
    printf "%s" "${UI_STEPS_LOADER_FRAMES[0]}"
    UI_STEPS_CURRENT=loader framework.ui.steps::run Working work one two'
  assert_succeeded
  assert_contains "$OUTPUT one" "$ERRORS"
}
