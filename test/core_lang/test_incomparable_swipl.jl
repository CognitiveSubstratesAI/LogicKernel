# ORIGINAL: a differential of the consumers of the flag `incomparable` (pl-prims.c compare_std, compareStandard, compareStandardOrder,
# raiseIncomparable, ERR_INCOMPARABLE of pl-error.c; pl-list.c nat_sort and its `err`/`culprit`; pl-thread.c copy_local_data) against swipl at
# the pin; test/core_lang/test_bisim_swipl.jl's harness. The shapes are the `flag_*` tests of swipl-devel's tests/core_lang/test_compare_cyclic.pl.
# test/core_lang/test_incomparable_swipl.jl — through a PROGRAM: test_incomparable_swipl.pl holds the rows, each a predicate `tN(R)`; the
# kernel consults it and enumerates every solution of every tN/1, and its lines are compared with test_incomparable_swipl.out — swipl
# 10.1.20's own (the pin's), printed by the driver below. When `swipl` is on PATH the .out is checked against a live run as well.
# Rows t0-t9 compare/3 and the relations on a pair with no order (flag `error`: representation_error(standard_order(_, _)) with the
# predicate's context; ==/2, \==/2 and compare(=, _, _) never raise), t10-t14 the default and the flag read at each call, t15-t20 the
# culprit pair, t21-t28 pairs the fast walk orders or equates, t29-t50 sort/2, msort/2, sort/4, keysort/2, setof/3 (the raise and the
# comparable cases), t51-t55 acyclic terms and shared acyclic lists under the flag, t56-t58 partial_compare/3, t59-t62 the flag itself,
# t63-t69 variables, nested raise, dicts, t70-t74 an engine inherits the flag (copy_local_data), t75-t78 msort/2 on [A,B], [a,A,B],
# [a,A,a,B], [a,b,a,A,a,B] (the four comparison sites of pl-list.c nat_sort), t79-t85 the culprit pair of each sort (culp/4: always `ab`).
# The LK-ONLY testset states what swipl cannot: the walk's results on cells (CMP_ERROR with the exception pending, CMP_INCOMPARABLE
# with the culprit pair for compareStandardOrder_cells). UNTESTED when written: nothing compiled (PORT-G1; the rows are swipl's answers).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))             # `_rdb` for the LK-ONLY testset
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tls(::Type{T}, x) where {T} = lk_sym(T, Symbol(x))

_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function enc(t::T, seen::Vector{UInt64}=UInt64[])::String where {T}
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _IC_PL = joinpath(@__DIR__, "test_incomparable_swipl.pl")
const _IC_OUT = joinpath(@__DIR__, "test_incomparable_swipl.out")

# the rows' names, in the order of the program
_ic_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_IC_PL, String))])

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions
function kernel_lines(
    ::Type{T}, path::String, names::Vector{String}
)::Vector{String} where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * enc(ball::T)]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_tls(T, name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        sols = String[]
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        pvm = LK.PutVarMap()
        LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), pvm)
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        n = 0
        notported = false
        while (n += 1) <= 100
            rc = try
                LK.PL_next_solution(gd, ld, qid)
            catch e
                e isa LK.NotPortedError || rethrow()
                notported = true
                break
            end
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    try
                        enc(mk_expr(T, T[_tls(T, name), lk_answers(ld, (a:a)...)...]))
                    catch e
                        "export-error " * first(sprint(showerror, e), 80)
                    end
                )
                rc == LK.PL_S_LAST && break
            elseif rc == LK.PL_S_EXCEPTION
                push!(sols, "exception")
                break
            else
                break
            end
        end
        if notported
            push!(out, "$name notported")    # the run's ld is thrown away: the query stays open
            return out
        end
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        push!(out, "$name" * join(" " .* sols))
    end
    return out
end

# the driver swipl runs to print its lines (the .out is its output)
const DRIVER = raw"""
enc(T) :- enc(T, [], _).
enc(V, S0, S) :- var(V), !, ( vidx(S0, V, 0, I) -> S = S0 ; length(S0, I), append(S0, [V], S) ), format("V~w", [I]).
enc(T, S, S) :- T == [], !, write(nil).
enc(T, S, S) :- atom(T), !, atom_codes(T, Cs), format("a~w", [Cs]).
enc(T, S, S) :- string(T), !, string_codes(T, Cs), format("s~w", [Cs]).
enc(T, S, S) :- integer(T), !, format("i~w", [T]).
enc(T, S, S) :- rational(T, N, D), !, format("q~wr~w", [N, D]).
enc(T, S, S) :- float(T), !, format("f~w", [T]).
enc(T, S0, S) :- compound_name_arity(T, N, A),
    ( N == [] -> write('c[]') ; atom_codes(N, Cs), format("c~w", [Cs]) ),
    format("/~w(", [A]), encargs(1, A, T, S0, S), write(')').
encargs(I, A, _, S, S) :- I > A, !.
encargs(I, A, T, S0, S) :- arg(I, T, X), enc(X, S0, S1), ( I < A -> write(',') ; true ),
    I1 is I+1, encargs(I1, A, T, S1, S).
vidx([X|_], V, I, I) :- X == V, !.
vidx([_|Xs], V, I0, I) :- I1 is I0+1, vidx(Xs, V, I1, I).
fz_pred(N) :-
    format("~w", [N]), functor(G, N, 1),
    catch(findnsols(100, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
"""
function swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# ONE extractor for both sides: how many times a line holds an atom (as `enc` writes it)
_ic_count(lines, word) = sum(l -> length(findall(_codes(word), l)), lines; init=0)

