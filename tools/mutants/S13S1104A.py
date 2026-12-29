# ORIGINAL: the mutant list of S13S1104A (the fixes of swipl-devel 11.0.4: collection, flags, threads) - no swipl-devel counterpart.
# NOTHING was run when this list was written.
#   tools/mutate.sh run tools/mutants/S13S1104A.py
R = "test/core_lang/test_s13s1104a_swipl.jl"
GM = "test/core_lang/test_gc_mark.jl"
BT = "test/core_lang/test_s13bigt2_wb.jl"
GE = "test/core_lang/test_s13tgtm_gengc_wb.jl"
LA = "test/core_lang/test_sync10121_localatom.jl"
GG = "test/core_lang/test_s13up_gengc.jl"       # upstream's tests/GC/test_gc_generational.pl
G3 = "test/core_lang/test_s13up_gc3.jl"         # upstream's tests/GC/test_local_blobs.pl
UC = "test/core_lang/test_s13up_core.jl"        # upstream's tests/core_lang/test_undo.pl
CO = "test/core_lang/test_s13up_checkout.jl"    # upstream's tests/core_lang/test_wrap_predicate.pl
TL = "test/core_lang/test_tabling_triech_swipl.jl"    # LIM: runs of a limited table
TARGETS = [R, GM, BT, GE, LA, GG, G3, UC, CO, TL]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13S1104A-1 mergeTrailedAssignments: the undo/1 list is merged (a01e51a42)", "src/pl-gcwalk.jl",
      "            p == ld.undo_list && continue ", "            false && continue ", [UC]),
    m("S13S1104A-2 release_local_trie: nothing is reclaimable (40ffd489f)", "src/pl-trie.jl",
      "    pool === nothing || pool_add_reclaimable(pool, t.bytes + SIZEOF_TRIE)\n", "    t.flags &= ~TRIE_ORPHANED\n", [R, TL]),
    m("S13S1104A-3 alloc_from_pool: the garbage counts for the limit (40ffd489f)", "src/pl-allocpool.jl",
      "        pool.size + bytes <= pool.limit + pool.reclaimable || return false\n", "        return false\n", [R, TL]),
    m("S13S1104A-4 trie_alloc_bytes: the blocks and nodes are not counted (40ffd489f)", "src/pl-trie.jl",
      "        t.bytes += bytes\n", "        t.bytes += 0 * bytes\n", [R, TL]),
    m("S13S1104A-5 D_BREAK: updateAlerted resets slow_unify (e256191cc)", "src/pl-wam.jl",
      "    if dbk_c == B_UNIFY_VAR || dbk_c == B_UNIFY_FIRSTVAR    # switch(decode(c))", "    if false    # switch(decode(c))", [R]),
    m("S13S1104A-6 restore_frozen_bar: the bar stays the one before the compaction (d2210f797)", "src/pl-gcmark.jl",
      "        ld.frozen_bar = valPtr(ld.slots[sb + 1])\n", "", [GM, GG]),
    m("S13S1104A-7 freeStacks: the buffer of the generational roots stays (30ff2866c)", "src/pl-setup.jl",
      "    ld.gc.gen_roots = Int[]   ", "    empty!(ld.gc.gen_roots)   ", [BT]),
    m("S13S1104A-8 gen_remember: a full set grows without a compaction (8043c926e)", "src/pl-gcdriver.jl",
      "        if c > 0\n            gen_compact_remembered(ld)\n            c = r.count\n        end\n", "", [GE, GG]),
    m("S13S1104A-9 gen_term_refs_to_roots: the roots are appended to the set (8043c926e)", "src/pl-gcdriver.jl",
      "        keep && gen_forget(ld)                      # SYNC", "        # SYNC", [GG]),
    m("S13S1104A-10 promote_local_atom: a lost race keeps the counts (491c26769)", "src/pl-atom.jl",
      "    if reg !== nothing\n        @atomic reg.live -= 1\n        sub_size(reg, Val(:space), length)\n    end\n", "", [LA, G3]),
    m("S13S1104A-11 getLocalChunk: the slots of promoted atoms stay (d0b5bf606)", "src/pl-atom.jl",
      "        shedPromotedAtoms(atoms, ld)\n        al.cursor = length(al.chunks)\n", "", [LA, G3]),
    m("S13S1104A-12 getLocalChunk: no chunk is made of holes (d0b5bf606)", "src/pl-atom.jl",
      "            chunk = holeLocalChunk(atoms)\n", "            chunk = 0\n", [G3]),
    m("S13S1104A-13 holeLocalChunk: a chunk with few free slots is taken (d0b5bf606)", "src/pl-atom.jl",
      "            if nfree >= LOCAL_CHUNK_SIZE ÷ 4\n", "            if nfree >= 1\n", [LA, G3]),
    m("S13S1104A-14 checkPrologFlagsAccess: a frame is opened without stacks (24ce35d98)", "src/os/pl-prologflag.jl",
      "    fid = isempty(ld.slots) ? 0 : PL_open_foreign_frame(ld) ", "    fid = PL_open_foreign_frame(ld) ", [R]),
    m("S13S1104A-15 createSupervisor: a thread-local predicate is as a dynamic one (ebe5aad9b)", "src/pl-supervisor.jl",
      "    if (def.flags & P_THREAD_LOCAL) != 0\n        return", "    if false\n        return", [R]),
    m("S13S1104A-16 unify_closure: the closure's copy stays thread-local (b78a4ab42)", "src/pl-wrap.jl",
      "    clear(cdef, P_THREAD_LOCAL) ", "    nothing ", [CO]),
]
