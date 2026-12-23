# WAM2 handoff (edit-only; worktree ~/code/lk-lane-wam2, branch wip/wam2 from 6852d28f65f2f4cd2a2890f22004389d76a6f6ae)

State at the forced hand-back (context cap 150k). Pieces 1-3 are COMMITTED; test file, mutant list and cost rows are WRITTEN BUT UNCOMMITTED (the cap hook
blocked the commit call). Nothing was run (no fmt, no check, no Julia).

## Commits on wip/wam2
- eb6e7d376 PL_can_yield, print_unhandled_exception (pl-wam.c) + manifest rows
- 257f5bf4e PL_sigaction, pl_sigaction_t, SIG_USER_OFFSET, emptyStack, gcPolicy (pl-setup.c) + manifest rows
- a8c7ec17c enlargeMinFreeStacks, pl_spy, pl_nospy (pl-trace.c) + manifest rows

## UNCOMMITTED in the worktree (next agent: fix one thing, then commit)
- test/core_lang/test_wam2_swipl.jl (new; header `TERM TYPES PER CHUNK: ALL — src/pl-wam.jl, src/pl-setup.jl, src/pl-trace.jl`; testsets: PL_can_yield,
  print_unhandled_exception, PL_sigaction, emptyStack/gcPolicy, enlargeMinFreeStacks, $spy/$nospy). Pins from swipl 10.1.20 (queried): `'$can_yield'` no; `$spy(p)`
  prints spy(p) once (informational), second silent; `$nospy(p)` prints nospy(p) once; `$nospy(q)` raises existence_error(procedure,q); `$spy(q)` fails silently; debug flag true.
- tools/mutants/WAM2.py (48 mutants, every `old` counted EXACTLY once by a python check). ONE FIX OWED: mutant `WM-E6` carries a wrong
  `equivalent="unchecked: BOOLEX_FALSE must exist ..."` line: delete that keyword (BOOLEX_FALSE exists, src/pl-incl.jl:654); the mutant is killable (the test
  asserts `== LK.BOOLEX_TRUE`).
- test/pkgtest_costs.tsv and test/unit_costs.tsv: one row each, `core_lang/test_wam2_swipl.jl 3.0` after test_walks_cells (a GUESS: say so in the commit message;
  unit_costs.tsv's header says "never hand-edited": drop that row if the dispatcher prefers).
- Commit these four paths in one commit "ADDED: test_wam2_swipl.jl, WAM2 mutants and cost rows [WIP, unrun]" (cost values are guesses).

## Risks the first Julia run may expose (nothing ran)
- `_w_db()` is `_rdb_unbooted(((wy,nothing),(wp,nothing)))`: unbooted printMessage fallback pushes 3 entries on `ld.messages` per message (`:error`, text, term, "\n");
  the test counts messages by the canonical text of the term entry. If `print_message/2` is defined on the unbooted DB the message counts fail.
- `PL_open_query` of `wy` without `PL_next_solution`, then `PL_close_query`: assumed fine; `PL_new_term_ref` as the dummy `args`.
- `enlargeMinFreeStacks` on an unbooted DB calls `shiftTightStacks!` -> `clear_unused_stack`: expected `BOOLEX_TRUE`; `gd.stacks_params[1..3]` words.
- PL_sigaction rows assume `initSignals!` leaves slots 40..64 and 39 free (flags 0) on `setupProlog`, and `gd.signals_handlers` has 64 entries.
- manifest rows (`_manifest_wam2`): `LK.pl_sigaction_t{T}` constructor row `Tuple{}`; PL_sigaction row is on concrete args.
- Long code lines in the test were wrapped by hand; `tools/warm.sh fmt` will refit.

## Design notes kept (decisions made in the code)
- PL_sigaction takes `handlers::Vector{sig_handler{T}}`, returns the signal, -1 (EINVAL) or -2 (EBUSY). Upstream's `if (!sh)` cannot hold; Julia returns -2 when the
  sig 0 search finds no free slot (DIVERGES in the marker).
- emptyStack zeroes `gced_size` only (not wired into `emptyStacks!`); gcPolicy compares the policy record by identity with `ld.gc.global_policy` / `trail_policy`.
- enlargeMinFreeStacks: bytes in, words stored in `gd.stacks_params`, trail slip copied; NOT wired into `debugmode` (its comment names that deferred).
- pl_spy / pl_nospy: UNREGISTERED in pl-ext.jl `foreigns` (boot-image pin step's; a new entry changes the system predicate count).
- Skipped in pl-wam.c: PL_query_data, PL_set_query_data, protect_var (on wip/wam1), getProcDefinitionForThread (needs LocalDefinitions). Skipped in pl-setup.c:
  `$set_prolog_stack` (ported), handleSigInt (Windows only). Skipped in pl-trace.c: restoreStandardStreams (callee has no twin).

## Gate steps left (a later Julia step)
`tools/warm.sh fmt`, `check`, the new test file on all three term types, `test/test_type_discipline.jl`, `tools/pkgtest_way.sh test/core_lang/test_wam2_swipl.jl`,
mutants push (`mutants/WAM2` at the WIP SHA), branch-gate, D-0164-term grep, then `gate/wam2` and `mutants/WAM2` at the SAME SHA.
