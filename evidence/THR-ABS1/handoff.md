# THR-ABS1 handoff: a NAMED allowlist of abstract struct fields (audit D-1282 (1))

## STATE
Code and test written on wip/thr-t18 (stacked on 23d57e044). No src change, no struct change (no daemon restart needed).
Files: test/static_analysis_gates.jl (`ABSTRACT_FIELD_ALLOWED`, `abstract_fields_beyond`; `nonconcrete_fields`, `field_type_ok`
unchanged), test/test_type_discipline.jl (the field gate now runs `abstract_fields_beyond(LogicKernel)`; one new fixture testset).
`ANY_ALLOWED` stays EMPTY (a test line pins it).

## The four entries (key => declared type; the cycle line is in the table)
| key | declared type |
|---|---|
| thread_dcell.ld | AbstractLocalData |
| PL_thread_info.thread_data | Union{Nothing, AbstractLocalData} |
| thread_state.main_messages | Union{Nothing, AbstractMessageQueue} |
| PL_local_data.thread_messages | Union{Nothing, AbstractMessageQueue} |
Note on the two queue fields: the cycle of the brief is exact for `ld` and `thread_data`. For the queues the reason says what the
source shows: `message_queue{T}` is defined in pl-thread.jl, after pl-incl.jl (`thread_state`) and pl-global.jl (`PL_local_data`),
which hold it; `AbstractMessageQueue` (pl-incl.jl:4054) is the forward reference.

## (ii) READ SITES (git grep over src/, `# allow-grep-search`, list in ~/backups/lk-reports/abs1_reads.txt; every other `.ld` hit is another struct: wrappedIO, compileInfo, argv, read_data, write options, dict cursor)
thread_dcell.ld (reads of cells): pl-thread.jl:4018 `c.ld::PL_local_data{T}` TYPEASSERT. Creation pl-thread.jl:3648 `thread_dcell(ld, ..)` with `ld::PL_local_data{T}` (a write). No other read.
PL_thread_info.thread_data:
| site | kind |
|---|---|
| pl-thread.jl:198 | `!== nothing` test |
| :200, :2574 | write (`= nothing`) |
| :694 | `@assert !== nothing` test |
| :695 | READ WITHOUT narrowing: `TLD_set_LD(info.thread_data)`; the callee's parameter is `Union{Nothing, AbstractLocalData}` (same abstract type, no dispatch on the concrete type), so it is a pass-through; NO typeassert. REPORTED, src not edited |
| :776, :2597, :2684 | TYPEASSERT `::PL_local_data{T}` |
| :823, :1545, :1550, :2963 | `=== / !== nothing` test |
| :1553 | TYPEASSERT `(info.thread_data::PL_local_data{T})` |
| :2714-2715 | `od = oinfo.thread_data` then `od === nothing \|\| (ldold = od::PL_local_data{T})`: nothing test + TYPEASSERT |
| :3000-3001 | `isa PL_local_data{T}` narrowing |
| :3522-3523 | `=== nothing \|\|` test + TYPEASSERT |
thread_state.main_messages: write :159; read :1551 (value flows to `msgs`, tested `=== nothing`, returned `msgs::message_queue{T}` at :1561: narrowed at the use); read :1821 (same: `msgs === nothing ? nothing : msgs::message_queue{T}` at :1823).
PL_local_data.thread_messages: write :742; reads :1553 (via the :1561 typeassert on `msgs`), :1819 (:1823 typeassert), :2572 (`q === nothing \|\| destroy..(q::message_queue{T})`: nothing test + TYPEASSERT).
Result: one read without a typeassert / isa / nothing test: pl-thread.jl:695 `TLD_set_LD(info.thread_data)` (pass-through into a parameter of the same abstract union type; the asserted `!== nothing` is on the line above). The dispatcher decides.

## (iii) mutation evidence
Verdict-level, through the same extractor (`nonconcrete_fields`, via `abstract_fields_beyond`), on the planted fixture
`_TD_FIELD_FIXTURE` (testset "fixture: the abstract-field allowlist fails a fifth field, a stale entry and a changed type"; the
extractor's side is asserted non-empty and the list's side is non-empty in every row):
- fifth unlisted abstract field: the full list passes, the list minus `Bad4.d` gives `["abstract field: Bad4.d::Union{...}"]`, the empty list gives all four.
- stale entry, field gone (`Bad9.z`): `"Bad9.z: listed, but not an abstract field of the module"`.
- stale entry, field no longer abstract (`Good.e::Int`): the same line.
- declared type changed (`Bad2.b` listed as Number): `"Bad2.b: declared Real, the allowlist says Number"`.
Real tree: `abstract_fields_beyond(LogicKernel)` is empty and `nonconcrete_fields(LogicKernel)` has exactly the 4 listed keys
(the printed type strings match the table; no `LogicKernel.` prefix is printed, the module-prefix strip is a no-op there).
No mutant was run against src structs (the fixture rows are the mutants of the gate; a src change would need the 6-minute file run again).

## Commands run (warm daemon of lk-thr-t18, unit logickernel-warm-e1902496)
- `tools/warm.sh file test/test_type_discipline.jl`: 57 pass / 57, 6m15s, no Warning or SKIP lines (log: ~/backups/lk-reports/abs1_run1.log is empty, the summary is in the task output).
- `tools/warm.sh fmt`: rewrote test/test_type_discipline.jl (Blue-clean after).
- `tools/warm.sh check`: PASS in 846s (stages source_greps, term_scopes, meta, inert, format, port_check, manifest 7114 entries); the two Blue warnings are evidence/F1B and F2 templates, not this change.

