# ORIGINAL: a differential of pl-mutex.c's predicates (THR-M1, one OS thread) against swipl at the pin: mutex_create/1,2, mutex_destroy/1,
# mutex_lock/1, mutex_trylock/1, mutex_unlock/1, mutex_unlock_all/0, mutex_property/2 and with_mutex/2; test/core_lang/test_bisim_swipl.jl's harness
# test/core_lang/test_mutex_swipl.jl — through a PROGRAM: test_mutex_swipl.pl holds the rows, each a predicate `t_<id>(R)` run in order in
# one database; the kernel consults it and enumerates every solution of every row, and its lines are compared with test_mutex_swipl.out —
# swipl 10.1.20's own (the pin binary's, two runs byte-identical), printed by the driver below. When `swipl` is on PATH the .out is checked
# against a live run as well. Rows t_m01-t_m56: the main thread's behaviour; t_w01-t_w16: with_mutex/2 in its O_PLMT form.
# KNOWN DIFFERENCES (the kernel runs ONE thread; named in src/pl-mutex.jl's header): no row has a second thread, so a mutex another thread
# holds (EBUSY from mutex_trylock/1, "not owner" from mutex_unlock/1, a blocked mutex_lock/1) is not reached; swipl's own answers there come
# with the thread-create step. THE PIN IS 10.1.20: swipl 11.1.0 (af9e2e7e) counts a mutex's users (`get_mutex`/`put_mutex`) and releases a
# thread's mutexes when it exits; neither shows with one thread, and neither is ported (a row for each comes with the thread-exit step).
# UNTESTED when written: nothing compiled (edit-only).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: all three: the predicates take the term type through the term interface (atoms, integers, compounds)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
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

const _MX_PL = joinpath(@__DIR__, "test_mutex_swipl.pl")
const _MX_OUT = joinpath(@__DIR__, "test_mutex_swipl.out")

# the rows' names, in the order of the program
_mx_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t_[mw]\d+)\(R\) :-"m, read(_MX_PL, String))])

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions; the run's database for the white-box rows
function kernel_lines(::Type{T}, path::String, names::Vector{String}) where {T}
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
        LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), LK.PutVarMap())
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        n = 0
        while (n += 1) <= 50
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(sols, enc(mk_expr(T, T[_tls(T, name), lk_answers(ld, (a:a)...)...])))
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
    return out, gd, ld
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
    catch(findnsols(50, G, G, Gs), _, Gs = [exception]),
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
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# ONE extractor for both sides: how many times a line holds an atom (as `enc` writes it)
_mx_count(lines, word) = sum(l -> length(findall(_codes(word), l)), lines; init=0)

const _MX_WORDS = (
    "raised",
    "type_error",
    "existence_error",
    "permission_error",
    "domain_error",
    "instantiation_error",
    "uninstantiation_error",
    "locked",
    "unlocked",
    "status"
)

@testset "MUTEX: pl-mutex.c's predicates == swipl's answers (the .out), through a program" begin
    names = _mx_names()
    expected = String.(readlines(_MX_OUT))
    # not a vacuous agreement: the .out has a line per row, and the rows' own evidence is in it
    @test length(names) == 72
    @test names == [["t_m$(lpad(i, 2, '0'))" for i in 1:56]; ["t_w$(lpad(i, 2, '0'))" for i in 1:16]]
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i]), eachindex(names))
    body = expected[2:end]
    for w in _MX_WORDS
        @test _mx_count(body, w) >= 1
    end
    @test _mx_count(body, "raised") >= 25 && _mx_count(body, "locked") >= 10
    @test any(l -> !occursin(" ", l), body)                          # a row that failed: its line has no answer

    kl, gd, ld = kernel_lines(_TL, _MX_PL, names)
    @test length(kl) == length(expected)
    for w in _MX_WORDS
        @test _mx_count(kl[2:min(end, length(expected))], w) == _mx_count(body, w)
    end
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, expected[i])
    end
    @test LK.live_states(ld) == 0                                    # every mutex_property/2 state was given back

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "MUTEX DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        @test swipl_lines(_MX_PL, names) == expected                  # the .out is swipl's, still
    end
end
