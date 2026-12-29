#!/usr/bin/env bash
# vip.sh index            turns the documents below VIP_DIRS (settings.sh) into text and lists the names in the sources: vip_text/
#                         Run it once, and again when the VIP changes. Only new and changed documents are converted.
# vip.sh find <word...>   searches the documents, the sources and the examples of the VIP. The model uses this, too:
#                         it finds the right page for its task and reads only that page.
# vip.sh class <name>     fields, functions and parent classes of a VIP class
# vip.sh list             the documents with their number of pages
# Only reads the VIP folders. vip_text/ is a copy of the vendor documents: do not commit it.
. "$(dirname "$0")/common.sh"
T=vip_text
[ -n "$VIP_DIRS" ] || {
  [ "${1:-}" = index ] || { echo "No VIP folder is set (VIP_DIRS in settings.sh is empty), so there is nothing to search. Use only the code of the project."; exit 0; }
  die 'VIP_DIRS is empty in settings.sh. Write the folders of the VIP there: documents, sources, examples'; }

for d in $VIP_DIRS; do
  [ -e "$d" ] || die '%s does not exist' "$d"
  ! holds_rtl "$d" || die 'VIP_DIRS must not contain the RTL: %s' "$d"
done

# ------------------------------------------------------- Text of a file ----
pdf_text() {  # <file.pdf>: text with a line "=== page N" in front of each page
  if command -v pdftotext > /dev/null; then pdftotext -layout -enc UTF-8 "$1" - 2> "$g/err"
  elif command -v mutool > /dev/null; then mutool draw -q -F txt "$1" 2> "$g/err"
  elif command -v gs > /dev/null; then gs -q -dNOPAUSE -dBATCH -dSAFER -sDEVICE=txtwrite -sOutputFile=- "$1" 2> "$g/err"
  else return 3; fi |
  sed -e 's/\xef\xac\x80/ff/g' -e 's/\xef\xac\x81/fi/g' -e 's/\xef\xac\x82/fl/g' -e 's/\xef\xac\x83/ffi/g' -e 's/\xef\xac\x84/ffl/g' |      # joined letters
  # A line at the top or the bottom that is on every third page or more is the running header or footer: it would match every search.
  # It is the same on each page, or its first or last number runs with the page
  awk 'function first(x, p,   a) { if (!match(x, /[0-9]+/)) return x; a = substr(x, RSTART, RLENGTH); return substr(x, 1, RSTART - 1) "<" (a - p) ">" substr(x, RSTART + RLENGTH) }
    function last(x, p,   a, b) { if (!match(x, /[0-9]+[^0-9]*$/)) return x; a = b = substr(x, RSTART); sub(/[^0-9]*$/, "", a); return substr(x, 1, RSTART - 1) "<" (a - p) ">" substr(b, length(a) + 1) }
    function count(k, p) { if (on[k] != p) { on[k] = p; seen[k]++ } }
    function plain(x) { gsub(/[ \t]+/, " ", x); sub(/^ /, "", x); return x }
    BEGIN { RS = "\f" }
    { n = split($0, z, "\n"); m = 0; blank = 1
      for (i = 1; i <= n; i++) { sub(/[ \t\r]+$/, "", z[i]); if (z[i] == "") { if (blank) continue; blank = 1 } else blank = 0; t[NR, ++m] = z[i] }
      while (m && t[NR, m] == "") m--
      len[NR] = m; k = 0; for (i = 1; i <= m && k < 3; i++) if (t[NR, i] != "") { k++; edge[NR, i] = 1 }
      k = 0; for (i = m; i >= 1 && k < 3; i--) if (t[NR, i] != "") { k++; edge[NR, i] = 1 }
      for (i = 1; i <= m; i++) if ((NR, i) in edge) { x = plain(t[NR, i]); count("0" x, NR); count("1" first(x, NR), NR); count("2" last(x, NR), NR) } }
    END { for (p = 1; p <= NR; p++) { out = ""
        for (i = 1; i <= len[p]; i++) { x = plain(t[p, i])
          if (NR >= 8 && x != "" && (p, i) in edge && (seen["0" x] * 3 >= NR || seen["1" first(x, p)] * 3 >= NR || seen["2" last(x, p)] * 3 >= NR)) continue
          out = out t[p, i] "\n" }
        if (out ~ /[^ \n]/) printf "=== page %d\n%s", p, out } }'
}
stamp() { find -L "$1" -maxdepth 1 -type f -printf '%f %s %T@\n' 2>/dev/null | sort | cksum | tr ' ' '-'; }      # of a file or a folder
html_text() {  # HTML from stdin. Headings become "# text", <pre> keeps its lines
  awk 'BEGIN { RS = "<" }
    function flush(   k) {
      if (pre) sub(/ +$/, "", s); else gsub(/^ +| +$/, "", s)
      if (s == "") return
      if (head) s = "# " s
      while (length(s) > 160) { k = 160; while (k > 60 && substr(s, k, 1) != " ") k--; if (k <= 60) k = 160; print substr(s, 1, k); s = "  " substr(s, k + 1); if (s == "  ") { s = ""; break } }
      if (s != "") print s; s = "" }
    function decode(x) { if (x !~ /&/) return x
      gsub(/&nbsp;|&#160;/, " ", x); gsub(/&lt;|&#60;/, "<", x); gsub(/&gt;|&#62;/, ">", x); gsub(/&quot;|&#34;|&ldquo;|&rdquo;/, "\"", x); gsub(/&#39;|&apos;|&lsquo;|&rsquo;/, "\047", x); gsub(/&mdash;|&ndash;/, "-", x); gsub(/&amp;|&#38;/, "\\&", x); return x }
    { if (NR == 1) { tag = ""; text = $0 }
      else if (comment || substr($0, 1, 3) == "!--") { i = index($0, "-->"); comment = !i; if (!i) next; tag = ""; text = substr($0, i + 3) }
      else { i = index($0, ">"); if (!i) next; tag = tolower(substr($0, 1, i - 1)); sub(/[ \t\r\n].*/, "", tag); if (tag !~ /^\//) sub(/\/$/, "", tag); text = substr($0, i + 1) }
      if (skip != "") { if (tag == "/" skip) skip = ""; else next }
      if (tag == "script" || tag == "style") { skip = tag; next }
      if (tag ~ /^\/?(p|div|br|tr|li|ul|ol|dl|dt|dd|table|pre|hr|blockquote|section|title|h[1-6])$/) flush()
      if (tag ~ /^h[1-6]$/) head = 1; if (tag ~ /^\/h[1-6]$/) head = 0
      if (tag == "pre") pre = 1; if (tag == "/pre") pre = 0
      if (tag == "td" || tag == "th") { if (s != "" && s !~ /^ *$/) s = s " | " }
      text = decode(text)
      if (pre) { n = split(text, z, "\n"); for (i = 1; i <= n; i++) { sub(/\r$/, "", z[i]); s = s z[i]; if (i < n) { sub(/[ \t]+$/, "", s); if (s != "") print s; s = "" } } }
      else { gsub(/[ \t\r\n]+/, " ", text); s = s text } }
    END { flush() }'
}

case "${1:-}" in
# ------------------------------------------------------------------ Index ---
index)
  g=$(mktemp -d) || exit 1; trap 'rm -rf "$g"' EXIT; mkdir -p "$T/doc"
  only=$(printf '%s' "$VIP_ONLY" | tr -s ' ' '|'); only=${only:-.}
  # shellcheck disable=SC2086
  find -L $VIP_DIRS -type f 2>/dev/null | grep -iE -- "$only" | sort -u > "$g/all"
  [ -s "$g/all" ] || die 'there is no file below %s' "$VIP_DIRS"
  grep -iE '\.(pdf|txt|md|rst)$' "$g/all" | sed 's/^/1\t/' > "$g/docs"
  grep -iE '\.html?$' "$g/all" | grep -viE '/(index|search|javascript|styles|images)/[^/]*$' | sed -E 's|/[^/]*$||' | sort -u | sed 's/^/n\t/' >> "$g/docs"      # all HTML files of a folder become one text
  grep -iE '\.(sv|svh|svi|svp|svhp|v|vh|vp)$' "$g/all" > "$g/src"
  grep -iE '\.(docx?|chm|ps|rtf|odt|pptx?|xlsx?)$' "$g/all" > "$g/other"
  # <text file> <source>, the names stay the same from run to run
  awk -F'\t' '{ f = $2; sub(/.*\//, "", f); if ($1 == "n") { p = $2; sub(/\/[^\/]*$/, "", p); sub(/.*\//, "", p); f = p "_" f "_html" } else sub(/\.[^.]*$/, "", f)
      gsub(/[^A-Za-z0-9_.-]+/, "_", f); k = tolower(f); if (k in used) f = f "_" (++used[k]); else used[k] = 1; print f ".txt\t" $0 }' "$g/docs" > "$g/plan"
  total=$(wc -l < "$g/plan"); i=0; bad=0; no_pdf=0
  while IFS=$'\t' read -r name kind path; do
    i=$((i + 1)); o="$T/doc/$name"
    head="Source: $path"$'\n'"Stamp: $(stamp "$path")"
    [ -s "$o" ] && [ "$(head -2 "$o")" = "$head" ] && continue
    case "$kind,${path,,}" in
      n,*) find -L "$path" -maxdepth 1 -type f \( -iname '*.html' -o -iname '*.htm' \) | sort | while IFS= read -r f; do printf '=== page %s\n' "${f##*/}"; as_utf8 "$f" | html_text; done > "$g/text" ;;
      *.pdf) command -v pdftotext > /dev/null || command -v mutool > /dev/null || command -v gs > /dev/null || { no_pdf=$((no_pdf + 1)); continue; }
             pdf_text "$path" > "$g/text" ;;
      *) { echo '=== page 1'; as_utf8 "$path" | tr -d '\r'; } > "$g/text" ;;
    esac
    if [ "$(grep -v '^=== page' "$g/text" | tr -d ' \n' | head -c 200 | wc -c)" -lt 50 ]; then
      [ "$kind" = 1 ] || { rm -f "$o"; continue; }      # an HTML folder with frames or links only
      bad=$((bad + 1)); say 'no text in it (scanned pages, or copying is not allowed): %s' "$path"; rm -f "$o"; continue
    fi
    { printf '%s\n' "$head"; cat "$g/text"; } > "$o"
    say '[%s/%s] %s: %s pages' "$i" "$total" "$name" "$(grep -c '^=== page' "$o")"
  done < "$g/plan"
  # documents that are gone
  for o in "$T"/doc/*.txt; do [ -f "$o" ] && ! cut -f1 "$g/plan" | grep -q -x -F -- "${o##*/}" && rm -f "$o"; done

  # Names that are defined in the sources: kind, name, file, line, text
  tr '\n' '\0' < "$g/src" | xargs -0 -r grep -HnaE '^[[:space:]]*(((extern|static|virtual|local|protected|pure|automatic)[[:space:]]+)*(class|function|task|interface|package|module)[[:space:]]|`define[[:space:]]|typedef[[:space:]].*;)' 2>/dev/null | tr -d '\r' |
  awk '{ i = index($0, ":"); f = substr($0, 1, i - 1); r = substr($0, i + 1); i = index(r, ":"); n = substr(r, 1, i - 1); x = substr(r, i + 1); gsub(/[ \t]+/, " ", x); sub(/^ /, "", x)
      y = x; sub(/ ?\/\/.*/, "", y)
      if (y ~ /^`define /) { kind = "macro"; sub(/^`define /, "", y); sub(/[^A-Za-z0-9_].*/, "", y) }
      else if (y ~ /^typedef /) { kind = "typedef"; sub(/ ?;.*/, "", y); sub(/( ?\[[^]]*\])+$/, "", y); sub(/.*[^A-Za-z0-9_]/, "", y) }
      else { while (sub(/^(extern|static|virtual|local|protected|pure|automatic) /, "", y)) ; kind = y; sub(/ .*/, "", kind); sub(/^[a-z]+ /, "", y); while (sub(/^(automatic|static) /, "", y)) ;
             if (kind == "function" || kind == "task") { sub(/ ?[(;].*/, "", y); sub(/.*[^A-Za-z0-9_]/, "", y) } else sub(/[^A-Za-z0-9_].*/, "", y) }
      if (y != "" && y != "new") print kind "\t" y "\t" f "\t" n "\t" substr(x, 1, 180) }' > "$T/symbols.tsv"
  cp "$g/src" "$T/sources.txt"
  awk -F'\t' '$1 == "class" && $2 !~ /^uvm_/ { print $2 "\t" $3 "\t" $4 }' "$T/symbols.tsv" > "$T/classes.tsv"
  [ ! -s "$g/other" ] || say 'NOT READ, save them as PDF: %s' "$(head -5 "$g/other" | paste -sd' ' -)"
  [ "$no_pdf" = 0 ] || say '%s PDF file(s) were not read: pdftotext is missing (package poppler-utils)' "$no_pdf"
  say 'Documents: %s, not readable: %s. Source files: %s, names in them: %s' "$(find "$T/doc" -name '*.txt' | wc -l)" "$((bad + no_pdf))" "$(wc -l < "$T/sources.txt")" "$(wc -l < "$T/symbols.tsv")"
  say 'Try it: %s' 'tools/vip.sh find <word> <word>'
  exit 0 ;;

