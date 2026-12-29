# library.awk: compares requirement texts with those in the library. Called by library.sh.
# LIB (file)  : entry, places it was seen, places with an accepted test, text. A place is <project>__<Req ID>, places are separated with
#               spaces, columns with tabs, as in all lists here
# stdin       : requirement, interface, text. ALL requirements of the project: how common a word is depends on all of them
# ONLY        : " REQ-1 REQ-2 " these are compared, empty: all. LIMIT: %, below it a requirement is new
# WORDS       : optional, words of a second language for requirements that are not in English: number, unit, common or key, a tab, the words
# ME          : name of this project. The place of the requirement itself does not count as "seen before"; empty: it does
# Output      : requirement, interface, level, entry, %, places, projects, accepted tests, differences, important words, the text in words
# Levels      : SAME     the same words and values
#               VALUES   the same words, other numbers, units or names with "_"
#               SIMILAR  at least LIMIT % of the words are the same, rare words count more than common ones
#               NEW      everything else; the entry is the closest one
function stem(l) {      # the end of a word does not count: address, addresses. In Turkish the first 5 letters count
  if (l in SAMEWORD) return SAMEWORD[l]
  if (turkish) { if (match(l, /^([a-z]|[\300-\377][\200-\277]*)([a-z]|[\300-\377][\200-\277]*)([a-z]|[\300-\377][\200-\277]*)([a-z]|[\300-\377][\200-\277]*)([a-z]|[\300-\377][\200-\277]*)/)) return substr(l, 1, RLENGTH); return l }
  if (length(l) > 4 && !(l in KEY) && l !~ /(ss|us|is)$/) { sub(/(ing|ed|es|s)$/, "", l); if (length(l) > 4) sub(/e$/, "", l) }
  return l }
