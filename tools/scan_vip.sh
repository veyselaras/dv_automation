#!/usr/bin/env bash
# scan_vip.sh <vip folder>              lists the classes that look like transactions
# scan_vip.sh <vip folder> <class...>   time functions, fields, other functions and parent classes of a class
# scan_vip.sh <vip folder> <file...>    VIP classes used in these files (e.g. the existing subscriber)
# With VIP_INDEX and VIP_SOURCES (tools/vip.sh class) the lists of vip_text/ are used instead of reading the folder again.
# Only reads, changes nothing. It does not open encrypted parts, it says that they are encrypted.
. "$(dirname "$0")/common.sh"
LIMIT=60                                             # at most this many fields and this many functions per class
[ $# -ge 1 ] || { sed -n '2,5p' "$0" | sed 's/^# //'; exit 1; }
V=${1%/}; shift
[ -d "$V" ] || die 'the folder %s does not exist or is not visible from this machine' "$V"
g=$(mktemp -d) || exit 1; trap 'rm -rf "$g"' EXIT

# -------------------------------------------------------------- Class index --
if [ -s "${VIP_INDEX:-}" ]; then V='the VIP folders'; cp "$VIP_INDEX" "$g/index"; tr '\n' '\0' < "$VIP_SOURCES" > "$g/files"; else
find -L "$V" -type f \( -name '*.sv' -o -name '*.svh' -o -name '*.svp' -o -name '*.svhp' -o -name '*.v' -o -name '*.vh' -o -name '*.vp' -o -name '*.svi' \) \
  -print0 2>/dev/null > "$g/files"
[ -s "$g/files" ] || die 'there is no SystemVerilog file below %s' "$V"
xargs -0 grep -HnaE '^[[:space:]]*(virtual[[:space:]]+)?class[[:space:]]+[A-Za-z_]' < "$g/files" 2>/dev/null | tr -d '\r' | grep -av '\\[[:space:]]*$' |      # a line that ends with \ is inside a macro
  awk '{ i = index($0, ":"); d = substr($0, 1, i - 1); r = substr($0, i + 1); i = index(r, ":"); n = substr(r, 1, i - 1); s = substr(r, i + 1)
         sub(/^[ \t]*(virtual[ \t]+)?class[ \t]+((automatic|static)[ \t]+)?/, "", s); ad = s; sub(/[^A-Za-z0-9_].*/, "", ad)
         if (ad !~ /^uvm_/) print ad "\t" d "\t" n }' > "$g/index"
fi
[ -s "$g/index" ] || die 'no class definition below %s. The files may be fully encrypted or a compiled library' "$V"

encrypted() { grep -qaiE '^[[:space:]]*`(pragma[[:space:]]+protect|protected|protect)' "$1"; }

