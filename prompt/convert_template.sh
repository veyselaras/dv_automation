#!/usr/bin/env bash
# convert_<name>.sh <list.csv> <output.csv>: turns an exported list with an unusual layout into the simple form.
# This example: a VP in which the name of the test is only in a heading row, and the steps with their requirement follow below it.
#   RS: ID;Text;<other columns>            one row per requirement; headings and definitions stay as rows with an empty ID
#   VP: Test;Requirement;<other columns>   one row per test and requirement or step; the name of the test is in every row
. "$(dirname "$0")/../tools/common.sh"
[ $# -eq 2 ] || die 'Usage: %s' "$0 <list.csv> <output.csv>"
t=$(mktemp) || exit 1; trap 'rm -f "$t"' EXIT
csv_table "$1" "$t"        # one line per row, cells separated by tabs, a line break inside a cell is \036. Quotes and encoding are done
awk -F'\t' '
  function q(x) { gsub(/"/, "\"\"", x); gsub(/\036/, "\n", x); return "\"" x "\"" }      # a cell for the output
  function left_out(why) { dropped++; print "row " NR " left out: " why > "/dev/stderr" }
  { total++ }
  # ----------------------------------------------------------- change from here
  NR == 1 { print "Test;Requirement;Steps;Expected result"; left_out("header"); next }
  $1 != "" && $2 == "" && $3 == "" { test = $1; left_out("heading, it is the name of the test for the rows below"); next }
  test == "" { left_out("before the first test"); next }
  { print q(test) ";" q($1) ";" q($2) ";" q($3); written++ }
  # ----------------------------------------------------------- to here
  END { printf "rows read: %d, written: %d, left out: %d\n", total, written, dropped > "/dev/stderr" }
' "$t" > "$2"
