---
description: "Is a requirement testable, what is ambiguous. Usage: /req-review REQ-DEMO-003"
agent: analyst
---
Review the requirement below with the eyes of the engineer who will write its test. Do not write a file, do not suggest corrections.

!`tools/draft.sh --show $1`

Look for the answers to these questions ONLY in the text of the requirement and in the other rows of the RS above. If the answer is in none of them, that is a problem:
1. Is the trigger complete: which signal or register, which value, which mode?
2. Is the expected result measurable: which output, which value?
3. If a time is needed, is it given, with its unit and the moment it starts from? For periodic sending: is there a tolerance, is the period measured from start to start, when does the first one begin?
4. Are the boundary values and the case outside the range defined?
5. Is it clear what happens while the condition is absent or when it goes away?
6. Is the behavior during and after reset clear?
7. Is there a word with two meanings, such as "suitable", "sufficient", "if necessary", "normal", "etc.", "fast"?
8. Does one sentence contain several independent demands?

Skip a question that has nothing to do with the requirement (for example 6 for a text that is not about reset). A detail that does not really prevent writing the test is not a problem.

Format: one line per problem, nothing else. Keep the words PROBLEM and CLEAN and the | separators.
PROBLEM|<Req ID>|<question no>|<the words in the text, or: not in the text>|<a question to the owner of the requirement, one sentence>
If there is no problem:
CLEAN|<Req ID>|||

Answer in Turkish.
