#!/usr/bin/env bash
# install.sh <project folder>  installs the automation into a project, or updates it there. Does not overwrite a file of the project or one that
#                              somebody has changed: the new one is put next to it as <file>.new. Then: tools/setup.sh asks for the settings
# install.sh --permissions     writes RTL_DIRS and VIP_DIRS of settings.sh into the permissions of the agents (run it inside the project)
# install.sh --check           are the tools that the scripts need on this machine
case "${1:-}" in -*|'') P='' ;; *) P=$(cd "$1" 2>/dev/null && pwd) || { echo "ERROR: $1 does not exist" >&2; exit 1; } ;; esac
. "$(dirname "$0")/common.sh"

rtl_links() {  # <project> <RTL folders>: links in the project that lead into the RTL, or to a folder with the RTL in it. OpenCode compares the path the model used
  local l t r d
  (cd "$1" && find . -name '.?*' -prune -o -type l -print) | sed 's|^\./||' | while IFS= read -r l; do
    t=$(readlink -f "$1/$l") && [ -e "$t" ] || continue
    for d in $2; do d=${d#./}; d=${d%/}; r=$(readlink -f "$1/$d") || continue
      case "$d/" in "$l"/*) continue ;; esac      # the RTL folder itself is a link, or below one
      case "$t/" in "$r"/*) ;; *) case "$r/" in "$t"/*) ;; *) continue ;; esac ;; esac
      if [ -d "$t" ]; then printf '%s/*\n' "$l"; else printf '%s\n' "$l"; fi; break
    done
  done
}
write_permissions() {  # <project>: rewrites the "# RTL_DIRS" and "# VIP_DIRS" lines of the agent files from settings.sh
  local f d lines='' dirs vip='' p links=''
  # shellcheck source=/dev/null
  dirs=$(. "$1/settings.sh" > /dev/null; printf '%s' "$RTL_DIRS")
  for d in $dirs; do
    d=${d#./}; d=${d%/}
    lines="$lines  - { action: read, resource: \"$d/*\", effect: deny } # RTL_DIRS
"
  done
  while IFS= read -r d; do
    links="$links ${d%/\*}"; lines="$lines  - { action: read, resource: \"$d\", effect: deny } # RTL_DIRS
"
  done < <(rtl_links "$1" "$dirs")
  # Folders of the VIP outside the project: the agent that drafts code may read them without asking. If a folder is a link
  # both paths are needed: OpenCode compares the path the model used
  # shellcheck source=/dev/null
  for d in $(. "$1/settings.sh" > /dev/null; printf '%s' "$VIP_DIRS"); do
    p=$(cd "$1" && { cd "$d" || cd "$(dirname "$d")"; } 2>/dev/null && pwd && pwd -P) || { say 'WARNING: %s does not exist' "$d"; continue; }
    if (cd "$1" && RTL_DIRS=$dirs && holds_rtl "$d"); then say 'WARNING: VIP_DIRS must not contain the RTL: %s' "$d"; continue; fi
    for p in $(printf '%s\n' "$p" | sort -u); do
      case "$p/" in "$1"/*|"$(cd "$1" && pwd -P)"/*) continue ;; esac
      vip="$vip  - { action: external_directory, resource: \"$p/*\", effect: allow } # VIP_DIRS
"
    done
  done
  for f in "$1"/.opencode/agents/*.md; do
    grep -q '# RTL_DIRS' "$f" || continue
    L="$lines" V="$vip" awk '/# RTL_DIRS/ { if (!y) printf "%s", ENVIRON["L"]; y = 1; next } /# VIP_DIRS/ { next } { print }
      /action: external_directory, resource: "\*", effect: ask/ { printf "%s", ENVIRON["V"] }' "$f" > "$f.tmp" && { cmp -s "$f.tmp" "$f" || cat "$f.tmp" > "$f"; }; rm -f "$f.tmp"
  done
  say 'RTL folders closed to the agents: %s' "$dirs"
  [ -z "$links" ] || say 'closed as well, because they lead there:%s' "$links"
  [ -z "$vip" ] || say 'VIP folders open for reading: %s' "$(printf '%s' "$vip" | sed 's/.*resource: "\([^"]*\)\/\*".*/\1/' | paste -sd' ' -)"
}
check_tools() {
  local a missing='' s
  for a in awk grep sed find sort diff cmp sha256sum flock timeout iconv svn svnversion; do command -v "$a" > /dev/null || missing="$missing $a"; done
  if [ -z "$missing" ]; then say 'All tools are there'; else say 'MISSING TOOLS:%s' "$missing"; fi
  find . -maxdepth 0 -printf '' 2>/dev/null || say 'MISSING: find does not know -printf (GNU find is needed)'
  command -v pdftotext > /dev/null || command -v mutool > /dev/null || command -v gs > /dev/null ||
    say 'Note: pdftotext is missing (package poppler-utils). The PDF documents of the VIP cannot be read without it'
  command -v tmux > /dev/null || say "Note: tmux is missing. Install it for the nightly run, or use 'nohup ./nightly.sh &'"
  if s=$(opencode --version 2>/dev/null); then
    case "$(printf '%s' "$s" | grep -oE '[0-9]+' | head -1)" in
      0|1) say 'WARNING: %s. The permission files are in V2 format, V1 ignores them' "$s" ;;
      *) say 'OpenCode: %s' "$s" ;;
    esac
  else say 'Note: opencode is not on this machine or does not start'; fi
}

