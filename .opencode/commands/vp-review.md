---
description: "Does a test of the VP really verify the requirements listed under it. Usage: /vp-review <name of the test in the VP>"
agent: auditor
---
Compare one test of the verification procedure (VP) with the requirements that are listed under it. The requirement specification (RS) is the source of truth; the VP can be incomplete or wrong. Do not write a file.

!`tools/draft.sh --show-vp "$ARGUMENTS"`

For EVERY requirement listed under the test:
1. Take the requirement text of the RS apart: condition, value, limit, time, state after reset. A sentence can hold several demands, look at each one.
2. Find the words in the steps and expected results of the VP that create this condition and that measure this result.
3. Compare the numbers, names and units one by one.
4. If the VP has only names and no steps, but files of the existing tests are given at the end, read those files and compare with the code instead. Write `file:line` in place of the words.

Format: one line per requirement, nothing else. Keep the capital words and the | separators.
<result>|<Req ID>|<the words in the VP that verify it, or: not in the VP>|<what is missing or different, one sentence>|<the step or check to add, one sentence>
Result is one of:
- COVERED: every demand of the requirement has a step and a measurable expected result. The last two parts stay empty.
- PARTIAL: some demands have no step or no expected result
- NOT COVERED: the requirement is listed, but no step has to do with it
- DIFFERENT: the VP has another value, time, name or condition than the RS
- NO STEPS: the VP gives only the name of the test and there is no code to look at

A copy of the requirement text in the VP is not a step. "The behavior is checked" without a value is not an expected result. If you are not sure, it is not COVERED.

Answer in Turkish.
