# req_log.awk: which requirement was checked in which log. Called by req_log.sh.
# Input: for each log a line "\001<path>", then its lines that matter as "<line number>:<text>" (grep -n)
# Output, one line for each requirement and checker of a log: requirement, log, test, seed, checker, checks, failed, result of the log, line of the
# first check, line of the first error that names the requirement, in the test case (yes, no, -), counted by (counter: the lines CHECKS_REQ at the end of the log, messages: the messages that name the requirement)
# and for each log of a test a line "\002<path>", tab, "PASS" or "FAIL", tab, number of requirements in it. The test of a checker (ct_*) says nothing
# about the design and is left out
# Environment: PATTERN (format of the requirement IDs), KNOWN (file with the requirement IDs of the project, one per line; empty: all are accepted)
BEGIN { PATTERN = ENVIRON["PATTERN"]; OFS = "\t"; if (ENVIRON["KNOWN"] != "") while ((getline s < ENVIRON["KNOWN"]) > 0) { known[s] = 1; has_known = 1 } }
function last_number(s) { sub(/[ \t]+$/, "", s); sub(/.*[^0-9]/, "", s); return s + 0 }
function clear() { split("", first); split("", total); split("", bad); split("", order); split("", listed); split("", errors); split("", infos); split("", at); split("", wrong_at); split("", from); split("", named); split("", counted); split("", sum); nk = nn = 0; test = seed = "-"; e = f = -1; summary = tool = 0; result = ""; has_list = 0 }
function key(r, c, n) { k = r "\t" c; if (!(k in first)) { first[k] = n; order[++nk] = k } return k }
function finish(   i, k, p, r, c, n, state) {
  if (log_ == "" || test ~ /^ct_/ || (test == "-" && !summary && !nk)) return
  state = (result != "" ? result : (summary && e == 0 && f == 0 && !tool ? "PASS" : "FAIL"))
  for (i = 1; i <= nk; i++) {
    k = order[i]; split(k, p, "\t"); r = p[1]; if (!(r in counted)) { counted[r] = 1; n++ } sum[r] += bad[k]
    if (!(k in total)) total[k] = "1 or more"      # no totals in the log: it did not get to its end, or nobody calls report()
    print r, log_, test, seed, p[2], total[k], bad[k] + 0, state, first[k], (bad[k] && (r in wrong_at) ? wrong_at[r] : "-"), (has_list ? ((r in listed) ? "yes" : "no") : "-"), "counter"
  }
  for (i = 1; i <= nn; i++) {      # named in messages only, or more errors than the counters know of
    r = named[i]; c = errors[r] + infos[r]; if (r in counted) { c = errors[r] - sum[r]; if (c <= 0) continue } else n++
    print r, log_, test, seed, from[r], c, (r in counted ? c : errors[r] + 0), state, at[r], (r in wrong_at ? wrong_at[r] : "-"), (has_list ? ((r in listed) ? "yes" : "no") : "-"), "messages"
  }
  print "\002" log_, state, n + 0
}
function component(s) { if (match(s, /@[ \t]*[0-9.]+[ \t]*[munpf]?s?[ \t]*:[ \t]*[^ \t]+/)) { s = substr(s, RSTART, RLENGTH); sub(/.*[ \t:]/, "", s); return s } return "-" }
/^\001/ { finish(); clear(); log_ = substr($0, 2); next }
{ sub(/\r$/, ""); i = index($0, ":"); n = substr($0, 1, i - 1) + 0; s = substr($0, i + 1) }
s ~ /^## / {      # written by run_seed
  if (s ~ /^## Test case *: /) { test = s; sub(/^[^:]*: */, "", test) }
  else if (s ~ /^## Seed *: /) { seed = s; sub(/^[^:]*: */, "", seed) }
  else if (s ~ /^## Result *: /) { result = s; sub(/^[^:]*: */, "", result); sub(/ .*/, "", result) }
  else if (s ~ /^## Requirements *: /) { x = s; sub(/^[^:]*: */, "", x); m = split(x, a, " "); for (i = 1; i <= m; i++) { listed[a[i]] = 1; has_list = 1 } }
  next }
{ sub(/^#[ \t]*/, "", s) }
(i = index(s, "[DV_COUNT] FIRST_CHECK ")) { if (split(substr(s, i + 23), a, " ") >= 2) key(a[1], a[2], n); next }
(i = index(s, "[DV_COUNT] CHECKS_REQ ")) {
  x = substr(s, i + 22); if (split(x, a, " ") < 2) next
  i = index(a[2], "="); if (!i) next
  k = key(a[1], substr(a[2], 1, i - 1), n); total[k] = substr(a[2], i + 1) + 0; bad[k] = (match(x, /FAILED=[0-9]+/) ? substr(x, RSTART + 7, RLENGTH - 7) + 0 : 0); next }
index(s, "[DV_COUNT]") { next }
s ~ /--- UVM Report Summary ---/ { summary = 1; next }
s ~ /^UVM_ERROR[ \t]*:[ \t]*[0-9]+[ \t]*$/ { e = last_number(s); next }
s ~ /^UVM_FATAL[ \t]*:[ \t]*[0-9]+[ \t]*$/ { f = last_number(s); next }
s ~ /\[RNTST\] Running test / { if (test == "-") { test = s; sub(/.*Running test /, "", test); sub(/[^A-Za-z0-9_].*/, "", test) } next }
s ~ /^\*\* (Error|Fatal)/ || s ~ /^(\[[0-9]+\] )?%Error/ { tool++; next }
s ~ /^Errors: [0-9]+/ { x = s; sub(/^Errors: /, "", x); if (x + 0 > 0) tool++; next }
s ~ /[Ss][Vv]_?[Ss][Ee][Ee][Dd]/ { if (seed == "-" && match(s, /[Ss][Vv]_?[Ss][Ee][Ee][Dd][ \t=:]+[0-9]+/)) { seed = substr(s, RSTART, RLENGTH); sub(/.*[^0-9]/, "", seed) } }
s ~ /^UVM_(INFO|ERROR|FATAL|WARNING)/ && match(s, PATTERN) {
  x = s; split("", seen)
  while (match(x, PATTERN)) { r = substr(x, RSTART, RLENGTH); x = substr(x, RSTART + RLENGTH); if ((r in seen) || (has_known && !(r in known))) continue; seen[r] = 1
    if (!(r in at)) { at[r] = n; from[r] = component(s); named[++nn] = r }
    if (s ~ /^UVM_(ERROR|FATAL)/) { if (!errors[r]++) wrong_at[r] = n } else if (s ~ /^UVM_INFO/) infos[r]++ } }
END { finish() }
