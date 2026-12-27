# ORIGINAL: white-box rows of the pl-index.c functions LEFTROWS15 ported (`$set_candidate_indexes/2` as pl_set_candidate_indexes2_va,
# sort_indexes!) on a booted database — no swipl-devel counterpart in tests/: the rows call the `_va` function directly (the predicate
# is UNREGISTERED here; the boot-image pin step adds its PL_extension row) and read the indexes through `unify_index_pattern`
# (`predicate_property(P, indexed(L))`).
# test/db/test_index_leftrows15.jl — the expected indexes of the static predicates are what swipl 10.1.20 answers to
# `'$set_candidate_indexes'(PI, Max)` followed by `predicate_property(Head, indexed(L))` (the same pl-index.c code at the pin: the
# facts of each predicate are named in the comment of its testset); the rows of the exceptions are from pl-index.c:3538-3553 and
# pl-error.c, the KNOWN DIFFERENCE row (Max < 0) pins this kernel's answer and swipl's in its comment.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/LEFTROWS15.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the index layer reads clause heads built on the term layer: src/pl-index.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_lr_sym(n) = lk_sym(_LR, Symbol(n))
_lr_gnd(v) = lk_gnd(_LR, v)
_lr_e(f, xs...) = mk_expr(_LR, _LR[_lr_sym(f), xs...])

"A fresh booted database with its foreign frame open: `(gd, ld)`."
function _lr_engine()
    gd = LK.PL_global_data{_LR}()
    ld = LK.PL_local_data{_LR}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"""
The STATIC predicate `name/arity` of the user module with the facts `rows` (a vector of argument vectors), consulted as `consult/1`
would: compiled and added at the end. Its definition (`rows` empty: `arity` names the arity of the empty predicate).
"""
function _lr_facts!(gd, ld, name::Symbol, rows; arity::Int=length(first(rows)))
    user = LK.MODULE_user(gd)
    pr = LK.lookupProcedure(_lr_sym(name), arity, user)
    for r in rows
        cl = LK.compileClause(gd, ld, _lr_e(name, r...), nothing, pr, user)
        LK.assertDefinition!(gd, pr.definition, cl, LK.CL_END)
    end
    return pr.definition
end

"The term `Name/Arity`."
_lr_pi(name::Symbol, arity::Int) = _lr_e("/", _lr_sym(name), _lr_gnd(arity))

"""
Call `'\$set_candidate_indexes'(PI, Max)` through the `_va` entry: two consecutive term references (`nothing`: an unbound
variable, else the term put as `putSlotValue!` does). The answer, `FTRUE` or `FFALSE`.
"""
function _lr_set(ld, pind::Union{Nothing, _LR}, mx::Union{Nothing, _LR})::LK.foreign_t
    a = LK.PL_new_term_refs(ld, 2)
    pvm = LK.PutVarMap()
    pind === nothing ? LK.PL_put_variable(ld, a) : LK.putSlotValue!(ld, a + 1, pind, pvm)
    mx === nothing ? LK.PL_put_variable(ld, a + 1) : LK.putSlotValue!(ld, a + 2, mx, pvm)
    ctx = LK.foreign_context{_LR}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    return LK.pl_set_candidate_indexes2_va(ld, a, 2, ctx)
end
_lr_set(ld, name::Symbol, arity::Int, mx::Int) =
    _lr_set(ld, _lr_pi(name, arity), _lr_gnd(mx))

"The pending exception's formal as `(name, first argument text, second argument integer or nothing)`; the exception is cleared."
function _lr_formal(ld)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    f = LK.PL_new_term_refs(ld, 2)
    @test LK._PL_get_arg(ld, 1, ex, f)                      # error(Formal, _)
    na = LK.PL_get_name_arity(ld, f)
    @test na !== nothing
    name = String(lk_name(na[1]))
    a1 = ""
    a2 = nothing
    if na[2] >= 1 && LK._PL_get_arg(ld, 1, f, f + 1)
        a = LK.PL_get_atom(ld, f + 1)
        a === nothing || (a1 = String(lk_name(a)))
    end
    if na[2] >= 2 && LK._PL_get_arg(ld, 2, f, f + 1)
        a2 = LK.PL_get_integer(ld, f + 1)
    end
    LK.PL_clear_exception(ld)
    return name, a1, a2
end

