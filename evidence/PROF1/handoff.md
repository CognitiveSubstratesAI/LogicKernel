# PROF1 handoff: pl-prof.c gap names (swipl-devel 18168e629eab), second piece

Lane ~/code/lk-lane-read1, branch wip/read1, BASE 5b2cd5aea4534f2a7a77e74909bbaa97569bc0ec (REC1's tip). Never pushed. No Julia
process, no daemon, no gate command was run: everything was written from the C and read statically. fmt has NOT been run.

## Commits (after BASE)
- c39bdab77 UPSTREAM: src/pl-prof.jl `sig_profile` (+ a NOT-PORTED-style comment block with the code reason of invariant_tsc,
  check_thread_cycles, callTimer, both stopItimer, prof_clear_*; file-wide note 6 for prof_release_def, free_relatives, node_name,
  the text of d86bbc0e5 verbatim); manifest row `(LK.sig_profile, Tuple{LD, Int}, false)`.
- 24329244f TEST: test/core_lang/test_prof1_swipl.jl; 30 mutants appended to tools/mutants/PROF1.py (the file already held PROF1-1..73
  of the first half: ids PROF1-sig-*, PROF1-profile-*, PROF1-stop-*, PROF1-start-*, PROF1-reset-*; every `old` counted once, bad 0,
  against src/pl-prof.jl at c39bdab77); cost rows pkgtest 3.0 and unit 4.0 (GUESSES, flagged in the message).
- DOC: this file and table.md.

## Result
Of the 12 names one is code (sig_profile); eleven are platform (CPUID, Windows timers, setitimer state), frame walks without a
`prof_node` field, a module reference, a Vector's GC, or O_DEBUG. Decision and reason per name: table.md. No struct field was added,
so no daemon restart is owed by this piece.

## Risk spots for the gate (nothing was run)
1. Test premises: `sym_text(e.culprit)` reads the SYM culprit of NotPortedError (as test_prof_swipl.jl's `sym_text` use);
   `call_node` has fields `ticks`, `siblings`, `parent`; `ld.profile.accounting` is a Bool; `PL_local_data{T}(gd)` as in test_prof.
2. The reset row builds a two-node chain by hand (siblings/parent) and expects `freeProfileData` to leave `nodes == 0`.
3. A merge with d86bbc0e5 (wip/stacka, wip/sl1r2) should be clean: note 6 is the same text at the same place; the new block sits
   after `thread_prof_ticks`, away from it.
4. The mutants `PROF1-sig-always` / `PROF1-sig-tick-then-profile` assume `profile!` counts the sample before the refusal could
   happen: `sig_profile` evaluates `thread_prof_ticks(ld)` as the argument, so a refusal leaves the counters as they were.
5. test_type_discipline.jl: the test file uses a global `_P1` type const like test_prof_swipl.jl's `_TL`; no helper builds a term.

## Gate order owed (by the agent that runs it)
fmt, check (Pkg.test-way run for test_prof1_swipl.jl: tools/pkgtest_way.sh), test_prof1_swipl.jl on the three term types, test_type_discipline.jl,
push mutants/PROF1 at the WIP SHA, branch-gate, the D-0164 terms scan, gate/prof1 and mutants/PROF1 at the same SHA.
