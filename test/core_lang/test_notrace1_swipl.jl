# ORIGINAL: a differential of pl-pro.c's `'$notrace'/1` and pl-trace.c's notrace/0 and tracing/0 (PORT-E1) against swipl at the pin;
# test/core_lang/test_bisim_swipl.jl's harness (a program of rows, the kernel's lines against swipl 10.1.20's .out).
# test/core_lang/test_notrace1_swipl.jl — through a PROGRAM: test_notrace1_swipl.pl holds the rows, each a predicate `tN(R)`; the kernel
# consults it and enumerates every solution of every tN/1, and its lines are compared with test_notrace1_swipl.out — swipl 10.1.20's
# own (the pin's), printed by the driver below. When `swipl` is on PATH the .out is checked against a live run as well.
# Rows t0-t16 are `'$notrace'/1` (once, bindings kept, failure, the errors, a caught ball re-raised), t17-t21 the context module
# of the goal, t22-t32 its tracing status and `'$notrace'/2` inside it, t33-t41 notrace/0 and tracing/0, t42-t46 notrace/1 beside it.
# trace/0 is registered (the second testset) but no row calls it: swipl would enter the tracer. UNTESTED when written: nothing compiled.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _N1TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_n1_tls(::Type{T}, x) where {T} = lk_sym(T, Symbol(x))

_n1_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function _n1_enc(t::T, seen::Vector{UInt64}=UInt64[])::String where {T}
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _n1_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _n1_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _n1_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_n1_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _N1_PL = joinpath(@__DIR__, "test_notrace1_swipl.pl")
const _N1_OUT = joinpath(@__DIR__, "test_notrace1_swipl.out")

# the rows' names, in the order of the program
_n1_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_N1_PL, String))])

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions
function _n1_kernel_lines(
    ::Type{T}, path::String, names::Vector{String}
)::Vector{String} where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * _n1_enc(ball::T)]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_n1_tls(T, name)), 1, LK.MODULE_user(gd))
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
        while (n += 1) <= 100
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    try
                        _n1_enc(mk_expr(T, T[_n1_tls(T, name), lk_answers(ld, (a:a)...)...]))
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
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        push!(out, "$name" * join(" " .* sols))
    end
    return out
end

# the driver swipl runs to print its lines (the .out is its output)
const _N1_DRIVER = raw"""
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
function _n1_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _N1_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stderr=devnull, stdin=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# ONE extractor for both sides: how many times a line holds an atom (as `_n1_enc` writes it)
_n1_count(lines, word) = sum(l -> length(findall(_n1_codes(word), l)), lines; init=0)

const _N1_WORDS = (
    "caught", "failed", "not_tracing", "instantiation_error", "type_error",
    "existence_error", "inner", "user", "lists"
)

@testset "PORT-E1: '\$notrace'/1, notrace/0, tracing/0 == swipl's answers (the .out), through a program" begin
    names = _n1_names()
    expected = String.(readlines(_N1_OUT))
    # not a vacuous agreement: the .out has a line per row, and the rows' own evidence is in it
    @test length(names) == 47 && names == ["t$i" for i in 0:46]
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    body = expected[2:end]
    for w in _N1_WORDS
        @test _n1_count(body, w) >= 1
    end
    @test _n1_count(body, "not_tracing") >= 5 && _n1_count(body, "failed") >= 4

    kl = _n1_kernel_lines(_N1TL, _N1_PL, names)
    @test length(kl) == length(expected)
    for w in _N1_WORDS
        @test _n1_count(kl[2:min(end, length(expected))], w) == _n1_count(body, w)
    end
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, expected[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "PORT-E1 DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        @test _n1_swipl_lines(_N1_PL, names) == expected                      # the .out is swipl's, still
    end
end

# the registrations, as pl-ext.c's FRG table and pl-pro.c's PRED_DEF table make them (system module, the arities)
function _n1_registered(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    res = Tuple{String, Int, Bool}[]
    for (n, ar) in (("\$notrace", 1), ("trace", 0), ("notrace", 0), ("tracing", 0))
        proc = LK.isCurrentProcedure(sym_key(_n1_tls(T, n)), ar, LK.MODULE_system(gd))
        push!(res, (n, ar, proc !== nothing && LK.isDefinedProcedure(gd, proc)))
    end
    return res
end

@testset "PORT-E1: the four entries are defined in system" begin
    @test _n1_registered(_N1TL) ==
          [("\$notrace", 1, true), ("trace", 0, true), ("notrace", 0, true), ("tracing", 0, true)]
end
