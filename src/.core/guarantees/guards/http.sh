# shellcheck shell=bash

# http: no program that connects, and no fetch, is given an unencrypted
# address. One that's only mentioned (a message, a namespace, a referer), or
# only known as the command runs, goes ahead.

hey::use core.guarantees.calls

core.guarantees.guards.http::check() {
  local url
  url=$(printf '%s' "$GUARANTEE_URL" | tr '[:upper:]' '[:lower:]')
  [[ "$url" != http://* ]] && core.guarantees.guards.http::is_encrypted \
    || core.guarantees.dispatch::deny HEY-G-HTTP
}

core.guarantees.guards.http::is_encrypted() {
  printf '%s\n' "$CALLS_RECORDS" | LC_ALL=C awk -F '\037' '
    BEGIN {
      CLIENT = "^(curl|wget|aria2c|lynx|w3m|fetch|https?|xh|git|hg|svn|npm|pnpm|yarn|pip3?|composer|docker|brew|gem)$"
      # The options whose value is no address to connect to
      ASIDE = "^--?(referer|proxy|preproxy|noproxy|header|user|user-agent|cookie|origin|output|output-document|out|write-out|json|post-data|form|form-string|data[a-z-]*)$"
      # The short ones that take a value, as the last of their group
      TAKES["curl"] = "^-[a-zA-Z]*[AbcCdDeEFhHKmoPQrtTuUwxXyYz]$"
      TAKES["wget"] = "^-[a-zA-Z]*[aeioOPQtTUwABDIRXl]$"
    }

    # Whether git is given an address to connect to, not a setting or a search.
    function is_git_transfer(   k, word) {
      for (k = 9; k <= NF; k++) {
        word = substr($k, 2)
        if (word ~ /^-[Cc]$/) { k++; continue }
        if (word !~ /^-/) return word ~ /^(clone|fetch|pull|push|ls-remote|remote|submodule)$/
      }
      return 0
    }

    $1 != "C" { next }
    {
      name = substr($8, 2); sub(/^.*\//, "", name)
      if (name !~ CLIENT || (name == "git" && !is_git_transfer())) next
      bare = 0; schemes = 0; is_unsure = 0
      for (k = 9; k <= NF; k++) {
        if (substr($k, 1, 1) != "W") continue
        word = tolower(substr($k, 2)); before = substr($(k - 1), 2)
        if (before ~ ASIDE || ((name in TAKES) && before ~ TAKES[name])) continue
        if (match(word, /^--?[a-z-]+=/)) {
          if (substr(word, 1, RLENGTH - 1) ~ ASIDE) continue
          word = substr(word, RLENGTH + 1)
          if (word !~ /:\/\//) continue
        }
        if (word ~ /^-/) continue
        if (word ~ /^http:\/\/[^\/]/) plain = 1
        if (word ~ /^[a-z][a-z0-9+.-]*:\/\//) schemes++
        # Known only as it runs, or the value of an option not told apart
        else if (word ~ /^[\034\035\005\006\016]/ || before ~ /^--[a-z0-9.-]+$/) is_unsure = 1
        else bare++
      }
      # curl and wget take an address without a scheme as plain http
      if ((name == "curl" || name == "wget") && bare && !schemes && !is_unsure) plain = 1
    }
    END { exit plain }
  '
}
