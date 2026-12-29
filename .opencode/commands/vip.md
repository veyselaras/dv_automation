---
description: "Answers a question from the documents, sources and examples of the VIP, with page and line. Usage: /vip how is a single AXI4-Lite write started"
agent: drafter
---
Question about the VIP: $ARGUMENTS

Documents that were indexed:

!`tools/vip.sh list`

1. Search with `tools/vip.sh find <2 to 4 words>`, in English also if the question is not: use the words that the document or the code would use. If the result does not fit, try the name of a class, a protocol term or another word, at most 6 searches.
2. Open the place that fits best with `read`: about 60 lines, starting 15 lines before the line of the search. The answer is often on the next page: read on if it is not complete.
3. Check it against the installed version: do the class, the fields and the functions really exist in the sources (`tools/vip.sh class <name>`), and is there an example that uses them the same way? If document and source differ, the source counts, write the difference.
4. If this project already uses this part of the VIP, look for the call that works there and compare.

Format of the answer:
- The answer, at most 10 lines
- The shortest code that shows it, if the question is about code. Only names you saw, with `// source: file:line` behind them. A value the project must fill in is written as `<...>`
- Sources: for a PDF its name and page, for HTML the file and the heading, for code file:line
- `NOT FOUND:` what you could not find, and the words you searched for

Do not write a file. Do not answer from memory: names differ between versions of a VIP. If the search finds nothing, say so.

Answer in Turkish.
