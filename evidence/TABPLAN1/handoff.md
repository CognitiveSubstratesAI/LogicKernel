# TABPLAN-1 handoff (doc and comment edits only; no Julia run, no push)

Base e6530bd16 (wip/tabplan). Plan: evidence/TABPLAN/plan.md sections 0, 1, 5 step 1.

## Changed (comments, docstrings, docs only)
- src/pl-supervisor.jl header: "refuses S_TABLED by name" now says S_TABLED runs since TAB1 TB3.
- src/pl-wam.jl line 10, src/pl-vmi.jl line 9 (PIN1 ledger): the S_TABLED/S_TRIE_GEN/T_DELAY hunks are ported, each has a body, none has an owners row.
- src/pl-tabling.jl: PIN1 ledger line 10 and the file header ("nothing of the tabled evaluation", "TAB1 (NOT STARTED)") re-stated to plan section 1: the single-thread evaluation is coded (TB0-TB9, TR1-TR4); TH1 (the O_PLMT half, 14 `tbl_refuse` sites) is left for a later piece.
- docs/architecture.md: PIN1 step C item (T1-T5 line, formerly "S_TABLED stays the named refusal at pl-wam.jl:5068") gets a status sentence; the line naming the four TAB1 rows gets a "since left" note; the T3 section (S_TABLED NAMED REFUSAL text), its item 7 and the WRAP1 sentence at the section's end are marked as the state at that time. All outside the generated blocks.
- docs/r2_owners.tsv: the NOTE (3rd column) of `refusal:src/pl-wam.jl::PL_next_solution_guarded::the VM instruction $(codeTable(thiscode).name)` no longer says S_TABLED removes the site; the key and owner (TAB1) are unchanged.

## Generated block: nothing to regenerate for this edit
docs/r2_owners.tsv is HAND-EDITED (its own line 1), not generated; the generated R2 block of architecture.md (tools/r2_status.jl) prints the KEY of a row (line ~2678 "| TAB1 | 1 | 0 | 1 | `refusal the VM instruction ...`"), not the note, and no key changed. The cfile:pl-tabling.c row is already gone from the table. So `julia tools/port_check.jl --write-inventory` is not needed for this commit; if the gate shows INVENTORY-DRIFT or code-DRIFT, run it then (I ran no Julia).

## Left as is (listed, per the brief)
- The runtime string `the VM instruction $(codeTable(thiscode).name)` ("V4b and later") at src/pl-wam.jl:3365 (the NotPortedError after `@vmi_dispatch`): it is the key of the owners row, so it stays.
- src/pl-cont.jl:12 says the tabling branches "were refused by name ... until TB2c": already past tense, correct, untouched.
- Whether the dispatch fallthrough still catches any instruction (which instruction has no body) was not measured: the row note says only that S_TABLED is not one. Question for the gate: if the fallthrough is unreachable the row could leave the table (the owners file removes a row only with its site).
- Older sections of architecture.md that narrate the S_TABLED refusal as history (TB-era text) beyond the four sites above were not rewritten.

## Checks
- diff scanned for the D-0164 terms and for the withheld words: none added. Every src/ change is a comment line.
- Not run: fmt, check (comment-only; the gate runs them), Julia.
