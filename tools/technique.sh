#!/usr/bin/env bash
# technique.sh                    the techniques the AI knows, how often each was used, and those that wait for your approval
# technique.sh show <name>        one of them
# technique.sh approve [<name>]   checks and shows what the AI has written down (code_drafts/techniques/) and stores it after your yes
# technique.sh edit <name>        puts a technique back into code_drafts/techniques/, to change it by hand or with /learn. Then approve it again
# technique.sh forget <name> "<reason in English>"   the AI does not use it any more
#
# A technique is a way of doing things that comes back: how the last data of a packet is found, how a test waits for it... A model remembers
# nothing between two sessions, so this is its memory: it writes a technique down (/learn, or by itself when it meets one), a person approves
# it, and from then on its situation ("use when") is in the list of skills that every session sees: .opencode/skills/technique-<name>/. The
# model opens it when a task is like that. Accepted and rejected tests that used it are added to it as experience.
# Stored in LIBRARY/techniques/ for all projects, or in techniques/ of the project if LIBRARY is empty in settings.sh.
# Used by the scripts and commands: sync, list, where <name...>, when <name>, request <tc>, stamp <tc>, of <test> [full], remarks <test>,
# used <tc> <accepted|rejected> [<code> <text>]
. "$(dirname "$0")/common.sh"
cmd=${1:-}; [ $# -gt 0 ] && shift
M=$TECHNIQUES; X="$M/experience.tsv"; D=code_drafts/techniques; S=.opencode/skills
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "${tmp:?}"' EXIT

plain_name() { local a=${1##*/}; a=${a%.md}; printf '%s' "${a#technique-}"; }
known() { [ -n "$1" ] && [ -f "$M/$1.md" ]; }
good_name() { [ "${#1}" -le 40 ] && [[ $1 =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; }
names() { local f n; for f in "$M"/*.md; do n=$(plain_name "$f"); [ -f "$f" ] && good_name "$n" && echo "$n"; done; }
there_is() { known "$1" || die "there is no technique '%s'. The names: %s" "$1" "$(names | tr '\n' ' ')"; }
head_of() {  # <file> <key>: value of a line above the first section. It can go on in the next lines
  K="$2" awk '{ sub(/\r$/, ""); gsub(/\*\*/, "") } /^<!--/ { skip = 1 } skip { if (/-->/) skip = 0; next } /^## / { exit } /^(# |---)/ { k = ""; next } { sub(/^- +/, "") }
    match($0, /^[A-Za-z][A-Za-z ]*:/) { k = tolower(substr($0, 1, RLENGTH - 1)); v = substr($0, RLENGTH + 1); if (k == ENVIRON["K"]) s = v; next }
    k == ENVIRON["K"] && /[^ \t]/ { s = s " " $0 }
    END { gsub(/[ \t]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s); if (s ~ /^".*"$/) s = substr(s, 2, length(s) - 2); print s }' "$1"
}
body_of() { awk '{ sub(/\r$/, "") } /^## / { on = ($0 !~ /^## (Experience|Removed)/) } on' "$1"; }
code_of() {  # <file> <place or "*">: the code of a section
  P="$2" awk '{ sub(/\r$/, "") } /^## / { on = (/^## Code:/ && (ENVIRON["P"] == "*" || index(tolower($0), "code: " ENVIRON["P"]) > 0)); next } /^[ \t]*```/ { inside = !inside; next } on && inside' "$1"
}
calls_of() {  # <file> <place>: names of what the code calls
  code_of "$1" "$2" | sed 's|//.*||' | grep -oE '[A-Za-z_$`<][A-Za-z0-9_<>]*[[:space:]]*\(' | tr -d ' \t(' | grep -v -x -E 'if|for|while|repeat|case|wait|foreach|forever|\$.*|`.*|data_t|addr_t|int' | sort -u
}
own_calls() { calls_of "$1" test | grep -v -x -E 'bus_(write|read)|check_.*|wait_cycles|do_reset|set_input|get_output'; }      # those that make the technique
as_pattern() { sed 's/<[^>]*>/[A-Za-z0-9_]+/g'; }      # clear_<if>_end -> clear_[A-Za-z0-9_]+_end
experience() {  # <name>: what happened to the tests that used it
  N="$1" awk -F'\t' '$2 != ENVIRON["N"] { next } $5 == "accepted" { if (!(($3, $4) in a)) { a[$3, $4] = 1; n++ } next } { r[++m] = "- " $4 " (" $3 "): " $6 ": " $7 }
    END { if (!n && !m) exit; print "\n## Experience"; if (n) print "Used in " n " accepted test(s)."
      if (m) { print "Tests that used it and were rejected. Do not repeat these mistakes:"; for (i = m; i > 0 && i > m - 5; i--) print r[i] } }' "$X" 2>/dev/null
}
description() { local w; w=$(head_of "$1" words); w=${w%.}; printf 'Use when %s.%s' "$(head_of "$1" 'use when' | sed 's/\.$//')" "${w:+ Words: $w.}"; }
skill() {  # <name>: the file that OpenCode shows to the model
  local f="$M/$1.md"
  printf -- '---\nname: technique-%s\ndescription: "%s"\n---\n' "$1" "$(description "$f" | sed 's/\\/\\\\/g; s/"/\\"/g')"
  printf '# Technique %s\n\nA way this team does things, approved by %s on %s. ' "$1" "$(head_of "$f" 'approved by')" "$(head_of "$f" 'approved on')"
  # shellcheck disable=SC2016
  printf 'It shows the way, it is no source of values or of expected results: they come from the requirement and the test case. Replace every name in `<...>` by the one of this project, and look whether it exists. Read the traps. If a test uses it, write `// Technique : %s` below its `// Req` line.\n\n' "$1"
  body_of "$f"; experience "$1"
}
sync() {  # the skills of this project are a copy of what is stored. If that cannot be reached, the copy stays
  local n f d
  if [ -n "$LIBRARY" ] && [ -d techniques ]; then      # from the time before there was a library, or when it could not be reached
    if ls techniques/*.md > /dev/null 2>&1 && mkdir -p "$M"; then
      for f in techniques/*.md; do
        if [ ! -e "$M/${f##*/}" ]; then mv "$f" "$M/"
        elif cmp -s "$f" "$M/${f##*/}"; then rm -f "${f:?}"
        else say 'Note: the library has another technique with this name, not taken over: %s' "$f"; fi
      done
    fi
    if [ -d "$M" ] && [ -f techniques/experience.tsv ]; then cat techniques/experience.tsv >> "$X" && rm -f techniques/experience.tsv; fi
    if [ -d "$M" ] && ls techniques/removed/*.md > /dev/null 2>&1; then mkdir -p "$M/removed"; mv techniques/removed/*.md "$M/removed/"; fi
    rmdir techniques/removed techniques 2>/dev/null
  fi
  [ -d "$M" ] || return 0
  for n in $(names); do
    d="$S/technique-$n"; skill "$n" > "$tmp/skill"; cmp -s "$tmp/skill" "$d/SKILL.md" 2>/dev/null || { mkdir -p "$d"; cat "$tmp/skill" > "$d/SKILL.md"; }
  done
  for d in "$S"/technique-*/; do
    [ -d "$d" ] || continue; n=${d%/}; n=${n##*/technique-}
    known "$n" || { rm -f "$S/technique-${n:?}/SKILL.md"; rmdir "$S/technique-${n:?}" 2>/dev/null; }
  done
}
when_of() { local f; f=$(technique_file "$1") && { head_of "$f" 'use when' | grep . || head_of "$f" description | sed 's/^Use when //'; }; }
list() { local d n; for d in "$S"/technique-*/SKILL.md; do [ -f "$d" ] || continue; n=${d%/SKILL.md}; n=${n##*/technique-}; printf -- '- %s: %s\n' "$n" "$(when_of "$n")"; done; }
of_test() { sed -n 's|^[[:space:]]*// *Technique *: *||p' "$1" 2>/dev/null | head -1 | technique_names; }      # <test>: the techniques its header names

KEYWORDS=' begin end if else for foreach forever while repeat do case casez endcase default break continue return function endfunction task endtask class endclass extends virtual protected local static automatic const extern pure new null this super input output inout ref int integer bit byte logic reg wire time realtime real string void event unsigned signed shortint longint posedge negedge or and not wait fork join join_any join_none disable assert property sequence assign initial always always_ff always_comb interface endinterface module endmodule modport clocking endclocking typedef enum struct packed parameter localparam import package inside rand randc constraint unique priority iff mailbox semaphore process size push_back push_front pop_front pop_back delete insert exists num first last next get put try_get peek write read name triggered await self kill raise_objection drop_objection get_full_name get_name get_type_name type_id create build_phase connect_phase run_phase check_phase report_phase phase parent us ns ms ps '
invented() {  # <file>: names in its code that are neither in the files it names as source, nor generalized, nor marked as new
  local w f
  code_of "$1" '*' | grep -oE '// *source: *[^ :]+' | sed 's/.*source: *//' | sort -u > "$tmp/sources"; [ -s "$tmp/sources" ] || return 0
  while IFS= read -r f; do [ ! -f "$f" ] || cat "$f"; done < "$tmp/sources" | grep -oE '[A-Za-z_][A-Za-z0-9_]*' > "$tmp/there"
  [ -s "$tmp/there" ] || return 0
  cat prompt/tasks.svh prompt/constants.svh 2>/dev/null | grep -oE '[A-Za-z_][A-Za-z0-9_]*' >> "$tmp/there"
  code_of "$1" '*' | grep -v '// *NEW' | sed -e 's|//.*||' -e 's/"[^"]*"//g' -e 's/[A-Za-z0-9_]*<[^>]*>[A-Za-z0-9_]*/ /g' -e "s/'[hdbo][0-9A-Fa-f_xz]*/ /g" | grep -oE '[A-Za-z_][A-Za-z0-9_]*' | sort -u |
    while IFS= read -r w; do
      case "$KEYWORDS" in *" $w "*) continue ;; esac; case "$w" in uvm_*|UVM_*|?) continue ;; esac
      grep -q -x -F -- "$w" "$tmp/there" || printf '%s ' "$w"
    done
}
like() {  # <file>: the stored technique that has the most in common with it, if it is a lot
  local n; for n in $(names); do [ "$n" = "$(plain_name "$1")" ] || printf '%s\t%s %s\n' "$n" "$(head_of "$M/$n.md" 'use when')" "$(head_of "$M/$n.md" words)"; done |
  Q="$(head_of "$1" 'use when') $(head_of "$1" words)" awk -F'\t' '
    function words(s, W,   n, a, i, k) { split("", W); n = split(tolower(s), a, /[^a-z0-9]+/); k = 0
      for (i = 1; i <= n; i++) if ((length(a[i]) > 3 || a[i] ~ /^(spi|i2c|can|irq|axi|apb)$/) && !(a[i] in W)) { W[a[i]] = 1; k++ } return k }
    BEGIN { nq = words(ENVIRON["Q"], q) } { n = words($2, w); c = 0; for (x in w) if (x in q) c++; j = c / (n + nq - c + 0.001); if (j > best) { best = j; b = $1 } } END { if (best >= 0.4) print b }'
}
errors=0; missing=''
E() { errors=$((errors + 1)); printf '  '; say "$@"; }
W() { printf '  '; say "$@"; }
check() {  # <file>
  local f=$1 n hit x t; n=$(plain_name "$f"); errors=0; missing=''
  good_name "$n" || E 'ERROR: the name has only small letters, digits and "-", at most 40: %s' "$n"
  x=$(head_of "$f" name); [ -z "$x" ] || [ "$(plain_name "$x")" = "$n" ] || E "ERROR: 'name: %s' is not the name of the file" "$x"
  x=$(head_of "$f" 'use when'); [ "$(printf '%s' "$x" | wc -w)" -ge 5 ] || E "ERROR: 'use when' has to describe the situation in one sentence"
  [ -n "$(head_of "$f" words)" ] || E "ERROR: 'words' is empty: other words for the same situation, with commas"
  x=$(description "$f"); if [ "${#x}" -gt 1000 ]; then E "ERROR: 'use when' and 'words' together are longer than 1000 characters"
    elif [ "${#x}" -gt 500 ]; then W "WARNING: 'use when' and 'words' have %s characters together. The AI reads them in every session: one sentence and a few words are enough" "${#x}"; fi
  for x in '## How it works' '## Traps'; do grep -q -i "^$x" "$f" || E "ERROR: the section '%s' is missing" "$x"; done
  grep -q '^## Code:' "$f" || W 'WARNING: there is no code. A technique without an example is hard to follow'
  hit=$(as_utf8 "$f" | turkish_lines 3); [ -z "$hit" ] || E 'ERROR: write it in English, line %s' "$(printf '%s' "$hit" | head -1)"
  ! code_of "$f" '*' | LC_ALL=C grep -q '[^ -~	]' || E 'ERROR: the code has a character that is not ASCII'
  x=$({ head_of "$f" 'use when'; body_of "$f"; } | grep -oE "$REQ_PATTERN" | sort -u | head -3 | tr '\n' ' '); [ -z "$x" ] || W 'WARNING: Req IDs of one project do not belong into a technique: %s' "$x"
  code_of "$f" test > "$tmp/test"
  if [ -s "$tmp/test" ]; then
    sed 's/<[^>]*>/X/g' "$tmp/test" > "$tmp/part.svh"
    ./check.sh "$tmp/part.svh" > "$tmp/forbidden" || E 'ERROR: this is forbidden in a generated test, put it into a task of the base test: %s' "$(head -1 "$tmp/forbidden" | sed 's/^[^:]*:[0-9]*: //')"
    x=$(sed 's|//.*||' "$tmp/test" | grep -m1 -E '(^|[^A-Za-z0-9_])(vif|wait[[:space:]]*\(|@[[:space:]]*[A-Za-z(]|#[[:space:]]*[0-9(])' | sed 's/^ *//')
    [ -z "$x" ] || E 'ERROR: a test only calls tasks. Put this into a task of the base test, with an upper limit for the wait: %s' "$x"
    for x in $(calls_of "$f" test); do task_names | grep -q -x -E -- "$(printf '%s' "$x" | as_pattern)" || missing="${missing:+$missing }$x"; done
  fi
  code_of "$f" '*' | grep -oE '// *source: *[^ :]+' | sed 's/.*source: *//' | sort -u > "$tmp/named"
  [ -s "$tmp/named" ] || W 'WARNING: no source is named (// source: file:line). Was this seen in a file, or only described?'
  x=$(while IFS= read -r t; do [ -f "$t" ] || printf '%s ' "$t"; done < "$tmp/named"); [ -z "$x" ] || W 'WARNING: this source does not exist here: %s' "$x"
  x=$(invented "$f"); [ -z "$x" ] || W 'WARNING: names in the code that are not in the files named as source. New, or made up? %s' "$x"
  x=$(like "$f"); [ -z "$x" ] || W 'WARNING: this is close to a technique that is there already: %s. If it is the same, change that one: %s' "$x" "tools/technique.sh edit $x"
  [ "$(wc -c < "$f")" -le 16000 ] || W 'WARNING: %s characters. Keep it short, the model reads all of it' "$(wc -c < "$f")"
}

case "$cmd" in
'')
  sync; n=0
  for t in $(names); do
    n=$((n + 1)); r=$(N="$t" awk -F'\t' '$2 == ENVIRON["N"] { if ($5 == "accepted") a[$3, $4] = 1; else r++ } END { for (x in a) n++; print n + 0, r + 0 }' "$X" 2>/dev/null); r=${r:-0 0}
    say '%s: used in %s accepted test(s), %s rejected' "$t" "${r% *}" "${r#* }"; printf '    %s\n' "$(head_of "$M/$t.md" 'use when')"
  done
  if [ -n "$LIBRARY" ] && [ ! -d "$LIBRARY" ] && ls "$S"/technique-*/SKILL.md > /dev/null 2>&1; then say 'Note: the library cannot be reached: %s. The AI works with the copies in .opencode/skills' "$LIBRARY"; exit 0; fi
  [ "$n" -gt 0 ] || say 'The AI knows no technique yet. In OpenCode: %s' '/learn <how you do it, in your own words> <files where it is used>'
  for f in "$D"/*.md; do [ -f "$f" ] && say 'Waits for your approval: %s' "tools/technique.sh approve $(plain_name "$f")"; done
  exit 0 ;;

show) t=$(plain_name "${1:-}"); there_is "$t"; for_model; cat "$M/$t.md"; experience "$t"; exit 0 ;;

approve)
  by_person; if [ $# -gt 0 ]; then set -- "$D/$(plain_name "$1").md"; else set -- "$D"/*.md; fi
  [ -f "$1" ] || die 'there is nothing to approve: %s does not exist. The AI writes it with %s' "$1" '/learn'
  bad=0
  for f in "$@"; do
    t=$(plain_name "$f"); body_of "$f" > "$tmp/body"
    echo "===== $t"; say 'Use when: %s' "$(head_of "$f" 'use when')"; say 'Words: %s' "$(head_of "$f" words)"; printf '\n'; cat "$tmp/body"; printf '\n'
    if known "$t"; then
      say 'It replaces the one that is there. The difference:'
      { head_of "$M/$t.md" 'use when'; head_of "$M/$t.md" words; body_of "$M/$t.md"; } > "$tmp/old"
      { head_of "$f" 'use when'; head_of "$f" words; cat "$tmp/body"; } | diff "$tmp/old" - | grep '^[<>]' | cut -c1-200; printf '\n'
    fi
    check "$f"; if [ "$errors" != 0 ]; then echo; say 'Not stored, correct these first: %s' "$f"; bad=1; continue; fi
    printf '\n'; say 'Does your team do it this way? The AI will use it from now on. [y/n]'; read -r answer
    case " $(local_text 'y yes') " in *" $(printf '%s' "${answer:-none}" | tr 'A-Z' 'a-z') "*) ;; *) echo; say 'Not stored. To correct it: %s' "$f"; continue ;; esac
    mkdir -p "$M" || die '%s cannot be written' "$M"
    if known "$t"; then mkdir -p "$M/removed"; cp "$M/$t.md" "$M/removed/$t.$(date +%Y%m%d_%H%M%S).md"; fi      # the version before this one
    { printf 'name: %s\nuse when: %s\nwords: %s\napproved by: %s\napproved on: %s\nproject: %s\n\n' "$t" "$(head_of "$f" 'use when')" "$(head_of "$f" words)" "$(person)" "$(date +%F)" "$(project_name)"; cat "$tmp/body"; } > "$tmp/new"
    cat "$tmp/new" > "$M/$t.md" || die '%s cannot be written' "$M"
    rm -f "${f:?}"; sync; say 'Stored: %s. Every OpenCode session that is started from now on knows it' "$M/$t.md"
    [ -z "$missing" ] || say 'A test needs tasks for it that are not in prompt/tasks.svh yet: %s. In OpenCode: %s' "$missing" "/use-technique $t <interface>"
  done
  exit "$bad" ;;

edit)
  t=$(plain_name "${1:-}"); there_is "$t"; [ ! -e "$D/$t.md" ] || die '%s is there already' "$D/$t.md"
  mkdir -p "$D"; grep -v -E '^(approved by|approved on|project):' "$M/$t.md" > "$D/$t.md"
  say 'Change it, then: %s' "tools/technique.sh approve $t"; printf '%s\n' "$D/$t.md"; exit 0 ;;

forget)
  by_person; t=$(plain_name "${1:-}"); there_is "$t"; [ -n "${2:-}" ] || die 'Usage: %s' 'tools/technique.sh forget <name> "<reason in English>"'; need_english "$2"
  gone="$M/removed/$t.$(date +%Y%m%d_%H%M%S).md"; mkdir -p "$M/removed"; mv "$M/$t.md" "$gone" || die '%s cannot be written' "$M"
  printf '\n## Removed\n%s, %s: %s\n' "$(now)" "$(person)" "$2" >> "$gone"; sync; say 'The AI does not use %s any more. It was kept: %s' "$t" "$gone"; exit 0 ;;

sync) sync; exit 0 ;;
when) when_of "$1"; exit 0 ;;
list) sync > /dev/null; list | grep . || echo '(none yet)'; exit 0 ;;      # for the request to a model that chooses one
of)  # <test> [full]
  for t in $(of_test "$1"); do
    if [ -z "${2:-}" ]; then echo "$t"
    elif known "$t"; then echo "$t (approved by $(head_of "$M/$t.md" 'approved by') on $(head_of "$M/$t.md" 'approved on'))"
    else echo "$t ($(technique_file "$t" > /dev/null || echo 'not ')approved)"; fi
  done
  exit 0 ;;

where)  # <name...>, for the model: where signals, tasks and classes occur in the testbench and the tests. Never in the RTL
  for_model; dirs=''
  for d in $TB_DIRS tests $OLD_TESTS; do [ -d "$d" ] && ! holds_rtl "$d" && dirs="$dirs $d"; done
  [ -n "$dirs" ] || { echo 'There is no folder to search in: TB_DIRS and OLD_TESTS in settings.sh'; exit 0; }
  for w in "$@"; do
    w=$(printf '%s' "$w" | tr -cd 'A-Za-z0-9_'); [ "${#w}" -ge 3 ] || continue
    # shellcheck disable=SC2086
    grep -rniI --include='*.sv' --include='*.svh' --include='*.svi' --include='*.v' --exclude-dir=rejected --exclude-dir=.svn -F -e "$w" $dirs 2>/dev/null | tr -d '\r' | sort -t: -k1,1 -k2,2n -u > "$tmp/hits"
    if [ ! -s "$tmp/hits" ]; then echo "== $w: not found in$dirs"; continue; fi
    n=$(wc -l < "$tmp/hits"); echo "== $w: $n line(s) in $(cut -d: -f1 "$tmp/hits" | sort -u | wc -l) file(s)"
    # The lines that set it, wait for it or define it say the most, comments the least
    awk -F: '{ s = $0; sub(/^[^:]*:[^:]*:[ \t]*/, "", s); l = tolower(s)
        k = (l ~ /^\/\// ? 3 : (l ~ /[^=!<>]=[^=]|<=|wait|@|->/ || l ~ /(^|[^a-z0-9_])(class|task|function|logic|event|bit)[^a-z0-9_]/) ? 1 : 2); print k "\t" $1 ":" $2 ": " substr(s, 1, 160) }' "$tmp/hits" | sort -s -k1,1n | cut -f2- | head -20
    [ "$n" -le 20 ] || echo "(+$((n - 20)) more, in: $(cut -d: -f1 "$tmp/hits" | sort | uniq -c | sort -rn | head -8 | awk '{ printf "%s%s (%s)", (NR > 1 ? ", " : ""), $2, $1 }'))"
  done
  exit 0 ;;

request)  # <tc>: part of the request to the model that writes the test
  d=$(tc_find "$1") || exit 0; chosen=0
  for t in $(tc_techniques "tc/$d/$1.yaml"); do
    f="$S/technique-$t/SKILL.md"; [ -f "$f" ] || continue; chosen=1
    echo; echo "TECHNIQUE of this test case: $t. Do the step it is for in this way. The rules of the uvm-test skill count first."; echo '---'
    awk 'n < 2 && /^---$/ { n++; next } n >= 2' "$f"; echo '---'
  done
  if [ "$chosen" = 0 ] && ls "$S"/technique-*/SKILL.md > /dev/null 2>&1; then
    echo; echo 'TECHNIQUES of this team, and when to use them. If one fits a step of this test case, load the skill technique-<name> before you write. If none fits, do not force one.'; list
  fi
  exit 0 ;;

stamp)  # <tc>: a technique the test case names stands in the header of the test, also if the model forgot it
  d=$(tc_find "$1") || exit 0; f="tests/generated/$1.svh"; [ -f "$f" ] || exit 0
  x=$({ tc_techniques "tc/$d/$1.yaml"; of_test "$f"; } | sort -u | while IFS= read -r t; do technique_file "$t" > /dev/null && echo "$t"; done | paste -sd, - | sed 's/,/, /g')
  L="${x:+// Technique : $x}" awk '{ sub(/\r$/, "") } /^[ \t]*\/\/ *Technique *:/ { next } { l[++n] = $0; if (n < 12 && /^\/\/ *(Req|VP test|Library) *:/) at = n }
    END { if (ENVIRON["L"] != "" && !at) print ENVIRON["L"]; for (i = 1; i <= n; i++) { print l[i]; if (i == at && ENVIRON["L"] != "") print ENVIRON["L"] } }' "$f" > "$tmp/t"
  cmp -s "$tmp/t" "$f" || cat "$tmp/t" > "$f"; exit 0 ;;

