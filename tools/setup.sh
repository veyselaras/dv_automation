#!/usr/bin/env bash
# setup.sh <project folder>   from the package: installs it into the project, or updates it there, then goes on as below. Without a folder it asks
#                             which project is meant
# setup.sh                    inside the project: asks for what the automation has to know, one question after the other, and writes
#                             opencode.json and settings.sh. 1 model server, 2 folders of the design and the testbench,
#                             3 commands for compile and simulation, 4 a trial. It looks for the answers itself: most of the time Enter is
#                             enough. It can be run again at any time: what was answered before is offered again
# setup.sh --paths <folder>.. the Makefile needs paths this terminal does not have, for example those of the VIPs: looks for them below these folders
#                             and writes them into paths.mk
# setup.sh --apply            takes over what /find-settings has found (code_drafts/settings.txt), one value after the other after your yes
FROM=$PWD; case "${1:-}" in -*|'') P='' ;; *) P=$(cd "$1" 2>/dev/null && pwd) || { echo "ERROR: $1 does not exist" >&2; exit 1; } ;; esac
. "$(dirname "$0")/common.sh"
by_person

title() { printf '\n\n----- '; say "$@"; }
text() { if [ "$SCREEN_OUT" = 1 ]; then local_text "$1"; else printf '%s' "$1"; fi; }
line() {  # [text that stands in the line already]: reads a line into $A
  IFS= read -r -e -p '> ' ${1:+-i "$1"} A || { printf '\n'; die 'stopped, nothing more was changed'; }
  A=$(printf '%s' "$A" | sed 's/^[ \t]*//; s/[ \t\r]*$//')
}
ask() {  # <default> <question>: the answer is in $A. Enter takes the default
  local d=$1; shift; printf '\n'; say "$@"; [ -z "$d" ] || printf '  [%s]\n' "$d"; line; A=${A:-$d}
}
ask_command() {  # <default> <question>: on a terminal the default stands in the line and can be changed there
  local d=$1; shift
  while :; do
    if [ -t 0 ]; then printf '\n'; say "$@"; line "$d"; A=${A:-$d}; else ask "$d" "$@"; fi
    case "$A" in *"'"*) say 'A command cannot have a single quote in it, take double quotes instead' ;; *) return ;; esac
  done
}
yes_no() {  # <question>: Enter is yes
  ask '' "$@"; case " $(local_text 'n no') " in *" $(printf '%s' "${A:-yes}" | tr 'A-Z' 'a-z') "*) return 1 ;; esac; return 0
}
set_value() {  # <name> <value> [guess]: a line of settings.sh, its comment stays. Without guess the mark [VERIFY] goes
  N="$1" V="$2" G="${3:-}" Q="'" awk '{ h = ENVIRON["N"] "=" ENVIRON["Q"] }
    !done && index($0, h) == 1 { r = substr($0, length(h) + 1); r = substr(r, index(r, ENVIRON["Q"])); if (ENVIRON["G"] == "") sub(/\[VERIFY\] /, "", r); $0 = h ENVIRON["V"] r; done = 1 } { print }
    END { if (!done) print h ENVIRON["V"] ENVIRON["Q"] }' settings.sh > "$tmp/s" && cat "$tmp/s" > settings.sh
  export "$1=$2"
}
cut_command() {  # <command of settings.sh>: splits it into $go (the cd in front), $fix (variables that lead into this copy, see step 3) and $rest
  rest=$1; go=''; fix=''; case "$rest" in 'cd '*' && '*) go="${rest%%&& *}&& "; rest=${rest#*&& } ;; esac
  while case "$rest" in [A-Za-z_]*=/*' '*) case "${rest%%=*}" in *[!A-Za-z_0-9]*) false ;; *) case "${rest#*=}" in "$here"/*|"$here "*) true ;; *) false ;; esac ;; esac ;; *) false ;; esac; do fix="$fix${rest%% *} "; rest=${rest#* }; done
}
is_set() { ! grep -q "^$1=.*\[VERIFY\]" settings.sh; }      # <name>: has a person answered this already
HDL=(-name '*.sv' -o -name '*.svh' -o -name '*.v' -o -name '*.vh' -o -name '*.vhd' -o -name '*.vhdl' -o -name '*.sva')

projects() {  # top folders of the projects that have the automation: the one we stand in first. If there is none, the folder we stand in
  { d=$FROM; while [ "$d" != / ]; do printf '%s\n' "$d"; d=$(dirname "$d"); done
    find "$HOME" -maxdepth 6 \( -name '.?*' -o -name node_modules -o -name work \) -prune -o -path '*/tools/install.sh' -print 2>/dev/null | sed 's|/tools/install.sh$||' | sort
  } | while IFS= read -r d; do [ -f "$d/nightly.sh" ] && [ -f "$d/tools/install.sh" ] && [ ! -d "$d/selftest" ] && printf '%s\n' "$d"; done | awk '!seen[$0]++' | grep . && return
  [ "$FROM" = "$HOME" ] || [ -d "$FROM/selftest" ] || [ -z "$(find "$FROM" -maxdepth 8 -type f \( "${HDL[@]}" \) -print -quit 2>/dev/null)" ] || printf '%s\n' "$FROM"
}
if [ -d selftest ] && { [ -z "$P" ] || [ "$P" = "$ROOT" ]; }; then      # this is the package and no project was named
  list=$(projects)
  if [ -n "$list" ]; then say 'Projects on this machine:'; printf '%s\n' "$list" | awk '{ printf "  %d  %s\n", NR, $0 }'
    ask 1 'Which one? Type its number, or the path of another project: its top folder, with the design and the tests in it'
    case "$A" in *[!0-9]*) ;; *) A=$(printf '%s\n' "$list" | sed -n "${A}p") ;; esac
  else ask '' 'Path of your project: its top folder, with the design and the tests in it'; fi
  case "$A" in '~'/*) A=$HOME/${A#??} ;; esac
  P=$(cd "$FROM" && cd "${A:-/nothing}" 2>/dev/null && pwd) || die '%s does not exist' "${A:--}"
  [ ! -d "$P/selftest" ] || die '%s is this package and not your project' "$P"
fi
if [ -n "$P" ] && [ "$P" != "$ROOT" ]; then
  if [ ! -f "$P/tools/common.sh" ]; then      # a folder inside a project that has it already?
    d=$P; while [ "$d" != / ]; do d=$(dirname "$d"); if [ -f "$d/tools/common.sh" ] && [ ! -d "$d/selftest" ]; then if yes_no 'The automation is already installed in %s. Go on there? [Enter: yes, n: no]' "$d"; then P=$d; fi; break; fi; done
  fi
  [ -n "$(find "$P" -type f \( "${HDL[@]}" \) -print -quit)" ] || die 'there is no Verilog, SystemVerilog or VHDL file below %s. This has to be the top folder of the project, with the design and the tests in it' "$P"
  if [ -f "$P/settings.sh" ] && ! bash -n "$P/settings.sh" 2>/dev/null; then mv "$P/settings.sh" "$P/settings.sh.broken"
    say 'settings.sh of the project could not be read, a quote is missing in it. It is settings.sh.broken now, a new one comes in its place'; fi
  SETUP=1 bash tools/install.sh "$P" < /dev/null || exit 1
  cd "$P" && bash tools/setup.sh; exit      # no exec: the variables of the terminal are read from this process
fi
tmp=$(mktemp -d) || exit 1; trap 'rm -rf "${tmp:?}"' EXIT; here=$(pwd -P)

# ------------------------------------------------- paths of the machine ----
flow_files() {  # the files make reads for the compile, and the lists of files (-f) its commands name. stdin: dry_make
  local d; d=$(printf '%s' "$COMPILE_CMD" | sed -n 's/^cd \([^ ]*\) && .*/\1/p'); d=${d:-.}
  { printf '%s\n' "$d"/[Mm]akefile "$d"/GNUmakefile; tee "$tmp/says" | sed -n -E 's/^([^: ]+):[0-9]+: .*/\1/p' | sed "s|^\([^/]\)|$d/\1|"
    tr ' \t"=' '\n\n\n\n' < "$tmp/says" | grep -E '\.f$' | sed "s|^\([^/]\)|$d/\1|"; } | sort -u | while IFS= read -r f; do [ -f "$f" ] && printf '%s\n' "$f"; done
}
behind() {  # <variable>: what stands behind it in these files (stdin), the longest first: /compile/uart.mk
  tr '\n' '\0' | xargs -0 cat 2>/dev/null | N="$1" awk 'BEGIN { n = ENVIRON["N"]; form[1] = "$(" n ")"; form[2] = "${" n "}"; form[3] = "$" n }
    { for (k = 1; k <= 3; k++) { t = $0; while ((i = index(t, form[k]))) { t = substr(t, i + length(form[k])); if (match(t, /^\/[A-Za-z0-9_.\/+-]+/)) { x = substr(t, 1, RLENGTH); sub(/\/+$/, "", x); if (!(x in seen)) { seen[x] = 1; print length(x) "\t" x } } } } }' | sort -rn | cut -f2-
}
elsewhere() {  # stdin: "<name>=<value>": prints those that lead to another copy of this project, "<name>\t<value>\t<the same place in this copy>"
  local v x t a f d
  [ -s "$tmp/samples" ] || for d in $RTL_DIRS $TB_DIRS; do find -H "$d" -type f \( "${HDL[@]}" \) -print -quit 2>/dev/null; done | grep -v '^tb/dv_common' > "$tmp/samples"
  grep -E '^[A-Za-z_][A-Za-z_0-9]*=/' | grep -v -E '^(OLD)?PWD=' | while IFS='=' read -r v x; do
    case " $keep" in *" $v="*) continue ;; esac; t=$(readlink -f "$x" 2>/dev/null); [ -n "$t" ] && [ -e "$t" ] || continue; case "$t/" in "$here"/*) continue ;; esac
    a=$t; while [ "$a" != / ]; do      # the top folder of the other copy is $x itself or above it
      while IFS= read -r f; do if [ -f "$a/$f" ] && [ -e "$here${t#"$a"}" ]; then printf '%s\t%s\t%s\n' "$v" "$x" "$here${t#"$a"}"; break 2; fi; done < "$tmp/samples"
      a=$(dirname "$a")
    done
  done | sort -u
}
ready_file() {  # looks for a file that already sets the missing variables, for example the include.mk of another project. After a yes a copy of it is used
  local names n c f=paths.mk; names=$(nobody_sets < "$tmp/says" | paste -sd'|' -); [ -n "$names" ] || return
  grep -E '\.(mk|mak|make|inc)$|/[Mm]akefile[^/]*$' "$tmp/index" | grep -v -E "^$here/paths" | grep -v -x -F -f "$tmp/flow" | tr '\n' '\0' |
    xargs -0 grep -HoE "^[[:space:]]*(export[[:space:]]+|override[[:space:]]+)*($names)[[:space:]]*[:?+]?=" /dev/null 2>/dev/null | sed -E 's/^([^:]*):[[:space:]]*(export[[:space:]]+|override[[:space:]]+)*([A-Za-z_0-9]+).*/\1\t\3/' |
    sort -u | cut -f1 | uniq -c | sort -k1,1nr | head -9 | sed -E 's/^ *([0-9]+) (.*)/\1\t\2/' > "$tmp/ready"
  [ -s "$tmp/ready" ] || return
  n=$(printf '%s' "$names" | tr '|' '\n' | grep -c .); printf '\n'; say 'These files set variables that are missing (%s in all):' "$n"; W=$(text 'variables') awk -F'\t' '{ printf "  %d  %s   (%s %s)\n", NR, $2, $1, ENVIRON["W"] }' "$tmp/ready"
  ask 1 'Which one belongs to this project? Type its number, or 0 for none of them. A copy of it is used'; case "$A" in 0|*[!0-9]*) return ;; esac
  c=$(sed -n "${A}p" "$tmp/ready" | cut -f2); [ -n "$c" ] || return
  if grep -q -E 'MAKEFILE_LIST|^[[:space:]]*-?include[[:space:]]+[^/$]' "$c"; then f=$c; else f=$here/paths_$(basename "$c" | tr -c 'A-Za-z0-9._\n-' '_'); cp "$c" "$f"; fi      # it looks for other files next to it: used where it is
  printf 'include %s\n' "$f" >> paths.mk; printf '  include %s\n' "$f"
}
into_this_copy() {  # values in paths.mk and the files it includes that lead to another copy of the project
  local f; f=$(sed -n 's/^include //p' paths.mk)
  { echo "include $here/paths.mk"; cat paths.mk $f 2>/dev/null | sed -n -E 's/^[[:space:]]*((export|override)[[:space:]]+)*([A-Za-z_][A-Za-z_0-9]*)[[:space:]]*[:?+]?=.*/\3/p' | sort -u | sed 's/.*/$(info DV:&=$(&))/'; echo 'dv_nothing:;@:'; } > "$tmp/values.mk"
  cut_command "$COMPILE_CMD"; keep=''; vm_run 60 "${go}MAKEFILES= make -s -f $tmp/values.mk dv_nothing" 2>/dev/null | sed -n 's/^DV://p' | elsewhere > "$tmp/other"
  [ -s "$tmp/other" ] || return; printf '\n'; say 'Variables that lead to another copy of the project:'; awk -F'\t' '{ printf "  %s  %s\n", $1, $2 }' "$tmp/other"
  if yes_no 'As they are, that copy would be compiled and not this one. Shall they lead to this one? [Enter: yes, n: no]'; then awk -F'\t' '{ printf "export %s = %s\n", $1, $3 }' "$tmp/other" >> paths.mk; fi
}
find_paths() {  # <folder>...: writes the paths that are needed and that nobody sets into paths.mk, as far as they are found in this project or below the folders
  local name s c n again=1 tried=' '; missing=''
  say 'Looking for the missing paths...'; find "$here" "$@" -name '.?*' -prune -o -print 2>/dev/null > "$tmp/index"
  if [ ! -f paths.mk ]; then
    { echo '# Paths of this machine: make reads this file before the Makefile. Written by tools/setup.sh --paths, can be changed by hand. Do not commit it'
      team_env; printf '%s\n' "${E[@]}" | sed -n 's/^MAKEFILES=//p' | tr ' ' '\n' | grep . | sed 's/^/include /'; } > paths.mk
  fi
  for c in COMPILE_CMD RUN_CMD; do cut_command "${!c}"; case " $fix" in *' MAKEFILES='*) ;; *) set_value "$c" "$go${fix}MAKEFILES=$here/paths.mk $rest" mark ;; esac; done
  dry_make | flow_files > "$tmp/flow"; ready_file
  while [ "$again" = 1 ]; do again=0
    dry_make | flow_files > "$tmp/flow"
    { nobody_sets < "$tmp/says"; grep -E '\.f$' "$tmp/flow" | tr '\n' '\0' | xargs -0 cat 2>/dev/null | grep -oE '[$][({]?[A-Za-z_][A-Za-z_0-9]*' | tr -d '${(' | while IFS= read -r name; do
        team_env; printf '%s\n' "${E[@]}" | grep -q "^$name=" || grep -q "^export $name " paths.mk || printf '%s\n' "$name"; done; } | awk '!seen[$0]++' > "$tmp/names"
    while IFS= read -r name <&4; do case "$tried" in *" $name "*) continue ;; esac
      behind "$name" < "$tmp/flow" > "$tmp/behind"; [ -s "$tmp/behind" ] || continue      # no path behind it: an option and not a folder
      tried="$tried$name "; : > "$tmp/places"
      while IFS= read -r s; do S="$s" awk 'BEGIN { s = ENVIRON["S"]; l = length(s) } length($0) > l && substr($0, length($0) - l + 1) == s { print substr($0, 1, length($0) - l) }' "$tmp/index" > "$tmp/places"; [ ! -s "$tmp/places" ] || break; done < "$tmp/behind"
      # the places with the most of what stands behind it. In front: this project if the variable is one of the project (PRJ_WS_DIR) and not of a VIP,
      # the one that has the name of the variable, the newest version
      while IFS= read -r c; do n=0; while IFS= read -r s; do [ ! -e "$c$s" ] || n=$((n + 1)); done < "$tmp/behind"; printf '%s\t%s\n' "$n" "$c"; done < "$tmp/places" |
        N="$name" H="$here" awk -F'\t' 'BEGIN { n = tolower(ENVIRON["N"]); own = (n ~ /prj|proj|(^|_)ws(_|$)|work|trunk|repo|sandbox|design|rtl/ && n !~ /vip|uvc/); m = n; sub(/_(path|home|dir|root|base|loc|location)$/, "", m) }
          { b = tolower($2); sub(/.*\//, "", b); in_it = (index(ENVIRON["H"] "/", $2 "/") == 1 || index($2 "/", ENVIRON["H"] "/") == 1); print $1 "\t" (in_it == own) "\t" (b == n || b == m) "\t" (own && in_it) "\t" $2 }' |
        sort -t"$(printf '\t')" -k1,1nr -k2,2nr -k3,3nr -k5,5Vr | awk -F'\t' 'NR == 1 { max = $1; own = $4 } $1 == max && $4 == own { print $5 }' > "$tmp/best"
      n=$(wc -l < "$tmp/best"); c=$(head -1 "$tmp/best")
      if [ "$n" -gt 1 ]; then printf '\n'; say '%s: several places fit. What the Makefile expects in it:' "$name"; head -5 "$tmp/behind" | sed 's/^/     /'
        say 'The places:'; head -20 "$tmp/best" | awk '{ printf "  %d  %s\n", NR, $0 }'
        while :; do ask 1 'Which one? Type its number, another path, or 0 if none of them is right'
          case "$A" in 0) c='' ;; *[!0-9]*) c=$A; case "$c" in '~'/*) c=$HOME/${c#??} ;; esac; c=${c%/}; [ -e "$c$(head -1 "$tmp/behind")" ] || { say '%s does not exist' "$c$(head -1 "$tmp/behind")"; continue; } ;; *) c=$(sed -n "${A}p" "$tmp/best"); [ -n "$c" ] || continue ;; esac; break; done
      fi
      if [ -n "$c" ]; then printf 'export %s = %s\n' "$name" "$c" >> paths.mk; printf '  %s = %s\n' "$name" "$c"; again=1; else missing="$missing$name $(head -1 "$tmp/behind")
"; fi
    done 4< "$tmp/names"
  done
  into_this_copy
  [ -z "$missing" ] || { say 'Not found there (not every one of them has to be needed):'; printf '%s' "$missing" | awk '{ printf "  %s  ...%s\n", $1, $2 }'; }
}
if [ "${1:-}" = --paths ]; then shift
  [ $# -gt 0 ] || die 'Usage: %s' 'tools/setup.sh --paths <folder with the VIPs>'
  for d in "$@"; do [ -d "$FROM/$d" ] || [ -d "$d" ] || die '%s does not exist' "$d"; done
  cd "$FROM" && set -- $(for d in "$@"; do (cd "$d" && pwd); done) && cd "$ROOT" || exit 1
  find_paths "$@"; exec ./nightly.sh --dry-run
fi

if [ "${1:-}" = --apply ]; then
  f=code_drafts/settings.txt; [ -s "$f" ] || die 'there is no %s yet. In OpenCode: %s' "$f" '/find-settings'
  n=0
  while IFS= read -r l <&3; do
    name=${l%%=*}; case " COMPILE_CMD RUN_CMD SIM_LOG WAVE_FILE RTL_DIRS TB_DIRS HIERARCHY REQ_PATTERN OLD_TESTS VIP_DIRS VIP_ONLY GUARD_EXCLUDE " in *" $name "*) ;; *) continue ;; esac
    value=$(printf '%s' "$l" | sed -n "s/^[A-Z_]*='\([^']*\)'.*/\1/p"); why=$(printf '%s' "$l" | sed -n "s/^[A-Z_]*='[^']*'[ \t]*#* *//p")
    case "$name" in COMPILE_CMD|RUN_CMD) here=$(pwd -P); cut_command "$COMPILE_CMD"; x=$fix; cut_command "$value"; case "$value" in 'cd '*' && '*) value="${value%%&& *}&& $x$rest" ;; *) value=$x$rest ;; esac ;; esac      # the variables stay
    [ -n "$value" ] && [ "$value" != "${!name}" ] || continue
    printf '\n%s\n' "$name"; say '  now: %s' "${!name:--}"; say '  new: %s' "$value"; [ -z "$why" ] || printf '  (%s)\n' "$why"
    if yes_no 'Take it over? [Enter: yes, n: no]'; then set_value "$name" "$value"; n=$((n + 1)); fi
  done 3< <(tr -d '\r' < "$f")
  say '%s value(s) taken over' "$n"; tools/install.sh --permissions; say 'Next: %s' './nightly.sh --dry-run'; exit 0