"The indexes of `def` as `(arguments, buckets, speedup, list, realised)`, or `nothing` when it has none (`indexed(_)` fails)."
function _lr_indexes(def)
    ix = LK.unify_index_pattern(def)
    ix === nothing && return nothing
    return [(d.arguments, d.buckets, d.speedup, d.list, d.realised) for d in ix]
end

@testset "sort_indexes!" begin
    # pl-index.c:3489-3495: insertion sort, `cip[j-1]->speedup < ci->speedup` moves an element up, so equal speedups keep their order
    mk(xs) = [(speedup=Float32(s), id=i) for (i, s) in enumerate(xs)]
    ids(v) = [e.id for e in v]
    v = mk([1, 3, 3, 2])
    LK.sort_indexes!(v, 4)
    @test ids(v) == [2, 3, 4, 1]                            # decreasing; the two 3s keep their order (stable)
    v = mk([1, 3, 3, 2])
    LK.sort_indexes!(v, 3)
    @test ids(v) == [2, 3, 1, 4]                            # only the first `count` elements are sorted
    v = mk([5, 4, 3])
    LK.sort_indexes!(v, 3)
    @test ids(v) == [1, 2, 3]                               # sorted already: unchanged
    v = mk([1, 2, 3, 4])
    LK.sort_indexes!(v, 4)
    @test ids(v) == [4, 3, 2, 1]                            # reversed
    v = mk([1, 2])
    LK.sort_indexes!(v, 1)
    @test ids(v) == [1, 2]                                  # count 1: nothing to do
    LK.sort_indexes!(v, 0)
    @test ids(v) == [1, 2]                                  # count 0
    v = mk([2, 2, 2])
    LK.sort_indexes!(v, 3)
    @test ids(v) == [1, 2, 3]                               # all equal: untouched (the test is `<`, not `<=`)
end

@testset "set_candidate_indexes: one hashed argument" begin
    # d/2: d(1,a) .. d(100,a). swipl 10.1.20: after '$set_candidate_indexes'(d/2, 10), indexed([hash{arguments:[1], buckets:128,
    # collisions:0, list:false, position:[], realised:false, speedup:100.0}])
    gd, ld = _lr_engine()
    def = _lr_facts!(gd, ld, :d, [[_lr_gnd(i), _lr_sym("a")] for i in 1:100])
    @test !def.impl_clauses.fixed_indexes
    @test _lr_indexes(def) === nothing                      # indexed(_) fails before
    @test _lr_set(ld, :d, 2, 10) == LK.FTRUE
    @test def.impl_clauses.fixed_indexes
    @test _lr_indexes(def) == [([1], 128, 100.0f0, false, false)]   # not realised: filled at the first call
    # g/2: g(x,1) .. g(x,100): the first argument is the same everywhere, the second one discriminates
    def2 = _lr_facts!(gd, ld, :g, [[_lr_sym("x"), _lr_gnd(i)] for i in 1:100])
    @test _lr_set(ld, :g, 2, 10) == LK.FTRUE
    @test _lr_indexes(def2) == [([2], 128, 100.0f0, false, false)]
end

@testset "set_candidate_indexes: two single-argument indexes, best first" begin
    # e/2: e(I, I mod 5): arg 1 speedup 100 (128 buckets), arg 2 speedup 5 (8 buckets). swipl: [hash{arguments:[1] ..100.0}, hash{arguments:[2] ..5.0}]
    gd, ld = _lr_engine()
    def = _lr_facts!(gd, ld, :e, [[_lr_gnd(i), _lr_gnd(i % 5)] for i in 1:100])
    @test _lr_set(ld, :e, 2, 10) == LK.FTRUE
    @test _lr_indexes(def) ==
        [([1], 128, 100.0f0, false, false), ([2], 8, 5.0f0, false, false)]
    # f/2: f(I mod 5, I): the other way round — swipl: [hash{arguments:[2] ..100.0}, hash{arguments:[1] ..5.0}]
    def2 = _lr_facts!(gd, ld, :f, [[_lr_gnd(i % 5), _lr_gnd(i)] for i in 1:100])
    @test _lr_set(ld, :f, 2, 10) == LK.FTRUE
    @test _lr_indexes(def2) ==
        [([2], 128, 100.0f0, false, false), ([1], 8, 5.0f0, false, false)]
end

