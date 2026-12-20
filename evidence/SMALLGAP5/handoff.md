# SMALLGAP5 handoff (edit-only; nothing run: no Julia, no fmt, no check; worktree ~/code/lk-lane-smallgap5, branch wip/smallgap5 off 202366c80)

Scope (dispatcher note): pl-wam.c (4 names) and pl-atom.c (3 names) only. pl-attvar.c and pl-modul.c belong to SMALLGAP3
(wip/smallgap3 ace99ec01: on_attvar_chain and wakeup_state_exception written, unallocProcedureSymbol/unallocList (c)).
No attvar or modul file was touched here.

## Sorted names

### (b) written, 2 functions (commit 5d4cfd08a)
- pl-wam.c `debug_yield` -> `debug_yield(ld, port)` in src/pl-wam.jl (before "last-call arguments"). Returns `PL_S_YIELD_DEBUG`.
- pl-wam.c `is_yieled_exception` -> `is_yieled_exception(ld, ex)` in src/pl-wam.jl (before `uncachableException`).
  It CALLS `wakeup_state_exception` (SMALLGAP3, wip/smallgap3 ace99ec01): this branch needs that one below it. Alone it loads
  (late binding) but JET/check and the test of `is_yieled_exception` fail until then.
- State they read, added: `queryFrame.yield_wstate::wakeup_state`, `queryFrame.yield_term::Int` (src/pl-incl.jl; constructor row in
  `_grow_pool!`, src/pl-gc.jl; reset in `PL_open_query` as pl-wam.c:3055), `PL_local_data.trace_yield_port::Int` (src/pl-global.jl:
  field after depth_info_reached, and its `0` in the constructor), constants `YIELD_TERM_FOREIGN`, `YIELD_TERM_DEBUG` (src/pl-wam.jl),
  `PL_S_YIELD_DEBUG = 254` (src/SWI-Prolog.jl). A changed struct restarts the warm daemon. Manifest rows: test/static_analysis_manifest.jl
  next to `dbg_except_discard_frame`.
- No caller: the debugger's yield helpers (pl-vmi.c `debug_call_continue` and four others, the resume branch pl-wam.c:3884) have no code
  yet, and no query of the kernel opens with `PL_Q_ALLOW_YIELD`.

