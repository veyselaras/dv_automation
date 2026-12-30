#!/usr/bin/env bash
# official_run.sh [seed...]: runs the tests in done on the baseline and keeps the evidence in official/<date>_r<revision>/
#   Does not start if there are uncommitted changes or mixed revisions. No AI, no test case changes its place.
. "$(dirname "$0")/common.sh"
[ $# -gt 0 ] && SEEDS="$*"
v=$(svnversion -n . 2>/dev/null)
printf '%s' "$v" | grep -q -x -E '[0-9]+' || die "the working copy is not a baseline: svnversion '%s'. Update to one revision ('svn update -r <N>') and make sure 'svn status' is empty" "$v"
tools/lock.sh --check || die 'a locked file has changed'
set -- tc/done/*.yaml; [ -f "$1" ] || die 'the folder %s is empty' 'tc/done'
o="official/$(date +%Y%m%d_%H%M%S)_r$v"; mkdir -p "$o"
# shellcheck disable=SC2046
write_list $(for y in "$@"; do tc_name "$y"; echo; done)
{ echo "date=$(now)"; echo "person=$(person)"; echo "host=$(hostname)"; echo "operating_system=$(uname -srm)"; echo "svn=$v"
  echo "url=$(svn info . 2>/dev/null | sed -n 's/^URL: //p')"; echo "vsim=$(vsim_version)"; echo "seeds=$SEEDS"; echo "command=$RUN_CMD"; team_env; echo "variables_from_dv_env=${EXTRA# }"; } | tee "$o/environment.txt"
failed=0
for y in "$@"; do
  tc=$(tc_name "$y"); req=$(req_ids "$y" | tr '\n' ' ')
  for seed in $SEEDS; do
    run_seed "$tc" "$seed" "$o/${tc}_$seed.log" "$req" "$(checker_source "$y")" || failed=$((failed + 1))
    csv_add "$o/results.csv" 'date;tc;req;seed;result;uvm_error;uvm_fatal;uvm_warning;checks;reason' "$(now)" "$tc" "$req" "$seed" "$L_RESULT" "$L_ERR" "$L_FATAL" "$L_WARN" "$L_CHECKS" "$L_REASON"
    if [ "$SCREEN_OUT" = 1 ]; then echo "$tc seed=$seed $L_RESULT $L_REASON_UI"; else echo "$tc seed=$seed $L_RESULT $L_REASON"; fi
  done
done
tools/req_log.sh -o "$o/req_log.csv" "$o" > /dev/null      # which log checked which requirement
( cd "$o" && sha256sum ./* > sha256.txt )
say 'Evidence: %s, failed: %s' "$o" "$failed"
tools/lang_check.sh "$o" || die 'the evidence has text that is not in English. Correct the source of these lines and run again before you present it'
[ "$failed" = 0 ]
