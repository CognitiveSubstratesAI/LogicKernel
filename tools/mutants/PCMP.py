# ORIGINAL: PCMP's mutant list — no swipl-devel counterpart.
# tools/mutants/PCMP.py — the mutation battery of the flag `incomparable`'s consumers (PORT-G1): pl-prims.c compare_std,
# compareStandard, compareStandardOrder, raiseIncomparable; ERR_INCOMPARABLE of pl-error.c; pl-list.c nat_sort's four
# comparison sites, its `err`/`culprit` and pl_nat_sort's raise; pl-thread.c copy_local_data's flag copy. Run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's.
# Killed by test/core_lang/test_incomparable_swipl.jl (rows t0-t85 from swipl 10.1.20 and the LK-ONLY walk on cells); the row
# named in each comment is the one expected to kill it. The mutants of the shared walk (compare_std_cells,
# compareStandard_cells, compareStandardOrder_cells, raiseIncomparable) list also the other files that run it (D-0238):
# TS_CMP; those of the sorts TS_SORT; the thread copy TS_ENG.
# EQUIVALENT (declared with its code reason): PCMP-E1, the culprit vector allocated whether or not the flag is `error`.
# The `old` strings were written BEFORE `tools/warm.sh fmt`: re-check them after it (mutate_drive.py refuses a string
# that does not occur exactly once).
TS_CMP = [
    "test/core_lang/test_incomparable_swipl.jl",
    "test/core_lang/test_partial_compare_swipl.jl",
    "test/core_lang/test_compare_cells.jl",
    "test/core_lang/test_compare_swipl.jl",
    "test/core_lang/test_acyclic_cells.jl",
    "test/core_lang/test_cyclic_term_swipl.jl",
    "test/core_lang/test_flag_setters_swipl.jl",
    "test/core_lang/test_set_flag_swipl.jl",
    "test/core_lang/test_unify_swipl.jl",
    "test/core_text/test_read_term_swipl.jl",
]
TS_SORT = [
    "test/core_lang/test_incomparable_swipl.jl",
    "test/core_lang/test_sort_cells.jl",
    "test/core_lang/test_sortlist_swipl.jl",
    "test/core_lang/test_sort.jl",
]
TS_ENG = [
    "test/core_lang/test_incomparable_swipl.jl",
    "test/core_lang/test_engines_swipl.jl",
]
TARGETS = list(dict.fromkeys(TS_CMP + TS_SORT + TS_ENG))
P = "src/pl-prims.jl"
E = "src/pl-error.jl"
LST = "src/pl-list.jl"
TH = "src/pl-thread.jl"
MUTANTS = [
    # ── compare_std_cells: when the slow walk's answer replaces the fast one ─────────────────────────────
    dict(id="PCMP-S1 an incomparable pair raises whatever the flag says", file=P, targets=TS_CMP,
         old='''(rc2 == CMP_INCOMPARABLE && ld.prolog_flag_incomparable_error)''',
         new='''(rc2 == CMP_INCOMPARABLE)'''),                                    # t0, t10
    dict(id="PCMP-S2 an incomparable pair raises only under the flag `arbitrary`", file=P, targets=TS_CMP,
         old='''(rc2 == CMP_INCOMPARABLE && ld.prolog_flag_incomparable_error)''',
         new='''(rc2 == CMP_INCOMPARABLE && !ld.prolog_flag_incomparable_error)'''),   # t0, t10
    dict(id="PCMP-S3 the flag decides for an undecided pair, not an incomparable one", file=P, targets=TS_CMP,
         old='''(rc2 == CMP_INCOMPARABLE && ld.prolog_flag_incomparable_error)''',
         new='''(rc2 == CMP_UNDECIDED && ld.prolog_flag_incomparable_error)'''),       # t0, t10
    # ── compareStandard_cells: the culprit pair and the raise ────────────────────────────────────────────
    dict(id="PCMP-C1 compareStandard_cells never asks for the culprit pair", file=P, targets=TS_CMP,
         old='''    cul = ld.prolog_flag_incomparable_error ? Int[0, 0] : nothing
''',
         new='''    cul = nothing
'''),                                                                       # t0, LK-ONLY
    dict(id="PCMP-C2 compareStandard_cells raises on an undecided result, not an incomparable one", file=P, targets=TS_CMP,
         old='''    if rc == CMP_INCOMPARABLE
        return raiseIncomparable(''',
         new='''    if rc == CMP_UNDECIDED
        return raiseIncomparable('''),                                     # t0
    dict(id="PCMP-C3 compareStandard_cells hands the culprit pair over swapped", file=P, targets=TS_CMP,
         old='''raiseIncomparable(ld, (cul::Vector{Int})[1], cul[2])''',
         new='''raiseIncomparable(ld, cul[2], (cul::Vector{Int})[1])'''),         # t15
    dict(id="PCMP-E1 the culprit vector is allocated whether or not the flag is `error`", file=P, targets=TS_CMP,
         equivalent="src/pl-prims.jl:1699 only allocates: the walk writes the pair only at src/pl-prims.jl:1564/1597 (rc == CMP_UNDECIDED, which the order walk never answers: only partial mode does) and at :1674-1676 (partial mode, or the flag `error`), and the pair is read only at :1701-1702 after rc == CMP_INCOMPARABLE, which compare_std_cells answers in order mode only under the flag (:1673)",
         old='''    cul = ld.prolog_flag_incomparable_error ? Int[0, 0] : nothing
''',
         new='''    cul = Int[0, 0]
'''),
    # ── compareStandardOrder_cells: the sorts' comparison ────────────────────────────────────────────────
    dict(id="PCMP-O1 compareStandardOrder_cells compares in equality mode", file=P, targets=TS_CMP + TS_SORT,
         old=''') where {T} = compare_std_cells(ld, l1, l2, CMP_MODE_ORDER, cul)''',
         new=''') where {T} = compare_std_cells(ld, l1, l2, CMP_MODE_EQUAL, cul)'''),   # sorts fail
    dict(id="PCMP-O2 compareStandardOrder_cells asks for no culprit pair", file=P, targets=TS_CMP + TS_SORT,
         old=''') where {T} = compare_std_cells(ld, l1, l2, CMP_MODE_ORDER, cul)''',
         new=''') where {T} = compare_std_cells(ld, l1, l2, CMP_MODE_ORDER, nothing)'''),  # LK-ONLY cul != [0,0]
    # ── raiseIncomparable ────────────────────────────────────────────────────────────────────────────────
    dict(id="PCMP-R1 raiseIncomparable names the pair swapped", file=P, targets=TS_CMP + TS_SORT,
         old='''_deref_loc(ld, l1), _deref_loc(ld, l2))
    return CMP_ERROR''',
         new='''_deref_loc(ld, l2), _deref_loc(ld, l1))
    return CMP_ERROR'''),                                                  # t15, t16
    # ── pl-error.jl ERR_INCOMPARABLE ─────────────────────────────────────────────────────────────────────
    dict(id="PCMP-X1 the formal is type_error, not representation_error", file=E, targets=TS_CMP + TS_SORT,
         old='''_err_functor(ld, :representation_error, 1), inner)''',
         new='''_err_functor(ld, :type_error, 1), inner)'''),                      # t0
    dict(id="PCMP-X2 the inner term is partial_order/2", file=E, targets=TS_CMP + TS_SORT,
         old='''ld, inner, _err_functor(ld, :standard_order, 2),''',
         new='''ld, inner, _err_functor(ld, :partial_order, 2),'''),               # t0
    dict(id="PCMP-X3 the pair is put into the error swapped", file=E, targets=TS_CMP + TS_SORT,
         old='''            ld, inner, _err_functor(ld, :standard_order, 2),
            pushWordAsTermRef(ld, p1), pushWordAsTermRef(ld, p2)''',
         new='''            ld, inner, _err_functor(ld, :standard_order, 2),
            pushWordAsTermRef(ld, p2), pushWordAsTermRef(ld, p1)'''),              # t15, t20
    dict(id="PCMP-X4 ERR_INCOMPARABLE takes the occurs_check branch's shape", file=E, targets=TS_CMP + TS_SORT,
         old='''    if id == ERR_OCCURS_CHECK
        PL_cons_functor(''',
         new='''    if id == ERR_INCOMPARABLE
        PL_cons_functor('''),                                              # t0
    # ── pl-list.jl: _sort_compare, nat_sort and pl_nat_sort ──────────────────────────────────────────────
    dict(id="PCMP-L1 _sort_compare negates an incomparable result of a descending sort", file=LST, targets=TS_SORT,
         old='''    (c < CMPEX_LESS || c > CMPEX_GREATER) && return c''',
         new='''    false && return c'''),                                             # t31, t34, t35
    dict(id="PCMP-L2 pl_nat_sort does not raise on an incomparable pair", file=LST, targets=TS_SORT,
         old='''        err[] == CMP_INCOMPARABLE && raiseIncomparable(ld, culprit[1], culprit[2])
''',
         new=""),                                                           # t75-t85
    dict(id="PCMP-L3 pl_nat_sort raises with the pair swapped", file=LST, targets=TS_SORT,
         old='''raiseIncomparable(ld, culprit[1], culprit[2])''',
         new='''raiseIncomparable(ld, culprit[2], culprit[1])'''),                 # t79-t85
    dict(id="PCMP-L4 pl_nat_sort treats an error result as no error", file=LST, targets=TS_SORT,
         old='''    if err[] != CMPEX_EQUAL
        err[] == CMP_INCOMPARABLE''',
         new='''    if false
        err[] == CMP_INCOMPARABLE'''),                                     # t75-t85
    dict(id="PCMP-L5 nat_sort site 1 (the first pair of a run) goes on after an incomparable pair", file=LST, targets=TS_SORT,
         old='''            c = _sort_compare(ld, L, p, q, order, culprit)
            if c < CMPEX_LESS || c > CMPEX_GREATER''',
         new='''            c = _sort_compare(ld, L, p, q, order, culprit)
            if false'''),                                                  # t41
    dict(id="PCMP-L6 nat_sort site 2 (extending a run) goes on after an incomparable pair", file=LST, targets=TS_SORT,
         old='''                c = _sort_compare(ld, L, q, r, order, culprit)
                if c < CMPEX_LESS || c > CMPEX_GREATER''',
         new='''                c = _sort_compare(ld, L, q, r, order, culprit)
                if false'''),                                              # t76
    dict(id="PCMP-L7 nat_sort site 3 (the merge in the run loop) goes on after an incomparable pair", file=LST, targets=TS_SORT,
         old='''                c = _sort_compare(ld, L, q, p, order, culprit)
                if c < CMPEX_LESS || c > CMPEX_GREATER''',
         new='''                c = _sort_compare(ld, L, q, p, order, culprit)
                if false'''),                                              # t77
    dict(id="PCMP-L8 nat_sort site 4 (the final merge) goes on after an incomparable pair", file=LST, targets=TS_SORT,
         old='''
            c = _sort_compare(ld, L, q, p, order, culprit)
            if c < CMPEX_LESS || c > CMPEX_GREATER''',
         new='''
            c = _sort_compare(ld, L, q, p, order, culprit)
            if false'''),                                                  # t78
    # ── pl-thread.jl: copy_local_data! ───────────────────────────────────────────────────────────────────
    dict(id="PCMP-T1 a new thread's local data does not copy the flag", file=TH, targets=TS_ENG,
         old='''    ldnew.prolog_flag_incomparable_error = ldold.prolog_flag_incomparable_error
''',
         new=""),                                                           # t70, t74
]
