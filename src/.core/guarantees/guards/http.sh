# shellcheck shell=bash

# http: no program or fetch is given an unencrypted address. One that's only
# mentioned (a message, a search, what echo prints) goes ahead; one a program
# holds inside isn't seen here.

hey::use core.guarantees.calls

core.guarantees.guards.http::check() {
  local url
  url=$(printf '%s' "$GUARANTEE_URL" | tr '[:upper:]' '[:lower:]')
  [[ "$url" != http://* ]] && core.guarantees.guards.http::is_encrypted \
    || core.guarantees.dispatch::deny HEY-G-HTTP
}

# curl and wget take an address without a scheme, or one only known as it
# runs, as plain http: they need it written.
core.guarantees.guards.http::is_encrypted() {
  printf '%s\n' "$CALLS_RECORDS" | LC_ALL=C awk -F '\037' '
    $1 != "C" { next }
    {
      name = substr($8, 2); sub(/^.*\//, "", name)
      operands = 0; schemes = 0
      for (k = 9; k <= NF; k++) {
        if (substr($k, 1, 1) != "W") continue
        word = tolower(substr($k, 2))
        if (word !~ /^-/) operands++
        sub(/^--?[a-z-]+=/, "", word)
        if (word ~ /^http:\/\/[^\/]/) plain = 1
        if (word ~ /^[a-z][a-z0-9+.-]*:\/\//) schemes++
      }
      if ((name == "curl" || name == "wget") && operands && !schemes) plain = 1
    }
    END { exit plain }
  '
}
