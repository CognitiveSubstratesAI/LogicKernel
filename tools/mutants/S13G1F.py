# ORIGINAL: S13G1F's mutant list - no swipl-devel counterpart.
# tools/mutants/S13G1F.py - the numbers of the value table in a minor collection: gen_young_base! and gen_points_young (src/pl-gcdriver.jl),
# gc_renumber_boxes! (src/pl-gccompact.jl), gc_renumbered (src/pl-gcsweep.jl), _gc_is_global_ref (src/pl-gcmark.jl).
# G1GC6A.py has the lines a major collection runs as well (V1-V6). NOTHING was run when this list was written.
# Not listed: the two settings of the height in garbageCollect before the lock (upstream writes young_base twice as well, the second
# makes up for the first) and the one of its overflow return, as before this step.
#   tools/mutate.sh run tools/mutants/S13G1F.py
# KILL names a testset of WB by its first words: FIRST "the entries boxed in the old generation", RN "gc_renumber_boxes!", HOLD "one minor
# collection, a young value", LOOP "10^5 rounds"; PR = the program rows.
WB = "test/core_lang/test_s13g1f_minor_boxes_wb.jl"
PR = "test/core_lang/test_s13g1f_minor_swipl.jl"
GN = "test/core_lang/test_s13tgtn_gengc_wb.jl"
B2 = "test/core_lang/test_s13bigt2_wb.jl"
AR = "test/core_lang/test_s13vtest_argp_wb.jl"
GD = "test/core_lang/test_gc_driver.jl"
GC = "test/core_lang/test_gc_compact.jl"
TARGETS = [WB, PR, GN, B2, AR, GD, GC]
C = "src/pl-gccompact.jl"
S = "src/pl-gcsweep.jl"
M = "src/pl-gcmark.jl"
G = "src/pl-gcdriver.jl"


def m(id, file, old, new, **kw):
    return dict(id=id, file=file, old=old, new=new, targets=TARGETS, **kw)


MUTANTS = [
    m("S13G1F-Y1 gen_young_base!: no entry counts as old (KILL FIRST: old_boxes == nv; HOLD: an unmarked old entry goes)", G,
      "    ld.gc.old_boxes = h == 0 ? 0 : searchsortedlast(ld.vbox, h)\n",
      "    ld.gc.old_boxes = 0\n"),
    m("S13G1F-Y2 gen_young_base!: the entry above the height counts as old (KILL FIRST: old_boxes at the bar)", G,
      "searchsortedlast(ld.vbox, h)", "searchsortedfirst(ld.vbox, h)"),
    m("S13G1F-Y3 the count of old entries outlives the collection (KILL HOLD, PR: (0, 0) after it)", G,
      "        gen_young_base!(ld, 0)                      # LD->gc.young_base = NULL\n",
      "        ld.gc.young_base = 0                        # LD->gc.young_base = NULL\n"),
    m("S13G1F-R1 gc_renumber_boxes!: the young entries move over the old ones (KILL RN: vbox; HOLD: the old values)", C,
      "    live = old\n", "    live = 0\n"),
    m("S13G1F-R2 gc_renumber_boxes!: the old entries are walked (KILL RN: an index of 0 or less, a BoundsError)", C,
      "    for i in (old + 1):n\n", "    for i in 1:n\n"),
    m("S13G1F-R3 gc_renumbered: the word of an old entry is looked up (KILL RN: an index of 0 or less, a BoundsError)", S,
      "    i <= 0 && return w\n", ""),
    m("S13G1F-R4 gc_renumbered: the number is not counted from the first young entry (KILL RN; HOLD: the values)", S,
      "    i = valPtr(w) - ld.gc.old_boxes\n", "    i = valPtr(w)\n"),
    m("S13G1F-G1 _gc_is_global_ref: a word is young by its box's position in the renumbered table (KILL RN: the number above the "
      "table's end; HOLD: the nb_ variable keeps its old number)", M,
      "    _is_vword(w) && return valPtr(w) > ld.gc.old_boxes\n",
      "    _is_vword(w) && return get(ld.vbox, valPtr(w), 0) > ld.gc.young_base\n"),
    m("S13G1F-P1 gen_points_young: a word of an entry the table no longer has is a root (KILL FIRST: a + 4)", G,
      "    _is_vword(w) && return ld.gc.old_boxes < valPtr(w) <= length(ld.vbox)\n",
      "    _is_vword(w) && return ld.gc.old_boxes < valPtr(w)\n"),
    m("S13G1F-P2 gen_points_young: a word of an old entry is a root (KILL FIRST: a + 1)", G,
      "    _is_vword(w) && return ld.gc.old_boxes < valPtr(w) <= length(ld.vbox)\n",
      "    _is_vword(w) && return valPtr(w) <= length(ld.vbox)\n"),
    m("S13G1F-P3 gen_term_refs_to_roots: an old cell keeps the old number of its young entry (KILL HOLD: the remembered and the trailed cells)", G,
      "            ld.gstack[p] = gc_get_value(ld.slots[_gc_fli_slot(f, i - 1)])\n",
      "            _is_vword(ld.gstack[p]) || (ld.gstack[p] = gc_get_value(ld.slots[_gc_fli_slot(f, i - 1)]))\n"),
]
