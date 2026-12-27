# Mutants of S13DIVDICT1: pl-dict.c's overflow codes and unify_ptrs flags, get_dict/5's and put_dict/4's retry, put_fastheap's collection.
# Verdicts: written by the battery, not yet run. isCurrentFunctor's single read of the table (src/pl-funct.jl) has a two-thread test
# (test_functor_table.jl) and no row: without a rehash at the same moment the old code answers the same.
C = "test/core_lang/"
TWB = [C + "test_s13divdict1_wb.jl", C + "test_dict_preds_swipl.jl"]
TGC = [C + "test_g1gc_safe_points.jl", C + "test_dict_preds_swipl.jl"]
TFH = [C + n for n in ("test_g1gc_safe_points.jl", "test_s13divprims_swipl.jl", "test_fastrecord_swipl.jl")]
TARGETS = sorted(set(TWB + TGC + TFH))
D = "src/pl-dict.jl"
GS = "ALLOW_GC | ALLOW_SHIFT"
MUTANTS = [
    dict(id="DIVDICT1-1 put_fastheap does not collect (KILL g40)", file="src/pl-copyterm.jl", targets=TFH,
         old="ensureGlobalSpace(ld, fht.data_len, ALLOW_GC | ALLOW_SHIFT, :put_fastheap)",
         new="ensureGlobalSpace(ld, fht.data_len, ALLOW_SHIFT, :put_fastheap)"),
    dict(id="DIVDICT1-2 get_dict/5 makes room without a collection (KILL g41)", file=D, targets=TGC,
         old="ensureGlobalSpace(ld, new.n, ALLOW_GC, :get_dict5)",
         new="ensureGlobalSpace(ld, new.n, 0, :get_dict5)"),
    dict(id="DIVDICT1-3 put_dict/4 makes room without a collection (KILL g42)", file=D, targets=TGC,
         old="ensureGlobalSpace(ld, new.n, ALLOW_GC, :put_dict4)",
         new="ensureGlobalSpace(ld, new.n, 0, :put_dict4)"),
    dict(id="DIVDICT1-4 is_dict/2 unifies without a collection", file=D, targets=TWB,
         old="unify_ptrs_cells(ld, f + 1, -(A2 + 1), " + GS + ")",
         new="unify_ptrs_cells(ld, f + 1, -(A2 + 1), ALLOW_SHIFT)"),
    dict(id="DIVDICT1-5 get_dict/3 with a key unifies without a collection", file=D, targets=TWB,
         old="return if unify_ptrs_cells(ld, r[1], -(A3 + 1), " + GS + ")",
         new="return if unify_ptrs_cells(ld, r[1], -(A3 + 1), ALLOW_SHIFT)"),
    dict(id="DIVDICT1-6 get_dict/3 without a key unifies without a collection", file=D, targets=TWB,
         old="unify_ptrs_cells(ld, f + 1 + i, -(A3 + 1), " + GS + ")",
         new="unify_ptrs_cells(ld, f + 1 + i, -(A3 + 1), ALLOW_SHIFT)"),
    dict(id="DIVDICT1-7 get_dict/5 unifies without a collection", file=D, targets=TWB,
         old="unify_ptrs_cells(ld, r[1], -(A3 + 1), " + GS + ") || return FFALSE",
         new="unify_ptrs_cells(ld, r[1], -(A3 + 1), ALLOW_SHIFT) || return FFALSE"),
    dict(id="DIVDICT1-8 del_dict/4 unifies without a collection", file=D, targets=TWB,
         old="unify_ptrs_cells(ld, r[1], -(A3 + 1), " + GS + ") || break",
         new="unify_ptrs_cells(ld, r[1], -(A3 + 1), ALLOW_SHIFT) || break"),
    dict(id="DIVDICT1-9 :</2 fails when a stack is full", file=D, targets=TWB,
         old="        DiscardMark(ld, m)\n        makeMoreStackSpace(ld, rc, " + GS + ") || return FFALSE\n",
         new="        DiscardMark(ld, m)\n        return FFALSE\n"),
    dict(id="DIVDICT1-10 >:</2 fails when a stack is full", file=D, targets=TWB,
         old="# case true: case false: return rc\n        makeMoreStackSpace(ld, rc, " + GS + ") || return FFALSE\n",
         new="\n        return FFALSE\n"),
    dict(id="DIVDICT1-11 select_dict/3 fails when a stack is full", file=D, targets=TWB,
         old="            makeMoreStackSpace(ld, r, " + GS + ") || return FFALSE\n",
         new="            return FFALSE\n"),
    dict(id="DIVDICT1-12 the tags' overflow is taken for success", file=D, targets=TWB,
         old="    rc = unify_tags(ld, din, fin)                   # unify the tags\n    rc == BOOLEX_TRUE || return rc\n",
         new="    unify_tags(ld, din, fin) == BOOLEX_FALSE && return BOOLEX_FALSE\n"),
    dict(id="DIVDICT1-13 get_dict/5 does not retry (KILL g41)", file=D, targets=TGC,
         old="# G1-GC safe point: get_dict5\n            gc = false\n            continue\n",
         new="# G1-GC safe point: get_dict5\n            return FFALSE\n"),
    dict(id="DIVDICT1-14 put_dict/4 does not retry (KILL g42)", file=D, targets=TGC,
         old="# G1-GC safe point: put_dict4\n                gc = false\n                continue ",
         new="# G1-GC safe point: put_dict4\n                return FFALSE "),
]
