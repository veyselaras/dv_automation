---
description: "Drafts the parts a known technique needs in this project, for one interface. Usage: /use-technique packet-end-flag spi tb/spi_subscriber.svh"
agent: drafter
---
Prepare this project for the technique `$1`. For: $2

1. Load the skill `technique-$1`. Read all of it, the traps and the experience, too.
2. Which parts does it have (interface, subscriber, base test, `prompt/tasks.svh`, test)? For each part find the place in this project: read the files I named, search names with the shell tool: `tools/technique.sh where <name>`. If a part is there already, say where and leave it out.
3. Write the missing parts into one file: `code_drafts/$1_<interface>.svh`. In front of each part:
   `// PLACE: <file>, after line <n>: <the text of that line>`
   Use the names of this project instead of `<...>`. Do not copy whole files.
4. The part for `prompt/tasks.svh` is the signature with a comment that says what the task waits for, its upper limit, and that it does not check. Without this line the AI must not call the task.
5. Go through the traps of the technique once more, with the code you have written.

Rules:
- Next to every name of the project or the VIP write where you saw it: `// source: file:line`. If you did not see it, list it as `NOT FOUND:`.
- You do not change the testbench, I put the parts into their places.
- Comments and messages are in English.

Report in Turkish: a table with part | file and line | new or already there. Then what has to be locked again (`tools/lock.sh`), and how I can see in one short simulation that it works: which signal in the waveform, which line in the log.
