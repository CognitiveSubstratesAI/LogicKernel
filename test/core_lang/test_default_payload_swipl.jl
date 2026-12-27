# ORIGINAL: a system started on the package's own term type answers swipl's numbers; no swipl-devel test file asks this of an embedding.
# test/core_lang/test_default_payload_swipl.jl — T1: `PL_initialise!(DefaultTerm, argv)`, which a host calls that takes the
# default (packages/sweep/sweep.jl, packages/swipy/mod_swipl_module.jl), then goals whose answers need a big integer
# or a rational. The expected values are swipl's (10.1.20, probed 2026-12-25), asked again live where swipl is present.
# Not term-generic: the subject is `DefaultTerm`, the type the test files ask for as `Term` on the usual payload.
using Test, LogicKernel
const LK = LogicKernel

const _DP_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)
const _DP_SWIPL_REQUIRED = get(ENV, "LOGICKERNEL_REQUIRE_SWIPL", "") == "1"

const _DP_PROG = """
dp(X, Y) :- X is 2**100, Y is 1r3 + 1.
dp_neg(X) :- X is -(2**100).
dp_over(X) :- X is 9223372036854775807 + 1.
dp_under(X) :- X is 2**100 - 2**100 + 5.
dp_whole(X) :- X is 2r3 * 3.
dp_text(A) :- X is 2**100, Y is 1r3 + 1, format(atom(A), "~w ~w", [X, Y]).
dp_sorted(L) :- B is 2**70, msort([a, B, 1.0e30, 5r2, 2.5, 1, 1.0, 0.5, 1r3], L).
dp_is_big(N) :- N =:= 2**100, X is 2**100, N == X.
dp_is_third(Q) :- Q =:= 1r3, X is 1r3, Q == X.
dp_facts(1267650600228229401496703205376, big).
dp_facts(1r3, third).
"""

@testset "DefaultTerm is the term type of the usual payload" begin
    @test DefaultTerm === Term{Union{Int64, Float64, String, BigInt, Rational{BigInt}}}
end

@testset "a system started on DefaultTerm has swipl's big integers and rationals" begin
    T = DefaultTerm
    gd, ld, ok = LK.PL_initialise!(T, String["swipl", "-f", "none", "-F", "none"])
    @test ok
    path = joinpath(mktempdir(), "dp.pl")
    write(path, _DP_PROG)
    @test load_file!(gd, ld, path) == (:ok, nothing)
    v(k) = var_term(T, UInt64(k))
    g(name, args...) = mk_expr(T, T[mk_sym(T, name), args...])
    one(name) = gnd_value(child(only(query_answers(ld, g(name, v(1)))), 2))

    a = only(query_answers(ld, g(:dp, v(1), v(2))))
    x, y = gnd_value(child(a, 2)), gnd_value(child(a, 3))
    @test x isa BigInt && x == big(1267650600228229401496703205376)
    @test y isa Rational{BigInt} && y == big(4) // 3
    @test one(:dp_neg) == -big(1267650600228229401496703205376)
    @test one(:dp_over) == big(9223372036854775808)
    @test one(:dp_under) === Int64(5)                      # an integer that fits is an Int64 again
    @test one(:dp_whole) === Int64(2)                      # 2r1 is the integer
    text = only(query_answers(ld, g(:dp_text, v(1))))
    @test sym_text(child(text, 2)) == "1267650600228229401496703205376 4r3"
    # the standard order over all number types: by value, the float first on a tie
    l = child(only(query_answers(ld, g(:dp_sorted, v(1)))), 2)
    got = Any[]
    while is_pair(l)
        e = child(l, 2)
        push!(got, kind(e) === GND ? gnd_value(e) : sym_text(e))
        l = child(l, 3)
    end
    @test is_nil(l)
    want = Any[big(1) // 3, 0.5, 1.0, 1, 2.5, big(5) // 2, big(2) ^ 70, 1.0e30, "a"]
    @test length(got) == length(want) &&
        all(i -> got[i] isa typeof(want[i]) && got[i] == want[i], eachindex(want))

    # a host's own values go in
    @test length(query_answers(ld, g(:dp_is_big, mk_gnd(T, big(2)^100)))) == 1
    @test isempty(query_answers(ld, g(:dp_is_big, mk_gnd(T, big(2)^100 + 1))))
    @test length(query_answers(ld, g(:dp_is_third, mk_gnd(T, big(1) // 3)))) == 1
    # and find the clause a big constant stands in
    for (n, name) in ((big(2)^100, "big"), (big(1) // 3, "third"))
        f = only(query_answers(ld, g(:dp_facts, mk_gnd(T, n), v(1))))
        @test sym_text(child(f, 3)) == name
    end
    @test isempty(query_answers(ld, g(:dp_facts, mk_gnd(T, big(2)^100 + 1), v(1))))

    if _DP_SWIPL !== nothing
        goal =
            "consult('$path'), dp(X, Y), dp_neg(N), dp_over(O), dp_under(U), dp_whole(W), " *
            "dp_sorted(L), forall(member(E, [X, Y, N, O, U, W, L]), (print(E), nl))"
        out = read(
            pipeline(`$_DP_SWIPL -q -f none -F none -g $goal -t halt`; stdin=devnull),
            String
        )
        @test split(chomp(out), '\n') == [
            "1267650600228229401496703205376", "4r3", "-1267650600228229401496703205376",
            "9223372036854775808", "5", "2",
            "[1r3,0.5,1.0,1,2.5,5r2,1180591620717411303424,1.0e+30,a]"
        ]
    else
        @test !_DP_SWIPL_REQUIRED
        @warn "test_default_payload_swipl.jl: no swipl; the answers checked against the pinned values only"
    end
end
