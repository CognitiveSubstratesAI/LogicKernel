# ORIGINAL: a differential of put_byte/1,2, get_byte/1,2 and peek_byte/1,2 (os/pl-file.c) against swipl at the pin;
# rows t38 on call get_char/2, get_code/2, get_byte/2, the peeks, put_code/2 and skip/2 with a bound character
# argument, -1 and `end_of_file` included (PL_get_char's `eof`, pl-privitf.c); rows t69-t82 call peek_code/2; row t83
# peeks a byte inside an ANSI escape sequence and reads the position; each row
# `cN` calls get_char/1, peek_char/1 or peek_code/1 with the current input open on the file `lk_cur`, which holds `AB`
# test/files/test_byteio_swipl.jl — test_byteio_swipl.pl holds the rows, each a predicate `tN(R)`; the kernel consults it
# and enumerates every solution of every tN/1, and its lines are compared with test_byteio_swipl.out, swipl 10.1.20's own
# (18168e62). When `swipl` is on PATH the .out is checked against a live run as well. The driver and the row runner are
# those of test_seek_swipl.jl.
# UNVERIFIED on the kernel: gate decides
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tls(x) = lk_sym(_TL, Symbol(x))

_byteio_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function _byteio_enc(t::_TL, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _byteio_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _byteio_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _byteio_codes(sym_text(h))) *
           "/$(nchildren(t) - 1)(" *
           join([_byteio_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _BYTEIO_PL = joinpath(@__DIR__, "test_byteio_swipl.pl")
const _BYTEIO_OUT = joinpath(@__DIR__, "test_byteio_swipl.out")

_byteio_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_BYTEIO_PL, String))])
_byteio_cur_names() =
    unique([String(m[1]) for m in eachmatch(r"^(c\d+)\(R\) :-"m, read(_BYTEIO_PL, String))])

# run the row `name`/1 with the current input open on `lk_cur`, a fresh file holding `AB` (never the process's input);
# the current input before it is restored (swipl's side: set_input/1 in the driver)
function _byteio_cur_row(gd, ld, name::String)::Vector{String}
    write("lk_cur", "AB")
    s, errno = LK.Sopen_file("lk_cur", "r")
    s === nothing && error("lk_cur not opened: errno $errno")
    s.encoding = LK.ENC_UTF8
    old = ld.IO_streams[LK.SNO_CURRENT_INPUT + 1]
    ld.IO_streams[LK.SNO_CURRENT_INPUT + 1] = s
    try
        return _byteio_row(gd, ld, name)
    finally
        ld.IO_streams[LK.SNO_CURRENT_INPUT + 1] = old
        LK.Sclose(s)
    end
end

# run `f` in a fresh directory: the rows create their one file, `lk_bytes`, there
_byteio_in_fixture_dir(f::Function) = mktempdir(d -> cd(() -> f(d), d))

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions, the current-input rows last
function _byteio_kernel_lines(
    path::String, names::Vector{String}, cur_names::Vector{String}
)::Vector{String}
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * _byteio_enc(ball::_TL)]
    for name in names
        append!(out, _byteio_row(gd, ld, name))
    end
    for name in cur_names
        append!(out, _byteio_cur_row(gd, ld, name))
    end
    return out
end

# the solutions of the row `name`/1, as `enc` lines (a Julia exception, a refusal included, is not caught here)
function _byteio_row(gd, ld, name::String)::Vector{String}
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
                        _byteio_enc(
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

const _BYTEIO_DRIVER = raw"""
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
fz_cur(N) :-
    setup_call_cleanup(open(lk_cur, write, W), write(W, 'AB'), close(W)),
    current_input(Old),
    setup_call_cleanup(open(lk_cur, read, In),
        setup_call_cleanup(set_input(In), fz_pred(N), set_input(Old)),
        close(In)).
fz_run(File, Ns, Cs) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)),
    forall(member(C, Cs), fz_cur(C)).
"""
function _byteio_swipl_lines(
    path::String, names::Vector{String}, cur_names::Vector{String}
)::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _BYTEIO_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "], [" * join(cur_names, ",") * "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

@testset "BYTEIO: byte and character input == swipl's answers (the .out)" begin
    @test filesize(_BYTEIO_PL) > 0
    names = _byteio_names()
    cur_names = _byteio_cur_names()
    all_names = vcat(names, cur_names)
    expected = String.(readlines(_BYTEIO_OUT))
    # not a vacuous agreement: the .out has a line per row, and the error terms are in it
    @test length(names) == 83 && length(cur_names) == 18
    @test length(expected) == length(all_names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], all_names[i] * " "), eachindex(all_names))
    for w in ("raised", "type_error", "instantiation_error", "permission_error", "byte",
        "character", "character_code")
        @test (w, any(l -> occursin(_byteio_codes(w), l), expected)) == (w, true)
    end

    kl = _byteio_in_fixture_dir(
        _ -> _byteio_kernel_lines(_BYTEIO_PL, names, cur_names)
    )
    @test length(kl) == length(expected)
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, get(expected, i, ""))
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "BYTEIO DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        sw = _byteio_in_fixture_dir(
            _ -> _byteio_swipl_lines(_BYTEIO_PL, names, cur_names)
        )
        @test sw == expected                                       # the .out is swipl's, still
    end
end
