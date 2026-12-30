# triage.awk: groups failing runs by their first error. Called by triage.sh, needs no labels in the messages: UVM prints the file and
# the full name of the component on every line, whatever the ID is (many testbenches use get_full_name() as ID).
#
# Same group = same file (without the line number, it moves when the code changes), same component (index of an array left out), same text
# without its values. Values are numbers, times and data; an address, a register or a channel is no value but a place, see below.
#
# Input, for each run: a line "\001<test> <run> <requirements> <log> <reason>" (tabs), then the lines of the log around the first error
# Environment: PATTERN (format of the requirement IDs), DECISIONS (earlier decisions, one row each), ME (name of this project)
# Output, one line per group, sorted: group, tests, number of runs, requirements, component, file, message of the example, test and log of
# the example, places in the message, earlier decision, normalized text without and with the places
function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
function base(p) { sub(/.*[\/\\]/, "", p); return p }
function component(c) {      # agent[0] and agent[2] are the same component, the number of a sequence says nothing
  gsub(/\[[0-9]+\]/, "[*]", c); if ((i = index(c, "@@"))) { x = substr(c, i); gsub(/[0-9]+/, "#", x); c = substr(c, 1, i - 1) x } return c }

# Takes a text apart into words, numbers and the rest. T: token, K: w word, n number, x number with unknown bits, r requirement, p rest
function tokens(s, T, K,   n, t, u) {
  n = 0; split("", T); split("", K)
  while (s != "") {
    if (PATTERN != "" && match(s, "^(" PATTERN ")") && RLENGTH > 0) { t = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); T[++n] = t; K[n] = "r"; if (!(t in REQ)) { REQ[t] = 1; reqs = reqs " " t } }
    else if (match(s, /^([0-9]*\047[sS]?[hHdDbBoO][ ]*[0-9A-Fa-fxXzZ_?]+|0[xX][0-9A-Fa-fxXzZ_?]+)/)) {
      t = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); u = t; sub(/^([0-9]*\047[sS]?[hHdDbBoO][ ]*|0[xX])/, "", u); T[++n] = tolower(u); K[n] = (u ~ /[xXzZ?]/ ? "x" : "n") }
    else if (match(s, /^[0-9][0-9_]*(\.[0-9]+)?([eE][-+]?[0-9]+)?/) || (s ~ /^[-+][0-9]/ && (n == 0 || (K[n] == "p" && index(" \t=:([,", T[n]))) && match(s, /^[-+][0-9][0-9_]*(\.[0-9]+)?([eE][-+]?[0-9]+)?/))) {      # "-12" after a space is a negative number
      t = substr(s, 1, RLENGTH); u = substr(s, RLENGTH + 1)
      if (match(u, /^ ?([munpf]s|s|[kKMG]?Hz|m?V|m?A|%)/) && substr(u, RLENGTH + 1, 1) !~ /[A-Za-z0-9_]/) s = substr(u, RLENGTH + 1)      # "999 ns" and "1.0 us"
      else if (match(s, /^[0-9A-Za-z_]+/) && RLENGTH > length(t)) { t = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); if (t !~ /^[0-9A-Fa-f_]+$/) { T[++n] = t; K[n] = "w"; continue } }
      else s = u
      T[++n] = tolower(t); K[n] = "n" }
    else if (match(s, /^[A-Za-z_$][A-Za-z0-9_$]*/)) { t = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); T[++n] = t; K[n] = "w" }
    else { T[++n] = substr(s, 1, 1); K[n] = "p"; s = substr(s, 2) }
  }
  return n
}
function separator(t) { return t ~ /^[ \t,;|_-]$/ }
function near(T, K, n, i, d,   j) { for (j = i + d; j >= 1 && j <= n && K[j] == "p" && separator(T[j]); j += d) continue; return (j < 1 || j > n ? 0 : (K[j] == "n" || index("[](){}=:", T[j]) || (d < 0 && tolower(T[j]) in VALUE))) }
function hex_words(T, K, n,   i, again) {      # "a5 ff be 3": data printed without 0x. Words like "be" and "a" only count as data next to a number or where a value is expected
  for (again = 1; again <= 2; again++) for (i = 1; i <= n; i++) if (K[i] == "w" && T[i] ~ /^[0-9A-Fa-f]+$/ && length(T[i]) <= 16)
    if (T[i] ~ /[0-9]/ || (length(T[i]) > 1 && !(tolower(T[i]) in WORD)) || near(T, K, n, i, -1) || near(T, K, n, i, 1)) K[i] = "n"
}
function norm(T, K, n, keep,   i, j, s, last, w) {      # keep: with the places (address, register, channel...)
  s = last = ""
  for (i = 1; i <= n; i++) {
    if (K[i] == "p" && T[i] ~ /[ \t]/) { if (s !~ / $/ && s != "") s = s " "; continue }
    if (K[i] == "w") {
      w = T[i]; last = tolower(w); sub(/_?[0-9]+$/, "", last)
      if (keep || !(last in PLACE)) { if (!(last in PLACE)) sub(/_[0-9]+$/, "_#", w) } else sub(/_?[0-9]+$/, "#", w)      # seq_17: a number that was given out
      s = s w; continue }
    if (K[i] == "r") { s = s "<req>"; last = ""; continue }
    if (K[i] == "x") { s = s "X"; last = ""; continue }
    if (K[i] == "n") {
      if (last in PLACE) { if (keep) { w = T[i]; sub(/^0+/, "", w); s = s (w == "" ? "0" : w); PLACES = PLACES (PLACES == "" ? "" : " ") last "=" T[i] } else s = s "#"; last = ""; continue }
      sub(/ $/, "", s); if (s !~ /#$/) s = s "#"; last = ""      # a list of numbers is one, its length can differ
      while (i < n && ((K[i + 1] == "p" && separator(T[i + 1])) || K[i + 1] == "n")) { for (j = i + 1; j <= n && K[j] == "p" && separator(T[j]); j++) continue; if (j <= n && K[j] == "n") i = j; else break }
      continue }
    s = s T[i]; if (T[i] !~ /[=:(\[ @]/) last = ""
  }
  return trim(s)
}
function error_line(s) { return s ~ /^UVM_(ERROR|FATAL)([^A-Za-z0-9_]|$)/ && s !~ /^UVM_(ERROR|FATAL)[ \t]*:[ \t]*[0-9]+[ \t]*$/ || s ~ /^\*\* (Error|Fatal)/ || s ~ /^(\[[0-9]+\] )?%Error/ }

function finish_run(   i, s, n, t, id, d, j, ctx, k, field, at) {
  if (!have) return
  file = comp = label = ""; time = -1; text = ""; reqs = ""; split("", REQ)
  for (i = 1; i <= nl && !error_line(L[i]); i++) if (match(L[i], /\[MISCMP\] Miscompare for [^:]+/)) { field = substr(L[i], RSTART + 24, RLENGTH - 24); at = L[i] }
  if (i > nl) { text = reason; file = "-" }
  else if (L[i] ~ /^UVM_/) {
    s = L[i]; sub(/^UVM_(ERROR|FATAL)(\(UVM_[A-Z]+\))?[ \t]*/, "", s)
    if (match(s, /^[^ \t]+\([0-9]+\)[ \t]+/)) { file = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); sub(/\([0-9]+\)[ \t]+$/, "", file); file = base(file) }
    if (match(s, /^@[ \t]*[0-9.]+[ \t]*[munpf]?s?[ \t]*:[ \t]*/)) {
      t = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); gsub(/[^0-9.]/, "", t); time = t + 0
      match(s, /^[^ \t]+/); comp = substr(s, 1, RLENGTH); s = trim(substr(s, RLENGTH + 1))
      if (substr(s, 1, 1) == "[") { d = 0; for (j = 1; j <= length(s); j++) { t = substr(s, j, 1); if (t == "[") d++; if (t == "]" && !--d) break } id = substr(s, 2, j - 2); s = trim(substr(s, j + 1)) }
    } else if (match(s, /uvm_test_top[A-Za-z0-9_.@]*(\[[0-9]+\][A-Za-z0-9_.@]*)*/)) comp = substr(s, RSTART, RLENGTH)      # another report server: at least the component is there
    text = s
    # The message can start on the next line, or its first line is only a title
    for (j = i + 1; j <= nl && j <= i + 4 && L[j] !~ /^(UVM_|\*\* |%Error|---)/ && split(text, k, /[ \t]+/) < 4; j++) text = trim(text " " trim(L[j]))
    if (field != "" && text !~ /[0-9]/) text = text " (" field ")"      # "compare failed" says less than the field that UVM named before it
    while (comp != "" && (j = index(text, comp))) text = trim(substr(text, 1, j - 1) substr(text, j + length(comp)))
    if (id != "" && id != comp && id !~ /[.]/) label = id
    sub(/^[:,. -]+/, "", text)
  } else {      # message of the simulator, also an assertion: "** Error: ..." and in the next line "Time: ... Scope: ... File: ... Line: ..."
    s = L[i]; if (match(s, /^\[[0-9]+\] /)) { time = substr(s, 2, RLENGTH - 3) + 0; s = substr(s, RLENGTH + 1) }
    sub(/^(\*\* (Error|Fatal)[^:]*|%Error[^:]*):[ \t]*/, "", s)
    if (match(s, /^[^ :()]+(\([0-9]+\)|:[0-9]+(:[0-9]+)?):[ \t]*/)) { file = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); sub(/[:(].*/, "", file); file = base(file) }
    if (match(s, /Assertion failed in [^ :]+:?[ \t]*/)) { t = substr(s, RSTART + 20, RLENGTH - 20); comp = trim(t); sub(/:$/, "", comp); s = trim(substr(s, 1, RSTART - 1) "Assertion failed " substr(s, RSTART + RLENGTH)) }
    text = s
    for (j = i + 1; j <= nl && j <= i + 2; j++) {
      if (match(L[j], /Scope: [^ ]+/)) comp = substr(L[j], RSTART + 7, RLENGTH - 7)
      if (match(L[j], /File: [^ ]+/)) file = base(substr(L[j], RSTART + 6, RLENGTH - 6))
      if (match(L[j], /Time: [0-9.]+/)) time = substr(L[j], RSTART + 6, RLENGTH - 6) + 0
      if (L[j] ~ /Scope:|File:|Time:/) break }
  }
  if (file == "") file = "-"
  if (comp == "") comp = "-"
  if (file == test ".svh" || file == test ".sv") file = "<test>"      # every generated test has its own file
  gsub(/"/, "\047", text)      # the lists are CSV files
  while (test != "" && (j = index(text, test))) text = substr(text, 1, j - 1) "<test>" substr(text, j + length(test))
  n = tokens(text, T, K); hex_words(T, K, n)
  R++; PLACES = ""; exact[R] = norm(T, K, n, 1); places[R] = PLACES; general[R] = norm(T, K, n, 0)
  where[R] = file "\t" component(comp) "\t" label; r_file[R] = file; r_comp[R] = component(comp); r_text[R] = text; r_time[R] = time; r_test[R] = test; r_run[R] = run; r_req[R] = trim(req reqs); r_log[R] = log_file
}
BEGIN {
  FS = "\t"; PATTERN = ENVIRON["PATTERN"]
  n = split("addr address adr offset reg register irq ch chan channel port lane slave master", a, " "); for (i = 1; i <= n; i++) PLACE[a[i]] = 1
  n = split("a be bad bed bee add ad dad fed fee feed dead deaf deed face faced fade faded added decade cafe cab", a, " "); for (i = 1; i <= n; i++) WORD[a[i]] = 1
  n = split("expected actual exp act got want received observed read wrote", a, " "); for (i = 1; i <= n; i++) VALUE[a[i]] = 1
  while ((getline l < ENVIRON["DECISIONS"]) > 0) if (split(l, a, "\t") >= 9) { D++; for (i = 1; i <= 10; i++) { sub(/^ /, "", a[i]); dec[D, i] = a[i] } }
}
/^\001/ { finish_run(); have = 1; nl = 0; test = substr($1, 2); run = $2; req = $3; log_file = $4; reason = $5; next }
{ sub(/\r$/, ""); sub(/^#[ \t]?/, ""); sub(/^[ \t]+/, ""); L[++nl] = $0 }
END {
  finish_run()
  # How many tests have the same text, and is the place a fixed one (a register) or one that changes from seed to seed (a random address)
  for (r = 1; r <= R; r++) { g = where[r] "\t" general[r]; e = g "\t" exact[r]
    if (!((g, r_test[r]) in st)) { st[g, r_test[r]] = 1; tests_of[g]++ } if (!((g, exact[r]) in se)) { se[g, exact[r]] = 1; texts_of[g]++ }
    if ((g, r_test[r]) in first && first[g, r_test[r]] != exact[r]) varies[g] = 1; first[g, r_test[r]] = exact[r] }
  for (r = 1; r <= R; r++) { g = where[r] "\t" general[r]; split_it = (!(g in varies) && (texts_of[g] <= 3 || tests_of[g] >= 2 * texts_of[g])); k = g "\t" (split_it ? exact[r] : "")
    if (!(k in no)) { no[k] = ++G; key[G] = k; one[G] = split_it; best[G] = r } g = no[k]; group[r] = g; runs[g]++
    if (r_time[r] >= 0 && (r_time[best[g]] < 0 || r_time[r] < r_time[best[g]])) best[g] = r      # the shortest way to the error
    if (!((g, r_test[r]) in s1)) { s1[g, r_test[r]] = 1; nt[g]++; list[g] = list[g] (list[g] == "" ? "" : " ") r_test[r] }
    n = split(r_req[r], a, " "); for (i = 1; i <= n; i++) if (!((g, a[i]) in s2)) { s2[g, a[i]] = 1; rq[g] = rq[g] (rq[g] == "" ? "" : " ") a[i] }
    if (!one[g] && places[r] != "" && !((g, places[r]) in s3) && ++np[g] <= 6) { s3[g, places[r]] = 1; pl[g] = pl[g] (pl[g] == "" ? "" : ", ") places[r] } }
  for (m = 1; m <= G; m++) { b = 0; for (g = 1; g <= G; g++) if (!(g in out) && (!b || nt[g] > nt[b] || (nt[g] == nt[b] && runs[g] > runs[b]))) b = g
    out[b] = 1; r = best[b]; found = 0; was = ""
    # Decisions: date, class, note, person, file, component, text without places, text with places, project, all places
    for (d = 1; d <= D; d++) if (dec[d, 5] == r_file[r] && dec[d, 7] == general[r]) {
      same = (dec[d, 9] == ENVIRON["ME"] && dec[d, 6] == r_comp[r]); q = (same ? (dec[d, 8] == exact[r] || dec[d, 10] == "all" ? 3 : 2) : 1)
      if (q >= found) { found = q; was = dec[d, 1] "\036" dec[d, 2] "\036" dec[d, 3] "\036" dec[d, 9] } }
    printf "G%d\t%s\t%d\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", m, list[b], runs[b], (rq[b] == "" ? "-" : rq[b]), r_comp[r], r_file[r], (r_text[r] == "" ? "-" : r_text[r]), r_test[r] " " r_run[r], r_log[r], (pl[b] == "" ? "-" : pl[b]),
      (found ? found "\036" was : "-"), (general[r] == "" ? "-" : general[r]), (exact[r] == "" ? "-" : exact[r]), (one[b] ? "one" : "all") }
}