@testset "set_candidate_indexes: Max bounds the number of indexes" begin
    gd, ld = _lr_engine()
    # e1/2 as e/2 with Max 1: swipl keeps the best only: [hash{arguments:[1] ..100.0}]
    def = _lr_facts!(gd, ld, :e1, [[_lr_gnd(i), _lr_gnd(i % 5)] for i in 1:100])
    @test _lr_set(ld, :e1, 2, 1) == LK.FTRUE
    @test _lr_indexes(def) == [([1], 128, 100.0f0, false, false)]
    # e0/2 with Max 0: no index, but true and the predicate is fixed (pl-index.c: `clist->fixed_indexes = true` in the else branch)
    def0 = _lr_facts!(gd, ld, :e0, [[_lr_gnd(i), _lr_gnd(i % 5)] for i in 1:100])
    @test !def0.impl_clauses.fixed_indexes
    @test _lr_set(ld, :e0, 2, 0) == LK.FTRUE
    @test def0.impl_clauses.fixed_indexes
    @test _lr_indexes(def0) === nothing                     # swipl: predicate_property(e0(_,_), indexed(_)) fails
end

@testset "set_candidate_indexes: a combination of two arguments, sorted by speedup" begin
    # c/3: c(I mod 2, I mod 3, I) for I in 1..100. swipl 10.1.20, Max 10:
    #   [hash{arguments:[3] speedup:100.0 buckets:128}, hash{arguments:[1,2] speedup:5.834961891174316 buckets:8},
    #    hash{arguments:[2] speedup:2.958165168762207 buckets:8}, hash{arguments:[1] speedup:2.0 buckets:8}]
    # (the combination comes out of candidate_indexes after the single arguments and is moved up by sort_indexes: its speedup is above arg 2's)
    gd, ld = _lr_engine()
    def = _lr_facts!(
        gd, ld, :c, [[_lr_gnd(i % 2), _lr_gnd(i % 3), _lr_gnd(i)] for i in 1:100]
    )
    @test _lr_set(ld, :c, 3, 10) == LK.FTRUE
    ix = _lr_indexes(def)
    @test ix !== nothing && length(ix) == 4
    @test [x[1] for x in ix] == [[3], [1, 2], [2], [1]]
    # DIVERGES from the oracle 10.1.20 in the last number (8 there): hashIndex shifts the mask bits out of the key first (swipl-devel bb4ccf71),
    # so the keys of 0 and 1 have a hash without collisions in 4 buckets (pl-index.c perfect_size starts at 2<<MSB(2)); without the shift they need 8.
    @test [x[2] for x in ix] == [128, 8, 8, 4]
    @test ix[1][3] == 100.0f0 && ix[4][3] == 2.0f0
    @test isapprox(ix[2][3], 5.834961891174316f0; atol=1.0f-4)
    @test isapprox(ix[3][3], 2.958165168762207f0; atol=1.0f-4)
    @test !any(x[5] for x in ix) && !any(x[4] for x in ix) # none realised, no list index
    # Max 2: swipl: [arguments:[3], arguments:[1,2]]
    gd2, ld2 = _lr_engine()
    def2 = _lr_facts!(
        gd2, ld2, :c, [[_lr_gnd(i % 2), _lr_gnd(i % 3), _lr_gnd(i)] for i in 1:100]
    )
    @test _lr_set(ld2, :c, 3, 2) == LK.FTRUE
    @test [x[1] for x in _lr_indexes(def2)] == [[3], [1, 2]]
end

@testset "set_candidate_indexes: nothing worth an index" begin
    gd, ld = _lr_engine()
    # h/1: two clauses; n/2: one clause. swipl: true, and predicate_property(.., indexed(_)) fails
    defh = _lr_facts!(gd, ld, :h, [[_lr_gnd(1)], [_lr_gnd(2)]])
    @test _lr_set(ld, :h, 1, 10) == LK.FTRUE
    @test defh.impl_clauses.fixed_indexes
    @test _lr_indexes(defh) === nothing
    defn = _lr_facts!(gd, ld, :n, [[_lr_gnd(1), _lr_sym("a")]])
    @test _lr_set(ld, :n, 2, 10) == LK.FTRUE
    @test defn.impl_clauses.fixed_indexes
    @test _lr_indexes(defn) === nothing
    # a procedure without clauses (swipl: '$set_candidate_indexes'(nosuch/2, 10) is true; get_procedure's GP_RESOLVE makes it)
    @test _lr_set(ld, :nosuch, 2, 10) == LK.FTRUE
    @test LK.PL_exception(ld, 0) == 0