fi
json_text() { printf '%s' "$1" | sed 's/[\\"]/\\&/g'; }

# ---------------------------------------------------------------- 1 model ----
PLACEHOLDER='MODEL-SERVER\|MODEL-NAME-ON-THE-SERVER'
servers() {  # the model servers in the configurations of OpenCode on this machine: address, model, key, context, output, file
  { printf '%s\n' opencode.json "${OPENCODE_CONFIG:-}" "$HOME"/.config/opencode/{opencode.json,opencode.jsonc,config.json} "$HOME"/.opencode/{opencode.json,opencode.jsonc} /etc/opencode/{opencode.json,opencode.jsonc}
    printf '%s\n' .opencode/{opencode.json,opencode.jsonc} opencode.jsonc; d=$ROOT; while [ "$d" != / ]; do d=$(dirname "$d"); printf '%s\n' "$d"/{opencode.json,opencode.jsonc,.opencode/opencode.json,.opencode/opencode.jsonc}; done
  } | while IFS= read -r f; do
    [ -f "$f" ] && ! grep -q "$PLACEHOLDER" "$f" || continue
    json_flat "$f" | F="$f" awk -F'\t' '
      $1 == "model" { std = $2 }
      $1 ~ /^providers?\./ { x = $1; sub(/^providers?\./, "", x); p = x; sub(/\..*/, "", p); x = substr(x, length(p) + 2)
        if (x ~ /^(settings|options)\.baseURL$/) { if (!(p in url)) order[++n] = p; url[p] = $2 }
        else if (x ~ /^(settings|options)\.apiKey$/) key[p] = $2
        else if (x ~ /^models\./) { m = substr(x, 8); a = ""
          if (match(m, /\.(modelID|id|name|family|status|package|reasoning|attachment|temperature|tool_call|tools|release_date|experimental|limit|capabilities|cost|options|settings|request|headers|variants|modalities)(\..*)?$/)) { a = substr(m, RSTART + 1); m = substr(m, 1, RSTART - 1) }
          if (!((p, m) in seen)) { seen[p, m] = 1; list[p, ++k[p]] = m; id[p, m] = m }
          if (a == "modelID" || (a == "id" && id[p, m] == m)) id[p, m] = $2; if (a == "limit.context") ctx[p, m] = $2; if (a == "limit.output") out[p, m] = $2 } }
      END { for (i = 1; i <= n; i++) { p = order[i]; if (!k[p]) { m = std; if (sub("^" p "/", "", m)) { list[p, ++k[p]] = m; id[p, m] = m } }
          for (j = 1; j <= k[p]; j++) { m = list[p, j]; first = (std == p "/" m ? 0 : 1); print first "\t" url[p] "\t" id[p, m] "\t" (key[p] == "" ? "none" : key[p]) "\t" ctx[p, m] + 0 "\t" out[p, m] + 0 "\t" ENVIRON["F"] } } }'
  done | sort -s -k1,1n | cut -f2- | awk -F'\t' '!seen[$1, $2]++'
}
offered() {  # <address> <key>: the models the server has
  local h=(); [ "$2" = none ] || h=(-H "Authorization: Bearer $2")
  curl -s -m 10 ${h[@]+"${h[@]}"} "$1/models" > "$tmp/models" 2>/dev/null && json_flat "$tmp/models" | awk -F'\t' '$1 ~ /^data\.[0-9]+\.id$/ { print $2 }'
}
reason() { if [ "$SCREEN_OUT" = 1 ]; then printf '%s' "${L_REASON_UI:-$L_REASON}"; else printf '%s' "$L_REASON"; fi; }
choose_server() {  # sets url, model, key, context, output
  local n i; url=''; servers > "$tmp/servers"; n=$(wc -l < "$tmp/servers"); context=0; output=0
  if [ "$n" -gt 0 ]; then
    say 'The model servers in the settings of OpenCode on this machine:'
    awk -F'\t' -v h="$HOME" '{ f = $6; if (index(f, h "/") == 1) f = "~" substr(f, length(h) + 1); printf "  %d  %s   %s   (%s)\n", NR, $2, $1, f }' "$tmp/servers"
    ask 1 'Which one? Type its number, or 0 to type another one'; i=$A
    case "$i" in *[!0-9]*|0) ;; *) [ "$i" -le "$n" ] && IFS=$'\t' read -r url model key context output _ < <(sed -n "${i}p" "$tmp/servers") ;; esac
  fi
  [ -z "$url" ] || return 0
  while :; do ask '' 'Address of the model server, e.g. http://10.1.2.3:8000/v1'; url=${A%/}; [ -n "$url" ] && break; done
  case "$url" in *://*) ;; *) url="http://$url" ;; esac; case "${url#*://}" in */*) ;; *) url="$url/v1" ;; esac
  ask none 'Key of the server (apiKey). Enter if it has none'; key=$A
  offered "$url" "$key" > "$tmp/ids"; n=$(wc -l < "$tmp/ids")
  if [ "$n" -gt 0 ]; then
    say 'The server answers. Its models:'; awk '{ printf "  %d  %s\n", NR, $0 }' "$tmp/ids"
    ask 1 'Which one? Type its number'; model=$(sed -n "$(printf '%s' "$A" | tr -cd '0-9')p" "$tmp/ids" | head -1); model=${model:-$(head -1 "$tmp/ids")}
  else while :; do ask '' 'Name of the model on the server (modelID)'; model=$A; [ -n "$model" ] && break; done; fi
}
write_model() {  # opencode.json from the example
  local j; j=$(cat opencode.example.json)
  j=${j/'http://MODEL-SERVER:8000/v1'/"$(json_text "$url")"}; j=${j/MODEL-NAME-ON-THE-SERVER/"$(json_text "$model")"}; j=${j/'{env:DEEPSEEK_KEY}'/"$(json_text "$key")"}
  [ "${context:-0}" -lt 1000 ] || j=${j/65536/"$context"}; [ "${output:-0}" -lt 1000 ] || j=${j/8192/"$output"}
  if [ -f opencode.json ]; then f=log/archive/opencode.json.$(date +%Y%m%d_%H%M%S); cp opencode.json "$f"; say 'The old opencode.json is kept: %s' "$f"; fi
  printf '%s\n' "$j" > opencode.json
}
title '1/4 Model server'
mkdir -p log/archive; v=$(oc_version)
[ -n "$v" ] || say "WARNING: 'opencode --version' gives no answer in this terminal"
[ -z "$v" ] || [ "${v%%.*}" -ge 2 ] || die 'opencode %s found. The permission files are in V2 format and V1 ignores them. Install V2 first' "$v"
now_set=''; [ ! -f opencode.json ] || grep -q "$PLACEHOLDER" opencode.json ||
  now_set=$(json_flat opencode.json | awk -F'\t' '$1 ~ /baseURL$/ { u = $2 } $1 ~ /modelID$/ { m = $2 } END { if (u != "" && m != "") print m "   " u }')
