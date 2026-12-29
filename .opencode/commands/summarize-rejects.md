---
description: "Proposes rules for the skill from the reject records. Once a week. Usage: /summarize-rejects"
agent: auditor
---
From the reject records of the last two weeks propose rules that prevent the same mistake from happening again. Do not change a file, I will add the rule.

!`tools/weekly.sh 14`

Reject records (last 60):
!`tail -n 60 log/rejected.csv`

1. Read `.opencode/skills/uvm-test/SKILL.md`.
2. Look at the codes that occur 2 or more times. Read the explanations and find the common root cause. If the same code came from different causes write them separately.
3. If needed look at the old review packets below `log/archive`.

Format of the answer for each cause:
### <code>, <how many times>: <test cases>
Root cause: <one sentence>
Is it already in the skill: <if yes, which rule and why it did not help>
Rule to add (to paste as it is, in English, at most 10 lines, with a WRONG and a RIGHT example)
Can check.sh catch it: <if yes, the grep pattern and the risk of a false alarm; if no, why>

Do not propose a rule for a cause that occurred once. At most 3 rules, the most frequent first. Also name a rule of the skill that is out of date or contradicts another one.

Answer in Turkish.
