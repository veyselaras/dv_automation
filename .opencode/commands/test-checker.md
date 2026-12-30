---
description: "Drafts the cases that show whether a checker notices what it has to notice, before it is locked. Usage: /test-checker status_sub REQ-DEMO-006 REQ-DEMO-007"
agent: analyst
---
Write the list of cases that tests the checker `$1` on its own: `checker_tests/draft/$1.cases`
Requirements it covers: $2

A script gives made-up packets or bus accesses to the checker, without the DUT. A sequence that follows the requirement must stay quiet. The same sequence with one thing wrong must give an error. You write the sequences, I approve them, a script runs them.

!`tools/checker_test.sh --form $ARGUMENTS`

!`tools/library.sh cases $ARGUMENTS`

Method:
1. The list rests on the requirement text alone. You cannot open the checker, and that is on purpose: the list has to find its mistakes.
2. For each requirement write down first what it fixes: content, period, duration, time to the first packet, data that is read back, response.
3. One `quiet` case for each requirement. Use values just inside the limits, not the nominal ones: for 10 ms +/-5 % the packets come after 10.4 ms and after 9.6 ms.
4. One `error` case for each thing of step 2. Copy the quiet case and change exactly one thing:
   - limit: just outside it, 1 % to 5 % beyond. The upper and the lower limit are two cases.
   - constant content: one item is different. One case for the first item, one for an item in the middle, one for the last
   - length: the last item is missing
   - packet that stops coming: `wait:` with 5 times the period instead of the last packet
   - register: another value is read back; an access that has to give an error response gives none
5. If the text gives a limit without a tolerance, or does not give a value at all, do not invent it: leave the case out and ask in your answer.
6. At most 20 cases. `why:` has the words or the calculation the case rests on, in one line.

Rules:
- Names of cases and `why:` are in English. Every time has a unit.
- Do not write approval lines.

Answer in Turkish, short: the number of cases, what you left out and why, open questions. The last line is the next step, for the terminal: `tools/checker_test.sh "<the checker line of the file, for example: subscriber $1>"`
