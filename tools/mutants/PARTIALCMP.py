# ORIGINAL: PARTIALCMP's mutant list — no swipl-devel counterpart.
# tools/mutants/PARTIALCMP.py — the mutation battery of partial_compare/3 and CMP_MODE_PARTIAL on the cells
# (pl-prims.c partial_compare, compare_std/compare_fast/do_compare's `c1`/`c2` arguments; commit d11aabbc, tests
# 8ac10afc). Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format:
# tools/mutate_drive.py's. One mutant per decision of the diff: the var/var and the rank-mismatch UNDECIDED rules of
# compare_primitives_cells, each culprit store (`cul[1]`, `cul[2]`) of do_compare_cells, compare_fast_cells and
# compare_std_cells, the slow walk's replace-the-fast-result branch, the given Order's domain checks, the undecided /
# incomparable functor choice, the `<`/`=`/`>` atom choice and the registration.
# Killed by test/core_lang/test_partial_compare_swipl.jl (the swipl-judged rows and the white-box walks); the mutants of
# the shared walk (compare_primitives_cells .. compare_std_cells) list also the other files that run it (D-0238):
# test_compare_cells.jl, test_acyclic_cells.jl, test_unify_swipl.jl and test_attvar_wakeup.jl (compare/3 on an
# attributed variable).
# NOT LISTED (equivalent, with the code reason): none found by reading — every decision above is observed by a row of
# the file (the culprit stores by `cul == [0, 0]` after a non-partial walk and by `_pc_is_var` after a partial one).
# The `old` strings were written BEFORE `tools/warm.sh fmt`: re-check them after it (mutate_drive.py refuses a string
# that does not occur exactly once).
T = ["test/core_lang/test_partial_compare_swipl.jl"]
TS = [
    "test/core_lang/test_partial_compare_swipl.jl",
    "test/core_lang/test_compare_cells.jl",
    "test/core_lang/test_acyclic_cells.jl",
    "test/core_lang/test_unify_swipl.jl",
    "test/core_lang/test_attvar_wakeup.jl",
]
TARGETS = TS
P = "src/pl-prims.jl"
MUTANTS = [
    # ── compare_primitives_cells: where a pair is undecided ──────────────────────────────────────────────
    dict(id="PC-V1 two different variables are ordered in partial mode", file=P, targets=TS,
         old='''        mode == CMP_MODE_PARTIAL && return CMP_UNDECIDED     # p1 != p2: binding either decides
''',
         new=""),
    dict(id="PC-V2 the var/var undecided answer is taken in every mode", file=P, targets=TS,
         old='''        mode == CMP_MODE_PARTIAL && return CMP_UNDECIDED     # p1 != p2: binding either decides
''',
         new='''        return CMP_UNDECIDED
'''),
    dict(id="PC-R1 a variable against a nonvariable is ordered in partial mode", file=P, targets=TS,
         old='''        mode == CMP_MODE_PARTIAL && (r1 == 0 || r2 == 0) &&
            return CMP_UNDECIDED                             # binding the variable decides
''',
         new=""),
    dict(id="PC-R2 the rank-mismatch rule needs both sides to be variables", file=P, targets=TS,
         old='''        mode == CMP_MODE_PARTIAL && (r1 == 0 || r2 == 0) &&''',
         new='''        mode == CMP_MODE_PARTIAL && (r1 == 0 && r2 == 0) &&'''),
    dict(id="PC-R3 the rank-mismatch rule looks at the first side only", file=P, targets=TS,
         old='''        mode == CMP_MODE_PARTIAL && (r1 == 0 || r2 == 0) &&''',
         new='''        mode == CMP_MODE_PARTIAL && (r1 == 0) &&'''),
    dict(id="PC-R4 any two different kinds are undecided in partial mode", file=P, targets=TS,
         old='''        mode == CMP_MODE_PARTIAL && (r1 == 0 || r2 == 0) &&''',
         new='''        mode == CMP_MODE_PARTIAL &&'''),
    dict(id="PC-R5 the rank-mismatch rule applies in every mode", file=P, targets=TS,
         old='''        mode == CMP_MODE_PARTIAL && (r1 == 0 || r2 == 0) &&''',
         new='''        (r1 == 0 || r2 == 0) &&'''),
    # ── do_compare_cells: the culprit pair ───────────────────────────────────────────────────────────────
    dict(id="PC-D1 do_compare_cells does not store the culprit pair", file=P, targets=TS,
         old='''            if rc == CMP_UNDECIDED
                (cul::Vector{Int})[1] = a1                   # *c1 = p1
                cul[2] = a2                                  # *c2 = p2
            end
''',
         new=""),
    dict(id="PC-D2 do_compare_cells stores the second location as the first culprit", file=P, targets=TS,
         old='''                (cul::Vector{Int})[1] = a1                   # *c1 = p1''',
         new='''                (cul::Vector{Int})[1] = a2'''),
    dict(id="PC-D3 do_compare_cells stores the first location as the second culprit", file=P, targets=TS,
         old='''                cul[2] = a2                                  # *c2 = p2''',
         new='''                cul[2] = a1'''),
    dict(id="PC-D4 do_compare_cells does not store the second culprit", file=P, targets=TS,
         old='''                cul[2] = a2                                  # *c2 = p2
''',
         new=""),
    dict(id="PC-D5 do_compare_cells stores the culprit pair for every non-equal answer", file=P, targets=TS,
         old='''            if rc == CMP_UNDECIDED
                (cul::Vector{Int})[1] = a1                   # *c1 = p1''',
         new='''            if true
                (cul::Vector{Int})[1] = a1                   # *c1 = p1'''),
    # ── compare_fast_cells ───────────────────────────────────────────────────────────────────────────────
    dict(id="PC-F1 compare_fast_cells does not store the culprit pair of the top pair", file=P, targets=TS,
         old='''    if rc == CMP_UNDECIDED
        (cul::Vector{Int})[1] = l1                           # *c1 = p1
        cul[2] = l2                                          # *c2 = p2
    end
''',
         new=""),
    dict(id="PC-F2 compare_fast_cells stores the second location as the first culprit", file=P, targets=TS,
         old='''        (cul::Vector{Int})[1] = l1                           # *c1 = p1''',
         new='''        (cul::Vector{Int})[1] = l2'''),
    dict(id="PC-F3 compare_fast_cells stores the first location as the second culprit", file=P, targets=TS,
         old='''        cul[2] = l2                                          # *c2 = p2''',
         new='''        cul[2] = l1'''),
    dict(id="PC-F4 compare_fast_cells stores the culprit pair for every answer", file=P, targets=TS,
         old='''    if rc == CMP_UNDECIDED
        (cul::Vector{Int})[1] = l1                           # *c1 = p1''',
         new='''    if true
        (cul::Vector{Int})[1] = l1                           # *c1 = p1'''),
    dict(id="PC-F5 compare_fast_cells does not hand the culprit vector to do_compare_cells", file=P, targets=TS,
         old='''    rc, linked = do_compare_cells(ld, q1, q2, mode, cul)''',
         new='''    rc, linked = do_compare_cells(ld, q1, q2, mode)'''),
    # ── compare_std_cells: the slow walk's answer in partial mode ────────────────────────────────────────
    dict(id="PC-S1 compare_std_cells does not hand the culprit vector to compare_fast_cells", file=P, targets=TS,
         old='''    rc, linked = compare_fast_cells(ld, l1, l2, mode, cul)''',
         new='''    rc, linked = compare_fast_cells(ld, l1, l2, mode)'''),
    dict(id="PC-S2 the slow walk's undecided/incomparable never replaces the fast result", file=P, targets=TS,
         old='''                cul[2] = i2                                # *c2 = i2
                rc = rc2
''',
         new='''                cul[2] = i2                                # *c2 = i2
'''),
    dict(id="PC-S3 the slow walk's undecided/incomparable replaces the fast result in every mode", file=P, targets=TS,
         old='''            if mode == CMP_MODE_PARTIAL
                (cul::Vector{Int})[1] = i1                 # *c1 = i1''',
         new='''            if true
                (cul::Vector{Int})[1] = i1                 # *c1 = i1'''),
    dict(id="PC-S4 the slow walk's culprit pair is not stored", file=P, targets=TS,
         old='''                (cul::Vector{Int})[1] = i1                 # *c1 = i1
                cul[2] = i2                                # *c2 = i2
''',
         new=""),
    dict(id="PC-S5 the slow walk's first culprit is the second compound's", file=P, targets=TS,
         old='''                (cul::Vector{Int})[1] = i1                 # *c1 = i1''',
         new='''                (cul::Vector{Int})[1] = i2'''),
    dict(id="PC-S6 the slow walk's second culprit is the first compound's", file=P, targets=TS,
         old='''                cul[2] = i2                                # *c2 = i2''',
         new='''                cul[2] = i1'''),
    dict(id="PC-S7 the slow walk's undecided is not taken over", file=P, targets=TS,
         old='''        if rc2 == CMP_UNDECIDED || rc2 == CMP_INCOMPARABLE''',
         new='''        if rc2 == CMP_INCOMPARABLE'''),
    dict(id="PC-S8 the slow walk's incomparable is not taken over", file=P, targets=TS,
         old='''        if rc2 == CMP_UNDECIDED || rc2 == CMP_INCOMPARABLE''',
         new='''        if rc2 == CMP_UNDECIDED'''),
    dict(id="PC-S9 the slow walk's incomparable replaces the fast result outside partial mode", file=P, targets=TS,
         old='''                rc = rc2
            end                                            # else keep the fast result''',
         new='''                rc = rc2
            else
                rc = rc2
            end                                            # else keep the fast result'''),
    # ── partial_compare/3: the given Order's domain checks ───────────────────────────────────────────────
    dict(id="PC-E1 a given Order is not validated", file=P, targets=T,
         old='''    if !(k == DU_CELL || k == DU_ATTVAR)                     # !canBind(*d): Order is given, validate''',
         new='''    if false                                                 # !canBind(*d): Order is given, validate'''),
    dict(id="PC-E2 an atom other than <, =, > is accepted as the Order", file=P, targets=T,
         old='''            if !(kk == sym_key(mk_sym(T, :<)) || kk == sym_key(mk_sym(T, :(=))) ||
                 kk == sym_key(mk_sym(T, :>)))
                PL_error(ld, ERR_DOMAIN, mk_sym(T, :partial_order), A1)
                return FFALSE
            end
''',
         new=""),
    dict(id="PC-E3 the atom > is refused as the Order", file=P, targets=T,
         old='''                 kk == sym_key(mk_sym(T, :>)))
                PL_error(ld, ERR_DOMAIN, mk_sym(T, :partial_order), A1)''',
         new='''                 false)
                PL_error(ld, ERR_DOMAIN, mk_sym(T, :partial_order), A1)'''),
    dict(id="PC-E4 the atom = is refused as the Order", file=P, targets=T,
         old='''            if !(kk == sym_key(mk_sym(T, :<)) || kk == sym_key(mk_sym(T, :(=))) ||''',
         new='''            if !(kk == sym_key(mk_sym(T, :<)) ||'''),
    dict(id="PC-E5 the atom < is refused as the Order", file=P, targets=T,
         old='''            if !(kk == sym_key(mk_sym(T, :<)) || kk == sym_key(mk_sym(T, :(=))) ||''',
         new='''            if !(kk == sym_key(mk_sym(T, :(=))) ||'''),
    dict(id="PC-E6 a given undecided/2 is refused as the Order", file=P, targets=T,
         old='''                 (ld.gstack[valPtr(w)] == f_undecided ||     #                FUNCTOR_incomparable2)
                  ld.gstack[valPtr(w)] == f_incomparable))''',
         new='''                 (false ||
                  ld.gstack[valPtr(w)] == f_incomparable))'''),
    dict(id="PC-E7 a given incomparable/2 is refused as the Order", file=P, targets=T,
         old='''                 (ld.gstack[valPtr(w)] == f_undecided ||     #                FUNCTOR_incomparable2)
                  ld.gstack[valPtr(w)] == f_incomparable))''',
         new='''                 (ld.gstack[valPtr(w)] == f_undecided ||     #                FUNCTOR_incomparable2)
                  false))'''),
    dict(id="PC-E8 a compound other than undecided/2, incomparable/2 is accepted as the Order", file=P, targets=T,
         old='''        elseif !(k == DU_WORD && _is_gcompound(w) &&         # isTerm(*d) && (FUNCTOR_undecided2 ||
                 (ld.gstack[valPtr(w)] == f_undecided ||     #                FUNCTOR_incomparable2)
                  ld.gstack[valPtr(w)] == f_incomparable))
            PL_error(ld, ERR_DOMAIN, mk_sym(T, :partial_order), A1)
            return FFALSE
        end
''',
         new='''        end
'''),
    dict(id="PC-E9 the domain error of a refused Order names another domain", file=P, targets=T,
         old='''        elseif !(k == DU_WORD && _is_gcompound(w) &&         # isTerm(*d) && (FUNCTOR_undecided2 ||
                 (ld.gstack[valPtr(w)] == f_undecided ||     #                FUNCTOR_incomparable2)
                  ld.gstack[valPtr(w)] == f_incomparable))
            PL_error(ld, ERR_DOMAIN, mk_sym(T, :partial_order), A1)''',
         new='''        elseif !(k == DU_WORD && _is_gcompound(w) &&         # isTerm(*d) && (FUNCTOR_undecided2 ||
                 (ld.gstack[valPtr(w)] == f_undecided ||     #                FUNCTOR_incomparable2)
                  ld.gstack[valPtr(w)] == f_incomparable))
            PL_error(ld, ERR_DOMAIN, mk_sym(T, :order), A1)'''),
    dict(id="PC-E10 an attributed variable as the Order is validated like a given one", file=P, targets=T,
         old='''    if !(k == DU_CELL || k == DU_ATTVAR)                     # !canBind(*d): Order is given, validate''',
         new='''    if !(k == DU_CELL)                                       # !canBind(*d): Order is given, validate'''),
    # ── partial_compare/3: the answer ────────────────────────────────────────────────────────────────────
    dict(id="PC-A1 an incomparable pair answers as the order of the fast walk", file=P, targets=T,
         old='''    if val == CMP_UNDECIDED || val == CMP_INCOMPARABLE
        cv = PL_new_term_refs(ld, 2)''',
         new='''    if val == CMP_UNDECIDED
        cv = PL_new_term_refs(ld, 2)'''),
    dict(id="PC-A2 an undecided pair answers as the order of the fast walk", file=P, targets=T,
         old='''    if val == CMP_UNDECIDED || val == CMP_INCOMPARABLE
        cv = PL_new_term_refs(ld, 2)''',
         new='''    if val == CMP_INCOMPARABLE
        cv = PL_new_term_refs(ld, 2)'''),
    dict(id="PC-A3 the first argument of the answer is the second culprit", file=P, targets=T,
         old='''        _slot_link_loc!(ld, cv + 1, _deref_loc(ld, cul[1]))  # *valTermRef(cv+0) = linkValG(c1)''',
         new='''        _slot_link_loc!(ld, cv + 1, _deref_loc(ld, cul[2]))'''),
    dict(id="PC-A4 the second argument of the answer is the first culprit", file=P, targets=T,
         old='''        _slot_link_loc!(ld, cv + 2, _deref_loc(ld, cul[2]))  # *valTermRef(cv+1) = linkValG(c2)''',
         new='''        _slot_link_loc!(ld, cv + 2, _deref_loc(ld, cul[1]))'''),
    dict(id="PC-A5 an undecided pair answers incomparable/2 and the reverse", file=P, targets=T,
         old='''        fd = val == CMP_UNDECIDED ? f_undecided : f_incomparable''',
         new='''        fd = val == CMP_UNDECIDED ? f_incomparable : f_undecided'''),
    dict(id="PC-A6 an incomparable pair answers undecided/2", file=P, targets=T,
         old='''        fd = val == CMP_UNDECIDED ? f_undecided : f_incomparable''',
         new='''        fd = f_undecided'''),
    dict(id="PC-A7 the order atom of a less-than result is >", file=P, targets=T,
         old='''    a = val < 0 ? :< : (val > 0 ? :> : :(=))''',
         new='''    a = val < 0 ? :> : (val > 0 ? :> : :(=))'''),
    dict(id="PC-A8 the order atom of a greater-than result is <", file=P, targets=T,
         old='''    a = val < 0 ? :< : (val > 0 ? :> : :(=))''',
         new='''    a = val < 0 ? :< : (val > 0 ? :< : :(=))'''),
    dict(id="PC-A9 the order atom of an equal result is <", file=P, targets=T,
         old='''    a = val < 0 ? :< : (val > 0 ? :> : :(=))''',
         new='''    a = val < 0 ? :< : (val > 0 ? :> : :<)'''),
    dict(id="PC-A10 the walk runs in the order mode", file=P, targets=T,
         old='''    val = compare_std_cells(ld, p1, p2, CMP_MODE_PARTIAL, cul)''',
         new='''    val = compare_std_cells(ld, p1, p2, CMP_MODE_ORDER, cul)'''),
    dict(id="PC-A11 the walk compares the first argument against the second", file=P, targets=T,
         old='''    val = compare_std_cells(ld, p1, p2, CMP_MODE_PARTIAL, cul)''',
         new='''    val = compare_std_cells(ld, p2, p1, CMP_MODE_PARTIAL, cul)'''),
    # ── the registration ─────────────────────────────────────────────────────────────────────────────────
    dict(id="PC-G1 partial_compare/3 is not registered", file=P, targets=T,
         old='''    PL_extension("partial_compare", 3, pl_partial_compare3_va, PL_FA_VARARGS),
''',
         new=""),
]
