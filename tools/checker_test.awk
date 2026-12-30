# checker_test.awk: reads the case list of a checker (checker_tests/<checker>.cases). Called by checker_test.sh.
# MODE=check : problems, "E|W <code> <args...>" with tabs; the texts are in checker_test.sh. The limits are worked out again from the
#              requirement text here, without a model, and compared with the cases
# MODE=show  : for each case "<number> <expect> <requirement> <name> <nearest quiet case> <what is different> <why>"; steps of the quiet ones follow
# MODE=sv    : body of cases() for the generated test
# Environment: REQS (requirements of the list), TEXTS (their texts: "<ID><tab><text on one line>")
function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
function problem(kind, code, a, b, c) { if (MODE == "check") print kind "\t" code "\t" a "\t" b "\t" c; if (kind == "E") wrong = 1 }
function time_us(s,   v) {      # "2.09 us" -> 2.09, "" if it is no time
  s = trim(tolower(s)); gsub(/\302\265|\316\274/, "u", s)
  if (s !~ /^[0-9]+([.][0-9]+)? *(ps|ns|us|ms|s)$/) return ""
  v = s + 0; sub(/^[0-9.]+ */, "", s); return v * (s == "ps" ? 1e-6 : (s == "ns" ? 1e-3 : (s == "us" ? 1 : (s == "ms" ? 1e3 : 1e6)))) }
function short(v) { v = sprintf("%.6f", v); sub(/0+$/, "", v); sub(/[.]$/, "", v); return v }
function real(v) { v = short(v); return (v ~ /[.]/ ? v : v ".0") }
function number(s) { return s ~ /^(0[xX][0-9A-Fa-f_]+|[0-9]+|[0-9]*\047[hdb][0-9A-Fa-f_]+|[A-Za-z_][A-Za-z0-9_]*)$/ }
function sv_number(s) { if (s ~ /^0[xX]/) return "\047h" substr(s, 3); return s }
function add(text,   k) { k = ++steps[N]; step[N, k] = text; return k }

# ---- the limits that follow from the text of a requirement -------------------------------------------------------------------------
function lim(kind, v, phrase) { if (v > 0 && !((r, kind, short(v)) in has_limit)) { has_limit[r, kind, short(v)] = 1; nl++; l_req[nl] = r; l_kind[nl] = kind; l_value[nl] = v; phrase = trim(phrase); gsub(/~/, "+/-", phrase); if (phrase ~ /\(/ && phrase !~ /\)/) phrase = phrase ")"; l_text[nl] = phrase } }
function first_time(s) { return match(s, /[0-9]+([.][0-9]+)? *(ns|us|ms|s)([^a-z]|$)/) ? time_us(substr(s, RSTART, RLENGTH - (substr(s, RSTART + RLENGTH - 1, 1) ~ /[a-z0-9]/ ? 0 : 1))) : "" }
function limits(t,   s, x, p, v, w) {
  s = tolower(t); gsub(/\302\265|\316\274/, "u", s); gsub(/\302\261|\+ *\/ *-|\+-/, "~", s); gsub(/\342\200\223/, "-", s)
  while (match(s, /[0-9],[0-9][0-9]?[^0-9]/)) s = substr(s, 1, RSTART) "." substr(s, RSTART + 2)
  T = "[0-9]+([.][0-9]+)? *(ns|us|ms|s)"; TOL = "[^0-9a-z~]*((with )?(a )?tolerance( of)?[^0-9a-z~]*)?~ *"
  x = s; while (match(x, T TOL "[0-9]+([.][0-9]+)? *%")) {      # 2 us (+/-5%)
    p = substr(x, RSTART, RLENGTH); x = substr(x, RSTART + RLENGTH); v = first_time(p); w = p; sub(/.*~ */, "", w); w += 0; lim("lower", v * (1 - w / 100), p); lim("upper", v * (1 + w / 100), p) }
  x = s; while (match(x, T TOL T)) {                          # 2 us +/- 100 ns
    p = substr(x, RSTART, RLENGTH); x = substr(x, RSTART + RLENGTH); v = first_time(p); w = p; sub(/.*~ */, "", w); w = first_time(w " "); lim("lower", v - w, p); lim("upper", v + w, p) }
  x = s; while (match(x, "between [0-9]+([.][0-9]+)? *(ns|us|ms|s)? *and " T)) {
    p = substr(x, RSTART, RLENGTH); x = substr(x, RSTART + RLENGTH); w = p; sub(/.* and /, "", w); v = p; sub(/^between /, "", v); sub(/ *and .*/, "", v); if (v !~ /[a-z]/) { w2 = w; sub(/^[0-9.]+/, "", w2); v = v w2 }
    lim("lower", time_us(v), p); lim("upper", time_us(w), p) }
  x = s; gsub(/(not|no) (less|shorter|earlier) than/, "", x)
  while (match(x, "(within|at most|(not|no) (more|later|longer|greater) than|less than|shorter than|earlier than|maximum( of)?|max[.]?|up to|not exceed|by) *(a |an |the )?" T)) {
    p = substr(x, RSTART, RLENGTH); x = substr(x, RSTART + RLENGTH); lim("upper", first_time(p " "), p) }
  x = s; gsub(/(not|no) (more|later|longer|greater) than/, "", x)
  while (match(x, "(at least|(not|no) (less|shorter|earlier) than|more than|longer than|greater than|later than|minimum( of)?|min[.]?) *(a |an |the )?" T)) {
    p = substr(x, RSTART, RLENGTH); x = substr(x, RSTART + RLENGTH); lim("lower", first_time(p " "), p) }
}

