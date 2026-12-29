---
description: "Drafts the adapter from a VIP transaction to the common type (packet_txn or bus_txn). Usage: /write-adapter /path/vip_folder tb/status_subscriber.svh"
agent: drafter
---
Write the adapter that converts the transaction broadcast by the VIP to the common type: `code_drafts/<class name>.svh`

VIP folder: `$1`
File that uses this transaction today (or the name of the VIP class): `$2`

What a script found in the VIP folder:

!`tools/scan_vip.sh $1 $2`

1. If `$2` is a file read it, then read `tb/dv_common/dv_adapter.svh`, `tb/dv_common/packet_txn.svh` and `tb/dv_common/bus_txn.svh`.
2. Choose the base class: `packet_adapter` for an interface that sends packets or frames, `bus_txn_adapter` for reads and writes with an address.
3. Make the mapping table: target field | field or function of the VIP | conversion | source file:line
   - packet_txn: data, start of the packet, end of the packet, err
   - bus_txn: dir, addr, data, resp
4. Do not use any field or function that is not in the list above or in a file you read. Open the definition of a member you are not sure about with `read`. What a member means (unit of a time, is it the start or the end) is often only in the document: `tools/vip.sh find <class> <member>`. If a row of the table has no source do not write the code, list it as `NOT FOUND:` and stop.
5. Write the adapter: only `convert()`. Add the lines for the env (create, name of the port, connect) as a comment.

Rules:
- For the start and end of the packet use first the functions that the existing file uses today. If several functions look like they do the same, write the difference in the report and ask me which one.
- Do not multiply the time by hand: `p.set_times(<start>, <end>, vip_unit_ps)`. If the unit of the VIP is not 1ns set `vip_unit_ps` in the constructor. Write how you know the unit, if you do not know it write `NOT FOUND: time unit`.
- If the port broadcasts a base class the adapter is built with that base type, `$cast` is done inside, and if the cast fails it gives a `uvm_fatal`. A silent `return` is forbidden.
- All items of the packet are transferred in the order on the line. If a burst does not fit into one `bus_txn` do not silently take the first data item, ask how to handle it.
- Data that contains X is not cleaned. If the VIP field has 2 states (`bit`, `int`, `byte`) the X is already lost, write this in the report.
- Some VIPs broadcast the same object again and again: make a new `create()` in every call, copy the values, do not keep the VIP object.
- Comments and messages in the file are in English.

At the end write: 3 things to look at by hand (are the content, start and end of the first packet in the log the same as in the waveform) and the line to look for in the log: `ADAPTER <name> received=<n> skipped=0`.

Answer in Turkish.
