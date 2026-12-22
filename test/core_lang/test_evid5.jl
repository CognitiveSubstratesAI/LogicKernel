# ORIGINAL: a differential of pl-stream.c S__wait's observable behaviour (the timeout of a stream) against swipl at the pin, with the kernel's known difference pinned; upstream's suites have no unit for it
# test/core_lang/test_evid5.jl — EVID5 (audit D-1443 (c)): pl-stream.c S__wait is the one (c) candidate whose behaviour the kernel does NOT
# reproduce: S__wait is still without code (checked at cdef44bd6; the `timeout` field and `Sfileno`
# exist), and `set_stream(S, timeout(T))` for a finite T is refused with
# `permission_error(timeout, stream, S)` (src/os/pl-file.jl, the `timeout` arm of set_stream; src/os/pl-stream.jl `S__fillbuf`'s DIVERGES).
# Class (iv), BLOCKED on a prerequisite still without code (evidence/EVID5/handoff.md): this file does not claim S__wait covered. It
#   - runs the rows both sides answer alike (t0, t1, t2, t7: the construct the kernel has for the `infinite` timeout),
#   - PINS, for the four rows where the kernel differs (t3-t6), the exact answer the kernel gives today, with swipl's answer in the
#     .out and in a comment (a test that knowingly differs from swipl pins both answers), and
#   - pins the prerequisite: there is no `S__wait`. A step that writes it fails the tripwire, and flips the four pins to swipl's
#     lines.
# test_evid5.pl holds the rows, each a predicate `tN(R)`; test_evid5.out is the pin's own swipl (10.1.20, 18168e62) answers; when `swipl` is
# on PATH the .out is checked against a live run as well, so it cannot go stale.
# UNTESTED on the kernel: written without a compile, the gate decides
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _E5TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_e5s(x) = lk_sym(_E5TL, Symbol(x))

_e5codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function e5enc(t::_E5TL, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _e5codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _e5codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _e5codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([e5enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _E5_PL = joinpath(@__DIR__, "test_evid5.pl")
const _E5_OUT = joinpath(@__DIR__, "test_evid5.out")

# the rows' names, in the order of the program
_e5_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_E5_PL, String))])

# the solutions of the row `name`/1, as `e5enc` lines (a Julia exception, a refusal included, is not caught here)
function _e5_row(gd, ld, name::String)::Vector{String}
    proc = LK.isCurrentProcedure(sym_key(_e5s(name)), 1, LK.MODULE_user(gd))
    if proc === nothing || !LK.isDefinedProcedure(gd, proc)
        return String["$name undefined"]
    end
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_E5TL, LK.fresh_var_keys!(1)), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    try
        n = 0
        while (n += 1) <= 100
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    try
                        e5enc(
                            mk_expr(_E5TL, _E5TL[_e5s(name), lk_answers(ld, (a:a)...)...])
                        )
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
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
    return String["$name" * join(" " .* sols)]
end

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions
function e5_kernel_lines(path::String, names::Vector{String})::Vector{String}
    gd = LK.PL_global_data{_E5TL}()
    ld = LK.PL_local_data{_E5TL}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * e5enc(ball::_E5TL)]
    for name in names
        append!(out, _e5_row(gd, ld, name))
    end
    return out
end

# the driver swipl runs to print its lines (the .out is its output): the same as evidence/EVID5/probe_driver.pl
const _E5_DRIVER = raw"""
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
function e5_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _E5_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# the line of row `n` whose answer is `error(permission_error(timeout, stream))`: what the kernel answers today where swipl succeeds
# (pl-file.c:2380-2382 is the C line this error is, taken when Sset_timeout(s, tmo) != 0; swipl never takes it: Sset_timeout sets the field)
_e5_perm(n::Int) =
    "t$n c" * _e5codes("t$n") * "/1(c" * _e5codes("error") * "/1(c" *
    _e5codes("permission_error") * "/2(a" *
    _e5codes("timeout") * ",a" * _e5codes("stream") * ")))"

@testset "EVID5: S__wait, the rows both sides answer alike and the kernel's pinned difference" begin
    names = _e5_names()
    expected = String.(readlines(_E5_OUT))
    # not a vacuous agreement: the .out has a line per row, and swipl's own answers are in it
    @test names == ["t$i" for i in 0:7]
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    line(n) = only(filter(l -> startswith(l, n * " "), expected))
    @test occursin(_e5codes("infinite"), line("t0"))                     # a stream has no timeout: `infinite`
    @test occursin(_e5codes("infinite"), line("t1"))                     # timeout(infinite) is accepted
    @test occursin(_e5codes("float"), line("t2")) && occursin(_e5codes("foo"), line("t2"))   # timeout(foo): type_error(float, foo)
    # swipl's answers where the kernel differs (the .out): a finite timeout is accepted, a file stream reads and flushes at once
    @test occursin("f0.5,c" * _e5codes("foo") * "/1(i1)", line("t3"))    # S__wait polls a regular file: readable, the read answers foo(1)
    @test occursin("f0.5," * "a" * _e5codes("ok"), line("t4"))           # S__flushbuf's wait: writable, the flush goes through
    @test occursin(_e5codes("io_error") * "/1(a" * _e5codes("read"), line("t5"))   # a string stream has no descriptor: "not a socket" (pl-stream.c:478)
    @test occursin("f0.0", line("t6"))                                   # tmo < 0 becomes 0 (pl-file.c:2377)
    @test occursin("a" * _e5codes("infinite") * ",a" * _e5codes("abc"), line("t7"))   # infinite: S__wait not called, the string stream reads

    kl = e5_kernel_lines(_E5_PL, names)
    @test length(kl) == length(expected)
    @test kl[1] == "ok"
    for n in ("t0", "t1", "t2", "t7")                                    # same answer on both sides
        @test only(filter(l -> startswith(l, n * " "), kl)) == line(n)
    end
    # KNOWN DIFFERENCE, pinned: swipl succeeds (the lines above), the kernel refuses the finite timeout at set_stream. When S__wait is
    # written (a TIMEOUT1 step) these four become `== line(n)` and the tripwire below fails first.
    for (i, n) in enumerate(("t3", "t4", "t5", "t6"))
        @test only(filter(l -> startswith(l, n * " "), kl)) == _e5_perm(i + 2)
        @test only(filter(l -> startswith(l, n * " "), kl)) != line(n)
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "EVID5 DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        sw = e5_swipl_lines(_E5_PL, names)
        @test sw == expected                                        # the .out is swipl's, still
    end
end

# white box: the prerequisite S__wait waits for, and the one flag it sets
@testset "EVID5: S__wait is still without code (the tripwire) and its flag is the C bit" begin
    # pl-stream.c:461-492 reads `s->timeout` and `Sfileno(s)`; both exist here, S__wait does not
    # (checked at cdef44bd6), which is why the rows t3-t6 differ. A step that writes S__wait must
    # flip the pins above, and so fails this row first.
    @test :timeout in fieldnames(LK.IOSTREAM)
    @test !isdefined(LK, :S__wait)
    # S__wait's failure sets SIO_TIMEOUT|SIO_FERR (pl-stream.c:510): SIO_TIMEOUT = SmakeFlag(24) (SWI-Stream.h:303) = bit 23
    @test LK.SIO_TIMEOUT == UInt32(0x00800000)
    # it is a bit of its own next to SIO_FERR, which the failure sets with it
    @test (LK.SIO_TIMEOUT & LK.SIO_FERR) == 0
end
