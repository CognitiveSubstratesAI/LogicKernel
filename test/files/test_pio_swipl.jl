# ORIGINAL: a differential of fill_buffer/1, read_pending_codes/3, read_pending_chars/3 and peek_string/3 (os/pl-file.c) against swipl
# at the pin, and of library(pure_input)'s lazy lists that call them (phrase_from_file/2,3, stream_to_lazy_list/2, lazy_list_location//1,
# lazy_list_character_count//1): the program test_pio_swipl.pl (rows t1-t32: every encoding read_pending_input handles, the position
# after it, a buffer of 25 bytes, an incomplete multi-byte sequence, the restore after a failed unification, peek_string/3 and the
# errors) and test_pio_lazy_swipl.pl (rows t1-t10 over library(pure_input)). Each row `tN(R)`; the kernel consults the program and
# enumerates every solution of every tN/1, and its lines are compared with the .out, swipl 10.1.20's own (18168e62). When `swipl` is on
# PATH the .out is checked against a live run as well. The driver and the row runner are those of test_byteio_swipl.jl.
# UNVERIFIED on the kernel: gate decides (written edit-only: nothing was run).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the rows ride the term layer through the program: src/os/pl-file.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tls(x) = lk_sym(_TL, Symbol(x))

_pio_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function _pio_enc(t::_TL, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _pio_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _pio_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _pio_codes(sym_text(h))) *
           "/$(nchildren(t) - 1)(" *
           join([_pio_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end


const _PIO_SETS = (
    (joinpath(@__DIR__, "test_pio_swipl.pl"), joinpath(@__DIR__, "test_pio_swipl.out"), 32),
    (joinpath(@__DIR__, "test_pio_lazy_swipl.pl"), joinpath(@__DIR__, "test_pio_lazy_swipl.out"), 10)
)

_pio_names(pl::String) =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(pl, String))])

# run `f` in a fresh directory: the rows create their one file, `lk_pio`, there
_pio_in_fixture_dir(f::Function) = mktempdir(d -> cd(() -> f(d), d))

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions
function _pio_kernel_lines(path::String, names::Vector{String})::Vector{String}
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * _pio_enc(ball::_TL)]
    for name in names
        append!(out, _pio_row(gd, ld, name))
    end
    return out
end

# the solutions of the row `name`/1, as `enc` lines (a Julia exception, a refusal included, is not caught here)
function _pio_row(gd, ld, name::String)::Vector{String}
    proc = LK.isCurrentProcedure(sym_key(_tls(name)), 1, LK.MODULE_user(gd))
    if proc === nothing || !LK.isDefinedProcedure(gd, proc)
        return String["$name undefined"]
    end
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_TL, LK.fresh_var_keys!(1)), pvm)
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
                        _pio_enc(
                            mk_expr(_TL, _TL[_tls(name), lk_answers(ld, (a:a)...)...])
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

const _PIO_DRIVER = raw"""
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

function _pio_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _PIO_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(Cmd(`swipl -q $f`; dir=d); stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

@testset "PIO: fill_buffer/1, read_pending_codes/3, read_pending_chars/3, peek_string/3 and pure_input == swipl's answers (the .out)" begin
    for (pl, outf, nrows) in _PIO_SETS
        @test filesize(pl) > 0
        names = _pio_names(pl)
        expected = String.(readlines(outf))
        # not a vacuous agreement: a line per row, and successes and errors are in it
        @test length(names) == nrows
        @test length(expected) == length(names) + 1 && expected[1] == "ok"
        @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
        @test count(l -> occursin(_pio_codes("yes"), l), expected) >= 5
        kl = _pio_in_fixture_dir(_ -> _pio_kernel_lines(pl, names))
        @test length(kl) == length(expected)
        for i in eachindex(kl)
            @test (basename(pl), i, kl[i]) == (basename(pl), i, get(expected, i, ""))
        end
        swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
        if swipl === nothing
            @info "PIO DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
        else
            sw = _pio_in_fixture_dir(_ -> _pio_swipl_lines(pl, names))
            @test sw == expected                                   # the .out is swipl's, still
        end
    end
    @test count(l -> occursin(_pio_codes("raised"), l), String.(readlines(_PIO_SETS[1][2]))) >= 5
    @test any(l -> occursin(_pio_codes("permission_error"), l), String.(readlines(_PIO_SETS[1][2])))
end
