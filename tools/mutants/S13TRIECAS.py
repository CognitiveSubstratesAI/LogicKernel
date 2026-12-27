# Mutants of S13TRIECAS: the compare-and-swap of a trie's clause, the arenas a concurrent trie grows in, its locks and its
# counters (NOT RUN when written).
# KILL: test/core_lang/test_s13triecas_wb.jl; each id's comment names the testset that should fail.
# Rows marked "threads" can only fail with Threads.nthreads() > 1 (the testset "races on one TRIE_CONCURRENT trie" skips
# itself with one thread).
# No mutant for MEMORY_ACQUIRE / MEMORY_RELEASE (the fences): on x86-64 loads and stores are already ordered that way, so no
# test here can show a dropped fence.
TARGETS = [
    "test/core_lang/test_s13triecas_wb.jl",
    "test/core_lang/test_trie_swipl.jl",
    "test/core_lang/test_trie_preds_swipl.jl",
    "test/core_lang/test_trie_gen_swipl.jl",
    "test/core_lang/test_trie_compiled_swipl.jl",
    "test/core_lang/test_trie_attvar_swipl.jl",
    "test/core_lang/test_idg2.jl",
    "test/core_lang/test_indgap1.jl",
    "test/core_lang/test_s13agm7_wb.jl",
    "test/core_lang/test_s13trieag_wb.jl",
    "test/core_lang/test_shared_tables_swipl.jl",
]
TRIE = "src/pl-trie.jl"
WAM = "src/pl-wam.jl"
INCL = "src/pl-incl.jl"

