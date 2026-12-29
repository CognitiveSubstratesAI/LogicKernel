# ORIGINAL: a differential of the locale of an OUTPUT STREAM (pl-stream.c initStreamLocale/Ssetlocale, pl-locale.c set_locale/1's loop,
# pl-fmt.c:689-692 and :741-742: `~:d` and `~:f` read `fd->locale`) against swipl at the pin; test/core_text/test_locale_swipl.jl's harness
# test/core_text/test_locale_stream_swipl.jl (PORT-D3) — test_locale_stream_swipl.pl holds the rows, each a predicate `tN(R)` with ONE solution; the
# kernel consults the program and enumerates every solution of every tN/1, and its lines are compared with test_locale_stream_swipl.out — swipl
# 10.1.20's own, printed by the driver below (`ok`, then one line per row). When `swipl` is on PATH the .out is checked against a live run as well.
# Every locale a row makes is made from the name "C" with decimal_point, thousands_sep and grouping given explicitly (the machine's locale is never read:
# the .out is the same under LANG=C). UNTESTED when written (PORT-D3, edit-only): the .out is swipl's (two identical runs), the kernel's side was never
# run. The last testsets are white-box: the stream holds a SNAPSHOT of the locale (the DIVERGES of src/os/pl-stream.jl `PL_locale`), pinned here.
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

const _LSS_PL = joinpath(@__DIR__, "test_locale_stream_swipl.pl")
const _LSS_OUT = joinpath(@__DIR__, "test_locale_stream_swipl.out")

# the rows' names, in the order of the program
_lss_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_LSS_PL, String))])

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

# a `PL_locale` holds vectors, so `==` is identity: the fields are compared
loc_eq(a, b) =
    a !== nothing && b !== nothing && a.decimal_point == b.decimal_point &&
    a.thousands_sep == b.thousands_sep && a.grouping == b.grouping

