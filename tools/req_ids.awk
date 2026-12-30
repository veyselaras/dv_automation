# req_ids.awk: the messages of a SystemVerilog file and the checks they belong to. Called by req_ids.sh.
# MODE=list    a line for each message: place (line, or 42/2 for the second message in line 42), kind, how a passed check can be counted, condition,
#              text, requirement IDs in the message or in a comment next to it
# MODE=show    the same with the IDs of the list instead of the last field
# MODE=apply   the file, with the macros of tb/dv_common/req_macros.svh in the messages that have an ID in the list
# Environment: IDS: file with lines "<place><tab><requirement IDs>", PATTERN: format of the requirement IDs
#
# Text is only replaced in the messages themselves, and `req_passed is only added where the condition of an error did not hold: a new else
# branch, or in front of the statement that is already there. The code of the checker itself stays as it is.
BEGIN {
  MODE = ENVIRON["MODE"]; PATTERN = ENVIRON["PATTERN"]
  if (ENVIRON["IDS"] != "") while ((getline s < ENVIRON["IDS"]) > 0) { i = index(s, "\t"); ID[substr(s, 1, i - 1)] = substr(s, i + 1) }
  k = split("error fatal info warning", W, " "); for (i = 1; i <= k; i++) { KIND["`uvm_" W[i]] = W[i]; KIND["uvm_report_" W[i]] = W[i] }
  k = split("for foreach while repeat", W, " "); for (i = 1; i <= k; i++) LOOP[W[i]] = 1
  k = split("begin end fork join fork join_any fork join_none case endcase casex endcase casez endcase randcase endcase function endfunction task endtask class endclass", W, " ")
  for (i = 1; i < k; i += 2) { OPENS[W[i]] = 1; CLOSES[W[i + 1]] = (W[i] ~ /case/ ? "case" : W[i]) }
}

