---
description: "Ranks the possible causes of a failing test with evidence, does not decide. Usage: /analyze-fail tc_demo_003_01"
agent: auditor
---
The test below failed. Rank the possible causes with their evidence, I will decide.

!`tools/fail_digest.sh $1`

Classes:
- RTL BUG: the condition was created, the check was at the right moment and follows the requirement, the actual value violates the requirement
- TEST ERROR: the condition was not created, wrong address or value, check at the wrong moment
- CHECKER ERROR: the expectation of the checker violates the requirement
- REQUIREMENT PROBLEM: the text can be read in two ways, the test may have taken one and the design the other
- INFRASTRUCTURE: timeout, connection, license, compile

Method:
1. Go back from the first error line: which accesses happened until then, was the condition of the requirement in place at that moment?
2. Derive the expected value again yourself from the requirement text, compare it with the expected value in the test case and in the log.
3. Look at the difference between the seeds: does it fail always or sometimes?
4. If the message comes from the VIP (a protocol error or an assertion of the VIP) look up what it means: `tools/vip.sh find <name or number in the message>` with the shell tool, then read that place in the document. Write the page behind the evidence.
5. If the header of the test names a technique (`// Technique : <name>`), load the skill `technique-<name>` and go through its traps: does the log show one of them?
6. If other tests have the same first error, one cause has to explain all of them. If a person decided on this error before, check whether the evidence of this run fits that decision and say so. Do not take it over: the same message can have another cause.

Format of the answer, the most likely first, at most 3 items:
1. <class> | evidence: <line of the log or the code, as it is> | to tell them apart look at: <which signal in the waveform, which moment, what you must see to confirm this class>

Forbidden: suggesting to change the expected value, to make the time longer, to widen the mask or to remove the check. If you have no evidence write "no evidence".

Last line: the command that stores my decision, filled in for your first item, I will correct it:
`tools/triage.sh decide $1 <rtl|test|checker|requirement|infrastructure> "<cause in one English sentence>"`

Answer in Turkish.
