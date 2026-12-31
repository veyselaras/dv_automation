#!/usr/bin/env bash
# compile.sh: compiles and prints only the error lines (so that the log does not fill the context of the model). No arguments.
# Exit code: 0 compiled, 1 not compiled, 3 infrastructure problem (license)
. "$(dirname "$0")/tools/common.sh"
[ $# -eq 0 ] || die 'compile.sh takes no arguments'
mkdir -p log
log=log/last_compile.log
pattern='^#?[[:space:]]*\*\* (Error|Fatal)|^%Error|: error:|^make(\[[0-9]+\])?: \*\*\*'

# Files that generated tests write must be in English. Told here, so that the model can correct its own file.
for t in $(sed -n 's/^`include "\(generated\/.*\)".*/tests\/\1/p' "$LIST" 2>/dev/null); do
  [ -f "$t" ] || continue
  text=$(as_utf8 "$t" | turkish_lines 10)
  [ -z "$text" ] || { say 'LANGUAGE ERROR in %s: write comments, names and messages in English' "$t"; printf '%s\n' "$text" | sed 's/^/  line /'; exit 1; }
done

start=$(date +%s)
vm_run "$COMPILE_TIMEOUT" "$COMPILE_CMD" > "$log" 2>&1; rc=$?
secs=$(( $(date +%s) - start ))

if grep -a -q -E "$LICENSE_PATTERN" "$log" || { [ "$rc" != 0 ] && grep -a -q -E "$LICENSE_QUEUE" "$log"; }; then
  say 'INFRASTRUCTURE: no license. This is not a code error, do not change the test.'; result=infra; code=3
elif [ "$rc" = 0 ] && ! grep -a -q -E "$pattern" "$log"; then
  say 'COMPILE OK (%s s)' "$secs"; result=compiled; code=0
else
  say 'COMPILE FAILED (first 25 error lines, all of them in %s)' "$log"
  [ "$rc" = 124 ] && say 'The compile did not end within %s seconds' "$COMPILE_TIMEOUT"
  if grep -a -q -E "$pattern" "$log"; then grep -a -E "$pattern" "$log" | tr -d '\r' | cut -c1-300 | head -25; else tail -15 "$log"; fi
  result=not_compiled; code=1
fi
if [ -s log/.active_tc ]; then
  read -r tc stamp < log/.active_tc
  csv_add log/compile.csv 'date;tc;stamp;result;seconds' "$(now)" "$tc" "$stamp" "$result" "$secs"
fi
exit "$code"
