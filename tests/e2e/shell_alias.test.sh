# shellcheck shell=bash
# The hey alias in a person's shells, and the entry it runs.

# @tags f001

set_up() {
  project::new
}

# bash hey, for someone whose shell is <shell>.
hey_in() {
  local shell="$1"
  shift
  run env SHELL="/bin/$shell" bash ./hey "$@"
}

# How many aliases <file> in the home folder has.
aliases_in() {
  grep -c '^alias hey' "$HOME/$1"
}

bash_file() {
  [ "$(uname -s)" = Darwin ] && echo .bash_profile || echo .bashrc
}

test_the_alias_is_written_once_for_each_shell() {
  local shell file
  printf 'export EDITOR=vi\n' > "$HOME/.zshrc"
  while read -r shell file; do
    given hey_in "$shell" alias:add -y
    hey_in "$shell" alias:add -y
    assert_succeeded "$shell"
    assert_same 1 "$(aliases_in "$file")" "$shell"
  done <<SHELLS
bash $(bash_file)
zsh .zshrc
fish .config/fish/config.fish
tcsh .tcshrc
SHELLS
  assert_holds "export EDITOR=vi" "$HOME/.zshrc"
}

test_the_alias_runs_dothey_from_the_projects_root() {
  given hey_in bash alias:add -y
  run bash -O expand_aliases -c '. "$1"
hey version' _ "$HOME/$(bash_file)"
  assert_succeeded
  assert_contains dotHey "$OUTPUT"
  rm "$PROJECT/hey"
  run bash -O expand_aliases -c '. "$1"
hey version' _ "$HOME/$(bash_file)"
  assert_succeeded
}

test_removing_takes_it_out_of_every_shell_and_nothing_else() {
  given hey_in zsh alias:add --shell fish,ksh,zsh -y
  printf 'keep me\n' >> "$HOME/.zshrc"
  hey_in zsh alias:remove -y
  assert_succeeded
  assert_empty "$(cat "$HOME/.zshrc" "$HOME/.kshrc" "$HOME/.config/fish/config.fish" | grep 'alias hey')"
  assert_holds "keep me" "$HOME/.zshrc"
}

test_only_the_shells_named_are_written() {
  hey_in zsh alias:add --shell fish,ksh -y
  assert_succeeded
  assert_same "1 1" "$(aliases_in .kshrc) $(aliases_in .config/fish/config.fish)"
  assert_absent "$HOME/.zshrc"
  hey_in zsh alias:add --shell powershell -y
  assert_status 2
}

test_a_linked_file_is_written_through_its_link() {
  mkdir "$SCRATCH/dotfiles"
  : > "$SCRATCH/dotfiles/zshrc"
  ln -s ../dotfiles/zshrc "$HOME/.zshrc"
  hey_in zsh alias:add -y
  assert_succeeded
  assert_is_symlink "$HOME/.zshrc"
  assert_holds "alias hey=" "$SCRATCH/dotfiles/zshrc"
}

test_an_agent_cannot_change_a_persons_shell() {
  HEY_INTERNAL_CALL="" AI_AGENT=1 hey_in zsh alias:add -y
  assert_status 5
  assert_absent "$HOME/.zshrc"
}

test_setup_puts_back_a_missing_entry_and_says_how_to_run_it() {
  rm "$PROJECT/hey"
  run env SHELL=/bin/sh bash "$DOTHEY/.core/system/bin/hey" setup --harness agents --yes
  assert_succeeded
  assert_links_to "$DOTHEY/.core/system/bin/hey" "$PROJECT/hey"
  assert_contains "echo .hey/.core/system/bin/hey" "$OUTPUT"
  hey_in zsh setup --harness agents --yes
  assert_contains "bash hey alias:add" "$OUTPUT"
}