end

@testset "set_candidate_indexes: the module qualifier and a second call" begin
    gd, ld = _lr_engine()
    def = _lr_facts!(gd, ld, :d, [[_lr_gnd(i), _lr_sym("a")] for i in 1:100])
    # user:d/2 names the same predicate (swipl: true)
    @test _lr_set(ld, _lr_e(":", _lr_sym("user"), _lr_pi(:d, 2)), _lr_gnd(10)) == LK.FTRUE
    @test _lr_indexes(def) == [([1], 128, 100.0f0, false, false)]
    ci = def.impl_clauses.clause_indexes[1]
    # a second call keeps the index: get_existing_index finds the live one over the same arguments (swipl: the same list again)
    @test _lr_set(ld, :d, 2, 10) == LK.FTRUE
    @test _lr_indexes(def) == [([1], 128, 100.0f0, false, false)]
    @test def.impl_clauses.clause_indexes[1] === ci
    @test length(def.impl_clauses.clause_indexes) == 1
end

@testset "set_candidate_indexes: errors" begin
    gd, ld = _lr_engine()
    _lr_facts!(gd, ld, :d, [[_lr_gnd(i), _lr_sym("a")] for i in 1:100])
    # an unbound predicate indicator: get_procedure raises instantiation_error (swipl: error(instantiation_error, context(system:'$set_candidate_indexes'/2, _)))
    @test _lr_set(ld, nothing, _lr_gnd(10)) == LK.FFALSE
    @test _lr_formal(ld)[1] == "instantiation_error"
    # Max not an integer: PL_get_integer_ex (swipl: type_error(integer, a))
    @test _lr_set(ld, _lr_pi(:d, 2), _lr_sym("a")) == LK.FFALSE
    @test _lr_formal(ld)[1:2] == ("type_error", "integer")
    # Max a float: type_error(integer, 1.5)
    @test _lr_set(ld, _lr_pi(:d, 2), _lr_gnd(1.5)) == LK.FFALSE
    @test _lr_formal(ld)[1:2] == ("type_error", "integer")
    # Max unbound: instantiation_error
    @test _lr_set(ld, _lr_pi(:d, 2), nothing) == LK.FFALSE
    @test _lr_formal(ld)[1] == "instantiation_error"
    # KNOWN DIFFERENCE: Max < 0. pl-index.c:3550 `PL_domain_error("not_less_than_zero", A3)` names A3, a term reference past the two
    # arguments of this predicate: swipl 10.1.20 raises an API error there. This kernel names the Max given (A2):
    # domain_error(not_less_than_zero, -1). The row pins the exact current answer.
    @test _lr_set(ld, _lr_pi(:d, 2), _lr_gnd(-1)) == LK.FFALSE
    @test _lr_formal(ld) == ("domain_error", "not_less_than_zero", -1)
    # the predicate was left alone by every refused call
    @test LK.unify_index_pattern(
        LK.lookupProcedure(_lr_sym(:d), 2, LK.MODULE_user(gd)).definition
    ) === nothing
end

# ── `$candidate_indexes/3` (piece 3): pl_candidate_indexes3_va, put_hints, put_args, init_dict_keys ──────────────────────────────
# Expected values: swipl 10.1.20 `'$candidate_indexes'(PI, L, Max)` on the facts named in each testset (the C of these functions is the
# same at the pin). swipl's hash_info dicts are `hash_info{arguments:[..], list:B, ln_buckets:N, speedup:S}`.

"A fresh result variable and `Max`: call `'\$candidate_indexes'(PI, L, Max)`; `(answer, L's term reference)`."
function _lr_cand(ld, pind::Union{Nothing, _LR}, mx::Union{Nothing, _LR})
    a = LK.PL_new_term_refs(ld, 3)
    pvm = LK.PutVarMap()
    pind === nothing ? LK.PL_put_variable(ld, a) : LK.putSlotValue!(ld, a + 1, pind, pvm)
    LK.PL_put_variable(ld, a + 1)
    mx === nothing ? LK.PL_put_variable(ld, a + 2) : LK.putSlotValue!(ld, a + 3, mx, pvm)
    ctx = LK.foreign_context{_LR}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    return LK.pl_candidate_indexes3_va(ld, a, 3, ctx), a + 1
