# VMID1 handoff (piece D of evidence/VMIPLAN1/plan.md: the profiler hooks; base 4ce294564, wip/compplan1)

Forced hand-back at the 150k context cap (hook). Edit-only, no Julia process, no push. NOTHING IS COMMITTED: the commit hook
refuses a partial commit and the src edits are not yet paired with their test rows, so the src edits, the two mutant refits and
this file sit in the worktree /home/shivaji1012/code/lk-lane-compplan1 (`git diff` shows them). Prerequisites were all present
(the `profCall` family in src/pl-prof.jl: profCall, profResumeParent, profFail, profSetHandle, prof_node_at); no STOP.

## Upstream read (swipl-devel 18168e629eab)
Every `prof_node` / `Profile()` site of the VM: pl-vmi.c 1926 (depart_or_retry_continue `FR->prof_node = NULL`), 1995
(depart_alerted `Profile(FR->prof_node = profCall(DEF))`, after the undo hooks, before coverage and the depth limit), 2035-2037
(the DEBUGGER arm of depart_alerted: profSetHandle after getProcDefinedDefinition; no code yet, the debugger arm has no code yet),
2227-2230 (exit_continue -> exit_profile when active), 2251 (exit_det_error -> exit_profile always), 2265 (exit_watched
profResumeParent), 2276-2280 (VMH exit_profile), 2380-2389 (I_EXITQUERY: profResumeParent(parent->prof_node or NULL)),
3337-3340 (S_VIRGIN profSetHandle), 5590-5592 (i_metacall_common, the compiled-clause path: NFR->prof_node = FR->prof_node),
5716-5718 (mcall_cont: NFR->prof_node = NULL), 6855 (b_failed's alerted block: Profile(profFail(BFR->prof_node))).
pl-wam.c: 2552 `#define Profile(g) if ( unlikely(LD->profile.active) ) g`; 222-224 updateAlerted `ALERT_PROFILE`; 2932-2934
newChoice `ch->prof_node = LD->profile.current`; 3016-3021 PL_open_query top frame profCall/NULL; 3091-3094
`qf->choice.prof_node = NULL; fr->prof_node = NULL`. pl-incl.h 1830 (frame) and 1878 (choice) `prof_node`; 1040
`ALERT_PROFILE 0x004`. NOT in this piece: pl-prof.c 1440-1490 `prof_clear_stacks` (resetProfiler's frame walk; needs FR_MARKED,
queryOfFrame, unmark_stacks) and pl-gc.c 4424-4534 (garbage_collect's own profCall/profExit). Both noted below.

## Coded (uncommitted; `git diff 4ce294564`)
1. src/pl-incl.jl: `localFrame.prof_node::Int` (after `flags`, pl-incl.h order) and `choice.prof_node::Int` (after `frame`);
   0 = NULL, a node index into `ld.profile.node_table`. Struct comments updated (no longer "not kept"). New
   `# PORT: pl-incl.h ALERT_PROFILE` const `Int32(0x004)` above ALERT_WAKEUP; ALERT_WAKEUP's no code yet text updated.
   BOTH RECORDS CHANGE LAYOUT: the warm daemon restarts by itself on the first run.
2. src/pl-gc.jl `_grow_pool!`: the two positional constructors get the new `0` (the only constructors; git grep checked).
3. src/pl-wam.jl: updateAlerted sets ALERT_PROFILE (after the slow_unify block, upstream order); newChoice stores
   `c.prof_node = ld.profile.current`; PL_open_query: top frame profCall when active else 0, `c.prof_node = 0`, `f.prof_node = 0`;
   depart_or_retry_continue: `prof_node = 0` and ALERT_PROFILE in its alert mask (expression now a parenthesised 4-line form);
   depart_alerted: profCall after the undo block; exit_continue: `@goto exit_profile` when active; exit_det_error ends in
   `@goto exit_profile`; exit_watched: profResumeParent before frameFinished; NEW label `exit_profile` (`# PORT: pl-vmi.c
   exit_profile`, after exit_watched); I_EXITQUERY profile block (parentFrame); S_VIRGIN profSetHandle through
   `prof_node_at(...)::call_node{T}` when `prof_node != 0`; i_metacall_clause `mc_f2.prof_node = ld.frames[FR].prof_node`;
   mcall_cont `mc_nf.prof_node = 0`; deep_backtrack's alerted block restructured to `if ld.alerted != 0` { undo branch;
   profFail(ld, db_c.prof_node) when active } (the undo branch's lines are unchanged, one indent deeper).
   Every `Profile(...)` is spelled `if ld.profile.active != PROF_INACTIVE`. Comments that said "no code yet: the profiler" at
   these labels and at PL_open_query are rewritten to name VMID1 and the pin.
4. src/pl-prof.jl: header paragraph and file-wide DIVERGES 3 rewritten (VM now charges the tree; prof_clear_stacks still
   absent, explained: the profiler is started by no predicate, so there is no running query to clear; it comes with PROF1).
5. docs/port_inventory.md row 274 (pl-vmi.c -> pl-wam.jl) 272|167 -> 273|167 (exit_profile, no DIVERGES); row 195 (pl-incl.h
   -> pl-incl.jl) 317|35 -> 318|35 (ALERT_PROFILE). A GUESS like pieces A-C: `julia tools/port_check.jl --write-inventory` decides.
6. Mutant refits of OTHER steps' lists whose `old` text these edits moved: tools/mutants/P3.py P3-36 (the depart alert-mask
   expression, new 4-line text) and tools/mutants/TX1.py TX1-E4 (deep_backtrack's undo `if`, now `        if UNDO_SCHEDULED(ld)`
   one level in). mutchk after the refit: P3 43 bad 0, TX1 96 bad 0, VMIPLAN1 37 bad 0, union==TARGETS all three. If `warm.sh fmt`
   rewraps the alert-mask expression, re-fit P3-36 again.

## Left to do (next agent, in this order)
1. Re-read the diff once (`git diff 4ce294564 -- src`), then the tests. The kernel cannot START the profiler (startProfiler /
   activateProfiler refuse by name, PROF1), so rows are WHITE-BOX: set `ld.profile.active = LK.PROF_CPU`, `ld.profile.ports_control`
   (match swipl's `ports(...)` option), `LK.updateAlerted(ld)`, run the goal in a query, set INACTIVE + updateAlerted, then read
   `'$prof_procedure_data'(PI, _, _, Calls, Redos, Exits, _, _)` (ported, src/pl-prof.jl:437) per user predicate. Reset between
   rows with `active = PROF_INACTIVE` then `LK.resetProfiler(ld)` (it refuses while active). swipl side: `profile(G, [ports(P)])`
   of library(prolog_profile) calls `'$profile'(Goal, How, Ports, Rate)` (library line ~140; read lines 125-145 for the
   exact call), then the same `'$prof_procedure_data'` read; compare Calls/Redos/Exits only (ticks differ). Planned program: a
   nondeterministic `p_b/1` (two facts) under `p_a(X) :- p_b(X), p_c(X).` (profFail in deep_backtrack), a deterministic
   `p_det(X) :- p_c(X).` (exit_continue -> exit_profile), a recursive `p_len/2` (straight recursion: recur, not calls), a
   call/1 path `p_call(X) :- G = p_c(X), call(G).` (i_metacall_clause node inheritance), an undefined-then-autoloaded or dynamic
   predicate for S_VIRGIN. `vm_list/1` each clause in swipl first; pin swipl 10.1.20 twice byte-identical. Put the rows in a NEW
   testset of test/core_lang/test_vmiplan1_swipl.jl with its own program/harness (do not touch `_VI_PINNED`, its length guard
   counts the old cases). Guards: tables non-empty, positive and zero counts both present.
2. Mutants (append to tools/mutants/VMIPLAN1.py, ~12, m38..): updateAlerted without ALERT_PROFILE; depart mask without
   ALERT_PROFILE; depart_alerted profCall dropped; exit_continue never goes to exit_profile; exit_det_error to next_instruction;
   exit_profile without profResumeParent; exit_watched without it; I_EXITQUERY resumes NULL always; newChoice stores 0;
   deep_backtrack profFail dropped; i_metacall_clause stores 0; depart_or_retry_continue does not clear prof_node. TARGETS
   (D-0238): test_vmiplan1_swipl.jl plus every file the mutated labels run (all of test/core_lang for the hot labels; at least
   TS + TFLAG + TBODY of the list, and test files reading `'$prof_*'`: git grep `prof_procedure_data\|prof_node` in test/).
   `python3 -I ~/backups/lk-reports/mutchk.py tools/mutants/VMIPLAN1.py` bad 0, union==TARGETS.
3. Commits: UPSTREAM (src + inventory + P3/TX1 refits + test file + mutants staged together; subject e.g. `UPSTREAM: pl-wam.c
   updateAlerted newChoice PL_open_query, pl-vmi.c depart_or_retry_continue exit_continue exit_det_error exit_watched
   exit_profile I_EXITQUERY S_VIRGIN prof_node (swipl-devel 18168e629eab)`), then TEST if separate, then DOC (this file).
   pubscan `bash ~/backups/lk-tools/pubscan.sh 4ce294564..HEAD vmid1` 0/0/0 (avoid the D-0164 terms in messages).

## Gate order (after the commits)
`tools/warm.sh fmt` (re-fit P3-36 and any VMIPLAN1 `old` that moved; mutchk again); `tools/warm.sh check` (includes the
Pkg.test-way run); `julia tools/port_check.jl --write-inventory` (rows 195/274 as above, else take its numbers); per-file runs on all
three term types of test_vmiplan1_swipl.jl and the files reading the profiler (test/**/test_prof*.jl if any), P3's and TX1's
targets for the refit lines; test/test_type_discipline.jl; `tools/pkgtest_way.sh test/core_lang/test_vmiplan1_swipl.jl` (one at a
time); the alloc bench ONLY with the dispatcher's go (new unconditional work on hot paths: one Int store per call in
depart_or_retry_continue, one per choice point in newChoice, one branch per exit in exit_continue; no allocation expected);
push `mutants/VMIPLAN1` at the WIP SHA; `lk_gate_evidence.sh`; the D-0164 grep; then `gate/<step>` and `mutants/VMIPLAN1` at the
same SHA.

## Risks
- Two record layouts change (frame and choice): the warm daemon restarts by itself; any external code building these records
  positionally would break (only pl-gc.jl's pools do, both fixed).
- Hot-path cost: the three unconditional additions above; the bench decides.
- Stale node pointers: without `prof_clear_stacks`, a `resetProfiler` while frames still hold node indexes leaves them pointing
  at indexes a later run may reuse (upstream clears them). Reachable only when a test sets `ld.profile.active` by hand; it comes
  with PROF1's collection (or a small D2 piece: prof_clear_stacks + pl-gc.c's garbage_collect profCall/profExit).
- Plan deviation (recorded, not a design question): the plan counted 7 entries and 1 frame field; upstream's hooks also need the
  choice point field (newChoice and b_failed's profFail) and the field's writers (PL_open_query, i_metacall_common, mcall_cont),
  so all were ported together. The plan's "I_EXIT alerted profiler arm" has no upstream line (i_exit_alerted has no profiler
  code); the I_EXITQUERY block is the seventh entry.
- Merge: pl-wam.jl labels exit_* / deep_backtrack / newChoice / PL_open_query; dedup git grep over the wip/* refs NOT yet run
  (one `git grep -n prof_node` over the recently updated wip/* refs, `# allow-grep-search: dedup`; list refs editing these labels).