function joined(s,   o) { o = ""; while (match(s, /(CRC|RS|AES|SHA)-[0-9]/)) { o = o substr(s, 1, RSTART + RLENGTH - 3); s = substr(s, RSTART + RLENGTH - 1) } return o s }      # CRC-16 is one word
function words(s, R, C, S,   n, t, l, x, last) {      # R: the words, C: their kind (n number, u unit, @ name, w word, o sign), S: what is compared
  n = 0; last = ""; turkish = (s ~ /\304[\237\261\260]|\305[\236\237]|\303[\247\266\274]/); s = joined(s)
  gsub(/\302\261|\+\/-/, "+-", s); gsub(/\302\265|\316\274/, "u", s); gsub(/\342\211\244/, "<=", s); gsub(/\342\211\245/, ">=", s); gsub(/\302\260/, " deg", s); gsub(/\342\200[\220-\225]|\342\210\222/, "-", s); gsub(/\342\211\240/, "!=", s); gsub(/\303\227/, "*", s)
  # Every sign that can carry a meaning is a word of its own: "A & B" is not "A | B", "-5 V" is not "5 V", "(A | B) & C" is not "A | (B & C)"
  while (match(s, /0[xX][0-9A-Fa-f_]+|[0-9]*\047[sS]?[hHbBdDoO][0-9A-Fa-f_xXzZ?]+|-?[0-9]+([.,][0-9]+)*|[A-Za-z_\200-\377][A-Za-z0-9_\200-\377]*|<=|>=|!=|\+-|[<>=%&|^~!*\/#+()]|- /)) {
    t = substr(s, RSTART, RLENGTH); if (t ~ /^-[0-9]/ && RSTART == 1 && n) t = substr(t, 2); s = substr(s, RSTART + RLENGTH)      # "0-7" is no minus
    if (t !~ /[A-Za-z0-9_\200-\377]/ && t != "%") { sub(/ $/, "", t); n++; R[n] = t; C[n] = "o"; S[n] = "o" t; last = "o"; continue }
    if (t ~ /^[0-9]+$/ && match(s, /^[0-9A-F]*[A-F][0-9A-F]*/) && substr(s, RLENGTH + 1, 1) !~ /[A-Za-z0-9_]/) { t = t substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1) }      # a hex byte: 3C
    l = tolower(t)
    if (t ~ /^-?[0-9]/ || t ~ /\047/ || (t ~ /^[A-F0-9]+$/ && t ~ /[0-9]/) || l in NUMBER) x = "n"
    else if ((last == "n" && l in UNIT) || (last == "u" && l ~ /^(cycles?|times?)$/)) x = "u"
    else if (t ~ /_/ || (t ~ /[0-9]/ && !(l in PROTOCOL))) x = "@"
    else x = "w"
    n++; R[n] = l; C[n] = x; S[n] = (x == "w" ? stem(l) : (x == "@" ? "@" : (x == "u" ? "~" : "#"))); last = x }
  return n }
function others(text, own,   z, n, i, p, k, seen) {      # places without the own one -> PROJECTS (how many different ones)
  n = split(text, z, " "); k = PROJECTS = 0; split("", seen); for (i = 1; i <= n; i++) if (z[i] != own) { k++; p = z[i]; sub(/__.*/, "", p); if (!(p in seen)) { seen[p] = 1; PROJECTS++ } }
  return k }
function weight(k) { if (k == "#") return 0.4; if (k == "~") return 0.2; if (k == "@") return 0.6; if (k ~ /^o[()]/) return 0.1; if (k ~ /^o[^a-z]/) return 0.3; return (k in W ? W[k] : 1) }
function list(A, text,   z, n, i) { n = split(text, z, " "); for (i = 1; i <= n; i++) A[z[i]] = 1 }
BEGIN {
  list(NUMBER, "two three four five six seven eight nine ten sixteen")
  list(UNIT, "hz khz mhz ghz ns us ms ps s sec second seconds msec usec nsec bit bits byte bytes word words v mv ma a mw w % baud bps kbps mbps cycle cycles clock clocks deg degrees percent lsb kbit mbit")
  list(PROTOCOL, "i2c axi3 axi4 axi5 rs232 rs422 rs485 crc8 crc16 crc32 mil1553 a429 a664 sha256 sha1 aes128 aes256")
  list(COMMON, "the a an of to in is are be been shall and or when by for with on at as it its that this from which while during")
  # A difference in one of these words often turns the meaning around, it is always shown
  list(KEY, "not no never without except only unless until before after least most minimum maximum min max less more greater lower higher rising falling high low set clear cleared enable enabled disable disabled read write written transmit receive received send sent start stop first last next previous assert asserted deassert active inactive odd even msb lsb open close closed on off increase decrease above below inside outside up down master slave ack nack input output long short longer shorter earlier later transmitter receiver inverted")
  n = split("must=shall will=shall if=when once=when issue=generate create=generate produce=generate provide=generate transmit=send controller=master pulling=driving hiz=high", z, " "); for (i = 1; i <= n; i++) { split(z[i], y, "="); SAMEWORD[y[1]] = y[2] }
  if (ENVIRON["WORDS"] != "") while ((getline l < ENVIRON["WORDS"]) > 0) { split(l, f, "\t"); if (f[1] == "number") list(NUMBER, f[2]); if (f[1] == "unit") list(UNIT, f[2]); if (f[1] == "key") list(KEY, f[2])
    if (f[1] == "common") { list(COMMON, f[2]); turkish = 1; n = split(f[2], z, " "); for (i = 1; i <= n; i++) COMMON[stem(z[i])] = 1 } }
  LIMIT = ENVIRON["LIMIT"] + 0; ONLY = ENVIRON["ONLY"]; FS = OFS = "\t"
  while ((getline l < ENVIRON["LIB"]) > 0) { split(l, f, "\t"); m++; Le[m] = f[1]; Lp[m] = f[2]; La[m] = f[3]; Lg[m] = f[1]; sub(/\/.*/, "", Lg[m])
    split("", h); Ln[m] = words(f[4], r, c, s); for (i = 1; i <= Ln[m]; i++) { LR[m, i] = r[i]; LC[m, i] = c[i]; LS[m, i] = s[i]; h[s[i]]++ } for (x in h) { df[x]++; post[x] = post[x] " " m ":" h[x] } }
}
{ q++; Q[q] = $1; Qg[q] = $2; Qn[q] = words($3, r, c, s); split("", h); T3[q] = ""; for (i = 1; i <= Qn[q]; i++) { QR[q, i] = r[i]; QC[q, i] = c[i]; QS[q, i] = s[i]; h[s[i]]++; T3[q] = T3[q] (i > 1 ? " " : "") r[i] } for (x in h) df[x]++ }
END {
  for (x in df) { W[x] = (m + q + 10) / (m + q + 10 + 10 * df[x]); if (x in COMMON) W[x] *= 0.3 }      # the more texts have a word, the less it says
  for (e = 1; e <= m; e++) { w = 0; for (i = 1; i <= Ln[e]; i++) w += weight(LS[e, i]); LW[e] = w }
  for (j = 1; j <= q; j++) if (ONLY == "" || index(ONLY, " " Q[j] " ")) {
    qw = 0; split("", h); for (i = 1; i <= Qn[j]; i++) { qw += weight(QS[j, i]); h[QS[j, i]]++ }
    split("", acc); for (x in h) if (x in post) { k = split(post[x], z, " "); for (i = 1; i <= k; i++) { split(z[i], y, ":"); acc[y[1]] += weight(x) * (y[2] < h[x] ? y[2] : h[x]) } }
    best = 0; brank = -1; own = (ENVIRON["ME"] == "" ? "" : ENVIRON["ME"] "__" Q[j])
    if (own != "") for (x in acc) if (index(" " Lp[x] " ", " " own " ") && !others(Lp[x], own)) delete acc[x]
    for (round = 1; round <= 4; round++) {      # the 4 that share most words are compared in detail
      e = 0; es = 0; for (x in acc) { v = 2 * acc[x] / (LW[x] + qw); if (v > es + 0.000001 || (v > es - 0.000001 && x + 0 < e + 0)) { es = v; e = x } }
      if (!e) break; delete acc[e]
      if (round > 1 && es < 0.5) break
      detail(e + 0, j, qw); if (LEVEL == "") PERCENT = (es >= 0.99 ? 99 : int(100 * es + 0.5))
      rank = (LEVEL == "SAME" ? 300 : LEVEL == "VALUES" ? 200 : 0) + 100 * es + 20 * ORDER + (Lg[e] == Qg[j] ? 3 : 0) + (others(La[e], own) ? 2 : 0) + others(Lp[e], own) / 1000 - (LEVEL == "VALUES" ? nd * 4 : 0)      # the entry with the fewest other values
      if (rank > brank + 0.000001) { brank = rank; best = e; bl = LEVEL; bp = PERCENT; bd = DIFF; bk = IMPORTANT } }
    if (!best) print Q[j], Qg[j], "NEW", "-", 0, 0, 0, 0, "-", "-", T3[j]
    else print Q[j], Qg[j], (bl != "" ? bl : bp >= LIMIT ? "SIMILAR" : "NEW"), Le[best], bp, others(Lp[best], own), PROJECTS, others(La[best], own), (bd == "" ? "-" : bd), (bk == "" ? "-" : bk), T3[j] }
}
function out(a, b) { if (a != "" || b != "") { nd++; if (nd <= 10) DIFF = DIFF (DIFF == "" ? "" : "; ") (a == "" ? "added \"" b "\"" : b == "" ? "left out \"" a "\"" : a " -> " b) } dela = insb = "" }
function key(x, c) { if (c == "w" && (x in KEY || (x ~ /s$/ && substr(x, 1, length(x) - 1) in KEY)) && index(" " IMPORTANT " ", " " x " ") == 0) IMPORTANT = IMPORTANT (IMPORTANT == "" ? "" : " ") x }
function detail(e, j, qw,   a, b, n, k, v, i, x, y, na, nb, sum, same, value, moved, cd, ci) {      # the longest common sequence of words, then what is left
  na = (Ln[e] > 250 ? 250 : Ln[e]); nb = (Qn[j] > 250 ? 250 : Qn[j])
  for (b = 0; b <= nb; b++) T[0, b] = 0
  for (a = 1; a <= na; a++) { T[a, 0] = 0; x = LS[e, a]; v = weight(x)
    for (b = 1; b <= nb; b++) if (x == QS[j, b]) T[a, b] = T[a - 1, b - 1] + v + (LR[e, a] == QR[j, b] ? 0.001 : 0); else T[a, b] = (T[a - 1, b] >= T[a, b - 1] ? T[a - 1, b] : T[a, b - 1]) }
  a = na; b = nb; k = 0
  while (a > 0 || b > 0) {      # from the end. m: in both, d: only in the library, i: only in the new text
    if (a > 0 && b > 0 && LS[e, a] == QS[j, b] && T[a, b] - T[a - 1, b - 1] >= weight(LS[e, a]) - 0.0001) { OP[++k] = "m"; OA[k] = a--; OB[k] = b-- }
    else if (a > 0 && (b == 0 || T[a - 1, b] >= T[a, b - 1])) { OP[++k] = "d"; OA[k] = a--; OB[k] = 0 } else { OP[++k] = "i"; OB[k] = b--; OA[k] = 0 } }
  DIFF = IMPORTANT = dela = insb = ""; nd = brackets = 0; sum = 0; moved = 0; same = value = (Ln[e] <= 250 && Qn[j] <= 250)
  split("", cd); split("", ci)      # a word that only stands at another place is no difference in words
  for (i = 1; i <= k; i++) { if (OP[i] == "d") cd[LS[e, OA[i]]]++; if (OP[i] == "i") ci[QS[j, OB[i]]]++ }
  for (x in cd) if (x in ci) { v = (cd[x] < ci[x] ? cd[x] : ci[x]); cd[x] = ci[x] = v; moved += v } else cd[x] = 0
  for (x in ci) if (!(x in cd)) ci[x] = 0
  for (i = k; i >= 1; i--) {
    if (OP[i] == "m") { x = LR[e, OA[i]]; y = QR[j, OB[i]]; sum += 2 * weight(LS[e, OA[i]]); out(dela, insb); if (x == y) continue
      same = 0; if (LC[e, OA[i]] == "w") value = 0; n = ""
      if (LC[e, OA[i]] == "n" && i > 1 && OP[i - 1] == "m" && LC[e, OA[i - 1]] == "u") {      # the number with its unit
        if (LR[e, OA[i - 1]] == QR[j, OB[i - 1]]) n = " " LR[e, OA[i - 1]]; else { x = x " " LR[e, OA[i - 1]]; y = y " " QR[j, OB[i - 1]]; i--; sum += 2 * weight("~") } }
      out(x, y n); continue }
    same = 0
    if (OP[i] == "d") { x = LS[e, OA[i]]; if (cd[x] > 0) { cd[x]--; continue } x = LR[e, OA[i]]; if (x ~ /^[()]$/) { value = 0; brackets = 1; continue } dela = dela (dela == "" ? "" : " ") x; if (LC[e, OA[i]] ~ /[wo]/) value = 0; key(x, LC[e, OA[i]]) }
    else { x = QS[j, OB[i]]; if (ci[x] > 0) { ci[x]--; continue } x = QR[j, OB[i]]; if (x ~ /^[()]$/) { value = 0; brackets = 1; continue } insb = insb (insb == "" ? "" : " ") x; if (QC[j, OB[i]] ~ /[wo]/) value = 0; key(x, QC[j, OB[i]]) } }
  out(dela, insb); if (moved) { value = 0; DIFF = DIFF (DIFF == "" ? "" : "; ") "other word order" }
  if (DIFF == "" && brackets) DIFF = "other brackets"      # only worth a word if nothing else is different
  LEVEL = (same ? "SAME" : value ? "VALUES" : ""); ORDER = sum / (LW[e] + qw); if (LEVEL != "") PERCENT = 100 }
