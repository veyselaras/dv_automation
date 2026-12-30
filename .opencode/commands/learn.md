---
description: "Remembers a way of doing things of your team, so that the AI uses it when it is needed. Usage: /learn <how you do it, in your own words> <files where it is used>"
agent: drafter
---
I tell you about a technique: a way we do something in our testbenches or tests that will be needed again. Write it down, so that you know it in every later session. I approve it, then it is in your list of skills.

The technique, in my words (or only files: then find the techniques in them yourself, at most 3, one file each):
$ARGUMENTS

1. Read `prompt/technique_template.md`: the format, and a complete example.
2. Find it in the code. Search the names I use (signals, tasks, classes) with the shell tool: `tools/technique.sh where <name> <name>`. It shows the places in the testbench and in the tests. Read them, about 40 lines around each, and the files I named. Follow the technique from end to end: who finds the event, how it is passed on, who waits for it, who takes it back.
3. If I named no file and the search finds nothing, write it from my words alone, put `// NEW:` above the code, and say so in the report.
4. Is one of your `technique-...` skills already about this? Load it. If it is the same way, write the improved version under the same name instead of a second one.
5. Separate what is always the same from what belongs to this interface. The first is the technique. Names of the interface become `<if>`, addresses, limits and Req IDs become `<...>`.
6. Write the file `code_drafts/techniques/<name>.md`. The most important line is `use when`: the situation in the words of a test case ("the test has to go on when the last data of a packet has arrived"), not the solution ("uart_end"). You will see only this line when you decide whether to open it.
7. Traps: go through these questions and write down what applies. What if the event never comes? What if it is still there from the time before? What if it comes before the test waits for it? What does a reset in the middle do? Does the DUT see the signal? Two writers?
   If our code falls into one of these traps today, describe the way that avoids it, mark that line with `// NEW:` and tell me in the report: `OUR CODE: <file:line>: <what can go wrong>`.
8. The code for the test only calls tasks. What waits for a signal goes into a task of the base test, with an upper limit.

If you are not sure what I mean, ask me at most 2 questions before you write.

Report in Turkish, short: how you understood the technique in 2 or 3 sentences, what you generalized, what you did not find (`NOT FOUND:`), the `OUR CODE:` lines.
The last line is the next step, for the terminal: `tools/technique.sh approve <name>`
