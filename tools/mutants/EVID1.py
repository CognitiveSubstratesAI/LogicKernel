# ORIGINAL: EVID1's mutant list — not an upstream file.
# tools/mutants/EVID1.py — EVID1 (audit D-1443) wrote no definition: the rows of test/db/test_evid1.pl are evidence for names the kernel
# replaces by a Julia construct. These mutants are on that EXISTING code (the clause GC's unlink and trigger, the erased-clause
# statistics, the profiler's statistics), proving the rows sensitive to the replacement. Format: tools/mutate_drive.py's: `id`,
# `file`, `old` (must occur EXACTLY once: counted with python3 -I at wip/evid1 before this file was written), `new`, optional
# `equivalent` (file:line reason) and `targets`. Run ONCE, in CI. Verdicts: written by the battery, not yet run.
# TARGETS (audit D-0238): test_evid1.jl plus every older test that calls the mutated code (clause GC: the update-view, retract,
# index and event tests; the statistics: test_sys_swipl / test_gc_upstream_swipl / test_pr1_swipl; the profiler: test_prof*).
T_GC = [
    "test/db/test_evid1.jl", "test/db/test_update_view_gc.jl", "test/db/test_index_swipl.jl", "test/db/test_jit.jl",
    "test/core_lang/test_gc_upstream_swipl.jl", "test/core_lang/test_pr1_swipl.jl", "test/core_lang/test_sys_swipl.jl",
    "test/core_lang/test_event_swipl.jl",
]
T_LIST = ["test/db/test_evid1_gc_wb.jl"]
T_PROF = ["test/db/test_evid1.jl", "test/core_lang/test_prof1_swipl.jl", "test/core_lang/test_prof_swipl.jl"]
MUTANTS = [
    dict(id='EVID1-G1 cleanDefinition! unlinks an erased clause a running enumeration can still see (KILL t1, t2, t6: the logical update view)',
         file='src/pl-proc.jl', targets=T_GC,
         old='if (cl.flags & CL_ERASED) != 0 && ddi_is_garbage(ddi, start, tr_starts, cl)',
         new='if (cl.flags & CL_ERASED) != 0 && true'),
    dict(id='EVID1-G2 gcClauseList! unlinks an erased clause a running enumeration can still see (KILL test_evid1_gc_wb.jl: no row erases a clause in the clause list of a list index)',
         file='src/pl-index.jl', targets=T_LIST,
         old='if ddi_is_garbage(ddi, start, tr_starts, cl)',
         new='if true'),
    dict(id='EVID1-G3 clause GC never collects (erased_clauses > 5: KILL t4 and t5: the count and the space must fall back)',
         file='src/pl-proc.jl', targets=T_GC,
         old="def.impl_clauses.erased_clauses > 0\n"
             "            removed += cleanDefinition!",
         new="def.impl_clauses.erased_clauses > 5\n"
             "            removed += cleanDefinition!"),
    dict(id='EVID1-G4 clause GC does not mark the predicates its environments use (KILL t4: nothing is cleaned without DDI_MARKING)',
         file='src/pl-proc.jl', targets=T_GC,
         old="    markPredicatesInEnvironments!(ld, gd, tr_starts)\n"
             "    forThread",
         new="    nothing\n"
             "    forThread"),
    dict(id='EVID1-S1 statistics(erased_clauses) counts one clause too many (KILL t4)',
         file='src/pl-prims.jl', targets=T_GC,
         old='(gd.clauses_erased, gd.clauses_erased_size)::NTuple{2, Int}',
         new='(gd.clauses_erased + 1, gd.clauses_erased_size)::NTuple{2, Int}'),
    dict(id='EVID1-S2 statistics(erased_clause_space) is always 0 (KILL t5)',
         file='src/pl-prims.jl', targets=T_GC,
         old='(gd.clauses_erased, gd.clauses_erased_size)::NTuple{2, Int}',
         new='(gd.clauses_erased, 0)::NTuple{2, Int}'),
    dict(id="EVID1-P1 '$prof_statistics' reports one node too many after a reset (KILL t30, t33)",
         file='src/pl-prof.jl', targets=T_PROF,
         old='PL_unify_uint64(ld, PL__t0 + 4, p.nodes % UInt64) &&',
         new='PL_unify_uint64(ld, PL__t0 + 4, (p.nodes + 1) % UInt64) &&'),
    dict(id='EVID1-P2 profiler/2 reports the profiler on (KILL t31, t32)',
         file='src/pl-prof.jl', targets=T_PROF,
         old='PL_unify_atom(ld, A1, prof_status_atom(T, ld.profile.active)) || return FFALSE',
         new='PL_unify_atom(ld, A1, prof_status_atom(T, PROF_CPU)) || return FFALSE'),
]

TARGETS = sorted(set(T_GC) | set(T_LIST) | set(T_PROF))