if [ -n "$now_set" ] && ! model_closed; then case "$L_REASON" in *'is not a private one'*) ;; *) say 'opencode.json has to be written again: %s' "$(reason)"; now_set='' ;; esac; fi
if [ -n "$now_set" ] && yes_no 'opencode.json is filled in: %s. Keep it? [Enter: yes, n: no]' "$now_set"; then :; else choose_server; write_model; fi
while :; do
  if ! model_closed; then
    case "$L_REASON" in *'is not a private one'*)
      host=$(json_flat opencode.json | awk -F'\t' '$1 ~ /baseURL$/ { print $2; exit }' | sed 's|.*://||; s|[/:].*||')
      if yes_no 'The address %s does not look like one of an internal network. Is this server inside your company? [Enter: yes, n: no]' "$host"; then set_value MODEL_HOST "$host"; continue; fi ;;
    esac
  fi
  [ -n "$v" ] || break
  say 'Asking the model for one word...'
  if oc_ready analyst; then say 'The model answers'; break; fi
  say 'It does not work: %s' "$(reason)"
  yes_no 'Enter other values? [Enter: yes, n: go on without the model]' || break
  choose_server; write_model
done

# -------------------------------------------------------------- 2 folders ----
title '2/4 Folders of the design and the testbench'
SKIP=(-type d '(' -name '.?*' -o -name node_modules -o -name work ')' -prune -o)
OURS='^(log|reviews|official|code_drafts|checker_tests|req|vp|vip_text|prompt|docs|tools|tr|tc|tb/dv_common|tests/(examples|generated|rejected))(/|$)|^tests/generated_'
names() { sed -e 's|^\./||' -e 's|/$||' | grep -v -x -F . | grep -v -E "$OURS"; }
# A folder that is a link to a place outside the project belongs to it, too. At most 2000 files of each are looked at, it could be an installation of a tool
find . "${SKIP[@]}" -type l -xtype d -print | names | while IFS= read -r l; do t=$(readlink -f "$l"); case "$t/" in "$here"/*) ;; *) case "$here/" in "$t"/*) ;; *) printf '%s\n' "$l" ;; esac ;; esac; done > "$tmp/links"
{ find . "${SKIP[@]}" -type d -print; while IFS= read -r l; do find -H "$l" "${SKIP[@]}" -type d -print 2>/dev/null | head -2000; done < "$tmp/links"; } | names > "$tmp/dirs"
{ find . "${SKIP[@]}" -xtype f \( "${HDL[@]}" \) -print; while IFS= read -r l; do find -H "$l" "${SKIP[@]}" -xtype f \( "${HDL[@]}" \) -print 2>/dev/null | head -2000; done < "$tmp/links"; } | names > "$tmp/files"
[ -s "$tmp/files" ] || die 'there is no Verilog, SystemVerilog or VHDL file below %s. This has to be the top folder of the project, with the design and the tests in it' "$ROOT"
grep -q ' ' "$tmp/files" && say 'WARNING: a folder or file with a space in its name cannot be used: %s' "$(grep -m1 ' ' "$tmp/files")"
looks() { tr '\n' '\0' < "$tmp/files" | xargs -0 grep -l -i -E "$1" 2>/dev/null; }
looks 'uvm_|(^|[^a-z_])(class|program|randomize|interface|initial)([^a-z_]|$)|[$]finish|UVM_TESTNAME' > "$tmp/bench"
looks '(^|[^a-z_])(always|always_ff|always_comb|rising_edge|architecture)([^a-z_]|$)' | grep -v -x -F -f "$tmp/bench" > "$tmp/logic"
# What was answered before counts. Then the last name in the path that says something (rtl, hdl... or tb, test, dv...). If there is none, or two that
# contradict each other, the files decide. Folders go up to the one above as long as everything below that is of the same kind
R=''; T=''; ! is_set RTL_DIRS || { R=$RTL_DIRS; T=$TB_DIRS; }
R="$R" T="$T" awk -v dirs="$tmp/dirs" -v bench="$tmp/bench" -v logic="$tmp/logic" '
  function up(d) { return d ~ /\// ? substr(d, 1, match(d, /\/[^\/]*$/) - 1) : "." }
  function known(d, list,   a, i, k, best) { k = split(list, a, " "); best = 0; for (i = 1; i <= k; i++) if (index(d "/", a[i] "/") == 1 && length(a[i]) > best) best = length(a[i]); return best }
  BEGIN { while ((getline x < "tr/folders.txt") > 0) if (split(x, y, " ") == 2) word[y[2]] = y[1] }
  function named(d,   s, k, i, g, last, both) {
    k = split(tolower(d), s, "/"); last = ""
    for (i = k; i > 0; i--) { g = ""; if (s[i] ~ /^(rtl|hdl|vhdl|verilog)$/) g = "rtl"
      else if (s[i] ~ /^(tb|tbs|test|tests|testbench|testbenches|verif|verification|dv|sim|simulation|uvm|env|formal|fpv|sva|assertions?|checkers?|agents?|sequences?|vips?|cosim|coverage)$/ || s[i] ~ /[-_](tb|dv|test|tests|testbench|uvm|vip|verif)$/ || s[i] ~ /^(tb|uvm|pre_dv)[-_]/) g = "tb"
      else if (word[s[i]] ~ /^(rtl|tb)$/) g = word[s[i]]
      if (g != "" && last == "") last = g; else if (g != "" && g != last) both = 1 }
    if (last != "") return !both ? last : (last == "rtl" ? (t[d] * 2 >= n[d] ? "tb" : "rtl") : (l[d] * 2 > n[d] ? "rtl" : "tb"))
    for (i = k; i > 0; i--) if (s[i] ~ /^(design|src|source|sources|syn|ip|ips)$/ || word[s[i]] == "source") return "rtl"
    return t[d] * 2 >= n[d] ? "tb" : "rtl" }
  FILENAME == dirs { if ($0 != ".") { p = up($0); child[p] = child[p] "\n" $0 } next }
  FILENAME == bench { t[up($0)]++; next }
  FILENAME == logic { l[up($0)]++; next }
  { n[up($0)]++ }
  END { for (d in n) { r = known(d, ENVIRON["R"]); b = known(d, ENVIRON["T"]); kind[d] = (r + b ? (r >= b ? "rtl" : "tb") : named(d)); for (p = d; ; p = up(p)) { bs[p] += t[d]; ls[p] += l[d]; has[p, kind[d]] += n[d]; if (p == ".") break } }
    for (d in n) { k = kind[d]; other = (k == "tb" ? "rtl" : "tb"); top = d
      while (top != ".") { p = up(top); if (p == "." || (p, other) in has) break
        m = split(substr(child[p], 2), c, "\n"); ok = 1; for (i = 1; i <= m; i++) if (!((c[i], k) in has)) ok = 0; if (!ok) break; top = p }
      best[k "\t" top] = has[top, k] }
    for (x in best) { top = substr(x, index(x, "\t") + 1); print x "\t" best[x] "\t" (ls[top] > bs[top] ? "logic" : "") } }' "$tmp/dirs" "$tmp/bench" "$tmp/logic" "$tmp/files" | sort -t"$(printf '\t')" -k1,1 -k2,2 | awk -F'\t' '{ k[NR] = $1; d[NR] = $2; n[NR] = $3 "\t" $4 }
  END { for (i = 1; i <= NR; i++) { inside = 0; for (j = 1; j <= NR; j++) if (j != i && k[j] == k[i] && index(d[i] "/", d[j] "/") == 1) inside = 1; if (!inside) print k[i] "\t" d[i] "\t" n[i] } }' > "$tmp/kinds"
W=$(text 'files'); export W
say 'Design, the AI will not be able to read it:'; awk -F'\t' '$1 == "rtl" { printf "  %d  %s   (%d %s)\n", NR, $2, $3, ENVIRON["W"] }' "$tmp/kinds"; grep -q '^rtl' "$tmp/kinds" || printf '  -\n'
say 'Testbench and tests, the AI will read it:'; M=$(text 'looks like design, is it?') awk -F'\t' '$1 == "tb" { printf "  %d  %s   (%d %s)%s\n", NR, $2, $3, ENVIRON["W"], ($4 == "logic" ? "   <- " ENVIRON["M"] : "") }' "$tmp/kinds"; grep -q '^tb' "$tmp/kinds" || printf '  -\n'
while :; do
  ask '' 'Is this right? Enter: yes. If not: type the numbers of ALL design folders, e.g. 1 3'
  [ -n "$A" ] || { rtl=$(awk -F'\t' '$1 == "rtl" { print $2 }' "$tmp/kinds" | paste -sd' ' -); bench=$(awk -F'\t' '$1 == "tb" { print $2 }' "$tmp/kinds" | paste -sd' ' -); break; }
  case "$A" in *[!0-9\ ]*) continue ;; esac
  rtl=$(L=" $A " awk -F'\t' 'index(ENVIRON["L"], " " NR " ") { print $2 }' "$tmp/kinds" | paste -sd' ' -); bench=$(L=" $A " awk -F'\t' '!index(ENVIRON["L"], " " NR " ") { print $2 }' "$tmp/kinds" | paste -sd' ' -); break
done
[ -n "$rtl" ] || die 'no folder of the design is known, so nothing would be closed to the AI. Start again and type the numbers of the design folders'
case " $rtl " in *' . '*) die 'files of the design are directly in %s, not in a folder of their own, so they cannot be closed to the AI. Start setup.sh one folder higher' "$ROOT" ;; esac
case " $bench " in *' tb '*) ;; *) bench="${bench:+$bench }tb" ;; esac      # tb/dv_common of this package is there
set_value RTL_DIRS "$rtl"; set_value TB_DIRS "$bench"; tools/install.sh --permissions

# ------------------------------------------------------------- 3 commands ----
title '3/4 Commands for compile and simulation'
find . "${SKIP[@]}" -xtype f \( -iname 'makefile*' -o -name '*.mk' -o -name '*.do' -o -name '*.tcl' \) -print | names | grep -v '\.new$' > "$tmp/make"
while IFS= read -r f; do case "${f##*/}" in [Mm]akefile|GNUmakefile) ;; *) continue ;; esac
  d=$(dirname "$f"); s=5; grep -q -E '^[^#]*sim_debug[^=]*:' "$f" && s=2; case "/$d/" in */run*/*) s=$((s - 1)) ;; esac; printf '%s\t%s\n' "$s" "$d"; done < "$tmp/make" | sort -s -k1,1n | cut -f2 > "$tmp/run"
n=$(wc -l < "$tmp/run"); dir=$(head -1 "$tmp/run"); test_var=TEST_NAME; seed_var=''
old=$(printf '%s' "$COMPILE_CMD" | sed -n 's/^cd \([^ ]*\) && .*/\1/p'); i=$(grep -n -x -F -- "${old:--}" "$tmp/run" | cut -d: -f1)
if [ "$n" -gt 1 ]; then
  say 'There is a Makefile in these folders:'; awk '{ printf "  %d  %s\n", NR, $0 }' "$tmp/run"
  ask "${i:-1}" 'In which one do you start a test? Type its number'; dir=$(sed -n "$(printf '%s' "$A" | tr -cd '0-9')p" "$tmp/run" | head -1); dir=${dir:-$(head -1 "$tmp/run")}