### (c) declared-equivalent candidates (nothing deleted; AUDIT RULE D-1443 table, per function)
| name | Julia construct (file:line at 5d4cfd08a) | test / probe |
|---|---|---|
| pl-wam.c `API_STUB` (macro, :366, generates the exported no-LD wrapper of `PL_open_foreign_frame`) | `PL_open_foreign_frame(ld)`, src/pl-wam.jl:646 (one function, `ld` is the argument) | test_smallgap5.jl testset "API_STUB" (open, nested open, close; lTop back to the frame base); NOT RUN |
| pl-wam.c `FOREACH_VMH` (macro, :3500, builds the helper-argument structs) | the helpers' arguments are locals of the run loop named for the helper, src/pl-wam.jl:3379 (DIVERGES) and :3408 | no test yet beyond every run-loop test; no dedicated probe possible (a macro) |
| pl-vmi.c `VMH` (macro keyword, :195 the first use `VMH(wakeup, 0, (), ())`; mkvmi.c:190 reads a line that starts `VMH(` and sets `is_vmh`; pl-wam.c:3454 `#define VMH(Name,na,at,an)` = `_VMH_DECLARATION` + a braced prologue, closed by `END_VMH` :3457; 56 uses at the pin) | the keyword has no Julia function: each use is an `@label` of the run loop under its own `# PORT: pl-vmi.c <name>`; the first one, `wakeup`: marker src/pl-wam.jl:5218, `@label wakeup` :5222, `@goto normal_call`, its VMH_GOTO sites are `@goto wakeup` (src/pl-wam.jl:5210 at `check_wakeup`, :6953); the keyword and its use are explained in the comment src/pl-wam.jl:5213-5217; the list upstream's `FOREACH_VMH` iterates is `FOREACH_VMH` src/pl-wam.jl:4378 | test/core_lang/test_attvar_wakeup.jl testset "B_UNIFY_VC wakes an attributed variable bound to a constant without a word (AV3-W4)" (:858: the hook runs through the `wakeup` label) and "the run loop's check points and the non-waking rows" (:799); NOT RUN |
| pl-atom.c `static_assert` (:233, compile-time check of the C `PL_blob_t` layout) | `struct PL_blob_t` (flags, name), src/SWI-Prolog.jl:462: no C layout, the statistics live in the database | test_smallgap5.jl testset "static_assert": `fieldnames(PL_blob_t) == (:flags,:name)`; compile-time check, no run-time behaviour to compare; NOT RUN |
| pl-atom.c `track_atom` (:1108, `$track_atom/2`; guard `#ifdef O_DEBUG_ATOMGC` pl-atom.c:1060-1132 and :2939-2941, defined only by a Debug build, cmake/BuildType.cmake:135; REFUSED, see evidence/TRACKATOM1/refusal.md) | the kernel registers no such predicate: `PL_predicates_from_atom` src/pl-fli.jl:2284 (table has no `$track_atom`) | probe evidence/SMALLGAP5/probe_track_atom.pl/.out (swipl 10.1.20: current=no, defined=no, call -> `existence_error(procedure,'$track_atom'/2)`); test_smallgap5.jl testset "track_atom" (live swipl when on PATH + kernel `catch/3` answer); NOT RUN |
| pl-atom.c `atom_generator_create_key` (:2609, `pthread_key_create` for a thread with no Prolog engine) | none on THIS base: `atom_generator` is written on wip/atomgap1 (src/pl-fli.jl:2066 there) with an explicit `generator::Ref{Int}` cursor, every call has its engine `ld` | no test yet (atom_generator is not on this base). Counts only once wip/atomgap1 is below |

Platform candidates: none. Group (a): none (no code under another name found).

## Owed (next agent)
1. `tools/warm.sh fmt`, `check`, per-file runs of test/core_lang/test_smallgap5.jl on all three term types, `test/test_type_discipline.jl`,
   `tools/pkgtest_way.sh test/core_lang/test_smallgap5.jl`; push `mutants/SMALLGAP5` and `gate/smallgap5` at the same SHA after the branch-gate. First look: the
   positional constructors (`queryFrame{T}(` in src/pl-gc.jl `_grow_pool!`, `PL_local_data{T}(` in src/pl-global.jl:1049) for the two added slots; the test's
   `_rcall(...; at=...)` closure needs `ld.query` valid; the `_sg5_swipl` helper.
2. Stack on wip/smallgap3 (wakeup_state_exception) before running.
3. Mutants: tools/mutants/SMALLGAP5.py (13 rows, plan OK, every `old` once) is written; check it is committed (see git log).
4. Cost rows owed (never hand-edited): test/pkgtest_costs.tsv and test/unit_costs.tsv for test/core_lang/test_smallgap5.jl.
5. docs/port_inventory.md is generated: regenerate (pl-wam.c markers +2 plus YIELD_TERM_FOREIGN/DEBUG, SWI-Prolog.h PL_S_YIELD_DEBUG).
6. D-0164-term grep over diff and messages: the diff was grepped for the D-0164 terms and the absence wording by hand (one hit reworded); the final grep over the commit messages is OWED.
7. Not tested: the `st === nothing` fallback of `debug_yield` (no space), a pending wakeup list in `debug_yield` (saveWakeup is tested in test_attvar_wakeup.jl).

## Decisions for the audit
- Adding yield state to `queryFrame`/`PL_local_data` for functions with no caller: faithful to the pin, small; alternative is (c) "yield not kept (decision 1)", which D-1443 would not count as a replacement. Recommendation: keep.
- `API_STUB`/`FOREACH_VMH` are macros with no Julia meaning of their own: accept as (c) on the table above?
- Upstream findings: none found.
