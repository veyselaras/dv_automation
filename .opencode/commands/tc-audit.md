---
description: "Compares a drafted test case with the requirement text line by line. Usage: /tc-audit tc_demo_003_01"
agent: auditor
---
Compare the drafted test case below with the requirement text in it (`req_text`; lines that start with `[RS row ...]` are other rows of the RS that the test case uses). You did not write this draft, you look for its mistakes. Do not write a file.

!`tools/draft.sh --tc $1`

In this order:
1. For EVERY line in `expected`, quote the words of `req_text` it rests on. If there are no words to quote: UNSUPPORTED. A value that is only in the VP is UNSUPPORTED, too.
2. For EVERY condition, value and time in the requirement, show the line that tries it. If there is none: MISSING.
3. Do the steps in `stimulus` really create the condition? If not: NOT CREATED, and why.
4. A point that is ambiguous in the requirement but is not in `open_questions`: QUESTION.
5. If the field `technique` is filled: load the skill `technique-<name>`. Is this the situation it is for, and does the stimulus have the steps it needs? If not: NOT CREATED, and why.
6. If the VP test is shown at the end: does it say something else than `req_text` (value, time, condition), and is that not in `open_questions`: VP DIFFERENCE.

Format of the answer:
| Type | Where | Quote or what is missing | What to do |
| --- | --- | --- | --- |
Type: SUPPORTED, UNSUPPORTED, MISSING, NOT CREATED, QUESTION, VP DIFFERENCE. The ones with a problem first.
After the table one line: the number of lines with a problem. Do not write a sentence that decides, such as "can be approved".

Answer in Turkish.
