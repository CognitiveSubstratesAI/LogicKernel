# VMIC1 handoff (piece C of evidence/VMIPLAN1/plan.md; base d85c974fd = piece B, wip/compplan1) — PARTIAL, UNCOMMITTED

Forced hand-back at the 150k context cap (hook). Edit-only, no Julia process, no push. NOTHING IS COMMITTED: the src and test
edits below sit in the worktree /home/shivaji1012/code/lk-lane-compplan1 (`git diff` shows them). The next agent finishes the
test rows and mutants, then makes the ONE UPSTREAM commit `UPSTREAM: pl-vmi.c unify_var_cont B_UNIFY_EXIT B_UNIFY_FF B_UNIFY_FV
B_UNIFY_VV B_UNIFY_FC B_UNIFY_VC slow_unify field (swipl-devel 18168e629eab)` and a DOC commit for this file.

## Upstream read (18168e629eab)
- pl-wam.c:216-220 `updateAlerted`: `ld->slow_unify = !truePrologFlag(PLFLAG_VMI_BUILTIN) || occurs_check != OCCURS_CHECK_FALSE`.
- Callers that matter: pl-trace.c:2254 `debugmode`, pl-prologflag.c:740 `setOccursCheck`, pl-pro.c:341/382 notrace/restoretrace,
  pl-thread.c:7002 (new engine). `set_prolog_flag(vmi_builtin, _)` does NOT call it (row vb20 = 0).
- pl-wam.c:1417 `callBreakHook` sets `LD->slow_unify = true` for B_UNIFY_VAR/FIRSTVAR breakpoints: DBG1's (D_BREAK), not here.
- pl-vmi.c 1173-1380: the seven labels read `LD->slow_unify`; the kernel's labels already had the slow paths (ported V9a).

## Coded (uncommitted)
1. src/pl-global.jl: field `slow_unify::Bool` after `alerted` (pl-global.h:521 order) + doc line; constructor value
   `(gd.prolog_flag.mask & prologFlagMask(PLFLAG_VMI_BUILTIN)) == 0` (updateAlerted's value for a new engine). LD layout change:
   the warm daemon restarts by itself.
2. src/pl-wam.jl `updateAlerted`: computes `ld.slow_unify` (upstream lines as comments); its DIVERGES comment updated.
   `_slow_unify(ld) = ld.slow_unify` (comment names the refresh points). The seven read sites carry `# if ( LD->slow_unify )`
   comments; unify_var_cont's DIVERGES text names the field. No new PORT marker (all seven had one) -> docs/port_inventory.md
   rows unchanged (setOccursCheck's DIVERGES line was REWORDED, not removed: count kept; the gate's --write-inventory confirms).
3. src/os/pl-prologflag.jl `setOccursCheck`: calls `updateAlerted(ld)` after the store, as pl-prologflag.c:740.
4. TEN test files wrote `ld.prolog_flag_occurs_check = …` directly and then ran VM code (a direct write is their stand-in for
   set_prolog_flag): each write is now followed by `LK.updateAlerted(ld)` (LKB in test_builtins_swipl.jl), 13 sites:
   test/db/test_clause_swipl.jl, test/db/test_retract_swipl.jl, test/foreign/test_query.jl (2), test/core_lang/test_head_unify_swipl.jl (2),
   test_zero_exports.jl, test_catch_swipl.jl, test/foreign/test_builtins_swipl.jl (2), test_builtins_cells.jl, test_occurs_cells.jl,
   test_unifiable_cells.jl. Without it their occurs_check=true/error rows would run body `X = f(X)` inline (cyclic). Left alone
   (foreign unification only, which reads the flag itself): test_occurs_check.jl, test_unify_swipl.jl, test_clause_variables.jl,
   src/precompile_workload.jl.

## Left to do (next agent)
1. test/core_lang/test_vmiplan1_swipl.jl: replace the piece-C `@test_skip` (line ~571) with rows. Planned program additions
   (verify each clause's instructions with swipl `vm_list/1` first; a probe file was about to run in the scratchpad):
   `t_unify2(X,Y) :- Z = X, Y = Z.` (FV + VV), `t_ufv(X,R) :- R = f(X).` (unify_var_cont + B_UNIFY_EXIT), `t_ufc(R) :- X = a, R = X.`
   (FC + VV), `t_uvc(X) :- X = a.` (VC?), `t_uff(R) :- X = Y, R = X-Y.` (FF + var_cont/EXIT); drivers
   `vi_dinf(G,R) :- vi_inf(G,N), debug, vi_inf(G,D), nodebug, R is D-N.` with `vi_dinfr` minus `true` (su01-su04 = 1,2,1,0 per
   probe_slow_unify.out); `vi_oinf(G,M,R)` (occurs_check M then false: t_unify +1 for true/error, t_eq_vv 0, false 0);
   `vi_vinfr` (vmi_builtin false THEN set_prolog_flag(occurs_check,false): the setter refreshes, t_unify +1); `vi_ddinf`
   (debug, then set_prolog_flag(vmi_builtin,true): field stays true, t_unify +1). Pin from swipl 10.1.20, run twice identical;
   adjust the `infs` guard (`length(infs) == 35`) and the testset title/header comment (line 12, 554).
2. tools/mutants/VMIPLAN1.py m26..: (a) updateAlerted without the flag disjunct (KILL su01), (b) without the occurs disjunct (so01),
   (c) `_slow_unify` reads the flag live (vb20, sd01), (d) `_slow_unify` = old occurs-only read (su01), (e) setOccursCheck without
   updateAlerted (so01, sv01), (f)-(j) `if _slow_unify(ld)` -> `if false` in FF/FV/VV/FC/VC, (k) unify_var_cont `SLOW_UNIFY = false`,
   (l) debugmode's updateAlerted removed (src/pl-trace.jl). TARGETS (D-0238): TS + TFLAG + TBODY + the ten test files of item 4.
   `python3 -I ~/backups/lk-reports/mutchk.py` bad 0, union == TARGETS. Note the read sites' new trailing comments in `old`.
3. Commit (one UPSTREAM commit: src + 10 tests + vmiplan1 test + mutants), pubscan `bash ~/backups/lk-tools/pubscan.sh
   d85c974fd..HEAD vmic1` 0/0/0, then this file finished and a DOC commit.

## Gate order (after the commit)
fmt; `tools/warm.sh check` (Pkg.test-way); `julia tools/port_check.jl --write-inventory` (diff empty); test_vmiplan1_swipl.jl and
the ten files of item 4 on all three term types, plus test_debug_flag_swipl.jl, test_arg_body_swipl.jl, test_notrace_swipl.jl;
test/test_type_discipline.jl; `tools/pkgtest_way.sh test/core_lang/test_vmiplan1_swipl.jl`; alloc bench with the dispatcher's go
(one field read replaces one field compare at seven labels: no allocation expected).

## Risks
- LD struct change restarts the daemon. pl-wam.jl merge conflicts with other wip/* refs editing updateAlerted or B_UNIFY_*.
- Any other direct `prolog_flag_occurs_check =` writer outside the files above (none in src beyond the two foreign
  save/restore pairs of pl-prims.jl, which upstream also leaves unrefreshed) would now leave slow_unify stale.
- Dedup over wip/* refs NOT yet done (one git grep of `slow_unify` over the wip/* refs, marker once).