@testset "PORT-D3 STREAM LOCALE: `~:d` and `~:f` read the output stream's locale == swipl's answers (the .out), through a program" begin
    names = _lss_names()
    expected = String.(readlines(_LSS_OUT))
    @test length(names) == 11
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    @test all(l -> !endswith(l, " "), expected)
    @test !any(l -> endswith(l, " exception"), expected)
    # not a vacuous agreement: the locale shows in the answers (`.` as the thousands separator, `,` as the decimal point) and `~d`, `~D`, `~f` do not take it
    let t0 = expected[findfirst(startswith("t0 "), expected)]
        @test occursin(_codes("1.234.567"), t0) && occursin(_codes("1.000,00"), t0)
        @test occursin(_codes("1,000.00"), t0)                    # `~2D` builds its own locale
    end
    @test occursin(_codes("1.234.567,89"), expected[findfirst(startswith("t1 "), expected)])
    @test occursin(_codes("1234567.89"), expected[findfirst(startswith("t1 "), expected)])   # `~2f` takes no locale
    @test occursin(_codes("12_34_567;89"), expected[findfirst(startswith("t2 "), expected)])
    @test occursin(_codes("12345,67"), expected[findfirst(startswith("t3 "), expected)])
    @test occursin(
        _codes("1,0001.0001,000"), expected[findfirst(startswith("t5 "), expected)]
    )  # set_locale/1 reaches current_output
    # `_codes` brackets the whole list, so the check names the whole string swipl answered
    @test occursin(
        _codes("1,000cur_is_l"), expected[findfirst(startswith("t6 "), expected)]
    )
    @test occursin(
        _codes("1.234.567 1.234.567,50"), expected[findfirst(startswith("t8 "), expected)]
    )

    kl = kernel_lines(_TL, _LSS_PL, names)
    @test length(kl) == length(expected)
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, expected[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "STREAM LOCALE DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        @test swipl_lines(_LSS_PL, names) == expected             # the .out is swipl's, still
    end
end

# White-box, the creators and the standard streams (pl-locale.c initLocale/initDefaultsStreamsLocale, set_locale/1's loop over the five
# streams of `_PL_streams()`). initDefaultsStreamsLocale sets the FIRST TWO standard streams (Sinput, Soutput) to the default locale,
# the error stream has none until set_locale/1 loops it.
@testset "PORT-D3 STREAM LOCALE: the standard streams of an engine and set_locale/1's loop (white-box)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    dl = gd.locale.default_locale::LK.PL_locale_rec{_TL}
    snap(l) = LK.PL_locale(l.decimal_point, l.thousands_sep, l.grouping)
    @test loc_eq(LK.Suser_input(ld).locale, snap(dl))
    @test loc_eq(LK.Suser_output(ld).locale, snap(dl))
    @test LK.Suser_error(ld).locale === nothing                  # upstream: only the first two get the default
    # a stream made by an engine call gets the CURRENT locale
    mktempdir() do d
        f = joinpath(d, "ls.pl")
        write(
            f,
            "ls_mk :- locale_create(_, \"C\", [alias(lswb), decimal_point(';'), thousands_sep('_'), grouping([2])]).\n" *
            "ls_set :- set_locale(lswb).\n" *
            "ls_prop :- stream_property(user_output, locale(L)), L == default," *
            " \\+ stream_property(user_error, locale(_)).\n" *
            "ls_prop2 :- stream_property(user_output, locale(L)), L == lswb.\n" *
            "ls_prop3 :- locale_create(Y, \"C\", []), open_null_stream(N), set_stream(N, locale(Y))," *
            " stream_property(N, locale(C)), C == Y, close(N).\n"
        )
        st, _ = LK.load_file!(gd, ld, f)
        @test st === :ok
        lss_once(name) = begin
            proc = LK.isCurrentProcedure(sym_key(_tls(_TL, name)), 0, LK.MODULE_user(gd))
            fid = LK.PL_open_foreign_frame(ld)
            qid = LK.PL_open_query(
                gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc,
                LK.PL_new_term_refs(ld, 0)
            )
            rc = LK.PL_next_solution(gd, ld, qid)
            LK.PL_close_query(ld, qid)
            LK.PL_close_foreign_frame(ld, fid)
            rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        end
        # swipl 10.1.20: user_output answers `default`, user_error has no locale until set_locale/1; an unaliased locale is its blob
        @test lss_once("ls_prop")
        @test lss_once("ls_prop3")
        @test lss_once("ls_mk")
        @test lss_once("ls_set")                                     # set_locale/1: the five standard streams take it
        @test lss_once("ls_prop2")
        cur = ld.locale_current::LK.PL_locale_rec{_TL}
        @test cur.decimal_point == ";" && cur.thousands_sep == "_" && cur.grouping[1] == 2
        want = snap(cur)
        for i in 1:5
            s = ld.IO_streams[i]
            s === nothing || @test loc_eq(s.locale, want)
        end
        @test ld.IO_streams[LK.SNO_PROTOCOL + 1] === nothing
        # a stream made after it: the current locale (the open_null_stream/1 creator)
        s2 = LK.Snew(nothing, LK.SIO_NBUF | LK.SIO_OUTPUT | LK.SIO_TEXT, LK.Snullfunctions)
        @test s2.locale === nothing                              # `Snew` sets no locale (DIVERGES there): its creators call initStreamLocale
        @test LK.initStreamLocale(ld, s2)
        @test loc_eq(s2.locale, want)
        @test loc_eq(LK.Ssetlocale(s2, nothing), want)           # the old locale is returned
        @test s2.locale === nothing
    end
end

# The DIVERGES of src/os/pl-stream.jl `PL_locale`, pinned: upstream's stream SHARES the locale object, so `setlocale/3`'s `update_locale` of the default locale
# (here: the in-place change of its strings) reaches a stream made before it. The kernel's stream holds a SNAPSHOT of the three strings
# and keeps the old ones, but format/2 does not read them: `_stream_locale` reads the object (S13RULE1M).
@testset "PORT-D3 STREAM LOCALE: a stream made before setlocale/3 is written with the new strings" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    dl = gd.locale.default_locale::LK.PL_locale_rec{_TL}
    s = LK.Snew(nothing, LK.SIO_NBUF | LK.SIO_OUTPUT | LK.SIO_TEXT, LK.Snullfunctions)
    @test LK.initStreamLocale(gd, s)
    old = (dl.decimal_point, dl.thousands_sep, copy(dl.grouping))
    @test loc_eq(s.locale, LK.PL_locale(old[1], old[2], old[3]))
    # the default locale is updated in place (what update_locale does), a copy of what the stream holds is not
    dl.decimal_point = old[1] * "#"
    dl.thousands_sep = old[2] * "#"
    push!(dl.grouping, 7)
    try
        now = LK._stream_locale(ld, s)                           # what format/2 reads
        @test now.decimal_point == old[1] * "#" && now.thousands_sep == old[2] * "#"
        @test now.grouping == dl.grouping && now.serial == s.locale.serial
        @test s.locale.decimal_point == old[1]
        @test s.locale.thousands_sep == old[2]
        @test s.locale.grouping == old[3]                        # the snapshot copied the grouping (upstream: shares it)
        s2 = LK.Snew(nothing, LK.SIO_NBUF | LK.SIO_OUTPUT | LK.SIO_TEXT, LK.Snullfunctions)
        LK.initStreamLocale(gd, s2)                              # a stream made AFTER sees the new strings
        @test s2.locale.decimal_point == old[1] * "#"
    finally
        dl.decimal_point = old[1]
        dl.thousands_sep = old[2]
        pop!(dl.grouping)
    end
end