const _IC_WORDS = (
    "representation_error",
    "standard_order",
    "domain_error",
    "failed",
    "ordered",
    "caught",
    "compare",
    "sort",
    "msort",
    "keysort",
    "arbitrary",
    "error"
)

@testset "INCOMPARABLE: the flag's consumers == swipl's answers (the .out), through a program" begin
    names = _ic_names()
    expected = String.(readlines(_IC_OUT))
    # not a vacuous agreement: the .out has a line per row, and the rows' own evidence is in it
    @test length(names) == 86 && names == ["t$i" for i in 0:85]
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    body = expected[2:end]
    for w in _IC_WORDS
        @test _ic_count(body, w) >= 1
    end
    @test _ic_count(body, "standard_order") >= 30 && _ic_count(body, "failed") >= 1

    kl = kernel_lines(_TL, _IC_PL, names)
    @test length(kl) == length(expected)
    for w in _IC_WORDS
        @test _ic_count(kl[2:min(end, length(expected))], w) == _ic_count(body, w)
    end
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, expected[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "INCOMPARABLE DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        @test swipl_lines(_IC_PL, names) == expected                          # the .out is swipl's, still
    end
end

# LK-ONLY: the walk on cells. X = f(X, a) and Y = f(Y, b): the fast walk says `<`, the descent cycles (no order).
@testset "LK-ONLY: compareStandard_cells, compareStandardOrder_cells and the flag" begin
    X, Y = _rv(1), _rv(2)
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, 4)
    pvm = LK.PutVarMap()
    for (i, v) in enumerate(_R[X, _rf("f", X, _rs("a")), Y, _rf("f", Y, _rs("b"))])
        LK.putSlotValue!(ld, t + i, v, pvm)
    end
    @test LK.do_unify_cells(ld, -(t + 1), -(t + 2)) == LK.BOOLEX_TRUE      # X = f(X, a)
    @test LK.do_unify_cells(ld, -(t + 3), -(t + 4)) == LK.BOOLEX_TRUE      # Y = f(Y, b)
    l1, l2 = -(t + 1), -(t + 3)
    @test !ld.prolog_flag_incomparable_error
    # arbitrary: the fast answer, no exception, the culprit never asked for
    @test LK.compareStandard_cells(ld, l1, l2, false) == LK.CMP_LESS
    @test LK.PL_exception(ld, 0) == 0
    cul = Int[0, 0]
    @test LK.compareStandardOrder_cells(ld, l1, l2, cul) == LK.CMP_LESS
    @test cul == [0, 0]
    # error: compareStandardOrder_cells answers CMP_INCOMPARABLE with the pair, compareStandard_cells raises
    ld.prolog_flag_incomparable_error = true
    cul = Int[0, 0]
    @test LK.compareStandardOrder_cells(ld, l1, l2, cul) == LK.CMP_INCOMPARABLE
    @test cul != [0, 0]
    @test LK.PL_exception(ld, 0) == 0                    # nothing raised by the ordering part
    @test LK.compareStandard_cells(ld, l1, l2, false) == LK.CMP_ERROR
    @test LK.PL_exception(ld, 0) != 0                    # raiseIncomparable's exception is pending
    LK.PL_clear_exception(ld)
    # equality mode never raises and never asks for a culprit
    @test LK.compareStandard_cells(ld, l1, l2, true) == LK.CMP_NOTEQ
    @test LK.PL_exception(ld, 0) == 0
    # the same term twice, and an acyclic pair, are ordered under the flag
    @test LK.compareStandard_cells(ld, l1, l1, false) == LK.CMP_EQUAL
    @test LK.compareStandard_cells(ld, -(t + 2), -(t + 2), false) == LK.CMP_EQUAL
    ld.prolog_flag_incomparable_error = false
    @test isempty(ld.cycle_cells)                        # every link made by the walks is gone
end