# ---- what is different between two cases -------------------------------------------------------------------------------------------
function items(a, b,   x, y, i, n, m, s) {      # two packets: which items differ
  n = split(a, x, " "); m = split(b, y, " "); if (n != m) return " [" a "] -> [" b "]"
  for (i = 1; i <= n; i++) if (x[i] != y[i]) { s = s (s == "" ? "" : ",") " item " i ": " x[i] " -> " y[i]; ndiff++ } ndiff--; return s }
function difference(q, c,   i, j, a, b, s, d, n, x, y) {      # D: text, returns the number of differences
  ndiff = 0; D = ""; n = steps[q]; i = j = 1
  while (i <= n || j <= steps[c]) {
    if (i <= n && j <= steps[c] && step[q, i] == step[c, j]) { i++; j++; continue }
    split(step[q, i], x, "|"); split(step[c, j], y, "|"); s = ""
    if (j == steps[c] && y[1] == "wait" && x[1] != "wait") { ndiff++; D = D (D == "" ? "" : "; ") "then nothing for " y[2] " us"; break }      # the rest never comes
    if (i <= n && j <= steps[c] && x[1] == y[1] && x[1] !~ /^(open|close|reset)$/) {
      if (x[1] == "packet") {
        if (x[2] != y[2]) { ndiff++; s = s "," items(x[2], y[2]) } if (x[3] != y[3]) { ndiff++; s = s ", after " x[3] " -> " y[3] " us" }
        if (x[4] != y[4]) { ndiff++; s = s ", lasts " x[4] " -> " y[4] " us" } if (x[5] != y[5]) { ndiff++; s = s (y[5] ? ", bad" : ", not bad") }
      } else if (x[1] == "wait") { ndiff++; s = ", " x[2] " -> " y[2] " us" }
      else { if (x[2] != y[2]) { ndiff++; s = s ", " x[2] " -> " y[2] } if (x[3] != y[3]) { ndiff++; s = s ", address " x[3] " -> " y[3] }
             if (x[4] != y[4]) { ndiff++; s = s ", data " x[4] " -> " y[4] } if (x[5] != y[5]) { ndiff++; s = s ", " x[5] " -> " y[5] } }
      sub(/^, */, "", s); D = D (D == "" ? "" : "; ") word(x[1]) " " j ": " s; i++; j++; continue }
    if (j > steps[c] || (i < n && step[q, i + 1] == step[c, j])) { ndiff++; D = D (D == "" ? "" : "; ") "no " word(x[1]) " " i; i++; continue }
    ndiff++; D = D (D == "" ? "" : "; ") "+ " text_of(c, j); j++ }
  return ndiff }
