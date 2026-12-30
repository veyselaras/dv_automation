---
description: "Lists what an existing subscriber misses and connects it to this flow with the fewest changes. Usage: /adapt-subscriber tb/status_subscriber.svh REQ-DEMO-006 REQ-DEMO-007"
agent: drafter
---
Examine the file `$1`. Requirements it covers: $2
Do not change this file, write your proposal with the same name below `code_drafts/`.

!`tools/library.sh code $ARGUMENTS`

If there is a checker of another project above, compare it with this one: the gaps in part 2 are probably closed there. If it says NEW for a requirement, say so in your report and mark the part you had to find yourself with `// OWN SOLUTION: <what and why>`.

Read first: `$1`, `req/<ID>.txt` for each requirement, `tb/dv_common/packet_watchdog.svh`, `tb/dv_common/req_macros.svh`.

# 1. What it checks today
Table: line | check | sentence of the requirement it rests on | is the limit the same as in the text
Write `DIFFERENCE` for a value that does not match the text, `UNSUPPORTED` for a check that has no words in the text. List a check that is in the text but not in the file as `MISSING`.

# 2. What it misses
For each item write `YES`, `NO` or `NOT SURE` and the line number. YES: this gap is in this file.
1. If a packet never comes or is cut off, `write()` is not called and no check runs.
2. Expected packets left in the queue at the end of the test are not looked at in `check_phase`.
3. More packets than expected pass silently (a condition like `if (q.size() > 0)`).
4. It returns without an error when `$cast` fails or an unknown packet arrives.
5. The length is not compared: a short or long packet passes if its first items match.
6. Data is compared with `!=` or `==`: with an X the condition `if (a != b)` may not hold and the error is missed. Right is `!==`.
7. The time of the first packet is not checked or has no reference.
8. The queue and the time of the previous packet are not cleared at reset.
9. The unit of the time from the VIP and the unit of the limit can differ.
10. An error is written with `uvm_warning`, `uvm_info` or `$display` instead of `uvm_error`.
11. The number of comparisons is not counted, or the message does not say which requirement was checked.
12. Messages or comments are not in English.

# 3. Code with the fewest changes
If 11 is the only gap, write no code and recommend `/add-req-ids $1`: there a script changes the messages and nothing else.
Close only the gaps you found, do not rewrite comparisons that work. Put `// DV` at the end of every line you add or change.
- Requirement and counting: `` `uvm_error(<id>, <text>) `` of a check becomes `` `req_error("<Req ID>", <id>, <text>) ``. The message of a passed check becomes `` `req_info("<Req ID>", <id>, <text>, <verbosity>) ``. Where a passed check says nothing add `` else `req_passed("<Req ID>") ``. The first line of the file is `` `include "req_macros.svh" ``.
- Packet that never comes: `packet_watchdog`, as described in the comment at its top. Write times as plain numbers in microseconds (`0.2` for 200 ns), not `2.1us`.
- Left over: `uvm_error` in `check_phase` if the queue is not empty.
- Do not change limits and expected values, leave a `DIFFERENCE` to me.
- Translate the messages and comments of the file into English, without changing what they say.

At the end recommend in one sentence: should this file stay, or should a new one be written with `/write-subscriber`, and why. If it is based on `base_packet_subscriber` it can be tested on its own before the lock: `/test-checker <instance name> <Req IDs>`.

Answer in Turkish.