remarks)  # <test>: what the reviewer has to know about the techniques in its header. In English, for the review packet
  for t in $(of_test "$1"); do
    f=$(technique_file "$t") || { echo "The header names a technique that nobody has approved: $t"; continue; }
    x=$(own_calls "$f" | as_pattern | paste -sd'|' -)
    [ -z "$x" ] || strip_comments "$1" code | grep -q -E "(^|[^A-Za-z0-9_])($x)[[:space:]]*\(" || echo "The header names the technique $t, but the code does not call $(own_calls "$f" | paste -sd' ' - | sed 's/ / or /g')"
    N="$t" awk -F'\t' '$2 == ENVIRON["N"] && $5 == "rejected" { n++; last = $4 " (" $3 "), " $6 ": " $7 } END { if (n) print "Technique " ENVIRON["N"] ": " n " test(s) that used it were rejected before, the last one: " last }' "$X" 2>/dev/null
  done
  exit 0 ;;

used)  # <tc> <accepted|rejected> [<code> <text>]
  tc_find "$1" > /dev/null || exit 0
  case "$2:${3:-}:${4:-}" in rejected:R[1238]\ *|*:'requirement changed'*) exit 0 ;; esac      # the requirement, the test case or the checker was wrong, not the way
  for t in $(of_test "tests/generated/$1.svh"); do
    technique_file "$t" > /dev/null || continue
    [ -d "$M" ] || { mkdir -p techniques; X=techniques/experience.tsv; }      # the library cannot be reached: sync takes it over later
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(now)" "$t" "$(project_name)" "$1" "$2" "${3:--}" "$(printf '%s' "${4:--}" | one_line)" >> "$X"
  done
  sync; exit 0 ;;

*) sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
