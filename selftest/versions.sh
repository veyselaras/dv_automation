#!/usr/bin/env bash
# versions.sh: writes tools/versions.txt from the history of git: one sum for every earlier version of a file that is installed into a project. With it
# an update replaces a file that nobody has changed. Run it in a clone before each commit that changes such a file
cd "$(dirname "$0")/.." || exit 1
command -v git > /dev/null && git rev-parse HEAD > /dev/null 2>&1 || { echo 'ERROR: this is not a clone of the repository' >&2; exit 1; }
. <(sed -n '/^file_sum()/,/^}/p' tools/install.sh)      # the same function as at the installation
t=$(mktemp); trap 'rm -f "${t:?}"' EXIT
git rev-list HEAD | while IFS= read -r c; do git ls-tree -r "$c"; done | awk '{ print $3 "\t" substr($0, index($0, "\t") + 1) }' | sort -u |
  while IFS=$'\t' read -r blob f; do
    case "$f" in selftest/*|example_project/*|.git*|README.md|settings.sh|tools/versions.txt) continue ;; esac
    git cat-file blob "$blob" | sed 's/\r$//' > "$t"; file_sum "$t" "$f"
  done | sort -u > "$t.all" && mv "$t.all" tools/versions.txt
echo "tools/versions.txt: $(wc -l < tools/versions.txt) earlier versions"
