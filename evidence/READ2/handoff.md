# READ2 handoff: pl-read.c, the next uncoded functions (swipl-devel 18168e629eab)

Lane ~/code/lk-lane-read1, branch wip/read1, BASE 7700893ab. Never pushed. No Julia process, no daemon, no gate command. NO CODE was
written: after the dedup below, 2 pl-read.c functions remain without a port anywhere, fewer than the 8 asked for, and both were
declined twice already for a stated reason (READ1, SURGE-S10). This commit holds the table only.

## How the list was made (each step is repeatable)
1. `git show 18168e629eab:src/pl-read.c` (7476 lines); every function definition (a column-0 `name(` whose next lines reach a column-0
   `{`, plus the `#define name(..) LDFUNC(name, ..)` set): 201 names, 10 of them `PRED_IMPL` bodies.
2. The `# PORT: pl-read.c <name>` markers of this branch and of wip/stacka, wip/gcplan1, wip/file1, wip/atom2, wip/sl1r2, then of the
   ref set that carries pl-read.jl work: wip/ar1-pin, wip/blob-read2, wip/replay-qq, wip/thra3, wip/surge-s10, wip/cla-misc1,
   wip/qqread2, wip/stack-cla1, wip/measure-23, wip/integ-5s, wip/thr-k1-clean2: 258 distinct marker names. A name search is NOT
   the test: the PRED_IMPLs carry markers of the form `# PORT: pl-read.c code_class as pl_code_class2_va`.
3. Left after the first set (this branch + the refs named in the brief): 40 entries: 28 named functions, the 10 `PRED_IMPL` bodies, and need_unlock,
   unlock (the table below lists all but the last two); after the second set: 2 (need_unlock, unlock).

## The 38 entries the main-based refs lack, and where each is coded
| C name (pl-read.c line) | coded on |
|---|---|
| PL_is_id_start 288, PL_is_id_continue 293, PL_is_uppercase 298, PL_is_decimal 303, PL_is_layout 308 | wip/ar1-pin, wip/thra3, wip/replay-qq |
| truePrologFlagNoLD 429 | wip/cla-misc1, wip/stack-cla1 (wip/port-q8 carries pl-write.c's twin) |
| initCharConversion 557, pl_char_conversion 566, pl_current_char_conversion 580 | wip/ar1-pin, wip/replay-qq |
| unify_ptr_location 1154, save_var_name 2111, varInfo 2179, clear_term_stack 4130, readValHandleConst 4217, ensureSpaceForTermRefs 4227 | wip/surge-s10 (gate/wip-surge-s10 427202c33) |
| parse_quasi_quotations 2489, is_quasi_quotation_syntax 2523, get_quasi_quotation 3255, read_qq_start 6274, read_qq_resume 6326, `$qq_open` 2446 | wip/ar1-pin, wip/qqread2, wip/replay-qq |
| checkASCII 3597, PL_put_term_from_chars 7292, PL_chars_to_term 7356, PL_wchars_to_term 7362 | wip/ar1-pin, wip/thra3, wip/replay-qq |
| read_blob_start 6024, read_blob_arg 6012, read_blob_end 5979, read_blob_resume 6051 | wip/ar1-pin, wip/blob-read2, wip/replay-qq |
| `$code_class` 7422 | wip/ar1-pin, wip/replay-qq (gate/stack-lanes1r) |
| the other PRED_IMPLs (537, 6972, 7132, 7153, 7180, 7271, 7278, 7285) | `$is_named_var`, read_clause/3, read_term/3,2, read_term_from_atom/3, atom_to_term/3, term_to_atom/2, term_string/2: on this branch (`PL_predicates_from_read`) |

So the list the gapscan cache gives for pl-read.c is the list of main: wip/ar1-pin (the engines/AR1 stack) already carries 21 of the 28 named
functions and `$code_class`, `$qq_open`; the other 7 (truePrologFlagNoLD and the six SURGE-S10 helpers) are on wip/cla-misc1 and wip/surge-s10.
Coding any of them again here would be a second copy that conflicts at the merge (the same file, the same lines).

## What remains uncoded: need_unlock (pl-read.c:1000), unlock (1006)
They write and test `rd->locked`, the one atom a reader keeps registered (`PL_register_atom` count) while a token's atom is in flight;
`free_read_data` releases it (:976), `start_pframe`'s compound and blob starts hand it over to `f->u.*.unlock` (:5929, :6028), and
`prepare_op`, `read_dict_end`/`read_dict_key`/`read_dict_start`, `simple_term` (:5215, :6136, :6210, :6406) call `Unlock`. The kernel
has no `PL_register_atom` (pl-file.jl:60, pl-locale.jl:161, 234, 263; pl-prologflag.jl:1059: "no atom garbage collection"), so the
register count the lock holds does not exist and `read_data` has no `locked` field (its header lists it NOT PORTED). A port would be
a field no function reads, a struct change at `read_data` (and its one constructor call, init_read_data) for no behaviour, and a
merge conflict against wip/ar1-pin, which edits the same struct for the quasi-quotation fields. READ1 (handoff, need_unlock) and
SURGE-S10 (handoff, "Blocked on: atom GC") reached the same decision. The two come with the atom GC step (a `locked` field, the six call
sites above, `free_read_data`'s unregister).

## Question for the dispatcher (numbered, a recommendation)
1. Port need_unlock/unlock now as a field-only pair (`locked::Union{Nothing,T}` on `read_data`, the six Unlock/NeedUnlock sites, a
   `free_read_data` reset), tested white-box? Option A: no, wait for the atom GC step (recommended: no behaviour, a struct change that
   conflicts with wip/ar1-pin and restarts the daemon). Option B: yes, as a ~2-function commit on top of wip/ar1-pin instead of
   main (so the struct edit lands next to the qq fields), not on this branch.
2. pl-read.c is otherwise done on the stack: the next lane step should pick another file. The gapscan refresh should read the markers of
   wip/ar1-pin and the open gate refs, not main alone, or it lists names that exist.
