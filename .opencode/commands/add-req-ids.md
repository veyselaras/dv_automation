---
description: "Says which requirement each message of an existing checker belongs to. A script then puts the IDs into its messages. Usage: /add-req-ids tb/status_subscriber.svh [REQ-DEMO-006 REQ-DEMO-007]"
agent: drafter
---
The logs of an existing checker do not show which requirement it checks. Fill in the list that says it for each message of the file `$1`. You do not change the checker: a script puts the IDs into the messages after I have approved your list.
Requirements I named, can be empty: $2

!`tools/req_ids.sh --list $ARGUMENTS`

1. Read `$1` completely. Then look at the condition of each message: what is compared with what, and with which value?
2. Look for the requirement that says exactly this. Above are the ones I named, or, if I named none, the ones with the most words in common. If none of them fits, search `req/` with `glob` and `read`.
3. Replace the `?` after the line number:
   - `error`, `fatal`: the ID of the requirement that is violated when this line runs. More than one only if the condition really covers all of them: `42: REQ-DEMO-006 REQ-DEMO-007 | ...`
   - `info`: an ID only if the line runs after a check has passed ("match", "ok"). Messages like "packet received" or "started" get `-`.
   - `warning`: an ID if it is about a requirement, `-` if not.
   - `-` also for errors of the testbench itself: a failed `$cast`, a missing configuration, a randomization that failed.
4. Leave the `?` if you are not sure. An ID in the wrong place is worse than none: the log would say that a requirement was checked that was not.
5. An ID that the list already shows was found next to the message in the file. Check it, too.

Change only what stands between the line number and the first `|`. Do not change the line `sha256`.

Report in Turkish, short:
- each line you left at `?`, with the requirements that come into question and what speaks for each of them
- `DIFFERENCE: line <n>` if a limit or value in the code is not the one of the requirement
- requirements I named for which this file has no check

The last line is the next step, for the terminal: `tools/req_ids.sh $1`
