# ORIGINAL: a differential of ENC_ANSI in pl-stream.c (put_code, Scanrepresent, Sgetcode; pl-file.c read_pending_input: libc's
# wcrtomb/mbrtowc under the process LC_CTYPE, the mbstate in the stream) against swipl at the pin; test/core_lang/test_bisim_swipl.jl's harness
# test/files/test_ansi_swipl.jl — through a PROGRAM: test_ansi_swipl.pl holds the rows, each a predicate `tN(R)`; the kernel consults
# it and enumerates every solution of every tN/1, and its lines are compared with test_ansi_swipl.out — swipl 10.1.20's own (the
# pin's), printed by the driver below. When `swipl` is on PATH the .out is checked against a live run as well.
# Rows t0-t5 are put_code on a text-encoded null stream under LC_CTYPE C.utf8 (every code representable, 1 to 4 bytes) and C (ASCII
# only: an error above 127; with representation_errors(prolog|xml) the escape is written), t5 several codes on one stream (the
# mbstate), t6-t10 Scanrepresent through writeq/2 (an atom quoted when the stream cannot represent a character of it), t11-t18
# the read side (get_code, peek_code, read_pending_codes: 1 to 4 byte sequences, a bad byte, a sequence cut by the end of file, NUL). Every row
# sets LC_CTYPE itself (setlocale/3) and restores it, so the .out is the same under LANG=en_US.UTF-8, C.UTF-8 and LC_ALL=C
# (measured, swipl 10.1.20). UNTESTED when written (PORT-F3, edit-only): the .out is swipl's, the kernel's side was never run.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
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

const _AN_PL = joinpath(@__DIR__, "test_ansi_swipl.pl")
const _AN_OUT = joinpath(@__DIR__, "test_ansi_swipl.out")

# the rows' names, in the order of the program
_an_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_AN_PL, String))])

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
_an_count(lines, word) = sum(l -> length(findall(_codes(word), l)), lines; init=0)

@testset "ANSI: ENC_ANSI == swipl's answers (the .out), through a program" begin
    names = _an_names()
    expected = String.(readlines(_AN_OUT))
    # not a vacuous agreement: the .out has a line per row, and the rows' own evidence is in it
    @test length(names) == 19 && names == ["t$i" for i in 0:18]
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    body = expected[2:end]
    @test _an_count(body, "err") >= 1 && _an_count(body, "write") >= 3 &&
        _an_count(body, "n") >= 5

    kl = kernel_lines(_TL, _AN_PL, names)
    @test length(kl) == length(expected)
    for w in ("err", "write", "n")
        @test _an_count(kl[2:min(end, length(expected))], w) == _an_count(body, w)
    end
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, expected[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "ANSI DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        @test swipl_lines(_AN_PL, names) == expected                          # the .out is swipl's, still
    end
end

# the stream layer directly: the mbstate is made at the first ENC_ANSI write and kept; an unrepresentable code is -1 with the
# stream's error flag set (reperror), Scanrepresent answers by libc
@testset "ANSI: Sputcode/Scanrepresent on a memory stream under C.utf8 and C" begin
    old, _ = LK._libc_setlocale(LK.LC_CTYPE, nothing)
    try
        LK.ansi_locale_init()                           # before the rows' own locale (the first use sets it from the environment)
        LK._libc_setlocale(LK.LC_CTYPE, "C.utf8")
        bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
        sizep = Ref(0)
        w = LK.Sopenmem(bufp, sizep, "w")
        w.encoding = LK.ENC_ANSI
        @test w.mbstate === nothing
        @test LK.Sputcode(Int(0x3b1), w) == 0x3b1 && w.mbstate !== nothing
        st1 = w.mbstate
        @test LK.Sputcode(Int('a'), w) == Int('a')
        @test w.mbstate === st1                         # made once, kept
        @test LK.Scanrepresent(Int(0x1f600), w) == 0
        @test LK.Sclose(w) == 0
        @test bufp[][1:sizep[]] == UInt8[0xce, 0xb1, 0x61]
        LK._libc_setlocale(LK.LC_CTYPE, "C")
        w2 = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0), "w")
        w2.encoding = LK.ENC_ANSI
        @test LK.Scanrepresent(Int(0x3b1), w2) == -1 && LK.Scanrepresent(Int('a'), w2) == 0
        @test LK.Sputcode(Int(0x3b1), w2) == -1 && LK.Sferror(w2) == 1
    finally
        old === nothing || LK._libc_setlocale(LK.LC_CTYPE, old)
    end
