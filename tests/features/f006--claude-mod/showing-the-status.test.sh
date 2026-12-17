# shellcheck shell=bash
. "$(dirname -- "${BASH_SOURCE[0]}")/helpers.sh"

# Golden

test_status_show_gives_the_status_code() {
  assert_equal "$(status_value .status)" "HEY-SETUP"
}

test_status_show_gives_the_status_with_its_meaning() {
  local explained
  hey codes:explain HEY-SETUP --json
  explained="$OUTPUT"
  assert_equal "$(status_value .message)" "HEY-SETUP: $(json_value "$explained" .meaning) $(json_value "$explained" .next)"
}

test_the_newest_feature_and_its_stage_are_shown() {
  feature_record f001--old "" ""
  sleep 1
  feature_record f002--claude-mod "1. Do it." ""
  assert_equal "$(status_value .feature.id)" "f002"
  assert_equal "$(status_value .feature.name)" "claude-mod"
  assert_equal "$(status_value .feature.stage)" "planned"
}

test_a_feature_without_plan_or_map_is_documented() {
  feature_record f001--new "" ""
  assert_equal "$(status_value .feature.stage)" "documented"
}

test_a_feature_with_a_file_map_and_no_plan_is_built() {
  feature_record f001--done "" "- **Owns:** src/"
  assert_equal "$(status_value .feature.stage)" "built"
}

test_the_ui_settings_are_off_by_default() {
  hey status:show --json
  assert_contains "$OUTPUT" '"ui":{"toasts":false,"promptLine":false}'
}

test_each_ui_setting_turns_on_by_itself() {
  core "hey::use framework.helpers.json framework.helpers.fs; framework.helpers.json::set \"\$(cat '$DOTHEY/hey.json')\" .ui.toasts true | framework.helpers.fs::write '$DOTHEY/hey.json'"
  hey status:show --json
  assert_contains "$OUTPUT" '"ui":{"toasts":true,"promptLine":false}'
}

test_status_show_is_not_listed() {
  hey --json
  assert_not_contains "$OUTPUT" '"status:show"'
}

# Edge

test_no_feature_reads_as_null() {
  hey status:show --json
  assert_success
  assert_contains "$OUTPUT" '"feature":null'
}

test_files_that_are_not_records_are_ignored() {
  printf 'x\n' > "$DOTHEY/Features/notes.md"
  hey status:show --json
  assert_contains "$OUTPUT" '"feature":null'
}

# Adversarial

test_a_record_name_is_json_escaped() {
  feature_record 'f001--a"b' "" ""
  hey status:show --json
  assert_success
  assert_equal "$(json_value "$OUTPUT" .feature.id)" "f001"
}
