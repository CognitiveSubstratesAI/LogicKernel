# ORIGINAL: a differential of tell/1, append/1, told/0, telling/1, see/1, seen/0, seeing/1, fill_buffer/1, peek_string/3 and copy_stream_data/2,3 (os/pl-file.c) against swipl at the pin, and white-box rows for the stream-context flags (findStreamFromFile) and the buffer after fill_buffer/peek_string
# test/core_lang/test_file6_swipl.jl — FILE6. test_file6_swipl.pl holds the rows, each a predicate `tN(R)`; the kernel consults
# it and enumerates every solution of every tN/1, and its lines are compared with test_file6_swipl.out. The .out is swipl
# 10.1.20's own (18168e62: three byte-identical runs from fresh directories, taken with the driver below); when `swipl` is on
# PATH the .out is checked against a live run as well. Below the differential: what a Prolog program cannot see (the
# `stream_context_flags` of `findStreamFromFile`/`setStreamContextFlag`/`freeStream`, and the buffer positions after
# fill_buffer/peek_string), with expected values read off the C of pl-file.c (pin 18168e62: findStreamFromFile 4465-4485,
# fill_buffer 5905-5929, peek_string 3373-3436); `buffer_size` of the doubled buffer (8192) is swipl's own answer
# (`stream_property(S, buffer_size(N))` after `peek_string(S, 4500, _)` on a 5000-byte file).
# The rows leave out the shape "close the stream a see/1 opened, then see/1 the same file": swipl at the pin gives no answer
# to it (the report of the FILE7 step names it); every other row of the FILE6 list is here.
# [WIP, unrun: edit-only lane; the gate decides]
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}, Bool})
_tls(x) = lk_sym(_TL, Symbol(x))

_f6_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function _f6_enc(t::_TL, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _f6_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _f6_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _f6_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_f6_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _F6_PL = joinpath(@__DIR__, "test_file6_swipl.pl")
const _F6_OUT = joinpath(@__DIR__, "test_file6_swipl.out")

_f6_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_F6_PL, String))])

# run `f` in a fresh directory that holds the rows' input files
function _f6_in_fixture_dir(f::Function)
    return mktempdir() do d
        cd(d) do
            write("lk_f6_a", "abcdefghij\nklmno\npq")             # 19 bytes
            write("lk_f6_b", "XYZ")
            write("lk_f6_u8", "aé漢z\nbb")                         # 10 bytes
            write("lk_f6_e", "")                                   # empty
            f(d)
        end
    end
end

# a session: the program of the rows consulted into a fresh database
function _f6_load(path::String=_F6_PL)
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    return gd, ld, st, ball
end

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions
function _f6_kernel_lines(path::String, names::Vector{String})::Vector{String}
    gd, ld, st, ball = _f6_load(path)
    out = [st === :ok ? "ok" : "exc " * _f6_enc(ball::_TL)]
    for name in names
        append!(out, _f6_row(gd, ld, name))
    end
    return out
end

