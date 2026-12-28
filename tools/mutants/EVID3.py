# ORIGINAL: EVID3's mutant list — not an upstream file.
# tools/mutants/EVID3.py — EVID3 (audit D-1443 (1)) wrote no definition: the rows of test/core_lang/test_evid3.pl are evidence for the
# GAPS4 (c) candidates the kernel replaces by a Julia construct. These mutants are on that EXISTING code (statistics(stack, X), the
# wakeup and trie_gen_compiled/2 helpers of the run loop, reset_profiler, the relatives chains of '$prof_procedure_data'/8, the bounds of
# mpz_to_int64/mpz_to_uint64), proving the rows sensitive to the replacements. The gmp rows
# have no mutant here: the construct for mp_alloc/mp_realloc (gmp_check_size_limit) is on wip/threads-j1, whose own battery covers it.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once: counted with python3 -I at wip/evid3), `new`, optional
# `equivalent` (file:line reason) and `targets`. Run ONCE, in CI. Verdicts: written by the battery, not yet run.
# TARGETS (audit D-0238): test_evid3.jl plus every older test that calls the mutated code.
T_STACK = ["test/core_lang/test_evid3.jl", "test/core_lang/test_sys_swipl.jl", "test/core_lang/test_g1c_wiring_swipl.jl"]
T_WAKE = [
    "test/core_lang/test_evid3.jl", "test/core_lang/test_attvar_wakeup.jl", "test/core_lang/test_attvar_store.jl",
    "test/core_lang/test_attvar_words.jl",
]
T_TRIE = ["test/core_lang/test_evid3.jl", "test/core_lang/test_trie_compiled_swipl.jl", "test/core_lang/test_trie_gen_swipl.jl"]
T_PROF = ["test/core_lang/test_evid3.jl", "test/core_lang/test_prof_swipl.jl"]
T_GMP = ["test/core_lang/test_evid3.jl", "test/core_lang/test_arith_swipl.jl", "test/core_lang/test_sortlist_swipl.jl"]
MUTANTS = [
    dict(id='EVID3-S1 statistics(stack, X) answers 0 (KILL t4, t5)',
         file='src/pl-prims.jl', targets=T_STACK,
         old='v.i = _stack_space(ld)',
         new='v.i = 0'),
    dict(id='EVID3-S2 statistics(stack, X) leaves the global stack out (KILL t5)',
         file='src/pl-prims.jl', targets=T_STACK,
         old='8 * (_sizeStackP(ld, :global) + _sizeStackP(ld, :local) + _sizeStackP(ld, :trail))',
         new='8 * (_sizeStackP(ld, :local) + _sizeStackP(ld, :trail))'),
    dict(id='EVID3-W1 the wakeup helper calls $equals/2, not $wakeup/1 (KILL t16, t19)',
         file='src/pl-wam.jl', targets=T_WAKE,
         old='DEF = gd.procedures_dwakeup1.definition         # DEF = GD->procedures.dwakeup1->definition',
         new='DEF = gd.procedures_equals2.definition'),
    dict(id='EVID3-G1 trie_gen_compiled/2 names the culprit type trie (KILL t18)',
         file='src/pl-wam.jl', targets=T_TRIE,
         old='PL_type_error(ld, "trie_or_clause", tge_t)',
         new='PL_type_error(ld, "trie", tge_t)'),
    dict(id='EVID3-R1 reset_profiler leaves the time counter one second on (KILL t14)',
         file='src/pl-prof.jl', targets=T_PROF,
         old='    ld.profile.time = 0.0\n    ld.profile.mem = ld_profile_mem()                   # memset(&LD->profile.mem, 0, ..)\n    ld.profile.mode = PROF_INACTIVE',
         new='    ld.profile.time = 1.0\n    ld.profile.mem = ld_profile_mem()                   # memset(&LD->profile.mem, 0, ..)\n    ld.profile.mode = PROF_INACTIVE'),
    dict(id='EVID3-F1 $prof_procedure_data unifies the callees list from the callers chain (KILL w0, w1)',
         file='src/pl-prof.jl', targets=T_PROF,
         old='unify_relatives(gd, ld, PL__t0 + 7, sum.callees)',
         new='unify_relatives(gd, ld, PL__t0 + 7, sum.callers)'),
    dict(id='EVID3-F2 unify_relatives reads a chain first added first (KILL w0)',
         file='src/pl-prof.jl', targets=T_PROF,
         old='for r in Iterators.reverse(refs)',
         new='for r in refs'),
    dict(id='EVID3-F3 add_sibling_ref! joins a sibling to the reference of ANOTHER procedure (KILL w0)',
         file='src/pl-prof.jl', targets=T_PROF,
         old='if r.kind == kind && r.handle === handle && r.cycle == cycle\n            r.calls += sibling.calls',
         new='if r.kind == kind && r.handle !== handle && r.cycle == cycle\n            r.calls += sibling.calls'),
    dict(id='EVID3-F4 the recursive reference counts no calls (KILL w0)',
         file='src/pl-prof.jl', targets=T_PROF,
         old='n.recur != 0 && add_recursive_ref!(sum, n.recur, seen)',
         new='n.recur != 0 && add_recursive_ref!(sum, 0, seen)'),
    dict(id='EVID3-C1 mpz_to_int64 refuses typemax(Int64), the MPZ_MAX_INT64 bound (KILL the white box)',
         file='src/pl-gmp.jl', targets=T_GMP,
         old='if typemin(Int64) <= mpz <= typemax(Int64)              # MPZ_MIN_INT64 .. MPZ_MAX_INT64',
         new='if typemin(Int64) <= mpz < typemax(Int64)              # MPZ_MIN_INT64 .. MPZ_MAX_INT64'),
    dict(id='EVID3-C2 mpz_to_uint64 refuses typemax(UInt64), the MPZ_MAX_UINT64 bound (KILL the white box)',
         file='src/pl-gmp.jl', targets=T_GMP,
         old='mpz <= typemax(UInt64) && return (0, UInt64(mpz))',
         new='mpz < typemax(UInt64) && return (0, UInt64(mpz))'),
]
TARGETS = sorted(set(T_STACK) | set(T_WAKE) | set(T_TRIE) | set(T_PROF) | set(T_GMP))