end
_lr_cand(ld, name::Symbol, arity::Int, mx::Int) =
    _lr_cand(ld, _lr_pi(name, arity), _lr_gnd(mx))

"A proper list of integers `l` holds, or `nothing`."
function _lr_intlist(ld, l)
    h = LK.PL_new_term_refs(ld, 2)
    cur = LK.PL_copy_term_ref(ld, l)
    out = Int[]
    while LK.PL_get_list(ld, cur, h, cur)
        n = LK.PL_get_integer(ld, h)
        n === nothing && return nothing
        push!(out, n)
    end
    return LK.PL_get_nil(ld, cur) ? out : nothing
end

"The `hash_info` dicts of the list `l` holds as `[(tag, speedup, ln_buckets, list, arguments)]`, or `nothing` when it is no such list."
function _lr_hint_list(ld, l)
    h = LK.PL_new_term_refs(ld, 2)
    cur = LK.PL_copy_term_ref(ld, l)
    out = Any[]
    while LK.PL_get_list(ld, cur, h, cur)
        LK.PL_is_dict(ld, h) || return nothing
        na = LK.PL_get_name_arity(ld, h)
        na === nothing && return nothing
        n = (na[2] - 1) ÷ 2
        arg(i) = (a=LK.PL_new_term_refs(ld, 1); @test LK._PL_get_arg(ld, i, h, a); a)
        tg = LK.PL_get_atom(ld, arg(1))
        d = Dict{String, Any}()
        for j in 0:(n - 1)
            kt = LK.PL_get_atom(ld, arg(3 + 2 * j))
            vt = arg(2 + 2 * j)
            key = String(lk_name(kt))
            d[key] =
                if key == "speedup"
                    LK.PL_get_float(ld, vt)
                elseif key == "ln_buckets"
                    LK.PL_get_integer(ld, vt)
                elseif key == "list"
                    String(lk_name(LK.PL_get_atom(ld, vt)))
                elseif key == "arguments"
                    _lr_intlist(ld, vt)
                else
                    :unexpected
                end
        end
        push!(
            out,
            (
                String(lk_name(tg)), d["speedup"], d["ln_buckets"], d["list"] == "true",
                d["arguments"], sort!(collect(keys(d)))
            )
        )
    end
    return LK.PL_get_nil(ld, cur) ? out : nothing
end

"The expected entry of `_lr_hint_list`: `hash_info` with `speedup`, `ln_buckets`, `list`, `arguments` (the four keys sorted by name)."
_lr_hi(speedup, lnb, list, args) =
    ("hash_info", speedup, lnb, list, args, ["arguments", "list", "ln_buckets", "speedup"])

@testset "\$candidate_indexes: one and two hashed arguments" begin
    # swipl 10.1.20, facts d(1..100, a): [hash_info{arguments:[1],list:false,ln_buckets:6,speedup:100.0}]
    gd, ld = _lr_engine()
    _lr_facts!(gd, ld, :d, [[_lr_gnd(i), _lr_sym("a")] for i in 1:100])
    rc, l = _lr_cand(ld, :d, 2, 10)
    @test rc == LK.FTRUE
    @test _lr_hint_list(ld, l) == [_lr_hi(100.0, 6, false, [1])]
    # e(I, I mod 5): [hash_info{arguments:[1],..ln_buckets:6,speedup:100.0}, hash_info{arguments:[2],..ln_buckets:2,speedup:5.0}]
    _lr_facts!(gd, ld, :e, [[_lr_gnd(i), _lr_gnd(i % 5)] for i in 1:100])
    rc, l = _lr_cand(ld, :e, 2, 10)
    @test rc == LK.FTRUE
    @test _lr_hint_list(ld, l) == [_lr_hi(100.0, 6, false, [1]), _lr_hi(5.0, 2, false, [2])]
    # f(I mod 5, I): the other way round: [arguments:[2] 100.0 (6), arguments:[1] 5.0 (2)]
    _lr_facts!(gd, ld, :f, [[_lr_gnd(i % 5), _lr_gnd(i)] for i in 1:100])
    rc, l = _lr_cand(ld, :f, 2, 10)
    @test rc == LK.FTRUE
    @test _lr_hint_list(ld, l) == [_lr_hi(100.0, 6, false, [2]), _lr_hi(5.0, 2, false, [1])]
    # g(x, I): the first argument is the same everywhere: [hash_info{arguments:[2],list:false,ln_buckets:6,speedup:100.0}]
    _lr_facts!(gd, ld, :g, [[_lr_sym("x"), _lr_gnd(i)] for i in 1:100])
    rc, l = _lr_cand(ld, :g, 2, 10)
    @test _lr_hint_list(ld, l) == [_lr_hi(100.0, 6, false, [2])]
    # s(I, I, a): two equally good arguments keep their order (sort_indexes!/candidate order): swipl [arguments:[1] .. 100.0, arguments:[2] .. 100.0]
    _lr_facts!(gd, ld, :s, [[_lr_gnd(i), _lr_gnd(i), _lr_sym("a")] for i in 1:100])
    rc, l = _lr_cand(ld, :s, 3, 10)
    @test _lr_hint_list(ld, l) ==
        [_lr_hi(100.0, 6, false, [1]), _lr_hi(100.0, 6, false, [2])]
    # the call only asks: the predicate is not given indexes (candidate_indexes! does not set them)
    @test LK.unify_index_pattern(
        LK.lookupProcedure(_lr_sym(:d), 2, LK.MODULE_user(gd)).definition
    ) === nothing
