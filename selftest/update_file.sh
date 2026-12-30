#!/usr/bin/env bash
# update_file.sh <commit>: writes dist/dv_update.sh, one text file that holds every installed file that has changed since this commit. It is for machines
# to which files can only be brought one by one: "bash dv_update.sh <project>" puts them into ~/dv_automation and starts tools/setup.sh.
# Run it in a clone, after "git add -A" and before the commit
from=${1:-}; . "$(dirname "$0")/../tools/common.sh"
git rev-parse "${from:-none}" > /dev/null 2>&1 || die 'Usage: %s' 'bash selftest/update_file.sh <commit the other machine has>'
o=dist/dv_update.sh; mkdir -p dist; msg() { local_text "$1" | sed "s/'/'\\\\''/g"; }
git diff --cached --name-only --diff-filter=AM "$from" | grep -v -E '^(selftest|example_project|dist)/|^README.md$|^\.git|^tr/(rehber|kurulum)\.md$' > "$o.list"
{ cat <<E1
#!/usr/bin/env bash
case "\$(head -1 "\$0")" in *\$'\\r') sed 's/\\r\$//' "\$0" > "\$0.lf" && exec bash "\$0.lf" "\$@" ;; esac # it went through Windows
# dv_update.sh <project folder>: update of the DV automation in one file, for a copy of version $(git rev-parse --short "$from"). Written by selftest/update_file.sh.
# Puts the files below into ~/dv_automation (another place: DV_DIR=<folder> bash dv_update.sh ...), checks them, then starts tools/setup.sh for the project
D=\${DV_DIR:-\$HOME/dv_automation}; bad=''; list=''; n=0
[ -f "\$D/tools/install.sh" ] || { printf '$(msg 'ERROR'): $(msg 'the automation is not in %s. Put DV_DIR=<its folder> in front of the command')\\n' "\$D" >&2; exit 1; }
put() {  # <file> <sha256>, stdin: its text
  mkdir -p "\$(dirname "\$D/\$1")"; cat > "\$D/\$1.part"; list="\$list \$1"; n=\$((n + 1)); [ "\$(sha256sum "\$D/\$1.part" | cut -d' ' -f1)" = "\$2" ] || bad="\$bad \$1"
}
E1
  while IFS= read -r f; do
    [ -z "$(tail -c1 "$f")" ] && ! grep -q -x 'DV_END_OF_FILE' "$f" || die '%s cannot be packed' "$f"
    printf "put '%s' %s <<'DV_END_OF_FILE'\n" "$f" "$(sha "$f")"; cat "$f"; echo DV_END_OF_FILE
  done < "$o.list"
  cat <<E2
if [ -n "\$bad" ]; then for f in \$list; do rm -f "\$D/\$f.part"; done; printf '$(msg 'ERROR'): $(msg 'damaged on the way:%s. Nothing was changed. Download the file again, do not copy its text')\\n' "\$bad" >&2; exit 1; fi
for f in \$list; do mv "\$D/\$f.part" "\$D/\$f"; done
printf '$(msg '%s files updated')\\n' "\$n"; exec bash "\$D/tools/setup.sh" "\$@"
E2
} > "$o" || exit 1
rm -f "$o.list"; bash -n "$o" && echo "$o: $(grep -c "^put '" "$o") files, $(wc -c < "$o") bytes"
