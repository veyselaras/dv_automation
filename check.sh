#!/usr/bin/env bash
# check.sh <test file...>: prints forbidden constructs with their line and returns 1 if there are any. Comments are not scanned,
#   except for the language: comments and messages must be in English.
# nightly.sh calls this before simulation; a test with a forbidden construct is not simulated.
. "$(dirname "$0")/tools/common.sh"
[ $# -gt 0 ] || die 'Usage: %s' './check.sh <file...>'

# <name>|<where>|<pattern>    where: code = no comments, strings emptied; all = no comments, with strings
RULES=$(cat <<'EOF'
force/release/deassign/bind|code|(^|[^A-Za-z0-9_$])(force|release|deassign|bind)([^A-Za-z0-9_$]|$)
$deposit|code|\$deposit
uvm_hdl_*|code|uvm_hdl_
UVM_BACKDOOR|code|UVM_BACKDOOR
peek/poke|code|\.(peek|poke)[[:space:]]*\(|(peek|poke)_(reg|mem)
$assertoff and similar|code|\$assert[a-z]*
$finish/$stop/$exit|code|\$(finish|stop|exit)
uvm_report_catcher/server|code|uvm_report_(catcher|server)|(set|reset)_[a-z_]*(severity|quit|id)_count
set_report_*|code|set_report_
factory override|code|set_(type|inst)_override
compiler directive (`define, `include, `ifdef...)|code|`(define|undef|include|ifdef|ifndef|elsif|else|endif)
DPI|all|(import|export)[[:space:]]+"DPI
signal spy|code|(init_signal_(spy|driver)|signal_(force|release)|(enable|disable)_signal_spy)
$system|code|\$system
$root|code|\$root
writes to config/resource_db|code|uvm_(config|resource)_db.*::[[:space:]]*(set|write)
imitates a counter or a summary|all|dv_counter|CHECKS_(REQ|TOTAL)|NOT_MEASURED|UVM Report Summary|UVM_(ERROR|FATAL|WARNING)[[:space:]]*:
bypasses the wrapper (prim_*)|code|(^|[^A-Za-z0-9_])prim_[a-z]+
overrides a UVM phase|code|(run|main|check|report|extract|final|end_of_elaboration)_phase|\.jump[[:space:]]*\(
interferes with a checker|code|\.predict[[:space:]]*\(|on_reset|expected_q|mandatory[[:space:]]*=|base_(packet_subscriber|scoreboard)|packet_watchdog|start_after_reset|\.(activate|deactivate|packet_seen|write)[[:space:]]*\(
EOF
)
for h in $HIERARCHY; do
  RULES="$RULES
hierarchical access (${h}.)|all|(^|[^A-Za-z0-9_.\$])${h}[[:space:]]*(\\[[^]]*\\])?[[:space:]]*\\."
done

found=0
for f in "$@"; do
  [ -f "$f" ] || die '%s does not exist' "$f"
  code=$(mktemp) && all=$(mktemp) || exit 2
  strip_comments "$f" code > "$code"; strip_comments "$f" all > "$all"
  while IFS='|' read -r name where pattern; do
    [ -n "$name" ] || continue
    src=$code; [ "$where" = all ] && src=$all
    while IFS=: read -r line _; do
      say 'FORBIDDEN %s:%s: %s: %s' "$f" "$line" "$name" "$(sed -n "${line}p" "$f" | tr -d '\r' | sed 's/^[[:space:]]*//' | cut -c1-120)"
      found=1
    done < <(grep -a -nE -e "$pattern" "$src")
  done <<< "$RULES"
  rm -f "$code" "$all"
  while IFS= read -r line; do say 'FORBIDDEN %s: Turkish text, line %s' "$f" "$line"; found=1; done < <(as_utf8 "$f" | turkish_lines 1000)
done
[ "$found" = 0 ] && say 'CLEAN: %s' "$*"
exit "$found"