# ---------------------------------------------------------------- Tokens ----
function token(t, column) { T[++n] = t; L[n] = NR; C[n] = column }
{ line[NR] = $0; s = $0; col = 1
  while (s != "") {
    k = 0
    if (comment) { if ((k = index(s, "*/"))) { comment = 0; k++ } else k = length(s) }
    else if (string) { if (match(s, /^([^"\\]|\\.)*"/)) { k = RLENGTH; string = 0 } else k = length(s) }
    else if (match(s, /^[ \t\r]+/)) k = RLENGTH
    else if (substr(s, 1, 2) == "//") k = length(s)
    else if (substr(s, 1, 2) == "/*") { comment = 1; k = 2 }
    else if (match(s, /^"([^"\\]|\\.)*"/)) { k = RLENGTH; token(substr(s, 1, k), col) }
    else if (substr(s, 1, 1) == "\"") { k = length(s); string = 1; token(s, col) }
    else if (match(s, /^`?[A-Za-z_$][A-Za-z0-9_$]*/) || match(s, /^[0-9][0-9A-Za-z_.]*/)) { k = RLENGTH; token(substr(s, 1, k), col) }
    else { k = 1; token(substr(s, 1, 1), col) }
    s = substr(s, k + 1); col += k
  } }

# ------------------------------------------------------------- Structure ----
function last_col(i) { return C[i] + length(T[i]) - 1 }
function source_text(i, j,   s, k, x) {      # the source from token i to token j in one line
  if (i > j) return ""
  if (L[i] == L[j]) s = substr(line[L[i]], C[i], last_col(j) - C[i] + 1)
  else { s = substr(line[L[i]], C[i]); for (k = L[i] + 1; k < L[j]; k++) { x = line[k]; sub(/\/\/.*/, "", x); s = s " " x } s = s " " substr(line[L[j]], 1, last_col(j)) }
  gsub(/[ \t\r]+/, " ", s); return s
}
function pairs(   i, k, t, np, nb) {      # P: partner of a bracket or of a block, E: the opener of the block around a token
  np = nb = 0
  for (i = 1; i <= n; i++) {
    t = T[i]
    if (t in CLOSES) { while (nb && kind_of(B[nb]) != CLOSES[t]) nb--; if (nb) { P[B[nb]] = i; P[i] = B[nb]; nb-- } }
    E[i] = (nb ? B[nb] : 0); for (k = nb; k && T[B[k]] != "class" && !method(B[k]); k--) continue
    CLASS[i] = (k > 0)
    if ((t in OPENS) && !(t == "fork" && (T[i - 1] == "wait" || T[i - 1] == "disable")) && !(t == "class" && T[i - 1] == "typedef")) B[++nb] = i
    else if (t == "(" || t == "[" || t == "{") R[++np] = i
    else if ((t == ")" || t == "]" || t == "}") && np) { P[R[np]] = i; P[i] = R[np]; np-- }
  }
}
function method(i) { if (T[i] !~ /^(function|task)$/) return 0; for (; i <= n && T[i] !~ /^[(;]$/; i++) if (T[i] == ":" && T[i + 1] == ":") return 1; return 0 }      # function void my_sub::write(...)
function kind_of(i) { return (T[i] ~ /case/ ? "case" : T[i]) }
function statement_end(i,   j) {      # last token of the statement that starts at token i, 0: not clear
  if (i < 1 || i > n) return 0
  if (T[i] ~ /^[A-Za-z_]/ && T[i + 1] == ":" && T[i + 2] == "begin") i += 2
  if (T[i] == "unique" || T[i] == "unique0" || T[i] == "priority") i++
  if (T[i] == "begin" || T[i] == "fork" || T[i] ~ /^(rand)?case[xz]?$/) { j = P[i]; if (j && T[j + 1] == ":") j += 2; return j + 0 }
  if (T[i] == "if") { j = statement_end(P[i + 1] + 1); return (j && T[j + 1] == "else" ? statement_end(j + 2) : j) }
  if (T[i] in LOOP) return statement_end(P[i + 1] + 1)
  if (T[i] == "forever") return statement_end(i + 1)
  if (T[i] ~ /^`/) { if (T[i + 1] != "(" || !P[i + 1]) return 0; j = P[i + 1]; return (T[j + 1] == ";" ? j + 1 : j) }
  if (T[i] ~ /^(@|#|do|assert|assume|cover|end|else)$/) return 0
  for (j = i; j <= n && T[j] != ";"; j++) { if (T[j] ~ /^[(\[]$/ || T[j] == "{") { if (!P[j]) return 0; j = P[j] } if (T[j] ~ /^(end|begin|else|endfunction|endtask)$/) return 0 }
  return (j <= n ? j : 0)
}
function owners(   i, j, k) {      # O[else]: the if or assert it belongs to. S[else]: first token of the branch in front of it
  for (i = 1; i <= n; i++) {
    if (T[i] == "if" && T[i + 1] == "(" && P[i + 1]) k = P[i + 1]
    else if (T[i] == "assert") { for (j = i + 1; j < i + 4 && T[j] != "("; j++) continue; if (T[j] != "(" || !P[j]) continue; k = P[j]; if (T[k + 1] == "else") { O[k + 1] = i; S[k + 1] = 0; continue } }
    else continue
    if ((j = statement_end(k + 1)) && T[j + 1] == "else") { O[j + 1] = i; S[j + 1] = k + 1 }
  }
}
function directive(i, j) { for (; i <= j; i++) if (T[i] ~ /^`(ifdef|ifndef|else|elsif|endif|define)$/) return 1; return 0 }

# Where does the code go on when the check did not fail? i, j: first and last token of the message or of the statement around it
# HOW: else (a new branch after token AT), wrap (the statement AT..TO), assert (after token AT), none. COND: the condition. FROM: where the check begins
function passed_branch(i, j,   p, q, k) {
  HOW = "none"; COND = ""; AT = TO = 0; FROM = i
  for (;;) {
    p = i - 1; q = (T[p] == ")" ? P[p] - 1 : 0)
    if (q > 0 && T[q] == "if") {
      COND = source_text(q + 2, p - 1); FROM = q
      if (T[j + 1] == "else") { AT = j + 2; TO = statement_end(AT); if (TO) HOW = "wrap" } else { HOW = "else"; AT = j }
      if (HOW != "none" && directive(q, TO ? TO : j + 1)) HOW = "none"
      if (HOW == "else" || T[AT] == "if") { while (T[q - 1] == "else" && T[O[q - 1]] == "if") q = O[q - 1]; if (T[q - 1] ~ /^(unique0?|priority)$/) HOW = "none" }      # a new else would silence its own check
      return }
    if (T[p] == "else" && (p in O)) {
      FROM = O[p]; k = O[p]; while (T[k] != "(") k++; COND = "not (" source_text(k + 1, P[k] - 1) ")"
      if (S[p]) { HOW = "wrap"; AT = S[p]; TO = p - 1 } else { HOW = "assert"; AT = p - 1 }
      if (directive(FROM, j)) HOW = "none"
      return }
    if (q > 0 && ((T[q] in LOOP) || T[q] == "@")) { i = q; continue }
    if ((q > 0 && T[q] !~ /^`/) || T[p] ~ /^(else|forever|do|:)$/) return      # a branch of a case, or a statement this script does not know
    if (!E[i] || T[E[i]] != "begin" || !P[E[i]]) return
    i = E[i]; j = P[i]; if (T[j + 1] == ":") j += 2
    if (T[i - 1] == ":" && T[i - 2] ~ /^[A-Za-z_]/ && T[i - 3] ~ /^([;]|begin|end|else|[)])$/) i -= 2      # name : begin
  }
}
function find_ids(s,   x, r) { r = ""; while (match(s, PATTERN)) { x = substr(s, RSTART, RLENGTH); if (!index(" " r " ", " " x " ")) r = r (r == "" ? "" : " ") x; s = substr(s, RSTART + RLENGTH) } return r }
function neighbourhood(i, j,   l, s) {      # the lines from token i to token j and the comment above them
  while (T[i - 1] == ")" && (T[P[i - 1] - 1] in LOOP)) i = P[i - 1] - 1
  s = ""; for (l = L[i]; l <= L[j]; l++) s = s " " line[l]
  for (l = L[i] - 1; l > 0 && line[l] ~ /^[ \t]*(\/\/|\/\*|\*)/; l--) s = line[l] " " s
  return s
}
function join(a, b,   x, i, m) { m = split(b, x, " "); for (i = 1; i <= m; i++) if (!index(" " a " ", " " x[i] " ")) a = a (a == "" ? "" : " ") x[i]; return a }

# ---------------------------------------------------------------- Changes ----
# Insert at (line, column) instead of len characters. rank: 1 after a token, 2 in front of a token, 3 the token itself; the inner statement (larger from) first
function change(l, c, rank, from, len, text) { nc++; XL[nc] = l; XC[nc] = c; XR[nc] = rank; XF[nc] = from; XD[nc] = len; XT[nc] = text; HERE[l] = HERE[l] " " nc }
function before(a, b) { if (XC[a] != XC[b]) return XC[a] < XC[b]; if (XR[a] != XR[b]) return XR[a] < XR[b]; return XF[a] > XF[b] }
function changed(l,   a, m, i, j, x, out, pos) {
  m = split(HERE[l], a, " ")
  for (i = 2; i <= m; i++) for (j = i; j > 1 && before(a[j], a[j - 1]); j--) { x = a[j]; a[j] = a[j - 1]; a[j - 1] = x }
  out = ""; pos = 1; for (i = 1; i <= m; i++) { x = a[i]; out = out substr(line[l], pos, XC[x] - pos) XT[x]; pos = XC[x] + XD[x] }
  return out substr(line[l], pos)
}

END {
  pairs(); owners(); m = 0
  # The messages. MA: its first token, MZ: the closing bracket, ME: last token of the statement
  for (i = 1; i <= n; i++) {
    if (!(T[i] in KIND) || T[i + 1] != "(" || !P[i + 1] || T[i - 1] ~ /^(\.|void|function|task)$/) continue
    m++; MA[m] = i; MZ[m] = P[i + 1]; ME[m] = (T[i] !~ /^`/ && T[MZ[m] + 1] == ";" ? MZ[m] + 1 : MZ[m]); PLACE[m] = L[i] (++count[L[i]] > 1 ? "/" count[L[i]] : "")
    na = 1; X[m, 1] = i + 2; for (j = i + 2; j < MZ[m]; j++) { if (T[j] == "(" || T[j] == "[" || T[j] == "{") j = P[j]; else if (T[j] == ",") { Y[m, na] = j - 1; X[m, ++na] = j + 1 } }
    Y[m, na] = MZ[m] - 1; NA[m] = na
    WHAT[m] = KIND[T[i]]; if (!CLASS[i] || na < 2) WHAT[m] = "outside"
  }
  for (k = 1; k <= m; k++) {
    passed_branch(MA[k], ME[k]); HOWS[k] = HOW; ATS[k] = AT; TOS[k] = TO; FROMS[k] = FROM; CONDS[k] = COND
    if (WHAT[k] != "error" && WHAT[k] != "fatal") HOWS[k] = "-"
  }
  if (MODE == "list" || MODE == "show") {
    for (k = 1; k <= m; k++) {
      if (WHAT[k] == "outside") continue
      found = (MODE == "list" ? find_ids(neighbourhood(FROMS[k], MZ[k])) : ID[PLACE[k]])
      if (MODE == "show" && HOWS[k] != "-" && found != "" && counted_by_info(k)) HOWS[k] = "info"
      cond = CONDS[k]; text = source_text(X[k, 2], Y[k, 2]); gsub(/\t/, " ", cond)
      printf "%s\t%s\t%s\t%s\t%s\t%s\n", PLACE[k], WHAT[k], HOWS[k], (cond == "" ? "-" : cond), (text == "" ? "-" : text), (found == "" ? "-" : found)
    }
    exit
  }
  for (k = 1; k <= m; k++) {
    ids = ID[PLACE[k]]; if (WHAT[k] == "outside" || ids == "") continue
    i = MA[k]; change(L[i], C[i], 3, i, length(T[i]), "`req_" WHAT[k]); change(L[i + 1], C[i + 1], 3, i, 1, "(\"" ids "\", ")
    if (T[i] !~ /^`/) {      # uvm_report_error(id, text, verbosity, file, line); as a macro
      want = (WHAT[k] == "info" ? 3 : 2)
      if (NA[k] > want) for (l = L[Y[k, want]]; l <= L[MZ[k]]; l++) {
        from = (l == L[Y[k, want]] ? last_col(Y[k, want]) + 1 : 1); to = (l == L[MZ[k]] ? C[MZ[k]] - 1 : length(line[l])); if (to >= from) change(l, from, 3, i, to - from + 1, "") }
      if (NA[k] < want) change(L[MZ[k]], C[MZ[k]], 2, i, 0, ", UVM_MEDIUM")
      if (ME[k] > MZ[k]) change(L[ME[k]], C[ME[k]], 3, i, 1, "")
    }
    if (HOWS[k] == "-" || HOWS[k] == "none" || counted_by_info(k)) continue
    key = HOWS[k] " " ATS[k]; if (!(key in G)) { order[++ng] = key; GF[key] = FROMS[k]; GT[key] = TOS[k] } G[key] = join(G[key], ids)
  }
  for (g = 1; g <= ng; g++) {
    key = order[g]; split(key, W, " "); at = W[2] + 0; pass = "`req_passed(\"" G[key] "\")"
    if (W[1] == "else") change(L[at], last_col(at) + 1, 1, GF[key], 0, " else " pass)
    else if (W[1] == "assert") change(L[at], last_col(at) + 1, 1, GF[key], 0, " " pass)
    else { change(L[at], C[at], 2, at, 0, "begin " pass " "); change(L[GT[key]], last_col(GT[key]) + 1, 1, at - 0.5, 0, " end") }
  }
  for (l = 1; l <= NR; l++) {
    if (nc && n && l == L[1] && !have_include()) print "`include \"req_macros.svh\"" (line[l] ~ /\r$/ ? "\r" : "")
    print (l in HERE ? changed(l) : line[l])
  }
}
function have_include(   i) { for (i = 1; i < n; i++) if (T[i] == "`include" && index(T[i + 1], "req_macros.svh")) return 1; return 0 }
function counted_by_info(k,   j, x, i, y) {      # the branch of the passed check has a message that names one of its requirements
  if (HOWS[k] != "wrap") return 0
  for (j = 1; j <= m; j++) if (WHAT[j] == "info" && MA[j] >= ATS[k] && MA[j] <= TOS[k] && ID[PLACE[j]] != "") {
    y = split(ID[PLACE[k]], x, " "); for (i = 1; i <= y; i++) if (index(" " ID[PLACE[j]] " ", " " x[i] " ")) return 1 }
  return 0
}
