# shellcheck shell=bash

# Plugins, made and added as their authors and users do. Adding one through
# the command needs a person, so these call what it calls once they agreed.

# A plugin repo scaffolded in <directory> (its name by default).
new_plugin() {
  SCAFFOLDED="$1"
  once "plugin-${1/\//-}" scaffold_plugin
  cp -R "$ONCE/plugin" "$PROJECT/${2:-${1#*/}}"
}

scaffold_plugin() {
  local place="$1"
  project::new
  given hey plugins:new "$SCAFFOLDED" plugin
  mv "$PROJECT/plugin" "$place/plugin"
}

# The plugin repo in <directory>, with only the plugin.json <document>.
bare_plugin() {
  mkdir -p "$PROJECT/$1/dothey"
  printf '%s\n' "$2" > "$PROJECT/$1/dothey/plugin.json"
}

# Writes the plugin.json in <directory>: the current plugin API, and the
# entries given, as links takes them.
manifest() {
  local directory="$1" groups
  shift
  groups=$(printf '%s\n' "$@" | links::json)
  jq -nc --argjson groups "$groups" --argjson api "$(plugin_api)" \
    '{requires: $api, description: "Test plugin.", link: ($groups | del(.append, .skip, .inactive)), append: $groups.append}' \
    > "$PROJECT/$directory/dothey/plugin.json"
}

# The plugin API this dotHey has, as it declares it.
plugin_api() {
  sed -n 's/^PLUGIN_API=//p' "$SOURCE_DIR/.core/system/plugins/manifest.sh" | tr -d '"'
}

PLUGIN_VALIDATE='hey::use core.system.plugins.service core.system.plugins.manifest
  core.system.plugins.service::fetch "$1" "" "$2"
  core.system.plugins.manifest::validate "$PLUGIN_SOURCE" "$1"'

# Whether the plugin <name> in <directory> may be added.
validate_plugin() {
  core "$PLUGIN_VALIDATE" "$1" "$2"
}

# Adds the plugin <name> from <directory>, its links left waiting.
add_plugin() {
  given core 'hey::use core.system.plugins.service core.system.plugins.console
    core.system.plugins.service::fetch "$1" "" "$2"
    core.system.plugins.console::install "$1" "$PLUGIN_SOURCE"
    core.system.plugins.console::suggest --refresh-plugin "$1"' "$1" "$2"
}

# Makes a plugin's waiting links active, as its user does.
take_links() {
  given hey plugins:link "$1" -y
}

remove_plugin() {
  given core 'hey::use core.system.plugins.service core.system.plugins.manifest
    core.system.plugins.service::uninstall "$1"
    core.system.plugins.manifest::unlock "$1"' "$1"
}

# The command <owner>:probe of the installed plugin <name>, running <body>.
probe_command() {
  mkdir -p "$DOTHEY/.plugins/$1/commands"
  printf '#!/usr/bin/env bash\nDESCRIPTION="Probe."\nusage() { :; }\nhandle() { %s; }\n' "$2" > "$DOTHEY/.plugins/$1/commands/probe.sh"
}

scenario::plugin_added() {
  new_plugin acme/widgets
  add_plugin acme/widgets widgets
}
