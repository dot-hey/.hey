# Reads a shell command, on stdin, as the shell itself would: quotes, escapes,
# variables, substitutions, heredocs, pipes and compound commands. Out, one
# record per line, its fields split by \037, saying what the command does:
#
#   C id group pipe stage parent-pipe parent-stage word…   a program and its
#     words, each with its kind first: W, or T for what the program only takes
#     as text (a message, a pattern, what echo prints)
#   O id path      a file it writes: a redirect's, or a utility's that writes
#   X id path      a path it removes, moves or re-permissions, with all in it
#   R id path      a path it does so to alone, not to what it holds
#   I id op text   what it reads: < a file, << a heredoc, <<< a string
#   G group parent a substitution, $(…), `…` or <(…), and the one it's in
#   P group pipe stage  a group that stands for what comes into a pipe's
#     stage, as read takes it into a variable
#   D dir          the folder the records after it start from, once a cd changed
#     it; \035 when it's only known as it runs
#   E              it couldn't be read to its end
#
# In a word, \034<group>\034 stands for a substitution's output, \035 for a
# value only known as it runs, \005 \006 \016 for an unquoted * ? [, and \036
# for a newline. What a string makes a shell run (sh -c, eval, a heredoc) is
# read too, as commands of their own. -v cwd=<directory> is where it starts.

function set_of(list, target,   parts, count, k) {
  count = split(list, parts, " ")
  for (k = 1; k <= count; k++) target[parts[k]] = 1
}

BEGIN {
  FIELD = "\037"; UNKNOWN = "\035"; MARK = "\034"; DEPTH_LIMIT = 40
  set_of("sh bash zsh dash ksh ash fish", SHELL)
  set_of("sudo doas env command builtin exec nice ionice nohup time timeout stdbuf setsid xargs busybox", RUNNER)
  set_of("echo printf : true false", PRINTER)
  set_of("export declare typeset local readonly", DECLARER)
  set_of("grep egrep fgrep rg ag ack sed awk gawk mawk jq yq", SEARCHER)
  set_of("cat head tail less more wc sort uniq cut tr diff cmp find ls test [ [[ basename dirname", LOCAL)
  set_of("rm rmdir unlink shred chmod chown chgrp mv", REMOVER)
  set_of("truncate touch mkdir tee", WRITER)
  set_of("cp ln install rsync mv", COPIER)
  set_of("cd pushd popd", MOVER)
  set_of("curl wget aria2c", DOWNLOADER)
  CWD = cwd
  while ((getline line) > 0) text = text (lines++ ? "\n" : "") line
  S = text; P = 1; L = length(S)
  parse_list("")
  if (BAD) print "E"
}

