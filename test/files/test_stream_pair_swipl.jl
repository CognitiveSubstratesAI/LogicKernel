# ORIGINAL: a differential of pl-file.c's stream_pair/3, the pair branches of get_stream_handle and pl_close and the SH_NOPAIR users (PORT-E2)
# against swipl at the pin; test/core_lang/test_bisim_swipl.jl's harness (a program of rows, the kernel's lines against swipl 10.1.20's .out).
# test/files/test_stream_pair_swipl.jl — through a PROGRAM: test_stream_pair_swipl.pl holds the rows, each a predicate `tN(R)`; the kernel
# consults it and enumerates every solution of every tN/1, and its lines are compared with test_stream_pair_swipl.out — swipl 10.1.20's
# own (the pin's), printed by the driver below. When `swipl` is on PATH the .out is checked against a live run as well.
# Rows t0-t3 are the plunit_stream_pair block of tests/core_text/test_io.pl, t4-t10 making and taking apart a pair, t11-t25 the errors, t26-t30
# the side a pair gives to read/write calls, t31-t46 close/1,2 of a pair and of its sides, t47-t55 SH_NOPAIR (flag error_ambiguous_stream_pair
# false and true), t56-t58 a single stream as the pair, t59-t65 the side that answers, '$put_token'/2 and '$stream_property'/2. UNTESTED when written: nothing compiled.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SPTL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_sp_tls(::Type{T}, x) where {T} = lk_sym(T, Symbol(x))

_sp_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function _sp_enc(t::T, seen::Vector{UInt64}=UInt64[])::String where {T}
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _sp_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _sp_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _sp_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_sp_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _SP_PL = joinpath(@__DIR__, "test_stream_pair_swipl.pl")
const _SP_OUT = joinpath(@__DIR__, "test_stream_pair_swipl.out")

# the rows' names, in the order of the program
_sp_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_SP_PL, String))])

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions
function _sp_kernel_lines(
    ::Type{T}, path::String, names::Vector{String}
)::Vector{String} where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * _sp_enc(ball::T)]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_sp_tls(T, name)), 1, LK.MODULE_user(gd))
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
                        _sp_enc(mk_expr(T, T[_sp_tls(T, name), lk_answers(ld, (a:a)...)...]))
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
const _SP_DRIVER = raw"""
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
function _sp_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _SP_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stderr=devnull, stdin=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# ONE extractor for both sides: how many times a line holds an atom (as `_sp_enc` writes it)
_sp_count(lines, word) = sum(l -> length(findall(_sp_codes(word), l)), lines; init=0)

const _SP_WORDS = (
    "existence_error", "domain_error", "type_error", "permission_error", "instantiation_error",
    "stream_pair", "stream", "end_of_file", "unbound", "bound", "same", "failed", "ok", "aliases",
    "user_input", "user_output", "int", "read", "write"
)

@testset "PORT-E2: stream_pair/3 and a pair in get_stream_handle, pl_close == swipl's answers (the .out), through a program" begin
    names = _sp_names()
    expected = String.(readlines(_SP_OUT))
    # not a vacuous agreement: the .out has a line per row, and the rows' own evidence is in it
    @test length(names) == 66 && names == ["t$i" for i in 0:65]
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    body = expected[2:end]
    for w in _SP_WORDS
        @test _sp_count(body, w) >= 1
    end
    @test _sp_count(body, "existence_error") >= 8 && _sp_count(body, "type_error") >= 8 && _sp_count(body, "ok") >= 8

    kl = _sp_kernel_lines(_SPTL, _SP_PL, names)
    @test length(kl) == length(expected)
    for w in _SP_WORDS
        @test _sp_count(kl[2:min(end, length(expected))], w) == _sp_count(body, w)
    end
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, expected[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "PORT-E2 DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        @test _sp_swipl_lines(_SP_PL, names) == expected                      # the .out is swipl's, still
    end
end

# the registration, as pl-file.c's PRED_DEF table makes it (system module), and the lookup flag's value
@testset "PORT-E2: stream_pair/3 is defined in system, SH_NOPAIR is pl-file.c's 0x20" begin
    gd = LK.PL_global_data{_SPTL}()
    proc = LK.isCurrentProcedure(sym_key(_sp_tls(_SPTL, "stream_pair")), 3, LK.MODULE_system(gd))
    @test proc !== nothing && LK.isDefinedProcedure(gd, proc)
    @test LK.SH_NOPAIR == 0x20 && (LK.SH_NOPAIR & (LK.SH_ERRORS | LK.SH_ALIAS | LK.SH_UNLOCKED | LK.SH_OUTPUT | LK.SH_INPUT)) == 0
end
