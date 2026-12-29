#!/usr/bin/env bash
# scan_old.sh <folder...>: inventory of existing tests (class, Req ID, use of force, most used tasks and sequences)
. "$(dirname "$0")/common.sh"
[ $# -ge 1 ] || die 'Usage: %s' 'tools/scan_old.sh <folder...>'
g=$(mktemp -d) || exit 1; trap 'rm -rf "$g"' EXIT
find "$@" -type f \( -name '*.sv' -o -name '*.svh' \) 2>/dev/null | sort > "$g/files"
[ -s "$g/files" ] || die 'there is no .sv or .svh file below %s' "$*"
echo "## Files ($(wc -l < "$g/files"))"; echo "file | class | parent class | lines | lines with force/backdoor | lines not in English | Req ID"
while IFS= read -r f; do
  strip_comments "$f" code > "$g/code"; cat "$g/code" >> "$g/all"
  printf '%s | %s | %s | %s | %s | %s\n' "$f" \
    "$(awk 'match($0, /(^|[ \t])class[ \t]+[A-Za-z0-9_]+/) { x = substr($0, RSTART, RLENGTH); sub(/.*class[ \t]+/, "", x); u = "-"; if (match($0, /extends[ \t]+[A-Za-z0-9_:]+/)) { u = substr($0, RSTART, RLENGTH); sub(/extends[ \t]+/, "", u) } print x " | " u; v = 1; exit } END { if (!v) print "- | -" }' "$g/code")" \
    "$(wc -l < "$f")" \
    "$(grep -a -n -E '(^|[^A-Za-z0-9_$])(force|release)([^A-Za-z0-9_$]|$)|uvm_hdl_|UVM_BACKDOOR|\.(peek|poke)[ \t]*\(' "$g/code" | cut -d: -f1 | head -5 | tr '\n' ' ')" \
    "$(as_utf8 "$f" | turkish | wc -l)" \
    "$(grep -a -oE "$REQ_PATTERN" "$f" | sort -u | head -8 | tr '\n' ' ')"
done < "$g/files"
count() { sort | uniq -c | sort -rn | head -"$1" | awk '{ n = $1; $1 = ""; printf "%6d %s\n", n, $0 }'; }
echo; echo "## Most used tasks and functions (how many times)"
grep -a -oE '[A-Za-z_][A-Za-z0-9_.]*[ \t]*\(' "$g/all" | tr -d ' \t(' | grep -v -E '^(if|for|foreach|while|repeat|case|casex|casez|function|task|new|super\..*|assert|return|wait|fork|begin|int|bit|logic|disable|randomize|with|inside|class|extends|type_id.*|.*::.*)$' | count 40
echo; echo "## Sequence starts"
grep -a -oE '`uvm_do[a-z_]*[ \t]*\([ \t]*[A-Za-z0-9_]+|[A-Za-z0-9_]+\.start[ \t]*\([^)]*\)' "$g/all" | tr -s ' \t' ' ' | count 25
echo; echo "## Sequence and transaction types in use"
grep -a -oE '[A-Za-z0-9_]+(_seq|_sequence|_txn|_transaction|_item)([^A-Za-z0-9_]|$)' "$g/all" | grep -oE '[A-Za-z0-9_]+' | count 25
