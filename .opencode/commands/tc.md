---
description: "Drafts the test cases of a requirement as YAML. Usage: /tc REQ-DEMO-003"
agent: analyst
---
Draft the test cases for the requirement below.

!`tools/draft.sh --show-tc $1`

# Steps
First read `prompt/example_tc.yaml`: this is what a good test case looks like.
1. Take the requirement apart: precondition, trigger, expected behavior, limits (time, value, range). Find the words in the text for each part.
2. Write a question for each part that has no words in the text or that can be read in two ways.
3. Decide on the test cases. Each test case tries one thing:
   - normal case: the condition is created, the behavior is measured
   - boundary: if the text has a number, range or time, the lower limit, the upper limit and just outside
   - without the condition: if the text says what happens then
   - wrong input: if the text mentions a wrong or undefined case
   Most requirements need 1 to 4 test cases. Do not try the same thing twice.
4. Write each test case to its own file. Use the file names given above in order, do not overwrite an existing file.

# Format of the file: names and order of the fields exactly like this
```yaml
req: $1
req_text: |
  (copy the text word for word)
stimulus: |
  1. (which register or input, which value)
  2. (next step)
expected: |
  - (which output or register, which value, within which time)
checker: in_test
example: (the closest of the example tests above, empty if none fits)
open_questions: |
  - (question to the owner of the requirement)
approved_by: ''
approval_date: ''
reject_note: ''
```
If there is no question write `open_questions: ''`.

# The checker field
- `in_test`: a result measured with one read or one event
- `sva <name>`: a time with clock-cycle accuracy, or a rule that holds at every moment
- `scoreboard <name>`: data correctness over many accesses
- `subscriber <name>`: content, period and duration of a constant or periodic packet; order of events.
  Write in the stimulus how many packets to wait for: at least 3, because 3 packets give 2 periods.
If one of the locked checkers fits use its name, otherwise give a short new name.

# Rules
- Everything except `req_text` is in English, also when the requirement is in another language.
- Every line in `expected` rests on words in the text. If there are none do not write the line, ask a question.
- Do not use expressions that cannot be measured, such as "works correctly", "as expected", "properly".
- If the unit or the starting moment of a time is not clear, that is an open question.
- If the extra information says DAL A or B and the text does not say what happens outside the range or in an abnormal case, ask that too.
- Do not write anything you think of as "the design probably does it like this".
- Do not use tabs in the file.

When you are done write only the file names and the number of open questions in each.

Answer in Turkish.
