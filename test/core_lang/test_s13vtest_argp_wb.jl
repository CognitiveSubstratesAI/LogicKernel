# ORIGINAL: LK-ONLY — programs whose collections run while the argument stack points into the global stack (pl-gc.c `state.global_argp`,
# af9e2e7e:5091-5116), through the whole of `garbageCollect` (S13VTEST).
# test/core_lang/test_s13vtest_argp_wb.jl
# While a compound is being written its cells are filled through ARGP and the argument stack, without the write barrier, so the
# survivors of such a collection stay young: `gen_bar` does not move, the roots and the saved values of the trail are remembered again.
# The programs write a term of 100 nested compounds in one clause, by a head in write mode or as a body argument. `gc_force` collects
# whenever the global stack is full, and nearly all space is asked for inside that term (site `:B_RFUNCTOR`; by the head programs the
# outermost compound asks at `:H_RFUNCTOR`, so there every hit has ARGP on the global stack). Terms are read back by a head in read mode.
# The answers are those of swipl 11.1.0 on the same programs (ok; ok; the input list; 0, then y(1,2)).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-gcdriver.jl, src/pl-gcmark.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"`depth` nested `f/2` over `x`, the inner compound first and last in turn: both `B_FUNCTOR` (it pushes ARGP) and `B_RFUNCTOR`."
function _va_nest(::Type{T}, x::T, depth::Int)::T where {T}
    t = x
    for k in 1:depth
        t = isodd(k) ? _rf("f", t, x) : _rf("f", x, t)
    end
    return t
end

const _VA_PROG =
    let X = _rv(1), Xs = _rv(2), V = _rv(3), L = _rv(4), S = _rv(5), T = _rv(6), A = _rv(7)
        nest = _va_nest(_R, X, 100)
        gc = _rf("\$garbage_collect", _rg(0))
        xs = _rcons(X, Xs)
        vs = _rcons(_rf("v", X, V), L)
        # an old s/1 whose argument is bound to the new list, the check of the list at the end
        whole(name, loop) = (
            _rf(name, Xs, A),
            _rconj(
                _rf("=", S, _rf("s", _rv(8))), gc, _rf("=", S, _rf("s", T)),
                _rf(loop, Xs, T),
                _rf("=", S, _rf("s", L)), _rf("ground", L), _rf("check", Xs, L),
                _rf("=", A, _rs("ok"))
            )
        )
        Tuple{_R, Union{Nothing, _R}}[
            (_rf("r", X, nest), nothing),
            (_rf("e", A, A), nothing),
            # the terms stay alive: written by a head, written as a body argument
            (_rf("looph", _rnil(), _rnil()), nothing),
            (_rf("looph", xs, vs), _rconj(_rf("r", X, V), _rf("looph", Xs, L))),
            (_rf("loopb", _rnil(), _rnil()), nothing),
            (_rf("loopb", xs, vs), _rconj(_rf("e", V, nest), _rf("loopb", Xs, L))),
            (_rf("check", _rnil(), _rnil()), nothing),
            (_rf("check", xs, vs), _rconj(_rf("r", X, V), _rf("check", Xs, L))),
            whole("goh", "looph"),
            whole("gob", "loopb"),
            # the terms are garbage after one check, the list of their numbers stays
            (_rf("drop", _rnil(), _rnil()), nothing),
            (
                _rf("drop", xs, _rcons(X, L)),
                _rconj(_rf("r", X, V), _rf("r", X, V), _rf("drop", Xs, L))
            ),
            (
                _rf("god", Xs, A),
                _rconj(
                    _rf("=", S, _rf("s", _rv(8))), gc, _rf("=", S, _rf("s", T)),
                    _rf("drop", Xs, T), _rf("=", S, _rf("s", A))
                )
            ),
            # an old cell whose young value only the trail holds while the loop of inner2/1 collects
            (
                _rf("gou", Xs, A),
                _rconj(
                    _rf("=", S, _rf("s", _rg(0))), gc,
                    _rf("setarg", _rg(1), S, _rf("y", _rg(1), _rg(2))), _rf("inner", Xs, S),
                    _rf("=", S, _rf("s", A))
                )
            ),
            (
                _rf("inner", Xs, S),
                _rconj(_rf("setarg", _rg(1), S, _rg(0)), _rf("inner2", Xs))
            ),
            (_rf("inner", Xs, S), _rf("drop", Xs, L)),
            (_rf("inner2", Xs), nothing),
            (_rf("inner2", Xs), _rconj(_rf("drop", Xs, L), _rs("fail")))
        ]
    end

"The answers of `name(1..n, A)`, the sites of the forced collections and the totals (collections, minor ones); `from` is the answer after which they are forced."
function _va_run(name::String, n::Int, force::Bool; from::Int=0)
    db = _rdb(copy(_VA_PROG))
    ld = db.ld
    force && LK.setPrologFlagMask!(ld, LK.PLFLAG_GC_GENERATIONAL)
    ld.gc_force = force && from == 0
    out = _rcall(
        db, _rf(name, _rints(1:n), _rv(90));
        at=(qid, k) -> (force && k == from && (ld.gc_force = true); nothing)
    )
    ld.gc_force = false
    totals = ld.gc.stats.totals
    @test ld.gc.status.blocked == 0 && !ld.gc.status.active && ld.gc.young_base == 0
    @test LK.gen_check_no_marks(ld) == 0
    return first.(out), count(==(:B_RFUNCTOR), ld.gc_safe_hits),
    (totals.collections, totals.minor_collections)
end

_va_answer(name, n, a) = _rcanonical(_rf(name, _rints(1:n), a))

@testset "collections while a term is written: $name" for (name, n, from, answers) in (
    ("goh", 150, 0, _R[_rs("ok")]),                 # the terms stay alive, written by a head
    ("gob", 150, 0, _R[_rs("ok")]),                 # the same, a body argument
    ("god", 400, 0, _R[_rints(1:400)]),             # the terms are garbage: more collections, one after the other
    ("gou", 400, 1, _R[_rg(0), _rf("y", _rg(1), _rg(2))])    # forced after the first answer
)
    want = String[_va_answer(name, n, a) for a in answers]
    @test !isempty(want)
    off, hits0, _ = _va_run(name, n, false)
    @test off == want && hits0 == 0
    on, hits, (all_gc, minor) = _va_run(name, n, true; from)
    @test on == want
    # the row is empty without them: collections inside the term, and minor ones, one of which starts from what another remembered
    @test hits >= 2
    @test all_gc >= minor >= 2
end
