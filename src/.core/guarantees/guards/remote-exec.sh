# shellcheck shell=bash

# remoteExec: nothing a call downloads, or decodes, is run by that same call:
# piped, substituted, or saved to a file first. It follows the data from the
# program that brings it to the one that runs it, through any step between.
# Code that only takes a value from a download is no download.

hey::use core.guarantees.calls

core.guarantees.guards.remote-exec::check() {
  core.guarantees.guards.remote-exec::runs_nothing_remote || core.guarantees.dispatch::deny HEY-G-REMOTEEXEC
}

core.guarantees.guards.remote-exec::runs_nothing_remote() {
  printf '%s\n' "$CALLS_RECORDS" | LC_ALL=C awk -F '\037' -v FOLDER="$(core.guarantees.calls::directory)" '
    function base(word) { sub(/^.*\//, "", word); return word }

    # Whether <id> brings in what nobody has read: a download, or a decoding.
    function brings(id,   k) {
      if (NAME[id] ~ /^(curl|wget|aria2c|lynx|w3m|fetch|https?|xh|uudecode)$/) return 1
      if (NAME[id] !~ /^(base64|base32|openssl|xxd)$/) return 0
      for (k = 2; k <= COUNT[id]; k++) if (WORD[id, k] ~ /^(-d|-D|-r|--decode)$/) return 1
      return 0
    }

    # <word> as the path it is from where its command runs; one with a part
    # only known as it runs stands for itself.
    function place(word) {
      if (word == "" || word ~ /^\// || word ~ /^\034[0-9]+\034/) return word
      if (FOLDER == "\035" || word ~ /\035/) return ""
      while (sub(/^\.\//, "", word));
      return FOLDER "/" word
    }

    function is_inside(group, outer) {
      while (group != "" && group + 0 > 0) { if (group == outer) return 1; group = OUTER[group] }
      return 0
    }

    function is_remote_group(group,   id, found) {
      # Deeper than any real command goes: not to be told, so refused
      if (++DEPTH > 60) return 1
      found = (group in TAKEN_PIPE) && takes_remote(TAKEN_PIPE[group], TAKEN_STAGE[group])
      for (id in NAME) {
        if (found) break
        if (is_inside(GROUP[id], group)) found = brings(id) || takes_remote(PIPE[id], STAGE[id])
      }
      DEPTH--
      return found
    }

    # Whether <word> is what substitutions give, and that is remote.
    function is_remote(word,   group) {
      gsub(/[ \t\036]/, "", word)
      if (word !~ /^(\034[0-9]+\034)+$/) return 0
      while (match(word, /\034[0-9]+\034/)) {
        group = substr(word, RSTART + 1, RLENGTH - 2); word = substr(word, RSTART + RLENGTH)
        if (is_remote_group(group)) return 1
      }
      return 0
    }

    # Whether what leaves <pipe> up to <stage> is remote.
    function gives_remote(pipe, stage,   id, k, inner) {
      for (id in NAME) {
        if (PIPE[id] != pipe || STAGE[id] > stage) continue
        if (brings(id) || is_remote(INPUT[id])) return 1
        for (k = 2; k <= COUNT[id]; k++) if (is_remote(WORD[id, k])) return 1
      }
      for (inner in PARENT) if (PARENT[inner] == pipe && PARENT_STAGE[inner] <= stage && inner != pipe && gives_remote(inner, 1000)) return 1
      return 0
    }

    function takes_remote(pipe, stage) {
      while (pipe > 0) {
        if (stage > 0 && gives_remote(pipe, stage - 1)) return 1
        stage = PARENT_STAGE[pipe]; pipe = PARENT[pipe]
      }
      return 0
    }

    # Whether word <k> of <id> is a file the call saved a download to before.
    function is_brought(id, k,   path) {
      path = PLACE[id, k]
      return path != "" && (path in BROUGHT) && BROUGHT[path] < id + 0
    }

    # Whether <id> runs something remote: as its program, its code, or its input.
    function runs_remote(id,   k, word, name) {
      name = NAME[id]
      if (is_remote(WORD[id, 1]) || (WORD[id, 1] ~ /\// && is_brought(id, 1))) return 1
      if (name == "eval") { for (k = 2; k <= COUNT[id]; k++) if (is_remote(WORD[id, k])) return 1; return 0 }
      if (name !~ /^((ba|z|da|k|a|fi)?sh|source|\.|python[0-9.]*|perl[0-9.]*|ruby|node|nodejs|php|deno|bun|lua|tclsh|osascript|pwsh)$/) return 0
      for (k = 2; k <= COUNT[id]; k++) {
        word = WORD[id, k]
        if (word == "-" || word == "/dev/stdin" || (word == "-s" && name ~ /sh$/)) break
        if (word ~ /^-/) {
          if (word == "-m" && name ~ /^python/) return 0
          if (word ~ /^-[a-zA-Z]*[ceEpr]$/ || word ~ /^--(eval|print|run)$/) {
            # -l, -x and the like take no code; only these do
            if (name ~ /sh$|^python/ && word !~ /c$/) continue
            return is_remote(WORD[id, k + 1])
          }
          continue
        }
        return is_remote(word) || is_brought(id, k)
      }
      if (name == "source" || name == ".") return 0
      if (is_remote(INPUT[id])) return 1
      return takes_remote(PIPE[id], STAGE[id])
    }

    $1 == "D" { FOLDER = $2 }
    $1 == "G" { OUTER[$2] = $3 }
    $1 == "P" { TAKEN_PIPE[$2] = $3; TAKEN_STAGE[$2] = $4 }
    $1 == "I" { INPUT[$2] = INPUT[$2] $4 }
    $1 == "O" { WRITTEN[++writes] = place($3); WRITER[writes] = $2 }
    $1 == "C" {
      id = $2; GROUP[id] = $3; PIPE[id] = $4; STAGE[id] = $5
      PARENT[$4] = $6; PARENT_STAGE[$4] = $7; COUNT[id] = NF - 7
      for (k = 8; k <= NF; k++) { WORD[id, k - 7] = substr($k, 2); PLACE[id, k - 7] = place(WORD[id, k - 7]) }
      NAME[id] = base(WORD[id, 1])
    }

    END {
      for (k = 1; k <= writes; k++) {
        id = WRITER[k]
        if ((id in NAME) && gives_remote(PIPE[id], STAGE[id]) && !(WRITTEN[k] in BROUGHT)) BROUGHT[WRITTEN[k]] = id + 0
      }
      delete BROUGHT[""]
      for (id in NAME) if (runs_remote(id)) exit 1
    }
  '
}