MUTANTS = [
    # testset "trie_discard_clause: the clause and one reference go, a second call finds nothing"
    dict(id='S13TRIECAS-1 trie_discard_clause: the word left in place',
         file=TRIE, targets=TARGETS,
         old='COMPARE_AND_SWAP_ATOM(tr, Val(:clause), dbref, word(0))\n',
         new='COMPARE_AND_SWAP_ATOM(tr, Val(:clause), dbref, dbref)\n'),
    # testset "_trie_clause_cref: the kept reference only when it is of the clause the word names"
    dict(id='S13TRIECAS-2 _trie_clause_cref: identity test dropped',
         file=WAM, targets=TARGETS,
         old='    cref !== nothing && cref.clause === cl && return cref\n',
         new='    cref !== nothing && return cref\n'),
    # same testset (`=== a.clause_cref`)
    dict(id='S13TRIECAS-3 _trie_clause_cref: the kept reference never used',
         file=WAM, targets=TARGETS,
         old='    cref !== nothing && cref.clause === cl && return cref\n',
         new=''),
    # testset "trie_arena: push!, setindex!, resize! and empty!" (growing kept every entry)
    dict(id='S13TRIECAS-4 trie_arena push!: copyto! dropped',
         file=INCL, targets=TARGETS,
         old='        copyto!(s2, 1, s, 1, n)\n        s2[n + 1] = x\n',
         new='        s2[n + 1] = x\n'),
    # testset "compile_trie: a clause published meanwhile wins, the own clause is retracted"
    dict(id='S13TRIECAS-5 compile_trie: a plain store instead of the swap',
         file=TRIE, targets=TARGETS,
         old='if !COMPARE_AND_SWAP_ATOM(tr, Val(:clause), word(0), dbref)\n',
         new='if (tr.clause = dbref; false)\n'),
    # testset "compile_trie: a clause published meanwhile wins, the own clause is retracted" (the clause count)
    dict(id='S13TRIECAS-6 compile_trie: the losing clause not retracted',
         file=TRIE, targets=TARGETS,
         old='                    retractClauseDefinition!(gd, ld, def, cl, false)\n                    PL_close_foreign_frame',
         new='                    PL_close_foreign_frame'),
    # testset "races on one TRIE_CONCURRENT trie" (threads): trie_discard_clause by every thread; no lock lies between the read and the swap, so only a race shows it
    dict(id='S13TRIECAS-7 trie_discard_clause: a plain clear instead of the swap',
         file=TRIE, targets=TARGETS,
         old='COMPARE_AND_SWAP_ATOM(tr, Val(:clause), dbref, word(0))\n',
         new='(tr.clause = word(0); true)\n'),
    # testset "trie_arena: push!, setindex!, resize! and empty!" (`held[9]`, the length of the storage)
    dict(id='S13TRIECAS-8 trie_arena resize!: the storage kept',
         file=INCL, targets=TARGETS,
         old='    @atomic :release a.storage = s2\n    return a\n',
         new='    return a\n'),
    # testset "a copy of a trie: arenas, indirects and the mutex are its own" (`c[1] !== a[1]`)
    dict(id='S13TRIECAS-9 trie_arena deepcopy: the storage shared',
         file=INCL, targets=TARGETS,
         old='    s = Base.deepcopy_internal((@atomic :acquire a.storage), stay)::Memory{E}\n',
         new='    s = @atomic :acquire a.storage\n'),
    # testset "a copy of a trie: arenas, indirects and the mutex are its own" (`t2.indirects.mutex !== tr.indirects.mutex`)
    dict(id='S13TRIECAS-10 indirect_table deepcopy: the mutex shared',
         file=INCL, targets=TARGETS,
         old='copy(t.wild), ReentrantLock())',
         new='copy(t.wild), t.mutex)'),
    # testset "lock_arena: only a TRIE_CONCURRENT trie, ..."
    dict(id='S13TRIECAS-11 lock_arena: never locks',
         file=TRIE, targets=TARGETS,
         old='    (tr.flags & TRIE_CONCURRENT) == 0 && return nothing\n    m = tr.registry.lock\n',
         new='    return nothing\n    m = tr.registry.lock\n'),
    # testset "lock_arena: only a TRIE_CONCURRENT trie, ..." (`=== nothing`)
    dict(id='S13TRIECAS-12 lock_arena: always locks',
         file=TRIE, targets=TARGETS,
         old='    (tr.flags & TRIE_CONCURRENT) == 0 && return nothing\n    m = tr.registry.lock\n',
         new='    m = tr.registry.lock\n'),
    # testset "new_node_slot!: waits for the lock of the arenas ..."
    dict(id='S13TRIECAS-13 new_node_slot!: takes no lock',
         file=TRIE, targets=TARGETS,
         old='    m = lock_arena(tr)\n    try\n        if isempty(tr.free_ids)\n',
         new='    m = nothing\n    try\n        if isempty(tr.free_ids)\n'),
    # testset "trie_intern_indirect: a table made meanwhile is the one used"
    dict(id='S13TRIECAS-14 trie_intern_indirect: the second read of tr.indirects dropped',
         file=TRIE, targets=TARGETS,
         old='            tab = tr.indirects                                  # another thread may have come first\n',
         new=''),
    # testset "erase_value!: the slot of a record is emptied once and used again"
    dict(id='S13TRIECAS-15 erase_value!: the slot not emptied',
         file=TRIE, targets=TARGETS,
         old='            tr.records[idx] = nothing\n            push!(tr.free_records, idx)\n',
         new='            push!(tr.free_records, idx)\n'),
    # testset "races on one TRIE_CONCURRENT trie" (threads): the counters
    dict(id='S13TRIECAS-16 TRIE_COUNT_INC: not atomic',
         file=TRIE, targets=TARGETS,
         old='        ATOMIC_ADD(tr, c, 1)\n',
         new='        setfield!(tr, F, getfield(tr, F) + 1)\n'),
    # testset "TRIE_COUNT_INC, TRIE_COUNT_DEC: ...", with TRIE_CONCURRENT
    dict(id='S13TRIECAS-17 TRIE_COUNT_DEC: adds when atomic',
         file=TRIE, targets=TARGETS,
         old='        ATOMIC_SUB(tr, c, 1)\n',
         new='        ATOMIC_ADD(tr, c, 1)\n'),
    # testset "TRIE_COUNT_INC, TRIE_COUNT_DEC: ...", without TRIE_CONCURRENT
    dict(id='S13TRIECAS-18 TRIE_COUNT_DEC: nothing for a private trie',
         file=TRIE, targets=TARGETS,
         old='        setfield!(tr, F, getfield(tr, F) - 1)\n',
         new='        nothing\n'),
]