# the solutions of the row `name`/1, as `enc` lines (a Julia exception is not caught here)
function _f6_row(gd, ld, name::String)::Vector{String}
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
                        _f6_enc(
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

# the line of a set-up row `name(R)` that ended with R = ok
_f6_okline(name::String) =
    String[name * " c" * _f6_codes(name) * "/1(a" * _f6_codes("ok") * ")"]

# the open stream of the database `gd` that carries the file name `file` (the first one, in the table's order)
function _f6_stream_of(gd, file::String)
    for s in gd.stream_table
        s === nothing && continue
        fn = LK.fileNameStream(gd, s)
        fn !== nothing && sym_text(fn) == file && return s
    end
    return nothing
end

# the driver of test_seek_swipl.jl (swipl runs the same rows through it)
const _F6_DRIVER = raw"""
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
function _f6_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _F6_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

@testset "FILE6: tell/1, append/1, told/0, telling/1, see/1, seen/0, seeing/1, fill_buffer/1, peek_string/3, copy_stream_data/2,3 == swipl's answers (the .out)" begin
    @test filesize(_F6_PL) > 0
    names = _f6_names()
    expected = String.(readlines(_F6_OUT))
    # not a vacuous agreement: the .out has a line per row, and the error terms are in it
    @test length(names) == 79
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    has(w) = count(l -> occursin(_f6_codes(w), l), expected)
    @test has("raised") == 26
    @test has("permission_error") == 5
    @test has("existence_error") == 6
    @test has("domain_error") == 1
    @test has("instantiation_error") == 7
    @test has("type_error") == 7
    kl = _f6_in_fixture_dir(_ -> _f6_kernel_lines(_F6_PL, names))
    @test length(kl) == length(expected)
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, expected[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "FILE6 DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        sw = _f6_in_fixture_dir(d -> _f6_swipl_lines(_F6_PL, names))
        @test sw == expected                                       # the .out is swipl's, still
    end
end

# ── white box: the stream-context flags (pl-file.c findStreamFromFile 4465-4485; freeStream) ────────────────────────

@testset "FILE6: IO_TELL and IO_SEE are the flag bits of pl-file.c" begin
    @test LK.IO_TELL == 0x001
    @test LK.IO_SEE == 0x002
end

@testset "FILE6: see/1 flags its stream IO_SEE and seen/0 forgets the flag with the stream" begin
    _f6_in_fixture_dir() do _
        gd, ld, st, _ = _f6_load()
        @test st === :ok
        a = _tls("lk_f6_a")
        @test LK.findStreamFromFile(gd, a, LK.IO_SEE) === nothing       # nothing is open yet
        @test _f6_row(gd, ld, "w1") == _f6_okline("w1")                  # see(lk_f6_a)
        s = LK.findStreamFromFile(gd, a, LK.IO_SEE)
        @test s isa LK.IOSTREAM
        @test LK.Scurin(ld) === s                                        # the stream is the current input
        @test LK.findStreamFromFile(gd, a, LK.IO_TELL) === nothing       # `ison(ctx, flags)`: see is not tell
        @test LK.findStreamFromFile(gd, a, LK.IO_SEE | LK.IO_TELL) === s # either flag
        @test LK.findStreamFromFile(gd, _tls("lk_f6_b"), LK.IO_SEE) === nothing   # `ctx->filename == name`
        @test gd.stream_context_flags[s.context] == LK.IO_SEE
        ctx = s.context
        @test _f6_row(gd, ld, "w2") == _f6_okline("w2")                  # seen
        @test LK.findStreamFromFile(gd, a, LK.IO_SEE) === nothing
        @test !haskey(gd.stream_context_flags, ctx)                      # freeStream: `ctx->flags` goes with it
        @test LK.Scurin(ld) === LK.Suser_input(ld)
    end
end

@testset "FILE6: tell/1 flags its stream IO_TELL and told/0 forgets the flag with the stream" begin
    _f6_in_fixture_dir() do _
        gd, ld, st, _ = _f6_load()
        @test st === :ok
        a = _tls("lk_f6_w3")
        @test _f6_row(gd, ld, "w3") == _f6_okline("w3")                  # tell(lk_f6_w3)
        s = LK.findStreamFromFile(gd, a, LK.IO_TELL)
        @test s isa LK.IOSTREAM
        @test LK.Scurout(ld) === s
        @test LK.findStreamFromFile(gd, a, LK.IO_SEE) === nothing
        @test gd.stream_context_flags[s.context] == LK.IO_TELL
        ctx = s.context
        @test _f6_row(gd, ld, "w4") == _f6_okline("w4")                  # told
        @test LK.findStreamFromFile(gd, a, LK.IO_TELL) === nothing
        @test !haskey(gd.stream_context_flags, ctx)
        @test LK.Scurout(ld) === LK.Suser_output(ld)
    end
end

@testset "FILE6: a stream opened by open/3 has no flag until setStreamContextFlag sets one, and the flags are OR-ed" begin
    _f6_in_fixture_dir() do _
        gd, ld, st, _ = _f6_load()
        @test st === :ok
        a = _tls("lk_f6_a")
        @test _f6_row(gd, ld, "w5") == _f6_okline("w5")                  # open(lk_f6_a, read, _)
        s = _f6_stream_of(gd, "lk_f6_a")
        @test s isa LK.IOSTREAM
        @test LK.findStreamFromFile(gd, a, LK.IO_SEE) === nothing        # it has the name, not the flag
        @test LK.findStreamFromFile(gd, a, LK.IO_TELL) === nothing
        @test LK.setStreamContextFlag(gd, s, LK.IO_TELL) === nothing
        @test LK.findStreamFromFile(gd, a, LK.IO_TELL) === s
        @test LK.findStreamFromFile(gd, a, LK.IO_SEE) === nothing
        LK.setStreamContextFlag(gd, s, LK.IO_SEE)
        @test gd.stream_context_flags[s.context] == (LK.IO_TELL | LK.IO_SEE) == 0x003
        @test LK.findStreamFromFile(gd, a, LK.IO_SEE) === s
        @test LK.findStreamFromFile(gd, a, LK.IO_TELL) === s
        @test LK.findStreamFromFile(gd, _tls("lk_f6_b"), LK.IO_SEE) === nothing
        @test LK.findStreamFromFile(gd, a, 0) === nothing                # no flag asked, none found
    end
end

# ── white box: the buffer after fill_buffer/1 and peek_string/3 (pl-file.c 5905-5929, 3373-3436) ───────────────────────

@testset "FILE6: fill_buffer/1 and peek_string/3 leave every byte read unread (bufp at the start of the buffer)" begin
    _f6_in_fixture_dir() do _
        for (row, nb) in (("w6", 19), ("w7", 19))
            gd, ld, st, _ = _f6_load()
            @test st === :ok
            @test _f6_row(gd, ld, row) == _f6_okline(row)
            s = _f6_stream_of(gd, "lk_f6_a")
            @test s isa LK.IOSTREAM
            @test s.bufp == s.buffer                                     # `s->bufp--` after S__fillbuf
            @test s.limitp - s.buffer == nb                              # the whole file is in the buffer
            @test s.bufsize == 4096                                      # swipl: buffer_size(4096)
        end
    end
end

@testset "FILE6: peek_string/3 doubles the buffer when the text it needs does not fit (8192, swipl's buffer_size)" begin
    _f6_in_fixture_dir() do _
        gd, ld, st, _ = _f6_load()
        @test st === :ok
        @test _f6_row(gd, ld, "w8") == _f6_okline("w8")                  # peek_string(S, 4500, _) on 5000 bytes
        s = _f6_stream_of(gd, "lk_f6_big")
        @test s isa LK.IOSTREAM
        @test s.bufsize == 8192                                          # `Ssetbuffer(s, NULL, s->bufsize*2)`
        @test s.bufp == s.buffer
        @test s.limitp - s.buffer >= 4500
        gd, ld, st, _ = _f6_load()
        @test _f6_row(gd, ld, "w9") == _f6_okline("w9")                  # peek_string(S, 100000, _): to the end
        s = _f6_stream_of(gd, "lk_f6_big")
        @test s.limitp - s.buffer == 5000                                # all of it is peeked
        @test (s.flags & LK.SIO_FEOF) == 0                               # `s->flags &= ~SIO_FEOF`
    end
end
