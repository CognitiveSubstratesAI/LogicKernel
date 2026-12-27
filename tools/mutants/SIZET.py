# ORIGINAL: SIZE-T-FIX's mutant list — no swipl-devel counterpart.
# tools/mutants/SIZET.py — the mutation battery of SIZE-T-FIX (audit D-1113): `PL_get_size_ex` read as a `size_t` (pl-error.c) by
# `functor/3`, `compound_name_arity/3` and `'$term_size'/3` (pl-prims.c). The format is tools/mutate_drive.py's: `id`, `file`, `old` (must occur
# EXACTLY once), `new`, optional `targets`. NOT RUN YET (written edit-only, UNTESTED: nothing was compiled): the KILL named in each id is the
# row that is DESIGNED to fail.
# TS = test/core_lang/test_sortlist_swipl.jl: the rows of `_RB_CASES`, named by built-in and argument. TD =
# test/core_lang/test_depth_limit_swipl.jl (dl20 pins the `Int` method's representation_error(size_t)).
# TARGETS (audit D-0238): each list names the file of the designed killing row. Many more files call these built-ins; a SURVIVOR here says
# nothing about them: widen its targets before drawing any conclusion.
TS = ["test/core_lang/test_sortlist_swipl.jl"]
TD = ["test/core_lang/test_depth_limit_swipl.jl"]
E = "src/pl-error.jl"
P = "src/pl-prims.jl"
# the union of every mutant's `targets`
TARGETS = [
    "test/core_lang/test_sortlist_swipl.jl",
    "test/core_lang/test_depth_limit_swipl.jl",
]
MUTANTS = [
    dict(id="SZ-1 a size_t stops at typemax(Int) (KILL `functor`, 2^63: representation_error(size_t) for resource_error(stack))",
         file=E, targets=TS,
         old='''        elseif bv <= typemax(UInt64)                        # case 0: *i = v''',
         new='''        elseif bv <= typemax(Int)                           # case 0: *i = v'''),
    dict(id="SZ-2 the Int method takes the bits of a size past typemax(Int) (KILL dl20: representation_error(depth_limit) for size_t)",
         file=E, targets=TD,
         old='''    v <= typemax(Int) && return Int(v)''',
         new='''    return reinterpret(Int, v)'''),
    dict(id="SZ-3 `$term_size` reads Max as an Int (KILL `$term_size` Max 2^63: representation_error(size_t))", file=P, targets=TS,
         old='''        n = PL_get_size_ex(ld, mx, UInt64)''',
         new='''        n = PL_get_size_ex(ld, mx)'''),
    dict(id="SZ-4 the walk's limit is not cut at typemax(Int) (KILL `$term_size` Max 2^63: InexactError)", file=P, targets=TS,
         old='''    c = term_size_cells(ld, -(t + 1), Int(min(m, UInt64(typemax(Int)))))''',
         new='''    c = term_size_cells(ld, -(t + 1), Int(m))'''),
    dict(id="SZ-5 functor/3 reads the arity as an Int (KILL `functor`, 2^63: representation_error(size_t))", file=P, targets=TS,
         old='''    sarity = PL_get_size_ex(ld, A3, UInt64)             # size_t arity
    if sarity === nothing''',
         new='''    sarity = PL_get_size_ex(ld, A3)                     # size_t arity
    if sarity === nothing'''),
    dict(id="SZ-6 compound_name_arity/3 reads the arity as an Int (KILL `compound_name_arity`, 2^63: representation_error(size_t))",
         file=P, targets=TS,
         old='''    end

    name = PL_get_atom_ex(ld, A2)
    name === nothing && return FFALSE
    sarity = PL_get_size_ex(ld, A3, UInt64)             # size_t arity''',
         new='''    end

    name = PL_get_atom_ex(ld, A2)
    name === nothing && return FFALSE
    sarity = PL_get_size_ex(ld, A3)                     # size_t arity'''),
    dict(id="SZ-7 functor/3 takes `1 + arity` past the Int sums (KILL `functor`, 2^63-1 and 2^63: no resource_error(stack))",
         file=P, targets=TS,
         old='''        if sarity > typemax(Int) >> 2                   # 1 + arity cells''',
         new='''        if false                                        # 1 + arity cells'''),
    dict(id="SZ-8 compound_name_arity/3 takes `1 + arity` past the Int sums (KILL `compound_name_arity`, 2^63-1 and 2^63)",
         file=P, targets=TS,
         old='''    if sarity > typemax(Int) >> 2                       # as `functor/3`
        raiseStackOverflow(ld, GLOBAL_OVERFLOW)
        return FFALSE
    end
    arity = Int(sarity)

    ensureGlobalSpace(ld, 1 + arity, ALLOW_GC, :compound_name_arity3)''',
         new='''    if false                                            # as `functor/3`
        raiseStackOverflow(ld, GLOBAL_OVERFLOW)
        return FFALSE
    end
    arity = Int(sarity)

    ensureGlobalSpace(ld, 1 + arity, ALLOW_GC, :compound_name_arity3)'''),
]
