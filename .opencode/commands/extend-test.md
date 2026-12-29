---
description: "Adds requirements that are missing in the VP to an existing test. Usage: /extend-test tb/tests/reset_test.svh REQ-DEMO-005 REQ-DEMO-008"
agent: drafter
---
The requirements below are in the RS but are not verified by the existing test yet. Add them to the test `$1`: write the extended copy to `code_drafts/` with the same file name. The original file is not changed.

!`tools/draft.sh --show $2`

1. Read `$1` and the base class and helper tasks it uses. See how it writes and reads registers, how it waits, how it checks and how it reports a mismatch.
2. For each requirement decide what to add: condition, stimulus, check. The expected value comes ONLY from the RS text above, never from the RTL, from the existing test or from a value read from the DUT.
3. Put each addition where the state it needs is there, and leave the state behind it as the following steps expect it. If this is not possible, add it at the end, or say that a separate test is better and why.
4. Copy the whole file. Do not change, move or delete an existing line, not even a mistake: list a mistake in the report. Put the new lines between these comments:
```systemverilog
// DV-ADD begin REQ-DEMO-005: <what is verified, one sentence>
// DV-ADD end REQ-DEMO-005
```

Rules:
- Use only tasks, macros, fields and register names that you saw in a file, with `// source: file:line` behind the first use. If something is missing do not make it up, write `NOT FOUND:` in the report.
- Every check gives a message with the Req ID when it fails, in the same way as the existing checks. A check never depends on an `if` that can skip it.
- No force, no backdoor. If a requirement cannot be reached without it, do not write it, say so in the report.
- A part of the requirement that is ambiguous is not filled in by guessing: leave it out and write the question.
- New comments and messages are in English and ASCII.

Report at the end:
1. Table: Req ID | lines added | how it is verified | expected value and the words of the RS it comes from
2. What is not covered and why, and open questions
3. The rows to add to the VP, in English, ready to paste: `<name of the test>;<Req ID>;<steps>;<expected result>`

Answer in Turkish.