# ------------------------------------------------------------------ List ----
list)
  for_model; [ -d "$T/doc" ] || { echo "The documents were not indexed yet: tools/vip.sh index"; exit 0; }
  for o in "$T"/doc/*.txt; do [ -f "$o" ] && printf '%s: %s pages\n' "$o" "$(grep -c '^=== page' "$o")"; done | head -80
  echo "source files: $(wc -l < "$T/sources.txt"), classes: $(wc -l < "$T/classes.tsv")"
  exit 0 ;;

class)
  for_model; [ -s "$T/classes.tsv" ] || { echo "The sources were not indexed yet: tools/vip.sh index"; exit 0; }
  case "${2:-}" in ''|*[!A-Za-z0-9_]*) die 'Usage: %s' 'tools/vip.sh class <name>' ;; esac
  if ! awk -F'\t' -v a="$2" '$1 == a { f = 1 } END { exit !f }' "$T/classes.tsv"; then
    echo "There is no class '$2' in the VIP. Similar names:"; W="$2" awk -F'\t' 'index(tolower($1), tolower(ENVIRON["W"])) || index(tolower(ENVIRON["W"]), tolower($1)) { print "  " $1 " | " $2 ":" $3 }' "$T/classes.tsv" | head -20; exit 0
  fi
  VIP_INDEX="$T/classes.tsv" VIP_SOURCES="$T/sources.txt" tools/scan_vip.sh . "$2"; exit 0 ;;

# ------------------------------------------------------------------ Find ----
find) ;;
*) sed -n '2,8p' "$0" | sed 's/^# //'; exit 1 ;;
esac
shift; for_model
[ -s "$T/sources.txt" ] || [ -d "$T/doc" ] || { echo "The VIP was not indexed yet: tools/vip.sh index"; exit 0; }
g=$(mktemp -d) || exit 1; trap 'rm -rf "$g"' EXIT
printf '%s\n' "$*" | tr 'A-Z' 'a-z' | tr -cs 'a-z0-9_.$`:-' '\n' | awk 'length($0) > 1 && !($0 in s) && !/^(the|and|for|how|with|from|what|does|this|that|are|is|to|of|in|on|an|do)$/ { s[$0] = 1; print }' | head -8 > "$g/words"
[ -s "$g/words" ] || { echo "Usage: tools/vip.sh find <word> <word>, for example: tools/vip.sh find axi4 master write"; exit 1; }
words=$(paste -sd' ' "$g/words")

# found(line): how many of the words are in it, got[k]: which ones. The longest word first, and what it covers does not count
# again: "sequencer" is not also "sequence". A short word only counts at the beginning of a word: "set" is not in "reset"
FOUND='function found(l,   k, c, p, q, m) { c = 0
  for (k = 1; k <= n; k++) { got[k] = q = 0; m = length(w[k])
    while ((p = index(substr(l, q + 1), w[k]))) { p += q; q = p + m - 1; if (m <= 3 && p > 1 && substr(l, p - 1, 1) ~ /[a-z]/) continue
      got[k] = 1; l = substr(l, 1, p - 1) blank[k] substr(l, q + 1) }
    c += got[k] }
  return c }
BEGIN { n = split(ENVIRON["W"], w, " "); for (i = 2; i <= n; i++) for (j = i; j > 1 && length(w[j]) > length(w[j - 1]); j--) { x = w[j]; w[j] = w[j - 1]; w[j - 1] = x }
  for (i = 1; i <= n; i++) { blank[i] = w[i]; gsub(/./, " ", blank[i]) } }'

echo "# Documents (words: $words). Read the place with: read <file>, offset = the line"
grep -liaF -f "$g/words" "$T"/doc/*.txt 2>/dev/null > "$g/hit"
if [ -s "$g/hit" ]; then
  tr '\n' '\0' < "$g/hit" | W="$words" xargs -0 awk "$FOUND"'
    # A page of a PDF or a section of an HTML page counts by how many of the words it has, best in one line or in the heading
    function done(   k, c) { c = 0; for (k = 1; k <= n; k++) if (seen[k]) { c++; seen[k] = 0 }
      if (c) printf "%d\t%s\t%d\t%s\t%s\t%d of %d words\t%s\n", c * 100 + best * 20 + (hits > 9 ? 9 : hits) - (lines > 10 && numbers * 2 > lines ? 60 : 0), file, at, page, title, c, n, substr(line, 1, 170)
      best = hits = lines = numbers = 0; line = "" }      # a page where most lines end with a number is the index of the document: it comes later
    FNR <= 2 { if (FNR == 1) { done(); file = FILENAME; page = ""; title = "" } next }
    /^=== page / { done(); page = substr($0, 10); title = ""; next }
    /\.\.\.\.|\. \. \. / { next }                                                    # table of contents
    /^# / { done(); title = substr($0, 3, 70) }
    /^ *([0-9]+(\.[0-9]+)+|Chapter [0-9]+|Appendix [A-Z])\.? +[A-Z]/ { title = $0; gsub(/[ \t]+/, " ", title); sub(/^ /, "", title); title = substr(title, 1, 70) }
    /[^ ]/ { lines++ } /[^ ].*[ .,][0-9]+$/ { numbers++ }
    { c = found(tolower($0)); if (!c) next; hits += c; for (k = 1; k <= n; k++) if (got[k]) seen[k] = 1
      if (index(title, substr($0, 3, 40))) c += 0.5
      if (c > best) { best = c; line = $0; gsub(/[ \t]+/, " ", line); at = FNR } }
    END { done() }' | sort -t"$(printf '\t')" -k1,1nr -k2,2 -k3,3n | awk -F'\t' '!($7 in s) && ++c[$2] <= 5 { s[$7] = 1; print }' | head -12 |
    awk -F'\t' '{ printf "%s:%s  page %s%s, %s:%s\n", $2, $3, $4, ($5 == "" ? "" : ", \"" $5 "\""), $6, " " $7 }'
elif [ -z "$(ls "$T/doc")" ]; then echo "  no document was indexed, tell the user"
else echo "  nothing found"; fi

echo; echo "# Names defined in the sources (more about a class: tools/vip.sh class <name>)"
W="$words" awk -F'\t' "$FOUND"'
  { a = tolower($2); c = found(a); if (!c) next
    e = d = 0; for (k = 1; k <= n; k++) { name[k] = got[k]; if (a == w[k]) e = 1 }
    p = tolower($3); found(p); for (k = 1; k <= n; k++) if (got[k] && !name[k]) d++
    printf "%d\t%d\t%d\t%s:%s: %s\t%s\n", c * 30 + d * 10 + e * 20 + ($1 == "class") * 5, (p ~ /\/docs?\//), length(a), $3, $4, $5, $5 }' "$T/symbols.tsv" 2>/dev/null |
  sort -t"$(printf '\t')" -k1,1nr -k2,2n -k3,3n | awk -F'\t' '!($5 in s) { s[$5] = 1; print $4 }' | head -15 | grep . || echo "  nothing found"

echo; echo "# Used in examples and tests of the VIP"
grep -iE '/[^/]*(example|demo|tutorial|sample|test)[^/]*/' "$T/sources.txt" > "$g/examples" 2>/dev/null || cp "$T/sources.txt" "$g/examples"      # no such folder: all sources
tr '\n' '\0' < "$g/examples" | timeout 30 xargs -0 -r grep -HniaF -f "$g/words" 2>/dev/null | head -20000 |
  W="$words" awk "$FOUND"'
    { i = index($0, ":"); r = substr($0, i + 1); x = tolower(substr(r, index(r, ":") + 1)); if (x ~ /^[ \t]*(\/\/|\*|\/\*|`(include|ifndef|ifdef|define|endif|uvm_(component|object)))/) next
      c = found(x); gsub(/[ \t]+/, " "); sub(/^ /, "", x); if (c && !(x in s)) { s[x] = 1; print c "\t" substr($0, 1, 260) } }' |
  sort -t"$(printf '\t')" -k1,1nr -s | head -10 | cut -f2 | grep . || echo "  nothing found"
