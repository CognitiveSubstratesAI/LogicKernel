# ORIGINAL: S13LVM2's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13LVM.py - three pins of the local-variable commits after the merge with the engine line
# (src/pl-gc.jl, src/pl-prims.jl, src/pl-rec.jl). Format: tools/mutate_drive.py's. UNTESTED, nothing compiled.
T = [
    "test/core_lang/test_s13lvm_wb.jl",
    "test/core_lang/test_s13lv3b_wb.jl",
    "test/core_lang/test_s13lv3_wb.jl",
    "test/core_lang/test_s13lvtr_wb.jl",
]
# S13LVFOL's rows 4-11: a reference from slot to slot, followed by the six functions that link or dereference.
L = T + [
    "test/core_lang/test_attvar_words.jl",
    "test/core_lang/test_s13lv1_wb.jl",
    "test/core_lang/test_slot_indirects.jl",
    "test/core_lang/test_slot_words.jl",
]
Z = T + ["test/core_lang/test_trie_swipl.jl"]
TARGETS = L + ["test/core_lang/test_trie_swipl.jl"]
GC, PR, RE = "src/pl-gc.jl", "src/pl-prims.jl", "src/pl-rec.jl"
IN, FL, TR = "src/pl-inline.jl", "src/pl-fli.jl", "src/pl-trie.jl"
MUTANTS = [
    dict(id="S13LVM-1 a grown local stack starts with a non-zero word", file=GC, targets=T,
         old="fill!(view(ld.slots, (n + 1):size), word(0))", new="fill!(view(ld.slots, (n + 1):size), word(1))"),
    dict(id="S13LVM-2 the dereference does not follow a local reference", file=PR, targets=T,
         old="while tagex(w) == (TAG_REFERENCE | STG_LOCAL)", new="while false"),
    dict(id="S13LVM-3 the recorder reads a slot at the root as a global cell", file=RE, targets=T,
         old="if p < 0                                            # the root: a slot", new="if false"),
    dict(id="S13LVM-4 _slot_link! takes a slot number for a global position", file=IN, targets=L,
         old="""        p = unRef(w)
        if storage(w) == STG_LOCAL """,
         new="""        p = unRef(w)
        if false """),
    dict(id="S13LVM-5 _cell_link! takes a slot number for a global position", file=IN, targets=L,
         old="""            i = q
            @goto deref
        end
        while true
            c = ld.gstack[q]
            if needsRef(c)""",
         new="""        end
        while true
            c = ld.gstack[q]
            if needsRef(c)"""),
    dict(id="S13LVM-6 _cell_link_lower! takes a slot number for a global position", file=IN, targets=L,
         old="""            i = q
            @goto deref
        end
        while true
            c = ld.gstack[q]
            if isVar(c)""",
         new="""        end
        while true
            c = ld.gstack[q]
            if isVar(c)"""),
    dict(id="S13LVM-7 PL_put_term copies the reference to a slot", file=FL, targets=L,
         old="_slot_link!(ld, t1 + 1, t2 + 1)",
         new="ld.slots[t1 + 1] = ld.slots[t2 + 1]"),
    dict(id="S13LVM-8 PL_copy_term_ref copies the reference to a slot", file=FL, targets=L,
         old="_slot_link!(ld, t + 1, from + 1)",
         new="ld.slots[t + 1] = ld.slots[from + 1]"),
    dict(id="S13LVM-9 the recorder takes the root's slot number for a global position", file=RE, targets=T,
         old="if storage(w) == STG_LOCAL",
         new="if false"),
    dict(id="S13LVM-10 _fz_deref takes a slot number for a global position", file=PR, targets=Z,
         old="while storage(w) == STG_LOCAL",
         new="while false"),
    dict(id="S13LVM-11 trie_deref takes a slot number for a global position", file=TR, targets=Z,
         old="if storage(w) == STG_LOCAL",
         new="if false"),
]