elif [ "$n" = 0 ]; then ask "${old:-.}" 'There is no Makefile here. In which folder do you start a test?'; dir=${A%/}; fi
if [ -s "$tmp/make" ]; then
  x=$(tr '\n' '\0' < "$tmp/make" | xargs -0 cat 2>/dev/null | grep -oE 'UVM_TESTNAME=[$][({][A-Za-z_0-9]+' | head -1 | sed 's/.*[({]//'); test_var=${x:-TEST_NAME}
  seed_var=$(tr '\n' '\0' < "$tmp/make" | xargs -0 cat 2>/dev/null | grep -oE 'sv_seed[ =]+[$][({][A-Za-z_0-9]+' | head -1 | sed 's/.*[({]//')
fi
go=''; [ "$dir" = . ] || go="cd $dir && "; cd_dir=$go
cut_command "$COMPILE_CMD"; keep=$fix; compile=$rest; cut_command "$RUN_CMD"; run=$rest; first=1; ! is_set RUN_CMD || first=0
vm_run 30 'command -v vsim || command -v qrun' > /dev/null 2>&1 || say 'WARNING: Questa (vsim) is not known in this terminal. Your tests run only in a terminal that knows it'

# Variables of the terminal that lead to the project this folder was copied from? Then that one would be compiled, without the tests of the AI
: > "$tmp/samples"; for d in $rtl $bench; do D="$d/" awk 'index($0, ENVIRON["D"]) == 1 { print; exit }' "$tmp/files"; done > "$tmp/samples"
team_env; printf '%s\n' "${E[@]}" | elsewhere > "$tmp/other"
if [ -s "$tmp/other" ]; then
  printf '\n'; say 'Variables that lead to another copy of the project:'; awk -F'\t' '{ printf "  %s  %s\n", $1, $2 }' "$tmp/other"
  if yes_no 'As they are, that copy would be compiled and not this one. Shall they lead to this one? [Enter: yes, n: no]'; then keep="$keep$(awk -F'\t' '{ printf "%s=%s ", $1, $3 }' "$tmp/other")"; fi