end

@testset "\$candidate_indexes: a combination of arguments (put_args with two)" begin
    # swipl 10.1.20, c(I mod 2, I mod 3, I) for I in 1..100, Max 10:
    #   [hash_info{arguments:[3],list:false,ln_buckets:6,speedup:100.0}, hash_info{arguments:[1,2],list:false,ln_buckets:2,speedup:5.834961891174316},
    #    hash_info{arguments:[2],list:false,ln_buckets:2,speedup:2.958165168762207}, hash_info{arguments:[1],list:false,ln_buckets:2,speedup:2.0}]
    # Max 2 keeps the first two; Max 1 the first; Max 0 gives []
    gd, ld = _lr_engine()
    _lr_facts!(gd, ld, :c, [[_lr_gnd(i % 2), _lr_gnd(i % 3), _lr_gnd(i)] for i in 1:100])
    rc, l = _lr_cand(ld, :c, 3, 10)
    @test rc == LK.FTRUE
    hl = _lr_hint_list(ld, l)
    @test hl !== nothing && length(hl) == 4
    @test [x[5] for x in hl] == [[3], [1, 2], [2], [1]]     # the list of arguments built from the last to the first
    # the last number is 2 in the oracle 10.1.20: the same shift in hashIndex (swipl-devel bb4ccf71) as in the '$set_candidate_indexes' rows above
    @test [x[3] for x in hl] == [6, 2, 2, 1]
    @test hl[1][2] == 100.0 && hl[4][2] == 2.0
    @test isapprox(hl[2][2], 5.834961891174316; atol=1.0e-4)   # Float32 widened to the Float64 term
    @test isapprox(hl[3][2], 2.958165168762207; atol=1.0e-4)
    @test !any(x[4] for x in hl) &&
        all(x[6] == ["arguments", "list", "ln_buckets", "speedup"] for x in hl)
    rc, l = _lr_cand(ld, :c, 3, 2)
    @test [x[5] for x in _lr_hint_list(ld, l)] == [[3], [1, 2]]
    rc, l = _lr_cand(ld, :c, 3, 1)
    @test [x[5] for x in _lr_hint_list(ld, l)] == [[3]]
    rc, l = _lr_cand(ld, :c, 3, 0)
    @test rc == LK.FTRUE && _lr_hint_list(ld, l) == Any[]    # swipl: []
end

