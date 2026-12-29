# shellcheck shell=bash
# The code of where the project stands, from what hey.json records.

# @tags f004 f011 status

set_up() {
  project::new genuine
  ready_settings
}

# "<the code> <the change to a ready project's settings>"
standings() {
  bashunit::data_set READY .
  bashunit::data_set HEY-SETUP '.state.setup.pending = ["context", "verify"]'
  bashunit::data_set HEY-SETUP 'del(.state.setup)'
  bashunit::data_set HEY-CONTEXT '.state.isReady = false | .state.setup.pending = ["context"]'
  bashunit::data_set HEY-CONTEXT '.state.isReady = false | del(.project)'
  bashunit::data_set HEY-PROJECT 'del(.project.name)'
  bashunit::data_set HEY-PROJECT '.project.name = "   "'
  bashunit::data_set HEY-PROJECT '.project.description = 42'
}

# @data_provider standings
test_what_is_due_is_coded() {
  edit_settings "$2"
  core 'hey::use core.guarantees.session; core.guarantees.session::status'
  assert_same "$1" "$OUTPUT"
}