fi
set_value COMPILE_CMD "$cd_dir$keep$compile" mark; set_value RUN_CMD "$cd_dir$keep$run" mark

# Can make read its files? If not, paths are missing
need_files() { grep -q -E "No such file or directory|No rule to make target" "$tmp/says" && nobody_sets < "$tmp/says" | grep -q .; }
ask_folders() {  # asks where the missing files are and looks there. Enter: goes on without
  printf '\n'; say 'Variables that the Makefile uses and that are not set in this terminal: %s' "$(nobody_sets < "$tmp/says" | head -8 | paste -sd' ' -)"
  ask '' 'Files are missing, for example those of a VIP. In which folder are they (several: with a space between them)? The paths are looked for there. Enter: go on without'
  set -- $(printf '%s' "$A" | sed -E "s#(^| )~/#\\1$HOME/#g"); [ $# -gt 0 ] || return 1
  if find "$@" -maxdepth 0 > /dev/null 2>&1; then find_paths "$@"; else say '%s does not exist' "$*"; fi
}
missing=''; case "$compile" in make\ *) dry_make > "$tmp/says"; while need_files; do ask_folders || break; dry_make > "$tmp/says"; done; cut_command "$COMPILE_CMD"; keep=$fix ;; esac

# What the targets of the Makefile do, as make itself lists their commands (-n starts nothing): compile, run (without a window) or window
kind_of() {  # <target, variables>: prints the kind, a tab, and "test" if the name of the test gets into the commands
  local x f; x=$(vm_run 60 "$cd_dir${keep}make -n $1 $test_var=DV_TEST ${seed_var:-SEED}=1" 2>/dev/null) || return
  for f in $(printf '%s' "$x" | tr -s ' \t;&|"' '\n' | grep -E '\.(csh|tcsh|sh|do|tcl|pl|py)$' | sort -u | head -5); do case "$f" in /*) ;; *) f=$dir/$f ;; esac; [ ! -f "$f" ] || x="$x
$(head -2000 "$f")"; done
  printf '%s\n' "$x" | sed -e ':a' -e '/\\$/N; s/\\\n/ /; ta' | awk '{ s = " " $0 " "; gsub(/[;&|()"]/, " ", s); sub(/#.*/, "", s) }
    s ~ /[ \/@-](vsim|qrun) / && s !~ / -(compile|optimize) / { sim = 1; if (s ~ / -(c|batch) / && s !~ / -gui /) batch = 1; else gui = 1 }
    s ~ /[ \/@-](vlog|vcom|vopt|sccom) / || s ~ / -(compile|optimize) / { comp = 1 }
    /DV_TEST/ { test = 1 }
    END { k = (sim ? (batch && !gui ? "run" : "window") : (comp ? "compile" : "")); if (k != "") print k "\t" (test ? "test" : "") }'
}
targets() {
  local t k
  cat "$dir"/[Mm]akefile "$dir"/GNUmakefile 2>/dev/null | grep -oE '^[A-Za-z_][A-Za-z0-9_.-]*([[:space:]]+[A-Za-z0-9_.-]+)*[[:space:]]*::?([^=]|$)' | sed 's/:.*//' | tr -s ' \t' '\n\n' | grep . | awk '!seen[$0]++' | head -60 |
    while IFS= read -r t; do k=$(kind_of "$t"); [ -z "$k" ] || printf '%s\t%s\t%s\n' "${k%%	*}" "$t" "${k#*	}"; done
}
windowless() {  # <target that opens the window>: is there a variable in its call of vsim with which it runs without? Prints <NAME>="<value>"
  local v x m; for m in Makefile makefile GNUmakefile; do [ ! -f "$dir/$m" ] || break; done
  dry_make | flow_files | tr '\n' '\0' | xargs -0 grep -hE 'vsim|qrun|VSIM|QRUN' 2>/dev/null | grep -v '^[[:space:]]*#' | grep -oE '[$][({][A-Za-z_][A-Za-z_0-9]*[)}]' | tr -d '${}()' | sort -u | grep -v -i -E 'test|seed|top|lib|work|dir|path|home' | head -20 |
    while IFS= read -r v; do printf 'include %s\n$(info DV:$(%s))\n' "$m" "$v" > "$tmp/w.mk"
      x=$(vm_run 60 "$cd_dir${keep}make -n -f $tmp/w.mk $1" 2>/dev/null | sed -n 's/^DV://p' | head -1); case "$x" in *[\'\"]*) continue ;; esac
      case " $x " in *' -gui '*) x=$(printf ' %s ' "$x" | sed 's/ -gui / -c /; s/^ *//; s/ *$//') ;; *) x="${x:+$x }-c" ;; esac
      case "$(kind_of "$1 $v=\"$x\"")" in run*) printf '%s="%s"\n' "$v" "$x"; break ;; esac; done
}
[ "$first" = 0 ] || case "$compile" in make\ *) targets > "$tmp/targets"
  if [ -s "$tmp/targets" ]; then printf '\n'; say 'Targets of the Makefile:'
    C=$(text 'only compiles') R=$(text 'runs without a window') X=$(text 'opens the window of the simulator, the scripts cannot use it') awk -F'\t' '{ print "  " $2 "   " ($1 == "compile" ? ENVIRON["C"] : $1 == "run" ? ENVIRON["R"] : ENVIRON["X"]) }' "$tmp/targets"
    pick() { K="$1" P="$2" awk -F'\t' '$1 == ENVIRON["K"] { n = 2; if (tolower($2) ~ ENVIRON["P"]) n = 1; if ($3 == "test") n -= 0.5; if (best == "" || n < min) { best = $2; min = n } } END { print best }' "$tmp/targets"; }
    x=${compile#make }; k=$(T="${x%% *}" awk -F'\t' '$2 == ENVIRON["T"] { print $1 }' "$tmp/targets")
    c=$(pick compile '^(compile|comp|build|vlog|elab|all)$'); r=$(pick run '^(sim|run|batch|regress|cmd|test)'); [ "$k" != run ] || r=${x%% *}
    [ -z "$c$r" ] || { compile="make ${c:-$r}"; [ -z "$r" ] || run="make $r $test_var=@TEST@ ${seed_var:-SEED}=@SEED@"; }
    if [ "$k" = window ] && [ -z "$r" ]; then v=$(windowless "${x%% *}"); [ -z "$v" ] || { r=$v; run="make ${x%% *} $v $test_var=@TEST@ ${seed_var:-SEED}=@SEED@"; [ -n "$c" ] || compile="make ${x%% *} $v"; say 'With %s it runs without the window' "$v"; }; fi
    [ "$k" != window ] || [ -n "$r" ] || say 'None of the targets runs a test without the window. Look at the lines with vsim in the Makefile: is there a variable for its options? Then -c belongs there, for example make %s VSIM_OPTS=-c' "${x%% *}"
  fi ;; esac
case "$run" in 'make sim_debug TEST_NAME=@TEST@'*) [ "$first" = 0 ] || run="make sim_debug $test_var=@TEST@ ${seed_var:-SEED}=@SEED@" ;; esac
ask_command "$compile" 'Command that compiles, as you type it in %s' "$dir"; compile=$A
ask_command "$run" 'Command that runs one test. @TEST@ stands for the name of the test, @SEED@ for the seed'; run=$A
guess=''; if [ -z "$seed_var" ] && [ "$first" = 1 ]; then guess=1; fi
case "$run" in *@TEST@*) ;; *) say 'WARNING: without @TEST@ every run would start the same test' ;; esac
[ -n "$seed_var" ] || say 'Note: no -sv_seed was found in the Makefiles. If the seed does not reach vsim, all runs of a test are the same. /find-settings looks at it more closely'
set_value COMPILE_CMD "$cd_dir$keep$compile"; set_value RUN_CMD "$cd_dir$keep$run" "$guess"

