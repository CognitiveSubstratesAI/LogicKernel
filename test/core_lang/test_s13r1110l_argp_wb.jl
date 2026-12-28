# ORIGINAL: LK-ONLY — a young value that only an old cell holds while collections run with the argument stack pointing into the global
# stack (pl-gc.c `state.global_argp`, af9e2e7e:5091-5116): the old cell stays in the remembered set (S13R1110L; S13VTEST VA3, VA4).
# test/core_lang/test_s13r1110l_argp_wb.jl
# `s/1` is made old by `'$garbage_collect'`, then `setarg/3` puts a new `y(1,2)` into it: nothing else holds that term. The loop writes
# 100 nested compounds per element with `gc_force`, so the collections run while a term is written and the survivors stay young.
# In `va4` the loop runs while the old cell holds 0 and the trail holds `y(1,2)`; backtracking puts it back and the loop runs again.
# The answers are those of swipl 11.1.0 on the same programs (y(1,2) in both).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-gcdriver.jl, src/pl-gcmark.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"`depth` nested `f/2` over `x`, the inner compound first and last in turn: both `B_FUNCTOR` (it pushes ARGP) and `B_RFUNCTOR`."
function _vl_nest(::Type{T}, x::T, depth::Int)::T where {T}
    t = x
    for k in 1:depth
        t = isodd(k) ? _rf("f", t, x) : _rf("f", x, t)
    end
    return t
end

const _VL_PROG =
    let X = _rv(1), Xs = _rv(2), V = _rv(3), S = _rv(4), A = _rv(5)
        nest = _vl_nest(_R, X, 100)
        gc = _rf("\$garbage_collect", _rg(0))
        start = (
            _rf("=", S, _rf("s", _rg(0))), gc,
            _rf("setarg", _rg(1), S, _rf("y", _rg(1), _rg(2)))
        )
        Tuple{_R, Union{Nothing, _R}}[
            (_rf("e", A, A), nothing),
            (_rf("drop", _rnil()), nothing),
            (_rf("drop", _rcons(X, Xs)), _rconj(_rf("e", V, nest), _rf("drop", Xs))),
            (
                _rf("va3", Xs, A),
                _rconj(start..., _rf("drop", Xs), _rf("=", S, _rf("s", A)))
            ),
            (
                _rf("va4", Xs, A),
                _rconj(start..., _rf("ph", Xs, S), _rf("=", S, _rf("s", A)))
            ),
            (
                _rf("ph", Xs, S),
                _rconj(_rf("setarg", _rg(1), S, _rg(0)), _rf("drop", Xs), _rs("fail"))
            ),
            (_rf("ph", Xs, _rv(6)), _rf("drop", Xs))
        ]
    end

"The answers of `name(1..n, A)` under forced collections, the collections inside a term and the minor collections."
function _vl_run(name::String, n::Int, force::Bool)
    db = _rdb(copy(_VL_PROG))
    ld = db.ld
    force && LK.setPrologFlagMask!(ld, LK.PLFLAG_GC_GENERATIONAL)
    ld.gc_force = force
    out = _rcall(db, _rf(name, _rints(1:n), _rv(90)))
    ld.gc_force = false
    return first.(out),
    count(==(:B_RFUNCTOR), ld.gc_safe_hits),
    ld.gc.stats.totals.minor_collections
end

@testset "an old cell keeps its young value over collections while a term is written: $name" for name in
                                                                                                 (
    "va3", "va4"
)
    want = String[_rcanonical(_rf(name, _rints(1:100), _rf("y", _rg(1), _rg(2))))]
    off, hits0, _ = _vl_run(name, 100, false)
    @test off == want && hits0 == 0
    on, hits, minor = _vl_run(name, 100, true)
    @test on == want
    @test hits >= 2 && minor >= 2                    # the row is empty without them
end
