# shellcheck shell=bash
# What a prompt's flags ask for, and the filler pointed out after a reply.

# @tags f004 f005

set_up() {
  project::shared
}

# What the prompt <text> adds to the session.
on_prompt() {
  PROMPT="$1" guarantees 'guarantee prompt "GUARANTEE_PROMPT=\$PROMPT"; answer'
  assert_succeeded
}

test_each_flag_gives_its_directive_once() {
  local expected prompt
  while IFS='|' read -r expected prompt; do
    on_prompt "$prompt"
    assert_same "$expected" "$(sed -n 's/^- --\([a-z]*\):.*/\1/p' <<< "$OUTPUT" | joined)" "$prompt"
  done <<'CASES'
short|fix it --s
short|fix it --short
expand|fix it --expand
expand|fix it --e
xray|--x review this
xray|--xray review this
chat|show x004 --chat
short|--s do it --short
short|explain --s --e
CASES
}

test_what_is_no_flag_gives_nothing() {
  local prompt
  for prompt in 'fix the tests' 'rename --short-name and a--s' $'run `ls --s` and\n```\ncmd --x\n```'; do
    on_prompt "$prompt"
    assert_empty "$OUTPUT" "$prompt"
  done
}

# Ends a turn with the reply <text>, then gives what the next prompt adds; the
# fields each event has besides come after.
after_reply() {
  REPLY_TEXT="$1" guarantees 'guarantee stop "GUARANTEE_SESSION=s1; GUARANTEE_REPLY=\$REPLY_TEXT; $1"
    guarantee prompt "GUARANTEE_SESSION=s1; $2"; answer' "${2-}" "${3-}"
  assert_succeeded
}

test_filler_is_pointed_out_with_the_next_message() {
  local reply
  for reply in $'Done.\n\nLet me know if you need anything else!' 'Great question! It works like this.' \
    $'✅ Team invites · Done\n\nSay the word and I will start the next one.' 'Hope this helps.'; do
    after_reply "$reply"
    assert_contains HEY-R-FILLER "$OUTPUT" "$reply"
  done
}

test_a_clean_reply_adds_nothing() {
  after_reply 'Done: the tests pass.'
  assert_empty "$OUTPUT"
}

test_filler_inside_code_is_no_filler() {
  after_reply $'Added it: `echo hope this helps`\n```\nlet me know if\n```'
  assert_empty "$OUTPUT"
}

test_filler_is_pointed_out_once() {
  REPLY_TEXT='Hope this helps.' guarantees 'guarantee stop "GUARANTEE_SESSION=s1; GUARANTEE_REPLY=\$REPLY_TEXT"
    guarantee prompt GUARANTEE_SESSION=s1; answer; echo "<next>"
    guarantee prompt GUARANTEE_SESSION=s1; answer'
  assert_contains HEY-R-FILLER "${OUTPUT%%<next>*}"
  assert_empty "${OUTPUT#*<next>}"
}

test_only_its_own_session_is_told() {
  after_reply 'Hope this helps.' '' GUARANTEE_SESSION=s2
  assert_empty "$OUTPUT"
}

test_a_stop_that_goes_on_records_nothing() {
  after_reply 'Hope this helps.' GUARANTEE_CONTINUED=true
  assert_empty "$OUTPUT"
}

test_another_output_style_turns_the_check_off() {
  after_reply 'Hope this helps.' GUARANTEE_REPLIES_STYLE=other
  assert_empty "$OUTPUT"
  after_reply 'Hope this helps.' GUARANTEE_REPLIES_STYLE=dothey
  assert_contains HEY-R-FILLER "$OUTPUT"
}

test_the_finding_comes_beside_the_flags() {
  after_reply 'Hope this helps.' '' 'GUARANTEE_PROMPT="do it --s"'
  assert_contains HEY-R-FILLER "$OUTPUT"
  assert_contains '- --short:' "$OUTPUT"
}

test_a_session_id_cannot_lead_out_of_the_temporary_folder() {
  after_reply 'Hope this helps.' GUARANTEE_SESSION=../../x GUARANTEE_SESSION=../../x
  assert_empty "$OUTPUT"
  assert_empty "$(find "$SCRATCH" -name '*.replies')"
}

# --- Reports that keep to the card (f009)

test_a_report_line_past_the_card_or_a_label_of_words_is_pointed_out() {
  local reply long
  long=$(printf 'x%.0s' $(seq 1 61))
  for reply in $'✅ Fixed · Ready\n- Hook: '"$long" $'✅ Fixed · Ready\n- Text after the card: hidden' \
    $'⚠️ Partly · Ready\n⚠️ '"$long" $'✅ Fixed · Ready\n🔷 '"$long"; do
    after_reply "$reply"
    assert_contains HEY-R-REPORT "$OUTPUT" "$reply"
  done
}

test_a_report_within_the_card_and_what_is_no_report_add_nothing() {
  local reply fit
  # Characters are counted, not bytes: é and · take two and more
  fit=$(printf 'é%.0s' $(seq 1 60))
  for reply in $'✅ Fixed · Ready\n- Tests: 42 passed · 0 failed\n- Hook: '"$fit"$'\n⚠️ t009 is misnamed\n🔷 Run bash hey link' \
    "Plain answer: $fit$fit" $'✅✅✅ DONE BUILDING FEATURE\n- A long label: '"$fit$fit" \
    $'✅ Fixed · Ready\n```\n- Long code line: '"$fit$fit"$'\n```'; do
    after_reply "$reply"
    assert_empty "$OUTPUT" "$reply"
  done
}