@testset "\$candidate_indexes: list:true, nothing to index, the module qualifier" begin
    gd, ld = _lr_engine()
    # r(f(I), a) for I in 1..100 (swipl 10.1.20 answers the same for p([I|_]) and q([I,a])): the one functor everywhere makes a list-style
    # index: [hash_info{arguments:[1],list:true,ln_buckets:0,speedup:1.0}]
    _lr_facts!(gd, ld, :r, [[_lr_e("f", _lr_gnd(i)), _lr_sym("a")] for i in 1:100])
    rc, l = _lr_cand(ld, :r, 2, 10)
    @test rc == LK.FTRUE
    @test _lr_hint_list(ld, l) == [_lr_hi(1.0, 0, true, [1])]
    # two clauses and one clause, and a procedure without clauses: swipl [] each time (and true)
    _lr_facts!(gd, ld, :h, [[_lr_gnd(1)], [_lr_gnd(2)]])
    rc, l = _lr_cand(ld, :h, 1, 10)
    @test rc == LK.FTRUE && _lr_hint_list(ld, l) == Any[]
    _lr_facts!(gd, ld, :n, [[_lr_gnd(1), _lr_sym("a")]])
    rc, l = _lr_cand(ld, :n, 2, 10)
    @test rc == LK.FTRUE && _lr_hint_list(ld, l) == Any[]
    rc, l = _lr_cand(ld, :nosuch, 2, 10)
    @test rc == LK.FTRUE && _lr_hint_list(ld, l) == Any[]
    # user:d/2 names the same predicate (swipl: the same answer)
    _lr_facts!(gd, ld, :d, [[_lr_gnd(i), _lr_sym("a")] for i in 1:100])
    rc, l = _lr_cand(ld, _lr_e(":", _lr_sym("user"), _lr_pi(:d, 2)), _lr_gnd(10))
    @test rc == LK.FTRUE && _lr_hint_list(ld, l) == [_lr_hi(100.0, 6, false, [1])]
end

@testset "\$candidate_indexes: the answer is unified with the second argument" begin
    gd, ld = _lr_engine()
    _lr_facts!(gd, ld, :d, [[_lr_gnd(i), _lr_sym("a")] for i in 1:100])
    # A2 bound to something that is no list of the right length: swipl '$candidate_indexes'(d/2, foo, 10) and (d/2, f(x), 10) fail
    for bound in (_lr_sym("foo"), _lr_e("f", _lr_sym("x")))
        a = LK.PL_new_term_refs(ld, 3)
        pvm = LK.PutVarMap()
        LK.putSlotValue!(ld, a + 1, _lr_pi(:d, 2), pvm)
        LK.putSlotValue!(ld, a + 2, bound, pvm)
        LK.putSlotValue!(ld, a + 3, _lr_gnd(10), pvm)
        ctx = LK.foreign_context{_LR}(LK.FRG_FIRST_CALL, UInt(0), nothing)
        @test LK.pl_candidate_indexes3_va(ld, a, 3, ctx) == LK.FFALSE
        @test LK.PL_exception(ld, 0) == 0                  # a plain failure, no error
    end
    # the answer binds a variable A2: the dict is a dict (swipl: is_dict(X))
    rc, l = _lr_cand(ld, :d, 2, 10)
    @test rc == LK.FTRUE
    h = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_get_list(ld, l, h, h + 1) && LK.PL_is_dict(ld, h) &&
        LK.PL_get_nil(ld, h + 1)
end

@testset "\$candidate_indexes: errors" begin
    gd, ld = _lr_engine()
    _lr_facts!(gd, ld, :d, [[_lr_gnd(i), _lr_sym("a")] for i in 1:100])
    # swipl 10.1.20: error(instantiation_error, context(system:'$candidate_indexes'/3, _))
    rc, _ = _lr_cand(ld, nothing, _lr_gnd(3))
    @test rc == LK.FFALSE
    @test _lr_formal(ld)[1] == "instantiation_error"
    # Max = a: error(type_error(integer, a), _)
    rc, _ = _lr_cand(ld, _lr_pi(:d, 2), _lr_sym("a"))
    @test rc == LK.FFALSE
    @test _lr_formal(ld)[1:2] == ("type_error", "integer")
    # Max unbound: error(instantiation_error, _)
    rc, _ = _lr_cand(ld, _lr_pi(:d, 2), nothing)
    @test rc == LK.FFALSE
    @test _lr_formal(ld)[1] == "instantiation_error"
    # Max = -1: error(domain_error(not_less_than_zero, -1), _): A3 is the third argument here, as upstream (swipl names -1 too)
    rc, _ = _lr_cand(ld, _lr_pi(:d, 2), _lr_gnd(-1))
    @test rc == LK.FFALSE
    @test _lr_formal(ld) == ("domain_error", "not_less_than_zero", -1)
end
