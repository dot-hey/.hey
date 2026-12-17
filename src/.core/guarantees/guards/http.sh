# shellcheck shell=bash

# http: no unencrypted http:// request, by shell or fetch.

core.guarantees.guards.http::check() {
  local text
  text=$(printf '%s %s' "$(core.guarantees.dispatch::unquoted "$GUARANTEE_COMMAND")" "$GUARANTEE_URL" | tr '[:upper:]' '[:lower:]')
  [[ "$text" != *http://* ]] \
    || core.guarantees.dispatch::deny HEY-G-HTTP
}
