---
description: "Finds out how the exported RS and VP lists are built and gives the commands that read them. Usage: /csv-columns rs.csv vp.csv"
agent: analyst
---
Two lists were exported from Excel or DOORS: the requirement specification (RS: all interfaces and requirements) and the verification procedure (VP: which test covers which requirement). Find out how they are built, so that the scripts can read them. Do not write a file and do not summarize the content.

First rows of the RS, file `$1`:

!`tools/split_reqs.sh "$1"`

First rows of the VP, file `$2`:

!`tools/split_vp.sh "$2"`

The number in square brackets is the number of the column. An empty cell is not shown.

1. RS: which column has the ID of the requirement, which one has its text? If one cell has the ID and then the text, it is the same column twice. If headings and notes have an ID, too, and a column says which rows are requirements, add `"<column>=<value>"` as the last argument, for example `"Type=Requirement"`.
2. `REQ_PATTERN`: a regular expression for `grep -E` that matches every ID you see and nothing else. The value now: `REQ-[A-Za-z0-9_-]+`. Look at the IDs in both lists: do they have the same form?
3. VP: which column has the name of the test, which one has the IDs of the requirements?
4. Layout of the VP:
   - A: one row per requirement, per test or per step. The name of the test is in every row or only in the first one. A cell can hold several IDs, or several tests (one per line).
   - B: the requirement cell is filled only in the first of several rows that have different tests: add `--fill`.
   - C: there is no test column because the whole file is one test: `"=NAME OF THE TEST"` instead of the test column.
   - D: everything else, for example a matrix with X marks, or the name of the test is only in a heading row.
   For the RS: D if the ID and the text are not in the same row.
5. RS: is there a column with the verification method (test, analysis, inspection, review)? If yes, which of the values you see are not a test?

Format of the answer, nothing else:
```
REQ_PATTERN='...'                                          (for settings.sh, only if it is different)
NO_TEST='^<header of the method column>: (<value>|<value>)' (for settings.sh, only if there is such a column)
tools/split_reqs.sh <file> "<ID column>" "<text column>"
tools/split_vp.sh <file> "<test column>" "<requirement column>"
```
Give a column by its name in the header, or by its number if there is no header. For layout D write `SCRIPT NEEDED: /csv-script <file>` instead of the command and say in one sentence why.
If you are not sure about something write one line that starts with "Not sure:". If the rows do not show enough say which rows you need to see.

Answer in Turkish.
