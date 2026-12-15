# ORIGINAL: a differential of open_null_stream/1, byte_count/2, character_count/2, set_input/1, set_output/1, get/1 and get/2 (os/pl-file.c) against swipl at the pin, and white-box rows for the null-stream functions and re_buffer, skip_cr, get_ucs2
# test/core_lang/test_file4_swipl.jl — FILE4. test_file4_swipl.pl holds the rows, each a predicate `tN(R)`; the kernel consults
# it and enumerates every solution of every tN/1, and its lines are compared with test_file4_swipl.out. The .out is swipl
# 10.1.20's own (18168e62: two byte-identical runs from fresh directories, taken with the driver below); when `swipl` is on
# PATH the .out is checked against a live run as well. Below the differential: what a Prolog program cannot see (the
# functions of `Snullfunctions` and their dispatch in pl-stream.jl, `re_buffer`, `skip_cr`, `get_ucs2`), with expected values
# read off the C of pl-file.c (pin 18168e62, lines 4646-4713 for the null stream, 2991-3065 for the three helpers).
# [WIP, unrun: edit-only lane; the gate decides]
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}, Bool})
_tls(x) = lk_sym(_TL, Symbol(x))

_f4_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function _f4_enc(t::_TL, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _f4_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _f4_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _f4_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_f4_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _F4_PL = joinpath(@__DIR__, "test_file4_swipl.pl")
const _F4_OUT = joinpath(@__DIR__, "test_file4_swipl.out")

_f4_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_F4_PL, String))])

# run `f` in a fresh directory that holds the rows' input files
function _f4_in_fixture_dir(f::Function)
    return mktempdir() do d
        cd(d) do
            write("lk_f4_a", "abcdefghij\nklmno\npq")             # 19 bytes
            write("lk_f4_u8", "aé漢z\nbb")                         # 10 bytes
            write("lk_f4_sp", "  \n  xy\nz")                       # 9 bytes
            write("lk_f4_uni", "  　éb")             # three layout characters, é, b
            f(d)
        end
    end
end

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions
function _f4_kernel_lines(path::String, names::Vector{String})::Vector{String}
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * _f4_enc(ball::_TL)]
    for name in names
        append!(out, _f4_row(gd, ld, name))
    end
    return out
end