function at(n) { return substr(S, P, n) }
function mark(group) { return MARK group MARK }
function base(word) { sub(/^.*\//, "", word); return word }

# --- The folder commands run in

function go(folder) {
  if (folder == CWD) return
  CWD = folder
  print "D" FIELD plain(folder)
}

# Where cd leads from here: as the shell takes it, .. undoing the last step.
function change_folder(id, first, last, name,   k, word, count, parts, kept, n) {
  if (name == "popd") { go(UNKNOWN); return }
  for (k = first + 1; k <= last && WORD[id, k] ~ /^-[LPe@-]+$/; k++);
  word = k <= last ? WORD[id, k] : (name == "cd" ? variable("HOME") : UNKNOWN)
  if (word ~ /[\034\035\005\006\016]/ || word == "-" || word ~ /^\+[0-9]/) { go(UNKNOWN); return }
  if (word !~ /^\//) {
    if (CWD == UNKNOWN) return
    word = CWD "/" word
  }
  count = split(word, parts, "/"); n = 0
  for (k = 1; k <= count; k++) {
    if (parts[k] == "" || parts[k] == ".") continue
    if (parts[k] == "..") { if (n) n--; continue }
    kept[++n] = parts[k]
  }
  word = ""
  for (k = 1; k <= n; k++) word = word "/" kept[k]
  go(word == "" ? "/" : word)
}

# --- Lists, pipelines and compound commands

# Past blanks and escaped line ends.
function skip_blanks(   c) {
  while (P <= L) {
    c = at(1)
    if (c == " " || c == "\t" || c == "\r") P++
    else if (c == "\\" && at(2) == "\\\n") P += 2
    else return
  }
}

# Past a line end, and the heredocs whose bodies start after it.
function newline() {
  P++
  while (HEREDOC_NEXT < HEREDOCS) read_heredoc(++HEREDOC_NEXT)
}

function skip_comment() { while (P <= L && at(1) != "\n") P++ }

function skip_lines() {
  while (P <= L) {
    skip_blanks()
    if (at(1) == "\n") newline()
    else if (at(1) == "#") skip_comment()
    else return
  }
}

# The plain word ahead, for reserved words; nothing past 8 letters.
function ahead(   part) {
  part = at(9)
  if (!match(part, /^([a-z]+|[{}!])/)) return ""
  part = substr(part, 1, RLENGTH)
  return substr(S, P + RLENGTH, 1) ~ /^[ \t\r\n;&|()<>]?$/ ? part : ""
}

# Commands up to one of <closers> (" ) ", " fi ", …), which it returns.
function parse_list(closers,   c, word, before, found) {
  found = ""
  if (++DEPTH > DEPTH_LIMIT) { BAD = 1; P = L + 1 }
  while (1) {
    skip_lines()
    if (P > L) { if (closers != "") BAD = 1; break }
    c = at(1)
    if (at(2) == ";;" && index(closers, " ;; ")) { P += 2; found = ";;"; break }
    if (c == ")" && index(closers, " ) ")) { P++; found = ")"; break }
    if (c == ")" || c == ";" || c == "|" || (c == "&" && at(2) != "&>")) { P++; continue }
    word = ahead()
    if (word != "" && index(closers, " " word " ")) { P += length(word); found = word; break }
    if (word == "then" || word == "do" || word == "else" || word == "elif") { P += length(word); continue }
    before = P
    parse_pipeline()
    if (P == before) P++
  }
  DEPTH--
  return found
}

# Each stage of a pipe runs in a shell of its own, so its cd ends with it.
function parse_pipeline(   pipe, stage, folder) {
  pipe = ++PIPES; stage = 0; folder = CWD
  while (1) {
    skip_blanks()
    if (ahead() == "!") { P++; skip_blanks() }
    parse_command(pipe, stage)
    skip_blanks()
    if (at(1) != "|" || at(2) == "||") { if (stage) go(folder); return }
    go(folder)
    P += at(2) == "|&" ? 2 : 1
    stage++
    skip_lines()
  }
}

function parse_inside(closers, pipe, stage,   pipe_before, stage_before, found) {
  pipe_before = PARENT_PIPE; stage_before = PARENT_STAGE
  PARENT_PIPE = pipe; PARENT_STAGE = stage
  found = parse_list(closers)
  PARENT_PIPE = pipe_before; PARENT_STAGE = stage_before
  return found
}

# A subshell's cd ends with it, a function's comes only when it's called, and
# after a branch or a loop there's no telling whether its cd ran.
function parse_command(pipe, stage,   word, id, folder) {
  word = ahead(); folder = CWD
  id = ++COMMANDS; COUNT[id] = 0
  if (at(2) == "((") { P += 2; skip_arithmetic() }
  else if (at(1) == "(") { P++; parse_inside(" ) ", pipe, stage); go(folder) }
  else if (word == "{") { P++; parse_inside(" } ", pipe, stage) }
  else if (word == "if") { P += 2; parse_inside(" fi ", pipe, stage) }
  else if (word == "while" || word == "until") { P += 5; parse_inside(" done ", pipe, stage) }
  else if (word == "for" || word == "select") { P += length(word); parse_for(id, pipe, stage) }
  else if (word == "case") { P += 4; parse_case(id, pipe, stage) }
  else if (word == "function") {
    P += 8; skip_blanks(); read_words(id); skip_blanks()
    if (at(2) == "()") P += 2
    skip_lines()
    parse_command(pipe, stage)
    go(folder)
    return
  }
  else { parse_simple(id, pipe, stage); return }
  if (word ~ /^(if|while|until|for|select|case)$/ && CWD != folder) go(UNKNOWN)
  read_redirects(id)
}

# One pass of the loop stands for all of them, with the value that asks for
# the most care: an address, or a path in a hidden folder, before the others.
function parse_for(id, pipe, stage,   name, k) {
  skip_blanks()
  if (at(2) == "((") { P += 2; skip_arithmetic() }
  else {
    read_words(id); name = WORD[id, 1]
    skip_lines()
    if (ahead() == "in") { P += 2; read_all_words(id) }
    VALUE[name] = COUNT[id] > 1 ? WORD[id, 2] : UNKNOWN
    for (k = 2; k <= COUNT[id]; k++) if (WORD[id, k] ~ /^http:\/\/|(^|\/)\.[^.\/]/) VALUE[name] = WORD[id, k]
  }
  parse_inside(" done ", pipe, stage)
}

function parse_case(id, pipe, stage,   before) {
  skip_blanks(); read_words(id); skip_lines()
  P += 2
  while (P <= L) {
    skip_lines()
    if (ahead() == "esac") { P += 4; return }
    if (at(1) == "(") P++
    while (P <= L && at(1) != ")") { before = P; read_words(id); if (P == before) P++ }
    P++
    if (parse_inside(" ;; esac ", pipe, stage) != ";;") return
  }
}

function skip_arithmetic(   depth, c) {
  depth = 2
  while (P <= L && depth > 0) {
    c = at(1)
    if (c == "$") { dollar(1); continue }
    if (c == "(") depth++
    if (c == ")") depth--
    P++
  }
  if (depth > 0) BAD = 1
}

# --- One command: its words, assignments and redirects

function read_redirects(id,   part, op) {
  while (1) {
    skip_blanks()
    part = at(12)
    if (at(2) == "<(" || at(2) == ">(") return
    if (!match(part, /^[0-9]*(&>>|&>|<<<|<<-|<<|<&|>&|<>|>>|>\||<|>)/)) return
    op = substr(part, 1, RLENGTH); P += RLENGTH
    sub(/^[0-9]+/, "", op)
    skip_blanks()
    if (op == "<<" || op == "<<-") open_heredoc(id, op)
    else read_redirect(id, op)
  }
}

function read_redirect(id, op,   slot, k) {
  slot = ++COMMANDS; COUNT[slot] = 0
  read_words(slot)
  for (k = 1; k <= COUNT[slot]; k++) {
    if (op ~ /&$/ && WORD[slot, k] ~ /^[0-9-]+$/) continue
    if (op ~ />/) record("O", id, WORD[slot, k])
    else record("I", id FIELD op, WORD[slot, k])
    if (op == "<<<") STRING[id] = WORD[slot, k]
    if (op == "<") FROM[id] = 1
  }
}

function read_all_words(id,   before) {
  while (P <= L) {
    skip_blanks()
    before = P
    if (at(1) ~ /^[\n;&|)]?$/) return
    read_words(id)
    if (P == before) return
  }
}

function parse_simple(id, pipe, stage,   c, before, folder) {
  while (P <= L) {
    read_redirects(id)
    c = at(1)
    if (c == "" || c ~ /^[#\n;|)&]$/) break
    if (c == "(") {
      # A function's definition, read as if it ran
      if (COUNT[id] != 1 || !match(substr(S, P, 40), /^\([ \t]*\)/)) break
      P += RLENGTH
      skip_lines()
      folder = CWD
      parse_command(pipe, stage)
      go(folder)
      return
    }
    before = P
    read_words(id, COUNT[id] == 0)
    if (P == before) P++
    if (COUNT[id] == 1 && WORD[id, 1] == "[[") read_test(id)
  }
  analyse(id, 1, pipe, stage)
}

# The words of [[ … ]], whose operators aren't the shell's.
function read_test(id,   before) {
  while (P <= L && WORD[id, COUNT[id]] != "]]") {
    skip_lines()
    before = P
    if (at(1) !~ /^[<>&|()]$/) read_words(id)
    if (P == before) P++
  }
}

# Adds <word> to <id>'s, each of the words its braces make on its own.
function push(id, word,   open, depth, k, c, start, head, tail, made) {
  open = index(word, "\002")
  if (open) {
    head = substr(word, 1, open - 1); start = open + 1; depth = 0; made = ""
    for (k = open; k <= length(word); k++) {
      c = substr(word, k, 1)
      if (c == "\002") depth++
      if (c == "\003" && depth == 1) { made = made head substr(word, start, k - start) "\001"; start = k + 1 }
      if (c == "\004" && --depth == 0) break
    }
    if (depth == 0 && made != "") {
      made = made head substr(word, start, k - start) "\001"
      tail = substr(word, k + 1)
      while ((k = index(made, "\001")) > 0) { push(id, substr(made, 1, k - 1) tail); made = substr(made, k + 1) }
      return
    }
  }
  WORD[id, ++COUNT[id]] = unbraced(word)
}

function unbraced(word) {
  gsub(/\002/, "{", word); gsub(/\003/, ",", word); gsub(/\004/, "}", word)
  return word
}

# The word ahead into <id>'s words: none when there's none, several when a
# variable or braces make more; an assignment (<leading>) sets its variable.
function read_words(id, leading,   word, started, c, part, name, k) {
  word = ""; started = 0
  while (P <= L) {
    c = at(1)
    if ((c == "<" || c == ">") && at(2) == c "(") { P += 2; word = word substitution(); started = 1; continue }
    if (c ~ /^[ \t\r\n;&|()<>]$/) break
    if (c == "$") {
      part = dollar(0)
      if (QUOTED) { word = word part; started = 1; continue }
      if (!leading || word !~ /^[A-Za-z_][A-Za-z0-9_]*\+?=/) {
        gsub(/\*/, "\005", part); gsub(/\?/, "\006", part); gsub(/\[/, "\016", part)
        # Unquoted, a value's blanks end a word
        while (match(part, /[ \t\n]+/)) {
          word = word substr(part, 1, RSTART - 1); part = substr(part, RSTART + RLENGTH)
          if (word != "") push(id, word)
          word = ""
        }
      }
      word = word part
      if (part != "") started = 1
      continue
    }
    started = 1
    if (c == "\\") { if (at(2) != "\\\n") word = word substr(S, P + 1, 1); P += 2 }
    else if (c == "'") {
      k = index(substr(S, P + 1), "'")
      if (!k) { BAD = 1; P = L + 1; break }
      word = word substr(S, P + 1, k - 1); P += k + 1
    }
    else if (c == "\"") { P++; word = word quoted("\"") }
    else if (c == "`") word = word backquoted()
    else if (c == "~" && word == "" && substr(S, P + 1, 1) ~ /^[\/ \t\n;&|)]?$/) { P++; word = variable("HOME") }
    else {
      P++
      k = index("*?[{,}", c)
      word = word (k ? substr("\005\006\016\002\003\004", k, 1) : c)
      if (c == "=" && leading && at(1) == "(" && word ~ /^[A-Za-z_][A-Za-z0-9_]*\+?=$/) {
        read_array(substr(word, 1, index(word, "=") - 1))
        return
      }
    }
  }
  if (!started && word == "") return
  # [ and [[ are programs, not patterns
  if (word ~ /^\016+$/) gsub(/\016/, "[", word)
  if (leading && match(word, /^[A-Za-z_][A-Za-z0-9_]*\+?=/)) { assign(word); return }
  push(id, word)
}

function assign(word,   name) {
  match(word, /^[A-Za-z_][A-Za-z0-9_]*\+?=/)
  name = substr(word, 1, RLENGTH - 1)
  word = unbraced(substr(word, RLENGTH + 1))
  if (sub(/\+$/, "", name)) word = variable(name) word
  VALUE[name] = word
}

function read_array(name,   slot, before) {
  P++
  slot = ++COMMANDS; COUNT[slot] = 0
  while (P <= L) {
    skip_lines()
    if (at(1) == ")") break
    before = P
    read_words(slot)
    if (P == before) P++
  }
  P++
  VALUE[name] = COUNT[slot] ? WORD[slot, 1] : ""
}

# --- Expansions

function variable(name) {
  if (name in VALUE) return VALUE[name]
  if (name == "PWD") return CWD
  if (name in ENVIRON) return ENVIRON[name]
  return UNKNOWN
}

# Text up to <closer> (or the end, for a heredoc) as double quotes read it.
function quoted(closer,   text, c) {
  text = ""
  while (P <= L) {
    c = at(1)
    if (closer != "" && c == closer) { P++; return text }
    if (c == "\\") {
      c = substr(S, P + 1, 1); P += 2
      if (c != "\n") text = text (c ~ /^[$`"\\]$/ ? c : "\\" c)
    }
    else if (c == "$") text = text dollar(1)
    else if (c == "`") text = text backquoted()
    else { text = text c; P++ }
  }
  if (closer != "") BAD = 1
  return text
}

function enter(   group) {
  group = ++GROUPS
  print "G" FIELD group FIELD GROUP + 0
  return group
}

# $( or <( already read: its commands, up to the closing one.
function substitution(   group, group_before, folder) {
  group = enter(); folder = CWD
  # Its commands read the same input as the one it's in
  group_before = GROUP; GROUP = group
  parse_list(" ) ")
  GROUP = group_before; go(folder)
  QUOTED = 0
  return mark(group)
}

function backquoted(   text, c, group, group_before) {
  text = ""; P++
  while (P <= L && (c = at(1)) != "`") {
    if (c == "\\" && substr(S, P + 1, 1) ~ /^[`\\$]$/) { P++; c = at(1) }
    text = text c; P++
  }
  if (P > L) BAD = 1
  P++
  group = enter()
  group_before = GROUP; GROUP = group
  run_shell(text, PARENT_PIPE, PARENT_STAGE)
  GROUP = group_before
  QUOTED = 0
  return mark(group)
}

# What $ stands for here, <inside> double quotes or not; QUOTED says whether
# the value is one the shell leaves whole ($'…' and $"…").
function dollar(inside,   c, value, part) {
  QUOTED = 0
  c = substr(S, P + 1, 1)
  if (at(3) == "$((") { P += 3; skip_arithmetic(); QUOTED = 0; return UNKNOWN }
  if (c == "(") { P += 2; return substitution() }
  if (c == "{") { P += 2; value = braced(); QUOTED = 0; return value }
  if (c == "'" && !inside) { P += 2; value = ansi(); QUOTED = 1; return value }
  if (c == "\"" && !inside) { P += 2; value = quoted("\""); QUOTED = 1; return value }
  part = substr(S, P + 1, 80)
  if (match(part, /^[A-Za-z_][A-Za-z0-9_]*/)) { P += RLENGTH + 1; return variable(substr(part, 1, RLENGTH)) }
  if (c ~ /^[0-9@*#?$!-]$/) { P += 2; return UNKNOWN }
  P++
  return "$"
}

# ${ already read: its value, with the default it gives when it has none.
function braced(   part, name, rest, c, value) {
  part = substr(S, P, 80); name = ""; rest = ""
  if (match(part, /^[#!]?([A-Za-z_][A-Za-z0-9_]*|[0-9]+|[@*#?$!-])/)) { name = substr(part, 1, RLENGTH); P += RLENGTH }
  while (P <= L && (c = at(1)) != "}") {
    if (c == "$") rest = rest dollar(1)
    else if (c == "`") rest = rest backquoted()
    else if (c == "\"") { P++; rest = rest quoted("\"") }
    else if (c == "\\") { rest = rest substr(S, P + 1, 1); P += 2 }
    else { rest = rest c; P++ }
  }
  if (P > L) BAD = 1
  P++
  value = name ~ /^[A-Za-z_]/ ? variable(name) : UNKNOWN
  if (rest == "") return value
  if (match(rest, /^:?[-=]/)) {
    part = substr(rest, RLENGTH + 1)
    if (value != "" && value != UNKNOWN) return value
    if (rest ~ /^:?=/) VALUE[name] = part
    return part
  }
  # Any other form changes the value: only what's in it is known
  value = UNKNOWN
  while (match(rest, /\034[0-9]+\034/)) { value = value substr(rest, RSTART, RLENGTH); rest = substr(rest, RSTART + RLENGTH) }
  return value
}

function digits(text, radix,   k, value) {
  value = 0; text = tolower(text)
  for (k = 1; k <= length(text); k++) value = value * radix + index("0123456789abcdef", substr(text, k, 1)) - 1
  return value
}

# $'…', its escapes as the characters they name.
function ansi(   text, c, part) {
  text = ""
  while (P <= L && (c = at(1)) != "'") {
    if (c != "\\") { text = text c; P++; continue }
    part = substr(S, P + 1, 9)
    if (match(part, /^x[0-9A-Fa-f][0-9A-Fa-f]?/) || match(part, /^[uU][0-9A-Fa-f]+/)) { text = text sprintf("%c", digits(substr(part, 2, RLENGTH - 1), 16)); P += RLENGTH + 1 }
    else if (match(part, /^[0-7][0-7]?[0-7]?/)) { text = text sprintf("%c", digits(substr(part, 1, RLENGTH), 8)); P += RLENGTH + 1 }
    else {
      c = substr(part, 1, 1)
      text = text (c == "n" ? "\n" : c == "t" ? "\t" : c)
      P += 2
    }
  }
  if (P > L) BAD = 1
  P++
  return text
}

# --- Heredocs

function open_heredoc(id, op,   delimiter, c, literal) {
  delimiter = ""; literal = 0
  while (P <= L && (c = at(1)) !~ /^[ \t\r\n;&|()<>]$/) {
    P++
    if (c == "\\") { literal = 1; delimiter = delimiter at(1); P++ }
    else if (c == "'" || c == "\"") {
      literal = 1
      while (P <= L && at(1) != c) { delimiter = delimiter at(1); P++ }
      P++
    }
    else delimiter = delimiter c
  }
  HEREDOCS++
  HEREDOC[HEREDOCS] = delimiter; HEREDOC_OF[HEREDOCS] = id
  HEREDOC_LITERAL[HEREDOCS] = literal; HEREDOC_TABS[HEREDOCS] = (op == "<<-")
  FROM[id] = 1
}

function read_heredoc(n,   body, line, end, id, s, p, l) {
  body = ""; id = HEREDOC_OF[n]
  while (P <= L) {
    end = index(substr(S, P), "\n")
    line = end ? substr(S, P, end - 1) : substr(S, P)
    P += end ? end : length(line) + 1
    if (HEREDOC_TABS[n]) sub(/^\t+/, "", line)
    if (line == HEREDOC[n]) break
    body = body line "\n"
  }
  if (!HEREDOC_LITERAL[n]) {
    s = S; p = P; l = L
    S = body; P = 1; L = length(S)
    body = quoted("")
    S = s; P = p; L = l
  }
  record("I", id FIELD "<<", body)
  if (RUNS_INPUT[id]) run_shell(body, RUN_PIPE[id], RUN_STAGE[id])
}

# --- What a command does

function plain(word) {
  gsub(/\n/, "\036", word); gsub(/\037/, "", word)
  return word
}

function record(kind, id, word) { print kind FIELD id FIELD plain(word) }

# <text> read as the commands a shell makes of it, at a pipe's stage.
function run_text(text, pipe, stage,   s, p, l, opened, next_one) {
  s = S; p = P; l = L; opened = HEREDOCS; next_one = HEREDOC_NEXT
  HEREDOC_NEXT = HEREDOCS
  S = text; P = 1; L = length(S)
  parse_inside("", pipe, stage)
  S = s; P = p; L = l
  # The heredocs still waiting outside keep their turn
  if (opened == HEREDOCS) HEREDOC_NEXT = next_one
}

# <text> as a shell of its own runs it: its cd ends with it.
function run_shell(text, pipe, stage,   folder) {
  folder = CWD
  run_text(text, pipe, stage)
  go(folder)
}

function is_option(word) { return word ~ /^-./ }

# A program and its words, from <first> on, as records of what it does.
function analyse(id, first, pipe, stage,   name, last, k, kinds, out, shell_at) {
  last = COUNT[id]
  if (last < first) return
  name = base(WORD[id, first])
  if (name in SHELL) {
    for (k = first + 1; k <= last && is_option(WORD[id, k]); k++)
      if (WORD[id, k] ~ /^-[a-z]*c[a-z]*$/) { shell_at = ++k; break }
    # dotHey's own command line
    if (!shell_at && k <= last && base(WORD[id, k]) == "hey") name = "hey"
  }
  for (k = first; k <= last; k++) kinds[k] = "W"
  find_text(id, first, last, name, kinds)
  out = "C" FIELD id FIELD GROUP + 0 FIELD pipe FIELD stage FIELD PARENT_PIPE + 0 FIELD PARENT_STAGE + 0
  for (k = first; k <= last; k++) out = out FIELD kinds[k] plain(WORD[id, k])
  print out
  if (name in DECLARER) for (k = first + 1; k <= last; k++) if (WORD[id, k] ~ /^[A-Za-z_][A-Za-z0-9_]*\+?=/) assign(WORD[id, k])
  if (name ~ /^(read|mapfile|readarray)$/) take_input(id, first, last, pipe, stage)
  find_written(id, first, last, name)
  if (name in MOVER) change_folder(id, first, last, name)
  if (shell_at && shell_at <= last) run_shell(WORD[id, shell_at], pipe, stage)
  else if (name in SHELL && reads_program(id, first, last)) run_input(id, pipe, stage)
  else if (name == "eval") run_text(joined(id, first, last, 0), pipe, stage)
  else if (name == "find") {
    for (k = first + 1; k < last; k++) if (WORD[id, k] ~ /^-(exec|execdir|ok|okdir)$/) run_words(id, k + 1, pipe, stage)
  }
  else if (name in RUNNER) run_next(id, first, last, pipe, stage)
  if (name in PRINTER && stage == 0) PRINTED[pipe] = joined(id, first, last, 1)
}

# The variables read fills, from what comes into its stage.
function take_input(id, first, last, pipe, stage,   k, group) {
  group = enter()
  print "P" FIELD group FIELD pipe FIELD stage
  VALUE["REPLY"] = VALUE["MAPFILE"] = mark(group)
  for (k = first + 1; k <= last; k++) if (WORD[id, k] ~ /^[A-Za-z_][A-Za-z0-9_]*$/) VALUE[WORD[id, k]] = mark(group)
}

# Marks T the words the program only takes as text.
function find_text(id, first, last, name, kinds,   k, word, before, all, given, seen) {
  all = (name in PRINTER || name in DECLARER || name ~ /^(hey|test|\[|\[\[|basename|dirname)$/)
  # Listed as a folder, nothing in it is read
  if (name == "ls") for (k = first + 1; k <= last; k++) if (WORD[id, k] ~ /^-[a-zA-Z]*d/) all = 1
  if (name in SEARCHER) for (k = first + 1; k <= last; k++) if (WORD[id, k] ~ /^(-[a-zA-Z]*[ef]|--(regexp|expression|file)(=.*)?)$/) given = 1
  for (k = first + 1; k <= last; k++) {
    word = WORD[id, k]; before = WORD[id, k - 1]
    # A search's own expression, and find's from its first test on
    if (name == "find" && word ~ /^[-(!]/) all = 1
    if (name in SEARCHER && before ~ /^(-[a-zA-Z]*e|--(regexp|expression))$/) kinds[k] = "T"
    else if (name in SEARCHER && !given && !seen && !is_option(word) && word !~ /^[0-9]+$/) { kinds[k] = "T"; seen = 1 }
    # What an option says or leaves out, whatever the program
    if (before ~ /^(-m|--(message|title|body|description|notes|subject))$/) kinds[k] = "T"
    if (word ~ /^--(message|title|body|description|notes|subject)=/) kinds[k] = "T"
    if (word ~ /^--?(exclude|ignore|skip|not)[a-z-]*=/ || before ~ /^--?(exclude|ignore|skip|not)[a-z-]*$/) kinds[k] = "T"
    if ((name ~ /^(ls|tree|eza|exa)$/ && before == "-I") || (name ~ /^(diff|zip|unzip)$/ && before ~ /^-[a-zA-Z]*x$/)) kinds[k] = "T"
    # git works on its own folder by its own rules
    if (name == "git" && (word ~ /^--git-dir=/ || before == "--git-dir")) kinds[k] = "T"
    # An address given to a program that never connects
    if ((name in LOCAL || name in SEARCHER) && word ~ /^[a-z]+:\/\//) kinds[k] = "T"
    if (all) kinds[k] = "T"
  }
}

# The files it writes, for the utilities whose operands say so. What others
# write isn't told by their words.
function find_written(id, first, last, name,   k, word, inplace, target, count, ended, operand, is_deep, is_linked) {
  if (name in DOWNLOADER) { find_saved(id, first, last, name); return }
  for (k = first + 1; k <= last; k++) {
    word = WORD[id, k]
    if (name == "dd" && word ~ /^of=/) record("O", id, substr(word, 4))
    if (!ended && word == "--") { ended = 1; continue }
    if (!ended && is_option(word)) {
      if (word ~ /^-[A-Za-z0]*i|^--in-place/ && word !~ /^-[MmI]/) inplace = 1
      if (word ~ /^-[A-Za-z]*[rR]|^--recursive/) is_deep = 1
      if (word ~ /^-[A-Za-z]*[nhT]|^--no-/) is_linked = 1
      if (word ~ /^--target-directory=/) target = substr(word, index(word, "=") + 1)
      if (word ~ /^(-t|--target-directory)$/ && name in COPIER && k < last) target = WORD[id, ++k]
      continue
    }
    operand[++count] = word
  }
  for (k = 1; k <= count; k++) {
    if (name in REMOVER && (name != "mv" || target != "" || k < count)) record(name == "mv" || is_deep ? "X" : "R", id, operand[k])
    if (name in WRITER || ((name == "sed" || name == "perl") && inplace)) record("O", id, operand[k])
  }
  if (name in COPIER && target != "") record("O", id, target)
  else if (name in COPIER && count > 1) record(name == "ln" && is_linked ? "R" : "O", id, operand[count])
}

# The files a download is saved to: the one it's told, or the address's own
# name.
function find_saved(id, first, last, name,   k, word, given, own, address, option) {
  own = (name == "wget" || name == "aria2c")
  option = name == "wget" ? "^(-[a-zA-Z]*O|--output-document=)" : "^(-[a-zA-Z]*o|--output=)"
  for (k = first + 1; k <= last; k++) {
    word = WORD[id, k]
    if (match(word, option) && word !~ /^--[a-z-]+$/) {
      given = substr(word, RLENGTH + 1)
      if (given == "" && word !~ /=$/) given = WORD[id, ++k]
    }
    else if (word ~ /^--(output|output-document|out)$/) given = WORD[id, ++k]
    else if (name == "curl" && word ~ /^(-[a-zA-Z]*O[a-zA-Z]*|--remote-name)$/) own = 1
    else if (word ~ /^[a-z]+:\/\//) address = word
  }
  if (given != "") { if (given != "-") record("O", id, given); return }
  sub(/[?#].*$/, "", address)
  if (own && address ~ /^[a-z]+:\/\/[^\/]+\/.*[^\/]$/) record("O", id, base(address))
}

function joined(id, first, last, is_printed,   k, out) {
  out = ""
  for (k = first + 1; k <= last; k++) if (!is_printed || !is_option(WORD[id, k])) out = out (out == "" ? "" : " ") WORD[id, k]
  if (is_printed) gsub(/\\n/, "\n", out)
  return out
}

# Whether a shell takes its program from its input: no script among its words.
function reads_program(id, first, last,   k) {
  for (k = first + 1; k <= last; k++) {
    if (WORD[id, k] == "-" || WORD[id, k] == "-s" || WORD[id, k] == "/dev/stdin") return 1
    if (!is_option(WORD[id, k])) return 0
  }
  return 1
}

# What a shell reads as its program, when the command itself says it: a string,
# a heredoc (read once its body comes), or what echo prints to it.
function run_input(id, pipe, stage,   owner) {
  owner = (id in OWNER) ? OWNER[id] : id
  if (owner in STRING) run_shell(STRING[owner], pipe, stage)
  else if (owner in FROM) { RUNS_INPUT[owner] = 1; RUN_PIPE[owner] = pipe; RUN_STAGE[owner] = stage }
  else if (stage == 1 && (pipe in PRINTED)) run_shell(PRINTED[pipe], pipe, stage)
}

# A program that runs another: from the first word that can be its name.
function run_next(id, first, last, pipe, stage,   k, word) {
  # command -v only says where a program is
  if (WORD[id, first] == "command" && WORD[id, first + 1] ~ /^-[vV]+$/) return
  for (k = first + 1; k <= last; k++) {
    word = WORD[id, k]
    if (is_option(word) || word ~ /^[0-9.]+[smhd]?$/ || word ~ /^[A-Za-z_][A-Za-z0-9_]*=/) continue
    run_words(id, k, pipe, stage)
    # After an option, it may be that option's value (sudo -u name)
    if (!is_option(WORD[id, k - 1]) || WORD[id, k - 1] == "--") return
  }
}

# <id>'s words from <first> on, as a command of its own at the same stage.
function run_words(id, first, pipe, stage,   copy, k) {
  copy = ++COMMANDS; COUNT[copy] = 0
  for (k = first; k <= COUNT[id]; k++) {
    if (WORD[id, k] == ";" || WORD[id, k] == "+") break
    WORD[copy, ++COUNT[copy]] = WORD[id, k]
  }
  OWNER[copy] = (id in OWNER) ? OWNER[id] : id
  analyse(copy, 1, pipe, stage)
}
