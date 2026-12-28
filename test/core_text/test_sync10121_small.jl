# ORIGINAL: the unit test of what the small files of swipl-devel V10.1.21 changed: os/pl-fmt.c (the largest precision, column and repeat count, the
# digit group of ~NI, the argument overflow) and pl-copyterm.c (unshare_attvar on an attribute list that is none). The expected values are read
# from the C of 10.1.21: the swipl on PATH is 10.1.20, which has none of the limits and does not return from the copy.
# test/core_text/test_sync10121_small.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SM = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SM_PL = raw"""
f(F, As, R) :- catch(format(atom(A), F, As), error(E, _), true), ( var(E) -> R = A ; R = E ).
len(F, As, N) :- format(atom(A), F, As), atom_length(A, N).
copy_bad(As) :- put_attrs(X, foo(1)), copy_term(X, Y), Y \== X, get_attrs(Y, As).
"""

"The engine with the program above loaded."
function _sm_engine()
    gd = LK.PL_global_data{_SM}()
    ld = LK.PL_local_data{_SM}(gd)
    f = joinpath(mktempdir(), "sm.pl")
    write(f, _SM_PL)
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("load failed")
    return gd, ld
end

"The last argument of `name(args..., R)`."
function _sm_ask(gd, ld, name::Symbol, args...)::_SM
    n = length(args) + 1
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_SM, name)), n, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, n)
    for (i, x) in enumerate(args)
        LK.putSlotValue!(ld, a + i, x)
    end
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    try
        rc = LK.PL_next_solution(gd, ld, qid)
        (rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST) || return lk_sym(_SM, :no_answer)
        return only(lk_answers(ld, (a + n - 1):(a + n - 1)...))
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
end

_sm_i(n) = lk_gnd(_SM, Int64(n))
_sm_list(items::Vector{_SM}) = foldr(
    (h, t) -> mk_expr(_SM, _SM[lk_sym(_SM, Symbol("[|]")), h, t]), items;
    init=mk_nil(_SM)
)
_sm_err(msg) = mk_expr(_SM, _SM[lk_sym(_SM, :format), lk_sym(_SM, Symbol(msg))])

@testset "sm01 the limits of format/3's numeric argument" begin
    gd, ld = _sm_engine()
    ask(fmt, args...) =
        _sm_ask(gd, ld, :f, lk_gnd(_SM, fmt), _sm_list(_SM[args...]))
    rep, prec, col = "repeat count too large", "precision too large", "column too large"
    limited = true
    for (fmt, args, msg) in (
        ("~1000001c", (_sm_i(97),), rep),
        ("~1000001c", (), rep),                         # before the arguments are counted
        ("~1000001n", (), rep),
        ("~1000001d", (_sm_i(1),), prec),
        ("~1000001D", (_sm_i(1),), prec),
        ("~*d", (_sm_i(1000001), _sm_i(1)), prec),
        ("~1000001e", (_sm_i(1),), prec),
        ("~1000001f", (_sm_i(1),), prec),
        ("~1000001g", (lk_gnd(_SM, 1.5),), prec),
        ("~1000001h", (lk_gnd(_SM, 1.5),), prec),
        ("~1000001s", (lk_gnd(_SM, "a"),), col),
        ("~1000001|", (), col),
        ("~1000001+", (), col),
        ("~600000|~600000+", (), col),                  # the sum
        ("~127I", (_sm_i(1),), "invalid digit group size"),
        ("~-1I", (_sm_i(1),), "invalid digit group size"),
        ("~2147483648d", (_sm_i(1),), "argument overflow"),
        # a column step past the limit from a column left of 0: the sum is within it, the argument is not
        ("~-5|~1000001+", (), col)
    )
        r = lk_eq(ask(fmt, args...), _sm_err(msg))
        @test r
        limited &= r
    end
    # the largest argument an int holds: asked only while the limit holds (without it the answer has 2^31 bytes)
    limited && @test lk_eq(ask("~2147483647d", _sm_i(1)), _sm_err(prec))
    @test lk_eq(ask("~126I", _sm_i(1234567)), lk_sym(_SM, Symbol("1234567")))
    @test lk_eq(ask("~1I", _sm_i(123)), lk_sym(_SM, Symbol("1_2_3")))
    for (fmt, args) in (("~1000000c", (_sm_i(97),)), ("~1000000|", ()))
        n = _sm_ask(gd, ld, :len, lk_gnd(_SM, fmt), _sm_list(_SM[args...]))
        @test lk_eq(n, _sm_i(1000000))
    end
end

# In a process of its own with a time limit: a walk of the attribute list that does not end yields to nobody, so only the end of
# its process stops it.
@testset "sm02 copy_term/2 of a variable whose attributes are no att/3 list" begin
    code = """
    using Test, LogicKernel
    const LK = LogicKernel
    include($(repr(joinpath(@__DIR__, "..", "term_under_test.jl"))))
    const _SM = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
    gd = LK.PL_global_data{_SM}()
    ld = LK.PL_local_data{_SM}(gd)
    f = joinpath(mktempdir(), "sm.pl")
    write(f, $(repr(_SM_PL)))
    first(LK.load_file!(gd, ld, f)) === :ok || error("load failed")
    goal = mk_expr(_SM, _SM[lk_sym(_SM, :copy_bad), lk_var(_SM, UInt64(1))])
    q = mk_expr(_SM, _SM[lk_sym(_SM, Symbol(":")), lk_sym(_SM, :user), goal])
    want = mk_expr(_SM, _SM[lk_sym(_SM, :foo), lk_gnd(_SM, Int64(1))])
    got = [LK.child(LK.child(a, 3), 2) for a in LK.query_answers(ld, q)]
    println(length(got) == 1 && lk_eq(only(got), want) ? "sm02 ok" : "sm02 other")
    """
    cmd = `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$(pkgdir(LogicKernel)) -e $code`
    out = joinpath(mktempdir(), "out")
    p = run(pipeline(ignorestatus(cmd); stdout=out); wait=false)
    # the child is on this file's term type; on an alternative one it compiles the kernel anew (195 s a start in CI)
    bound = get(ENV, "LOGICKERNEL_TERM", "reference") == "reference" ? 600.0 : 1800.0
    ended = timedwait(() -> process_exited(p), bound; pollint=1.0) === :ok
    ended || kill(p, Base.SIGKILL)
    wait(p)
    @test ended
    @test read(out, String) == "sm02 ok\n"
end
