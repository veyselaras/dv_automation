---
description: "Text of the defect report for a failure you decided is an RTL bug. Usage: /write-defect tc_demo_003_01"
agent: auditor
---
I have decided that the failure below is an RTL bug. Write the text of the defect report. Do not write a file.

!`tools/fail_digest.sh $1`

Format, with these field names:
Title: <which block, in which condition, what is wrong; at most 100 characters>
Req ID:
Expected: <quote from the requirement>
Observed: <value and time in the log, as they are>
Steps to reproduce: <command, test name, seed>
Version: <RTL and testbench revision>
Evidence: <path of the log file>
Impact: <which function is affected according to the requirement; if you do not know "to be determined">

Rules: use only the information above. Do not write a guess of the root cause or a proposed solution. Leave a field you are not sure about as "to be determined".
The text is a record: write it in English.