case "${1:-}" in
  --permissions) write_permissions "$ROOT"; exit 0 ;;
  --check) check_tools; exit 0 ;;
  '') die 'Usage: %s' 'tools/install.sh <project folder> | --permissions | --check' ;;
esac
[ "$P" != "$ROOT" ] || die 'the target cannot be the package itself'

put() {  # <file>: corrects line ends (if the package went through Windows), does not overwrite
  mkdir -p "$(dirname "$P/$1")"; sed 's/\r$//' "$1" > "$P/$1.install"
  if [ ! -e "$P/$1" ]; then mv "$P/$1.install" "$P/$1"; n=$((n + 1))
  elif cmp -s "$P/$1.install" "$P/$1" || [ "$(file_sum "$P/$1.install" "$1")" = "$(file_sum "$P/$1" "$1")" ]; then rm -f "$P/$1.install"
  elif [ "$1" = settings.sh ] && grep -q '^RTL_DIRS=' "$P/$1"; then      # the answers of the project stay, only lines that are new are added
    while IFS= read -r l; do grep -q "^${l%%=*}=" "$P/$1" || { printf '%s\n' "$l" >> "$P/$1"; say 'new setting in settings.sh: %s' "${l%%=*}"; }; done < <(grep -E '^[A-Z_]+=' "$P/$1.install"); rm -f "$P/$1.install"
  elif ours "$1"; then mv "$P/$1.install" "$P/$1"; updated=$((updated + 1))
  else mv "$P/$1.install" "$P/$1.new"; say 'already there, put next to it: %s' "$1.new"; fi
}
file_sum() {  # <file> <its path in the package>. The lines written by --permissions do not count
  { printf '%s\n' "$2"; grep -v -e '# RTL_DIRS$' -e '# VIP_DIRS$' "$1"; } | sha256sum | cut -c1-16
}
ours() { grep -q -x -F -- "$(file_sum "$P/$1" "$1")" tools/versions.txt 2>/dev/null; }      # an earlier version of this package that nobody has changed?
n=0; updated=0
for f in ./*.sh tools/*.sh tools/*.awk prompt/* tests/examples/*.svh tb/dv_common/* AGENTS.md opencode.example.json docs/*.md tr/*; do
  case "$f" in tr/ozet.txt) continue ;; esac
  [ -f "$f" ] && put "${f#./}"
done
while IFS= read -r f; do put "$f"; done < <(find .opencode -type f)
chmod +x "$P"/*.sh "$P"/tools/*.sh
for d in $STATES; do mkdir -p "$P/tc/$d"; done
mkdir -p "$P"/{req,vp,reviews,code_drafts/techniques,checker_tests/draft,official,log/archive,tests/generated,tests/rejected,tests/examples}
[ -f "$P/tests/generated_list.svh" ] || printf '// Written by a script, do not edit.\n' > "$P/tests/generated_list.svh"
say '%s files installed: %s' "$n" "$P"; [ "$updated" = 0 ] || say '%s files updated' "$updated"
write_permissions "$P"; check_tools
[ "${SETUP:-0}" = 1 ] || say 'Next: cd %s, then run: %s. It asks for the settings' "$P" 'tools/setup.sh'
