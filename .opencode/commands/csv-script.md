---
description: "Writes a small script that turns a list with an unusual layout into the form the other scripts read. Usage: /csv-script vp.csv the name of the test is only in the heading row"
agent: drafter
---
The list `$1` was exported from Excel or DOORS and has a layout that `tools/split_reqs.sh` or `tools/split_vp.sh` cannot read directly. Write the script `code_drafts/convert_<name of the list>.sh` that turns it into the simple form below. What I know about the layout, or what is wrong with an earlier version of the script: $2

If `code_drafts/convert_<name of the list>.sh` is there already, read it and correct it instead of starting again.

First rows:

!`tools/split_vp.sh "$1"`

If you need more rows read the file `$1` in parts.

# Simple form
- RS: header `ID;Text;` and then the other columns. One row per requirement. Headings, interface and register definitions and notes stay as rows with an empty ID, in the same order: the requirements refer to them.
- VP: header `Test;Requirement;` and then the other columns, such as the steps and the expected result. One row per test and requirement, or per test and step. The name of the test is in every row.

# How to write it
Read `prompt/convert_template.sh` first. It is a working example for a VP in which the name of the test is only in a heading row. Copy it and change only the part between the two marked lines, and the comment at the top. The reading of the list (quotes, line breaks inside a cell, encoding) is done by `csv_table` there, do not write it again.

# Rules
- Only bash and awk, no Python. The awk part must also run with mawk: no gawk functions such as `gensub` or `match` with 3 arguments.
- Every text is copied word for word. Nothing is shortened, corrected, translated or filled in by guessing.
- No row disappears silently: call `left_out(<reason>)` for each row that is not written.
- Comments and messages are in English.

At the end write: the command that runs the script, the `tools/split_...` command that reads the output, and 3 rows I should compare with the original list by hand.

Answer in Turkish.