function word(kind) { return kind == "bus" ? "access" : kind }
function text_of(c, k,   f) {
  split(step[c, k], f, "|")
  if (f[1] == "packet") return "packet " f[2] ", after " f[3] " us, lasts " f[4] " us" (f[5] ? ", bad" : "")
  if (f[1] == "wait") return "wait " f[2] " us"
  if (f[1] ~ /^(open|close|reset)$/) return f[1]
  return (f[1] == "bus" ? "" : f[1] " ") f[2] " " f[3] " = " f[4] (f[5] == "error" ? ", error" : "") }
function nearest(c,   q, d, best) { near = 0; best = 1e9
  for (q = 1; q <= N; q++) if (expect[q] == "quiet") { d = difference(q, c) + (req[q] == req[c] ? 0 : 0.5); if (d < best) { best = d; near = q } }
  if (near) best = difference(near, c); return best }

BEGIN { MODE = ENVIRON["MODE"]; n = split(ENVIRON["REQS"], a, " "); for (i = 1; i <= n; i++) known[a[i]] = 1
  while ((getline l < ENVIRON["TEXTS"]) > 0) { i = index(l, "\t"); text[substr(l, 1, i - 1)] = substr(l, i + 1) } }
{ sub(/\r$/, ""); line = $0; sub(/^[ \t]*[-*][ \t]+/, "", line); line = trim(line); if (line == "" || line ~ /^#/ || line ~ /^```/) next
  i = index(line, ":"); key = tolower(trim(substr(line, 1, i ? i - 1 : 0))); value = trim(substr(line, i + 1))
  if (key ~ /^(checker|requirements|approved_by|approval_date|approved_sha)$/) next
  if (key == "case") { N++; name[N] = value; gsub(/["\\|]/, "\047", name[N]); at[N] = NR; next }
  if (!i || !N) { problem("E", "line", NR, line); next }
  if (key == "req") { req[N] = value; next }
  if (key == "expect") { expect[N] = tolower(value); next }
  if (key == "why") { why[N] = value; next }
  n = split(value, f, "|"); for (i = 1; i <= n; i++) f[i] = trim(f[i]); bad = 0; times = 1; ok = 1
  if (key == "packet") {
    d = toupper(f[1]); gsub(/0X/, "", d); gsub(/[ ,]+/, " ", d); if (d !~ /^[0-9A-F]+( [0-9A-F]+)*$/) ok = 0; after = lasts = ""
    for (i = 2; i <= n; i++) { v = f[i]
      if (sub(/^after /, "", v)) after = time_us(v); else if (sub(/^lasts /, "", v)) lasts = time_us(v); else if (v == "bad") bad = 1; else if (sub(/^times /, "", v) && v ~ /^[0-9]+$/ && v + 0 >= 1 && v + 0 <= 200) times = v + 0; else ok = 0 }
    if (after == "" || lasts == "") ok = 0
    if (!ok) { problem("E", "packet", NR, line); next }
    for (i = 1; i <= times; i++) { if (last_kind == "packet" && steps[N] && after < last_lasts) problem("E", "overlap", NR, name[N]); add("packet|" d "|" short(after) "|" short(lasts) "|" bad); last_kind = "packet"; last_lasts = lasts }
    next }
  last_kind = key
  if (key == "wait") { v = time_us(value); if (v == "") problem("E", "time", NR, line); else add("wait|" short(v)); next }
  if (key ~ /^(open|close|reset)$/) { add(key); next }
  if (key ~ /^(write|read)$/) { kind = "bus"; dir = key; v = f[1] }
  else if (key ~ /^(in|out)$/ && match(f[1], /^(write|read) /)) { kind = key; dir = trim(substr(f[1], 1, RLENGTH)); v = substr(f[1], RLENGTH + 1) }
  else { problem("E", "line", NR, line); next }
  i = index(v, "="); a1 = trim(substr(v, 1, i ? i - 1 : 0)); a2 = trim(substr(v, i + 1)); resp = (n > 1 ? tolower(f[2]) : "ok")
  if (!i || !number(a1) || !number(a2) || resp !~ /^(ok|error)$/ || n > 2) { problem("E", "access", NR, line); next }
  add(kind "|" dir "|" a1 "|" a2 "|" resp)
}
END {
  if (!N) { problem("E", "empty"); exit }
  for (c = 1; c <= N; c++) { sig = ""; for (k = 1; k <= steps[c]; k++) sig = sig "/" step[c, k]
    if (!(req[c] in known)) problem("E", "req", name[c], req[c]); if (expect[c] !~ /^(quiet|error)$/) problem("E", "expect", name[c]); if (!steps[c]) problem("E", "steps", name[c])
    if (sig in seen) { if (expect[seen[sig]] != expect[c]) problem("E", "contrary", name[seen[sig]], name[c]); else problem("W", "twice", name[seen[sig]], name[c]) } else seen[sig] = c
    count[req[c], expect[c]]++ }
  if (wrong && MODE != "check") exit
  if (MODE == "check") {
    for (r in known) { if (!count[r, "quiet"]) problem("E", "no_quiet", r); if (!count[r, "error"]) problem("E", "no_error", r) }
    for (r in known) limits(text[r])
    for (i = 1; i <= nl; i++) { inside = outside = 0; v = l_value[i]
      for (c = 1; c <= N; c++) for (k = 1; k <= steps[c]; k++) { split(step[c, k], f, "|"); if (f[1] == "packet") for (j = 3; j <= 4; j++) {
        if (l_kind[i] == "upper") { if (expect[c] == "quiet" && f[j] >= 0.9 * v && f[j] <= v * (1 + 1e-6)) inside = 1; if (expect[c] == "error" && f[j] > v * (1 + 1e-6) && f[j] <= 1.1 * v) outside = 1 }
        else { if (expect[c] == "quiet" && f[j] >= v * (1 - 1e-6) && f[j] <= 1.1 * v) inside = 1; if (expect[c] == "error" && f[j] < v * (1 - 1e-6) && f[j] >= 0.9 * v) outside = 1 } } }
      if (packets() && !inside) problem("W", "inside_" l_kind[i], short(v), l_req[i], l_text[i]); if (packets() && !outside) problem("W", "outside_" l_kind[i], short(v), l_req[i], l_text[i]) }
    for (c = 1; c <= N; c++) if (expect[c] == "error" && steps[c]) { d = nearest(c); if (near && d > 1) problem("W", "several", name[c], D) }
    if (packets()) { found = 0; for (c = 1; c <= N; c++) if (expect[c] == "error") for (k = 1; k <= steps[c]; k++) if (step[c, k] ~ /^wait/) found = 1; if (!found) problem("W", "never") }
  }
  if (MODE == "show") for (c = 1; c <= N; c++) { near = 0; D = ""; if (expect[c] == "error") nearest(c)
    print c "\t" expect[c] "\t" req[c] "\t" name[c] "\t" near "\t" (D == "" ? "-" : D) "\t" (why[c] == "" ? "-" : why[c]); if (!near) for (k = 1; k <= steps[c]; k++) print "\t" text_of(c, k) }
  if (MODE == "sv") for (c = 1; c <= N; c++) { printf "    add_case(\"%s\", \"%s\", 1\047b%d);\n", name[c], req[c], (expect[c] == "error")
    for (k = 1; k <= steps[c]; k++) { split(step[c, k], f, "|")
      if (f[1] == "packet") printf "    packet(\"%s\", %s, %s%s);\n", f[2], real(f[3]), real(f[4]), (f[5] ? ", 1\047b1" : "")
      else if (f[1] == "wait") printf "    pause(%s);\n", real(f[2])
      else if (f[1] ~ /^(open|close|reset)$/) printf "    control(STEP_%s);\n", toupper(f[1])
      else printf "    access(STEP_%s, BUS_%s, addr_t\047(%s), data_t\047(%s), RESP_%s);\n", toupper(f[1]), toupper(f[2]), sv_number(f[3]), sv_number(f[4]), (f[5] == "error" ? "ERR" : "OK") } }
}
function packets(   c, k) { if (is_packet == "") { is_packet = 0; for (c = 1; c <= N; c++) for (k = 1; k <= steps[c]; k++) if (step[c, k] ~ /^packet/) is_packet = 1 } return is_packet }