# <file> <line>: header and members of a class. U <parent>, F <function>, A <field>, G <local or protected member>
members() {
  tail -n +"$2" "$1" | strip_comments - code | awk '
    function trim(x) { gsub(/[ \t]+/, " ", x); sub(/^ /, "", x); sub(/ $/, "", x); return x }
    function no_macro(x,   k, depth, c) {                 # a macro without a semicolon sticks to the next declaration
      x = trim(x)
      while (x ~ /^`[A-Za-z_]/) {
        sub(/^`[A-Za-z_][A-Za-z0-9_]* ?/, "", x)
        if (x ~ /^\(/) { depth = 0; for (k = 1; k <= length(x); k++) { c = substr(x, k, 1); if (c == "(") depth++; else if (c == ")" && !--depth) break }; x = trim(substr(x, k + 1)) }
      }
      return x }
    function declaration(x,   pre) {
      x = no_macro(x); if (x == "") return
      if (!header) { header = 1; u = x; if (sub(/^.*[^A-Za-z0-9_]extends /, "", u)) print "U\t" u; else print "U\t-"; return }
      pre = x; sub(/(function|task)([^A-Za-z0-9_].*|$)/, "", pre)
      if (x ~ /^((extern|static|virtual|local|protected|pure) )*(function|task) /) {
        if (pre !~ /extern|pure/) body = 1
        print (pre ~ /local|protected/ ? "G" : "F") "\t" x; return }
      if (x ~ /^(typedef|import|export|parameter|localparam|constraint|static constraint|extern constraint|extern static constraint)( |$)/) return
      print (x ~ /^((rand|randc|static|const|var) )*(local|protected) /) ? "G\t" x : "A\t" x }
    function word_end() {
      if (w == "") return
      if (w == "endclass" && !body) { finished = 1 }
      else if (body && (w == "endfunction" || w == "endtask")) { body = 0; s = ""; label = 1 }
      else if (group && w == "endgroup") { group = 0; s = ""; label = 1 }
      else if (!body && w == "covergroup") group = 1
      w = "" }
    /^[ \t]*`define/ || macro { macro = ($0 ~ /\\[ \t]*$/); next }
    /^[ \t]*`(ifdef|ifndef|elsif|else|endif|include|undef|timescale|pragma|resetall|default_nettype|line|protect)/ { next }
    { r = $0 " "; n = length(r)
      for (i = 1; i <= n && !finished; i++) {
        c = substr(r, i, 1)
        if (label == 1) { if (c ~ /[ \t]/) continue; if (c == ":") { label = 2; continue } label = 0 }
        if (label == 2) { if (c ~ /[ \t]/) continue; label = 3 }
        if (label == 3) { if (c ~ /[A-Za-z0-9_]/) continue; label = 0 }
        if (c ~ /[A-Za-z0-9_$`]/) { w = w c; if (!body && !group) s = s c; continue }
        word_end(); if (finished) break
        if (body || group) continue
        if (label == 1) { if (c == ":") label = 2; continue }
        if (c == ";" && !par && !brace) { declaration(s); s = ""; continue }
        s = s c
        if (c == "(") par++; else if (c == ")") par--; else if (c == "{") brace++
        else if (c == "}") { brace--; if (!brace && no_macro(s) ~ /^((extern|static) )*constraint /) s = "" }
      }
      if (finished) exit }'
}

TIMES='(^|_)(end|begin|start|stop|first|last)(_|$)|time|durat|delay|gap|period|latency|stamp'
other=${TR['names of time functions']:-}; TIMES="$TIMES${other:+|$other}"      # in-house VIPs can have names that are not English
print_class() {  # <name> <depth>
  local name=$1 depth=$2 n file line parent
  if grep -qxF -- "$name" "$g/printed" 2>/dev/null; then [ "$depth" = 0 ] || { echo; echo "### $name (parent class): see above"; }; return; fi
  printf '%s\n' "$name" >> "$g/printed"
  n=$(awk -F'\t' -v a="$name" '$1 == a' "$g/index" | sort -u | tee "$g/defs" | wc -l)
  if [ "$n" = 0 ]; then echo; echo "## $name"; echo "definition: NOT FOUND below $V"; return; fi
  IFS=$'\t' read -r _ file line < "$g/defs"
  members "$file" "$line" > "$g/members"
  parent=$(sed -n 's/^U\t//p' "$g/members" | head -1)
  echo; [ "$depth" = 0 ] && echo "## $name" || echo "### $name (parent class)"
  echo "definition: $file:$line"; echo "extends: $parent"
  [ "$n" -gt 1 ] && { echo "WARNING: $n definitions with this name, the first one is shown. Check which one is compiled:"; cut -f2,3 "$g/defs" | tr '\t' ':' | sed 's/^/  /' | head -8; }
  encrypted "$file" && echo "WARNING: this file has an encrypted part, some fields or functions may be missing in the list"
  # Name of a member: before "(" in a function, the last word in a field
  Z="$TIMES" awk -F'\t' '
    function no_params(x,   i, k, depth, c) {             # drops the #(...) parameters of the type
      while ((i = match(x, /# ?\(/))) {
        depth = 0; for (k = i; k <= length(x); k++) { c = substr(x, k, 1); if (c == "(") depth++; else if (c == ")" && !--depth) break }
        x = substr(x, 1, i - 1) " " substr(x, k + 1) }
      return x }
    $1 == "F" || $1 == "A" {
      a = no_params($2); if ($1 == "F") sub(/ ?\(.*/, "", a); else { sub(/ ?=.*/, "", a); while (sub(/ ?\[[^]]*\]$/, "", a)) ; sub(/ ?,.*/, "", a) }
      t = a; sub(/.*[^A-Za-z0-9_$]/, "", a)
      z = (tolower(a) ~ ENVIRON["Z"] || t ~ /(^| )(time|realtime)( |$)/) && a != "new"
      print (z ? "Z" : $1) "\t" a "\t" substr($2, 1, 220) }' "$g/members" > "$g/sorted"
  cut -f2 "$g/sorted" >> "$g/names"
  section() { local n; n=$(grep -c "^$1	" "$g/sorted"); [ "$n" -gt 0 ] || return 0; echo "$2 ($n):"; grep "^$1	" "$g/sorted" | cut -f3 | head -"$3" | sed 's/^/  /'; [ "$n" -le "$3" ] || echo "  ... $((n - $3)) more"; }
  section Z 'may be related to time' 40
  if [ "$depth" = 0 ]; then section A 'fields' $LIMIT; section F 'other functions' $LIMIT; else section A 'fields' 20; section F 'other functions' 20; fi
  n=$(grep -c '^G' "$g/members"); [ "$n" = 0 ] || echo "local/protected members not shown: $n (an adapter cannot reach them)"
  parent=$(printf '%s' "$parent" | sed -e 's/[ #(].*//' -e 's/.*:://')
  case "$parent" in
    -|'') ;;
    uvm_sequence_item|uvm_transaction|ovm_sequence_item|ovm_transaction) echo "time functions inherited from $parent: get_begin_time(), get_end_time(). They return -1 if the VIP does not call begin_tr/end_tr" ;;
    uvm_*|ovm_*) ;;
    *) [ "$depth" -ge 4 ] || print_class "$parent" $((depth + 1)) ;;
  esac
}
time_units() {
  echo; echo "## Time unit declarations in the folder (number of files)"
  xargs -0 grep -haoE '^[[:space:]]*(`timescale[[:space:]]+[0-9]+[[:space:]]*[munpf]?s[[:space:]]*/[[:space:]]*[0-9]+[[:space:]]*[munpf]?s|timeunit[^;]*;)' < "$g/files" 2>/dev/null |
    tr -s ' \t\r' ' ' | sed 's/^ //' | sort | uniq -c | sort -rn | head -6 | grep . ||
    echo "  none: the unit comes from -timescale in the compile command or from a file compiled earlier"
}

# ----------------------------------------------------------------- List -----
if [ $# -eq 0 ]; then
  grep -iE '^[^	]*(txn|trans|item|packet|pkt|frame|msg|message|transfer|xfer|word|data)' "$g/index" | sort -u > "$g/candidates" || cp "$g/index" "$g/candidates"
  echo "## $V: $(cut -f1 "$g/index" | sort -u | wc -l) classes, $(cut -f1 "$g/candidates" | sort -u | wc -l) look like a transaction"
  awk -F'\t' '{ print $1 " | " $2 ":" $3 }' "$g/candidates" | head -200
  [ "$(wc -l < "$g/candidates")" -le 200 ] || echo "... the list is cut, give a smaller subfolder"
  exit 0
fi

classes=''; n_files=0
for a in "$@"; do
  if [ -f "$a" ]; then n_files=$((n_files + 1)); continue; fi
  case "$a" in *[!A-Za-z0-9_]*) die '%s does not exist' "$a" ;; *) classes="$classes $a" ;; esac
done
if [ "$n_files" -gt 0 ] && [ -n "$classes" ]; then die 'give either files or class names, not both:%s' "$classes"; fi

# --------------------------------------------------- From existing files ----
if [ "$n_files" -gt 0 ]; then
  for f in "$@"; do strip_comments "$f" code; done > "$g/code"
  grep -oE '[A-Za-z_][A-Za-z0-9_]*' "$g/code" | sort -u > "$g/words"
  sed -n -E 's/^[[:space:]]*(virtual[[:space:]]+)?class[[:space:]]+([A-Za-z0-9_]+).*/\2/p' "$g/code" | sort -u > "$g/own"
  # The file may use the VIP class through a typedef
  # shellcheck disable=SC2086
  { printf '%s\0' "$@"; find $TB_DIRS -type f \( -name '*.sv' -o -name '*.svh' \) -print0 2>/dev/null; cat "$g/files"; } |
    xargs -0 grep -hE -A6 '^[[:space:]]*typedef[[:space:]]+[A-Za-z_]' 2>/dev/null | tr '\r\n' '  ' | tr ';' '\n' |
    sed -n -E 's/^.*typedef[[:space:]]+([A-Za-z0-9_:]+)([^A-Za-z0-9_:].*)?[^A-Za-z0-9_]([A-Za-z0-9_]+)[[:space:]]*$/\3	\1/p' | sed 's/	.*::/	/' | sort -u > "$g/typedef"
  awk -F'\t' 'NR == FNR { k[$1] = 1; next } $1 in k { print $1 "\t" $2 }' "$g/words" "$g/typedef" > "$g/aliases"
  { cat "$g/words"; cut -f2 "$g/aliases"; } | sort -u | grep -vxF -f "$g/own" |
    awk -F'\t' 'NR == FNR { v[$1] = 1; next } $1 in v' "$g/index" - > "$g/found"
  [ -s "$g/found" ] || die 'no class that is defined below %s is used in %s. If the transaction type is defined in another file, add that file' "$V" "$*"
  while IFS=$'\t' read -r alias original; do grep -qxF -- "$original" "$g/found" && echo "typedef: $alias = $original"; done < "$g/aliases"
  while IFS= read -r name; do print_class "$name" 0; done < "$g/found"
  pattern=$(sort -u "$g/names" | grep -vE '^(new|.{0,2})$' | head -400 | tr '\n' '|'); pattern=${pattern%|}
  if [ -n "$pattern" ]; then
    echo; echo "## How these files use them today"
    grep -nE "\\.($pattern)([^A-Za-z0-9_]|\$)|[\$]cast" "$@" /dev/null | tr -d '\r' | tr -s ' \t' ' ' | cut -c1-200 | head -40 | sed 's/^/  /' | grep . || echo "  no line uses a member of the VIP"
  fi
  # Port that the subscriber is connected to
  # shellcheck disable=SC2086
  while IFS= read -r name; do
    for i in $(grep -rhE --include='*.sv' --include='*.svh' "^[[:space:]]*$name([[:space:]]*#[[:space:]]*\\(.*\\))?[[:space:]]+[A-Za-z0-9_]+[[:space:]]*(\\[[^]]*\\])?[[:space:]]*;" $TB_DIRS 2>/dev/null | sed -E -e 's/[[:space:]]*(\[[^]]*\])?[[:space:]]*;.*//' -e 's/.*[^A-Za-z0-9_]//' | sort -u); do
      grep -rnE --include='*.sv' --include='*.svh' "connect.*[^A-Za-z0-9_]$i([^A-Za-z0-9_]|\$)" $TB_DIRS 2>/dev/null
    done
  done < "$g/own" | tr -d '\r' | tr -s ' \t' ' ' | sort -u | head -10 > "$g/connected"
  [ -s "$g/connected" ] && { echo; echo "## Connected to"; sed 's/^/  /' "$g/connected"; }
else
  for name in $classes; do print_class "$name" 0; done
fi
[ -s "${VIP_INDEX:-}" ] || time_units
