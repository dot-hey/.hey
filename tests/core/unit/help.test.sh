# shellcheck shell=bash
# Every command's help, read in one run: what holds for one holds for all.

# @tags cli

set_up() {
  project::shared
}

# The help page of every command of dotHey's, in <place>/<name>.
help_pages() {
  project::shared
  given core 'paths::read_flags
    kernel::core_commands > "$1/commands"
    while IFS="|" read -r name file; do (
      HEY_COMMAND="$name"; . "$file"
      { usage; kernel::docs_section "$file"; } | framework.console.output::help > "$1/$name"
    ) || { echo "$name failed" >&2; exit 1; }; done < "$1/commands"' "$1"
  assert_empty "$ERRORS"
}

test_every_command_loads_and_answers_help() {
  once help_pages help_pages
  assert_not_empty "$(cat "$ONCE/commands")"
  assert_empty "$(cd "$ONCE" && cut -d '|' -f 1 commands | xargs grep -L '^Usage:')"
}
