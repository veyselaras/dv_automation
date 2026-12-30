---
description: "Drafts the test cases of a requirement as YAML. Usage: /tc REQ-DEMO-003"
agent: analyst
---
Draft the test cases for the requirement below.

!`tools/draft.sh --show-tc $1`

# Sources
- RS (requirement specification): the only source of the expected result. First comes the text of the requirement. A value that is not in it, but in one of the other RS rows above (register address, bit, message format), may be used: name the row behind it, `(RS row 14)`. A script then copies the text of that row into the file.
- VP (verification procedure): shows how the test is done today. Use its order of steps, setup and names for `stimulus`. The VP can be incomplete or wrong:
  - It says something else than the RS (value, time, condition): follow the RS and write in `open_questions`: `VP DIFFERENCE: the VP says ..., the RS says ...`
  - It leaves out a condition or a limit of the requirement: write a test case for it anyway.
  - The requirement is not in the VP: derive the test cases from the RS alone, just as completely.
  - An expected result that is only in the VP and has no words in the RS is not used. Write it as a question: `ONLY IN THE VP: ...`
- Library (only if there is a part "Library: known from earlier projects?" above): what was accepted for the same or a similar requirement in another project.
  - KNOWN: use the accepted test cases as the template and change what follows from the differences. A value of the old project that is not in this RS must not stay.
  - NEW: there is no template. Work it out your own way, and do not copy a pattern that does not fit.
  - It is no source of the expected result either: every line in `expected` rests on words of this RS.

# Steps
First read `prompt/example_tc.yaml`: this is what a good test case looks like.
1. Take the requirement apart: precondition, trigger, expected behavior, limits (time, value, range). Find the words in the text for each part.
2. Write a question for each part that has no words in the RS or that can be read in two ways.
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
  (copy the text of the requirement word for word)
vp_test: '(name of the test in the VP)'
stimulus: |
  1. (which register or input, which value)
  2. (next step)
expected: |
  - (which output or register, which value, within which time)
checker: in_test
example: (the closest of the example tests above, empty if none fits)
technique: ''
open_questions: |
  - (question to the owner of the requirement)
approved_by: ''
approval_date: ''
reject_note: ''
```
If there is no question write `open_questions: ''`. A script adds the field `library`, do not write it.

# The vp_test field
- The requirement is listed under a test in the VP: the name of that test, exactly as it is written above.
- It is not in the VP, but one of the tests there uses the same interface and the same setup: the name of that test. The requirement will be added to it. If the names above are not enough to decide, read the files of 1 or 2 tests.
- No test fits: `'NEW <short name>'`.
- No VP was read: `''`.

# The technique field
A technique is a way this team does a step that comes back. The ones that exist, and when to use them:

!`tools/technique.sh list`

If one fits a step of the stimulus, load the skill `technique-<name>`, write the step so that it can be done that way, and write its name into the field. The person who approves sees it, and the test is written that way. Most test cases need none: then `''`. Never a name that is not in this list.

# The checker field
- `in_test`: a result measured with one read or one event
- `sva <name>`: a time with clock-cycle accuracy, or a rule that holds at every moment
- `scoreboard <name>`: data correctness over many accesses
- `subscriber <name>`: content, period and duration of a constant or periodic packet; order of events.
  Write in the stimulus how many packets to wait for: at least 3, because 3 packets give 2 periods.
If one of the locked checkers fits use its name, otherwise give a short new name.

# Rules
- Everything except `req_text` and the name in `vp_test` is in English, also when the requirement is in another language.
- Every line in `expected` rests on words in the RS. If there are none do not write the line, ask a question.
- Do not use expressions that cannot be measured, such as "works correctly", "as expected", "properly".
- If the unit or the starting moment of a time is not clear, that is an open question.
- If the extra information says DAL A or B and the text does not say what happens outside the range or in an abnormal case, ask that too.
- Do not write anything you think of as "the design probably does it like this".
- Do not use tabs in the file.

When you are done write only the file names, the VP test of each and the number of open questions in each.

Answer in Turkish.