# the solutions of the row `name`/1, as `enc` lines (a Julia exception is not caught here)
function _f4_row(gd, ld, name::String)::Vector{String}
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
                        _f4_enc(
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

# the driver of test_seek_swipl.jl (swipl runs the same rows through it)
const _F4_DRIVER = raw"""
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
function _f4_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _F4_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

@testset "FILE4: open_null_stream/1, byte_count/2, character_count/2, set_input/1, set_output/1, get/1,2 == swipl's answers (the .out)" begin
    @test filesize(_F4_PL) > 0
    names = _f4_names()
    expected = String.(readlines(_F4_OUT))
    # not a vacuous agreement: the .out has a line per row, and the error terms are in it
    @test length(names) == 72
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    has(w) = count(l -> occursin(_f4_codes(w), l), expected)
    @test has("raised") == 28
    @test has("permission_error") == 10
    @test has("existence_error") == 9
    @test has("domain_error") == 4
    @test has("instantiation_error") == 5
    @test has("failed") == 7
    kl = _f4_in_fixture_dir(_ -> _f4_kernel_lines(_F4_PL, names))
    @test length(kl) == length(expected)
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, expected[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "FILE4 DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        sw = _f4_in_fixture_dir(d -> _f4_swipl_lines(_F4_PL, names))
        @test sw == expected                                       # the .out is swipl's, still
    end
end

# ── white box: the functions of `nullFunctions` (pl-file.c:4646-4690); expected values are read off the C ───────────

@testset "FILE4: Swrite_null takes every byte, Sread_null is at the end, Sclose_null is 0 (pl-file.c)" begin
    buf = UInt8[1, 2, 3, 4]
    @test LK.Swrite_null(buf, 1, 4) == 4                          # `return size`
    @test LK.Swrite_null(buf, 2, 0) == 0
    @test LK.Swrite_null(buf, 3, 2) == 2
    @test LK.Sread_null(buf, 1, 4) == 0                           # `return 0`, whatever `size`
    @test LK.Sread_null(buf, 1, 1) == 0
    @test buf == UInt8[1, 2, 3, 4]                                # nothing is touched
    @test LK.Sclose_null() == 0
end

@testset "FILE4: Sseek_null answers an absolute position and -1 for every other whence (pl-file.c:4666-4678)" begin
    @test LK.Sseek_null(7, LK.SIO_SEEK_SET) == 7
    @test LK.Sseek_null(0, LK.SIO_SEEK_SET) == 0
    @test LK.Sseek_null(-3, LK.SIO_SEEK_SET) == -3                # `return offset`, no range test
    @test LK.Sseek_null(7, LK.SIO_SEEK_CUR) == -1
    @test LK.Sseek_null(7, LK.SIO_SEEK_END) == -1
    @test LK.Sseek_null(7, 99) == -1                              # `default:`
end

# `open_null_stream/1`'s own flags (pl-file.c:4702)
_f4_out_flags() = LK.SIO_NBUF | LK.SIO_RECORDPOS | LK.SIO_OUTPUT | LK.SIO_TEXT

@testset "FILE4: the dispatch of Snullfunctions in pl-stream.jl (S_write, S_read_wrapped, S_close_wrapped, S_seek64, S_has_seek)" begin
    s = LK.Snew(nothing, _f4_out_flags(), LK.Snullfunctions)
    s.encoding = LK.ENC_UTF8
    buf = UInt8[0x61, 0x62, 0x63]
    @test LK.S_write(s, buf, 1, 3) == 3
    @test LK.S_write(s, buf, 2, 2) == 2
    @test LK.S_read_wrapped(s, buf, 1, 3) == 0
    @test LK.S_has_seek(s)
    @test LK.S_seek64(s, Int64(9), LK.SIO_SEEK_SET) == (9, 0)
    @test LK.S_seek64(s, Int64(9), LK.SIO_SEEK_CUR) == (-1, LK.EINVAL)
    @test LK.S_seek64(s, Int64(9), LK.SIO_SEEK_END) == (-1, LK.EINVAL)
    @test LK.S_close_wrapped(s) == 0
    # the other function sets are not changed: a string stream still cannot seek
    str = LK.Sopen_string(Vector{UInt8}(codeunits("abc")), 3, "r")
    @test !LK.S_has_seek(str)
    @test LK.S_seek64(str, Int64(1), LK.SIO_SEEK_SET) == (-1, LK.ESPIPE)
end

@testset "FILE4: a null stream written through Sputcode keeps its position and drops the bytes" begin
    s = LK.Snew(nothing, _f4_out_flags(), LK.Snullfunctions)
    s.encoding = LK.ENC_UTF8
    for ch in "a\né"
        LK.Sputcode(Int(ch), s)
    end
    p = s.position::LK.IOPOS
    @test (p.byteno, p.charno, p.lineno, p.linepos) == (4, 3, 2, 1)   # a, \n, and é's two bytes
    @test LK.Sferror(s) == 0
    # a seek to an absolute position is taken (pl-file.c: `return offset`), `Stell64` reads it back
    @test LK.Sseek64(s, Int64(5), LK.SIO_SEEK_SET) == 0
    @test LK.Stell64(s) == 5
    # a relative seek is turned into an absolute one by Sseek64, so Sseek_null answers it
    @test LK.Sseek64(s, Int64(2), LK.SIO_SEEK_CUR) == 0
    @test LK.Stell64(s) == 7
    # a seek from the end is -1: the stream records the error
    @test LK.Sseek64(s, Int64(0), LK.SIO_SEEK_END) == -1
    @test LK.Sferror(s) != 0
    LK.Sclearerr(s)
    @test LK.Sclose(s) == 0
end

@testset "FILE4: an input stream over the null functions is at the end at once" begin
    s = LK.Snew(nothing, LK.SIO_INPUT | LK.SIO_TEXT | LK.SIO_RECORDPOS, LK.Snullfunctions)
    @test LK.Sgetcode(s) == LK.EOF                                # Sread_null: 0 bytes
    @test (s.flags & LK.SIO_FEOF) != 0
    @test LK.Sgetcode(s) == LK.EOF
    @test LK.Sclose(s) == 0
end

# ── white box: re_buffer (pl-file.c:2991-3005), expected values read off the C ──────────────────────────────────────

_f4_mem(text::String) = LK.Sopenmem(
    Ref{Union{Nothing, Vector{UInt8}}}(Vector{UInt8}(codeunits(text))),
    Ref(ncodeunits(text)), "r"
)

@testset "FILE4: re_buffer moves the unread bytes to the front, then the new bytes overwrite from there" begin
    s = _f4_mem("abcdefghij")
    @test LK.Sgetcode(s) == Int('a')
    b = s.buffer
    @test s.limitp - b == 10 && s.bufp - b == 1                   # nine bytes unread
    src = UInt8[0x78, 0x79, 0x7a, 0x77]                           # "xyzw"
    LK.re_buffer(s, src, 2, 2)                                    # from index 2, two bytes: "yz"
    @test s.bufp == b                                             # `s->bufp = s->buffer`
    @test s.limitp == b + 2                                       # `s->limitp = s->bufp+len`
    @test s.mem[b] == 0x79 && s.mem[b + 1] == 0x7a                # memcpy over the moved bytes
    @test LK.Sgetcode(s) == Int('y')
    @test LK.Sgetcode(s) == Int('z')
end

@testset "FILE4: re_buffer with nothing unread starts at the buffer" begin
    s = _f4_mem("abcd")
    for _ in 1:4
        LK.Sgetcode(s)
    end
    b = s.buffer
    @test s.bufp == s.limitp                                      # all read: the `else` branch
    LK.re_buffer(s, UInt8[0x78, 0x79, 0x7a], 1, 3)
    @test (s.bufp, s.limitp) == (b, b + 3)
    @test s.mem[b:(b + 2)] == UInt8[0x78, 0x79, 0x7a]
    @test LK.Sgetcode(s) == Int('x')
    # a length of 0 empties the buffer
    t = _f4_mem("abcd")
    LK.Sgetcode(t)
    LK.re_buffer(t, UInt8[0x78], 1, 0)
    @test t.bufp == t.limitp == t.buffer
end

@testset "FILE4: re_buffer moves the unread bytes first, so only the front of the buffer is overwritten" begin
    # nine unread bytes moved to the front (memmove of overlapping ranges): "bcdefghij" then a one-byte copy over 'b'
    s = _f4_mem("abcdefghij")
    LK.Sgetcode(s)
    b = s.buffer
    LK.re_buffer(s, UInt8[0x58], 1, 1)
    @test s.mem[b:(b + 9)] ==
        UInt8[0x58, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6a, 0x6a]
    @test (s.bufp, s.limitp) == (b, b + 1)
end

# ── white box: skip_cr (pl-file.c:3046-3057) and get_ucs2 (3060-3065) ───────────────────────────────────────────────

@testset "FILE4: skip_cr is true for a text stream in DOS mode, and a detecting stream takes DOS mode" begin
    s = LK.Sopen_string(Vector{UInt8}(codeunits("abc")), 3, "r")
    s.flags |= LK.SIO_TEXT
    s.newline = LK.SIO_NL_DETECT
    @test LK.skip_cr(s)
    @test s.newline == LK.SIO_NL_DOS                              # the FALLTHROUGH's assignment
    @test LK.skip_cr(s)                                           # now DOS itself
    @test s.newline == LK.SIO_NL_DOS
    s.newline = LK.SIO_NL_POSIX
    @test !LK.skip_cr(s)
    @test s.newline == LK.SIO_NL_POSIX                            # untouched
    # a binary stream is never skipped, whatever its newline mode
    s.flags &= ~LK.SIO_TEXT
    s.newline = LK.SIO_NL_DOS
    @test !LK.skip_cr(s)
    s.newline = LK.SIO_NL_DETECT
    @test !LK.skip_cr(s)
    @test s.newline == LK.SIO_NL_DETECT                           # no switch on a binary stream
end

@testset "FILE4: get_ucs2 reads two bytes, big or little endian, each masked to 8 bits" begin
    us = UInt8[0x12, 0x34]
    @test LK.get_ucs2(us, 1, true) == 0x1234
    @test LK.get_ucs2(us, 1, false) == 0x3412
    hi = UInt8[0xff, 0x80, 0x01]                                  # bytes above 0x7f must not be sign-extended
    @test LK.get_ucs2(hi, 1, true) == 0xff80
    @test LK.get_ucs2(hi, 1, false) == 0x80ff
    @test LK.get_ucs2(hi, 2, true) == 0x8001                      # from the second byte
    @test LK.get_ucs2(hi, 2, false) == 0x0180
    @test LK.get_ucs2(UInt8[0x00, 0x00], 1, true) == 0
end