end

@testset "ANSI: Sgetcode on a memory stream under C.utf8" begin
    old, _ = LK._libc_setlocale(LK.LC_CTYPE, nothing)
    try
        LK.ansi_locale_init()
        LK._libc_setlocale(LK.LC_CTYPE, "C.utf8")
        bytes = UInt8[0xce, 0xb1, 0xff, 0x61, 0xce]
        r = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(bytes), Ref(length(bytes)), "r")
        r.encoding = LK.ENC_ANSI
        @test r.mbstate === nothing
        @test LK.Sgetcode(r) == 0x3b1 && r.mbstate !== nothing
        st1 = r.mbstate
        @test LK.Sgetcode(r) == LK.UTF8_MALFORMED_REPLACEMENT
        @test r.message == "Illegal multibyte Sequence" && (r.flags & LK.SIO_WARN) != 0
        @test r.mbstate === st1                         # made once, kept
        @test LK.Sclose(r) == 0
        r2 = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(UInt8[0xce]), Ref(1), "r")
        r2.encoding = LK.ENC_ANSI
        @test LK.Sgetcode(r2) == -1 && (r2.flags & LK.SIO_WARN) == 0    # cut by the end of file: just the end
        LK._ANSI_LOCALE_READY[] = false                 # reading is a first use too
        r3 = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(UInt8[0x41]), Ref(1), "r")
        r3.encoding = LK.ENC_ANSI
        @test LK.Sgetcode(r3) == 0x41 && LK._ANSI_LOCALE_READY[]
    finally
        old === nothing || LK._libc_setlocale(LK.LC_CTYPE, old)
    end
end

# ansi_locale_init: the process LC_CTYPE comes from the environment ("") once, at the first ENC_ANSI use, and is then left
# alone (the environment's LC_ALL is set here so the answer does not depend on the host)
@testset "ANSI: the first ENC_ANSI use takes LC_CTYPE from the environment, once" begin
    old, _ = LK._libc_setlocale(LK.LC_CTYPE, nothing)
    oldall = get(ENV, "LC_ALL", nothing)
    ready = LK._ANSI_LOCALE_READY[]
    try
        ENV["LC_ALL"] = "C.utf8"
        LK._libc_setlocale(LK.LC_CTYPE, "C")
        LK._ANSI_LOCALE_READY[] = false
        LK.ansi_locale_init()
        @test first(LK._libc_setlocale(LK.LC_CTYPE, nothing)) == "C.utf8" &&
            LK._ANSI_LOCALE_READY[]
        LK._libc_setlocale(LK.LC_CTYPE, "C")
        LK.ansi_locale_init()                           # not again
        @test first(LK._libc_setlocale(LK.LC_CTYPE, nothing)) == "C"
        # put_code and Scanrepresent are the first use
        for use in (:put, :canrep)
            LK._libc_setlocale(LK.LC_CTYPE, "C")
            LK._ANSI_LOCALE_READY[] = false
            w = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0), "w")
            w.encoding = LK.ENC_ANSI
            r = use === :put ? LK.Sputcode(Int(0x3b1), w) : LK.Scanrepresent(Int(0x3b1), w)
            @test r == (use === :put ? 0x3b1 : 0)
        end
    finally
        oldall === nothing ? delete!(ENV, "LC_ALL") : (ENV["LC_ALL"] = oldall)
        old === nothing || LK._libc_setlocale(LK.LC_CTYPE, old)
        LK._ANSI_LOCALE_READY[] = ready
    end
end