# ---------------------------------------------------------------- 4 trial ----
title '4/4 Trial: model, permissions, compile'
ok=0; if yes_no 'It compiles your project once and takes as long as that takes. Start? [Enter: yes, n: no]'; then
  missing=''; while :; do ./nightly.sh --dry-run < /dev/null; if grep -q -x 'DRY RUN OK' log/summary.txt; then ok=1; break; fi
    if grep -q '^window' log/missing_here.txt 2>/dev/null; then
      ask_command "$compile" 'Command that compiles, as you type it in %s' "$dir"; [ "$A" != "$compile" ] || break
      case "$A" in "$compile "*) run="$run ${A#"$compile "}" ;; esac; compile=$A; ask_command "$run" 'Command that runs one test. @TEST@ stands for the name of the test, @SEED@ for the seed'; run=$A
      cut_command "$COMPILE_CMD"; set_value COMPILE_CMD "$go$fix$compile"; set_value RUN_CMD "$go$fix$run" mark; continue; fi
    [ -n "$missing" ] || grep -q '^variables' log/missing_here.txt 2>/dev/null || grep -a -q -E 'Failed to open|Cannot open|No such file' log/last_compile.log 2>/dev/null || break
    dry_make > "$tmp/says"; ask_folders || break
  done
fi
printf '\n'
if [ "$ok" = 1 ]; then say 'Done. Next: open this folder as a project in OpenCode or OpenChamber and type %s. It finds the remaining values. Then here: %s' '/find-settings' 'tools/setup.sh --apply'
else say 'To repeat the trial: %s. To answer the questions again: %s' './nightly.sh --dry-run' 'tools/setup.sh'; fi
