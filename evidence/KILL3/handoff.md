# KILL3 handoff (worktree ~/code/lk-lane-kill3, branch wip/kill3-s04e, base 75d8d7e38)

Edit-only: nothing was run (no daemon, no julia, no warm.sh). Every expected value is derived from the C control flow (pin 18168e629eab) and the Julia source
read in this step; each row is UNRUN. No src/ edit, no tools/mutants edit: each test file is already in the TARGETS of its mutant list. Raw table: VERDICTS/s04e9.tsv.

## Commits

| Survivor | SHA | Test file : row id | Kill or equivalent |
|---|---|---|---|
| THRA23 A23-M23 | 4b3e9bb24 | test/core_lang/test_thra23_swipl.jl : "THR-A23 r09 save_thread writes the handle number in hex" | KILL row |
| S02ENG ENG-M48 | 782194ffc | test/core_lang/test_s02_eng_swipl.jl : "S02-ENG r08 interactor_post_answer clears interactor.thread ..." | KILL row |
| QLFB6 QLFB6b-P1 | d89a7a4d4 | test/core_lang/test_qlfb.jl : "KILL3 loadPredicate: an `L` entry inside the record asserts its `$included/4` fact" | KILL row |
| QLFB8 QLFB8-P3 | 1a38ccafc | test/core_lang/test_qlfb_save2.jl : "saveWicClause / loadPredicate round trip: head arguments beyond Int64 (H_MPZ with a true big integer; QLFB8-P3)" | KILL row |
| QLFB7 QLFB7-X2 | e33c7bf41 | test/core_lang/test_qlfb_save.jl : "saveXR on a term type that tags no integer: the tagged range bounds the XR_INT (QLFB7-X2)" | KILL row |
| MUTEX1 MUTEX1-init-call-dropped | 448ed8033 | test/core_lang/test_mutex1.jl : "MUTEX1 r11: initMutexes registers the blob type itself, and makes a new table" | KILL row |
| THR-A7 A7-M21 | (this handoff's commit) | evidence/KILL3/equiv.md | EQUIVALENT (src/pl-trace.jl:659) |
| THR-A11 A11-M32 | (this handoff's commit) | evidence/KILL3/equiv.md | EQUIVALENT (src/pl-read.jl:1819) |

## Per survivor

### A23-M23 (save_thread writes the number in base 10)
Why it survived: r04 only saves handle number 1 (hex and decimal agree). Row r09 creates 16 handles, saves the eleventh (engine id 12, 0xb) and sixteenth
(engine id 17, 0x10) with report_error on in the boot session, and reads user_error: `Cannot save reference to <thread>(12,0xb)`, `...(17,0x10)`, and `<engine>(17,0x10)`
for a handle flagged TH_IS_INTERACTOR. Mutant: `11`, `16`. C: `%p` (pl-thread.c:1637-1639). Reach: the mutated line is in `save_thread`, called by the file's r04 and the new r09 (the A24 file does not call it).
First-run risk: low, the stream plumbing is r04's own (`set_standard_stream!`, `setPrologFlagMask!`, `bootsession`).

### ENG-M48 (post_answer: `th.interactor_thread = nothing` dropped)
Why it survived: r03 already reads `th.interactor_thread === nothing` after engine_next, but the main thread of the fixture database has no handle (`info.symbol == 0`), so
`thread_symbol(ld)` is `nothing` on entry and the field is `nothing` with or without the clear. Row r08 gives the main thread's record a handle
(`create_thread_handle(gd, ld.thread_info)`), asserts `thread_symbol(ld) !== nothing` (the row is not vacuous), then reads the field after engine_next/2 for an answer, the last answer,
an exception, and after engine_post/3. Mutant leaves the caller's symbol in it. First-run risk: medium-low: `create_thread_handle` on the main record (it returns the existing
handle when `info.symbol != 0`, otherwise makes one: both give a symbol); if `ld.thread_info` has `is_engine == false` (main), `thread_symbol` returns the blob term.

### QLFB6b-P1 (loadPredicate does not read an `L` record)
Why it survived: the one existing row (test_qlfb.jl, loadPredicate testset, `'Z','L'` + a version 68 entry) is read through by the loop (the C `switch` has no default, upstream
and port read on), and no row reads the asserted fact. C: pl-qlf.c:1457-1459 `case 'L': loadInclude(state, false); continue;`. New row: `qk3p/0` with clause, `L` + a
version 72 entry (`/s/kp.pl` line 77, file `/s/kf.pl`, time 2.25), clause, `X`, 0x55. Asserts: the call answers true with the stream at 0x55, exactly one new `system:'$included'/4` answer
with `'/s/kp.pl',77,'/s/kf.pl',2.25`, and the second clause's line (2) and code. Helpers `_qx_*`, `_q5_*`, `_q6_op`, `_rcall` are the file's own. First-run risk: medium:
the clause header layout is copied from the `cls` helper of the loadPredicate testset; the `$included` query copied from the "loadInclude non-skip" testset.

### QLFB8-P3 (`_qlf_literal_bigint` test inverted)
Why it survived: `bigint_value(lit)` of an Int64 literal equals `BigInt(int64_value(lit))`, and the existing H_MPZ row writes numbers inside Int64 only. New testset on the reference
type (payload holds BigInt in this file): head `qr9(2^63, -2^63-1, 10^40, -10^40)` and a mixed `qr10`, through `_s8_family` (compile, save, load, compare). Mutant sends a true big
integer to `int64_value`, which throws. Asserts the compiled literals include at least one integer that is no Int64 (non-vacuous). First-run risk: medium: that `compileClause` emits `H_MPZ`
with a BigInt literal for a head argument (the `ops` check in `_s8_family` asserts it), and that load rebuilds an equal literal (`_s8_lits` comparison). On the `alt` term types a BigInt payload may be
refused by `_rg`; if the dispatcher sees that, the row needs a guard on `LK_TERM_IMPL`, report it.

### QLFB7-X2 (saveXR: upper bound of the tagged range dropped)
Reach, by reading (the brief asks for it): the mutated line `i !== nothing && PLMINTAGGEDINT <= i <= PLMAXTAGGEDINT` (src/pl-qlf.jl:3955) is reached only when `_untagged_int(ld, xr)` answers
a value, and src/pl-fli.jl:673-680 returns `nothing` at once when `_holds_payload(T, Int64)`. The target file test_qlfb_save.jl builds `_R` with the default payload
`Union{Int64, Float64, String}`, so on the reference type the condition is never evaluated (and the survivor was recorded as "reach unknown"). The new row uses
`Term{Union{BigInt, Float64, String}}` (the fixture of the AV3-W4 row) with `PL_global_data{TB}()`: integers inside the tagged range (5, -5, both ends) are value-table words
(asserted `!isTaggedIntW`) and are written as `XR_INT`; integers above PLMAXTAGGEDINT (+1, 2^62, typemax) and below PLMINTAGGEDINT (-1, typemin) raise the `assert(0)` error of pl-qlf.c:2570-2573.
Mutant writes the upper ones as XR_INT instead of raising. First-run risk: medium: the fixture's `loadXR` for XR_INT goes through `mk_gnd(TB, ::Int64)` (BigInt, src/default_term.jl:163) and
`_word_of!`; the row builds its own reader and writer states of `wic_state{TB}`.

### MUTEX1-init-call-dropped (`initMutexRef(gd.atoms)` -> `nothing` in initMutexes)
Why it survived: `setupProlog` calls `initMutexRef` first (MUTEX3), so on every database the call inside `initMutexes` finds the type registered. Row r11 uses the file's `_gd_ld()`,
removes the `mutex_blob` registration from `gd.atoms.types`, calls `LK.initMutexes(gd)` directly, and asserts the registration is back (name atom `mutex`, negative rank, one record), the
`mutex_table` is a new object, a second call adds no record, and an anonymous mutex is a blob of the registered type. Mutant: no registration, `=== nothing` fails. C: pl-mutex.c:745-751.
First-run risk: low-medium: the row empties the registration of a database that already holds mutexes; the final `_anon(ld)` check is the one that could trip (lookupBlob of the new record);
if it does the first seven assertions still decide the kill.

### A7-M21 and A11-M32: EQUIVALENT, see evidence/KILL3/equiv.md
A7-M21: `0 <= value_pc` only differs at `value_pc == 0`, where the mutant answers `0 - 1 = -1` and the original `-1`.
A11-M32: `scan_decimal_mpz` restarts at the number's start and recomputes `grouped` over the whole number, so the passed flag is dead.

## What the dispatcher runs (per file, the three term types, then pkgtest_way)

`tools/warm.sh file <f>` takes the term-type variants as the dispatcher's gate order has them (reference, alt, alt_interned); for each of the six files:

```
tools/warm.sh file test/core_lang/test_thra23_swipl.jl
tools/warm.sh file test/core_lang/test_s02_eng_swipl.jl
tools/warm.sh file test/core_lang/test_qlfb.jl
tools/warm.sh file test/core_lang/test_qlfb_save2.jl
tools/warm.sh file test/core_lang/test_qlfb_save.jl
tools/warm.sh file test/core_lang/test_mutex1.jl
```
(each on all three term types, as the gate order says: LOGICKERNEL_TERM=reference, alt, alt_interned), then `tools/warm.sh fmt`, `tools/warm.sh check`, `test/test_type_discipline.jl`, and
one at a time `tools/pkgtest_way.sh <file>` for the six files. Mutant debugging, one at a time only: mutate_drive with the ids A23-M23, ENG-M48, QLFB6b-P1, QLFB8-P3, QLFB7-X2, MUTEX1-init-call-dropped
(their lists THRA23.py, S02ENG.py, QLFB6.py, QLFB8.py, QLFB7.py, MUTEX1.py already target these files; the A7/A11 lists need nothing).

## State

All six rows and equiv.md are committed. Not run. fmt not run: the long comment lines at the heads of the new testsets follow the files' own style; the Julia code lines are within the formatter's margin as far as read.
Daemon: this step used none; the dispatcher owns the registry.
