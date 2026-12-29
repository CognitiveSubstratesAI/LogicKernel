# ORIGINAL: the unit test of what os/pl-file.c, os/pl-stream.c and os/pl-utf8.c of swipl-devel V10.1.21 changed for input that cannot be
# decoded: the stream property encoding_errors(Mode), read_pending_codes/3 on UTF-8 that is not valid, the checks of Sgetcode, and one decoder for
# the skip functions. The expected values are read from the C of 10.1.21: the swipl on PATH is 10.1.20, which has none of this.
# test/files/test_sync10121_stream.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SY = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SY_PL = raw"""
put_all(_, []).
put_all(S, [B|Bs]) :- put_byte(S, B), put_all(S, Bs).
bytes(Bs) :- open('sy.bin', write, S, [type(binary)]), put_all(S, Bs), close(S).
in(Bs, Opts, S) :- bytes(Bs), open('sy.bin', read, S, [encoding(utf8)|Opts]).
formal(G, F) :- catch(G, error(F, _), true).
at(G, F, At) :- catch(G, error(F, stream(_, L, P, C)), At = L/P/C).

row(error, [A, F, At, B]) :-
    in([0'a, 0xff, 0'b], [encoding_errors(error)], S),
    get_code(S, A), at(get_code(S, _), F, At), get_code(S, B), close(S).
row(eof, [A, F, B]) :-
    in([0'a, 0xe6, 0xbc], [encoding_errors(error)], S),
    get_code(S, A), formal(get_code(S, _), F), get_code(S, B), close(S).
row(prop, [A, B, C]) :-
    in([], [], S), stream_property(S, encoding_errors(A)),
    set_stream(S, encoding_errors(error)), stream_property(S, encoding_errors(B)),
    set_stream(S, encoding_errors(warning)), stream_property(S, encoding_errors(C)), close(S).
row(prop_open, A) :-
    in([], [encoding_errors(error)], S), stream_property(S, encoding_errors(A)), close(S).
row(prop_out, A) :-
    open('sy.out', write, S), set_stream(S, encoding_errors(error)),
    ( stream_property(S, encoding_errors(_)) -> A = yes ; A = no ), close(S).
row(domain, [F, G, H]) :-
    bytes([]), formal(open('sy.bin', read, _, [encoding_errors(foo)]), F),
    in([], [], S), formal(set_stream(S, encoding_errors(foo)), G),
    formal(set_stream(S, encoding_errors(1)), H), close(S).
row(pending, [X, B, C]) :-
    in([0'a, 0xff, 0xc0, 0x80, 0xe6, 0'b], [], S), fill_buffer(S),
    read_pending_codes(S, X, []), byte_count(S, B), character_count(S, C), close(S).
row(pending_part, [X, B]) :-
    in([0'a, 0xe6, 0xbc], [], S),
    read_pending_codes(S, X, []), byte_count(S, B), close(S).
row(pending_eof, [X, B]) :-
    in([0'a, 0xe6, 0xbc], [], S), fill_buffer(S),
    read_pending_codes(S, X, []), byte_count(S, B), close(S).
"""

"The answer of `row(name, R)`, written with `~q`."
function _sy_row(name::String)::String
    gd = LK.PL_global_data{_SY}()
    ld = LK.PL_local_data{_SY}(gd)
    return mktempdir() do d
        write(
            joinpath(d, "sy.pl"),
            _SY_PL * "\nall(A) :- row($name, R), format(atom(A), \"~q\", [R]).\n"
        )
        st, _ = LK.load_file!(gd, ld, joinpath(d, "sy.pl"))
        st === :ok || return "not loaded"
        proc = LK.isCurrentProcedure(sym_key(lk_sym(_SY, :all)), 1, LK.MODULE_user(gd))
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        try
            rc = cd(() -> LK.PL_next_solution(gd, ld, qid), d)
            (rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST) || return "no answer: $rc"
            return sym_text(only(lk_answers(ld, (a:a)...)))
        finally
            LK.PL_close_query(ld, qid)
            LK.PL_close_foreign_frame(ld, fid)
        end
    end
end

"What `Sgetcode` reads from `bytes` in the encoding `enc`, and the warning of each character."
function _sy_codes(bytes::Vector{UInt8}, enc=LK.ENC_UTF8)
    s = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(bytes), Ref(length(bytes)), "r")
    s.encoding = enc
    out = Tuple{Int, Union{Nothing, String}}[]
    while (c = LK.Sgetcode(s)) != LK.EOF
        push!(out, (c, (s.flags & LK.SIO_WARN) != 0 ? s.message : nothing))
        LK.Sclearerr(s)
    end
    LK.Sclose(s)
    return out
end

@testset "st01 encoding_errors(error): a syntax error for input that cannot be decoded, and the stream goes on" begin
    @test _sy_row("error") == "[97,syntax_error(encoding('Illegal UTF-8 start')),1/2/2,98]"
    @test _sy_row("eof") == "[97,syntax_error(encoding('Illegal UTF-8 continuation')),-1]"
end

@testset "st02 encoding_errors(Mode) is a property of input streams, an option of open/4 and an attribute of set_stream/2" begin
    @test _sy_row("prop") == "[warning,error,warning]"
    @test _sy_row("prop_open") == "error"
    @test _sy_row("prop_out") == "no"
    @test _sy_row("domain") ==
        "[domain_error(encoding_errors,foo),domain_error(encoding_errors,foo),type_error(atom,1)]"
end

@testset "st03 the reader's own error is kept (reportStreamError)" begin
    ld = LK.PL_local_data{_SY}(LK.PL_global_data{_SY}())
    LK.PL_open_foreign_frame(ld)
    s = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(UInt8[0xff]), Ref(1), "r")
    s.encoding = LK.ENC_UTF8
    s.encoding_errors = true
    @test LK.Sgetcode(s) == 0xfffd
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, lk_sym(_SY, :mine))
    LK.PL_raise_exception(ld, t)
    @test !LK.reportStreamError(ld, s)
    @test lk_eq(lk_answer(ld, ld.exception_term), lk_sym(_SY, :mine))
    @test (s.flags & LK.SIO_WARN) == 0 && s.message === nothing
end

@testset "st04 read_pending_codes/3: U+FFFD for each byte that is not decoded" begin
    @test _sy_row("pending") == "[[97,65533,65533,65533,65533,98],6,6]"
    # the character may still be completed; at the end of the file it may not
    @test _sy_row("pending_part") == "[[97],1]"
    @test _sy_row("pending_eof") == "[[97,65533,65533],3]"
end

@testset "st05 utf8_incomplete" begin
    inc(b...) = LK.utf8_incomplete(UInt8[b...], 1, length(b) + 1)
    @test inc(0xe6) && inc(0xe6, 0xbc) && inc(0xf0, 0x9f, 0x98) && inc(0xc3)
    @test !inc(0xe6, 0xbc, 0xa2)                   # complete
    @test !inc(0xe6, 0x41)                         # no continuation byte
    @test !inc(0x41) && !inc(0x80) && !inc(0xff)   # starts no sequence
    @test !inc(0xf8, 0x88)                         # five bytes: beyond UNICODE_MAX
end

@testset "st06 Sgetcode: overlong, out of range, five and six bytes, the end of the data" begin
    start, cont, seq = "Illegal UTF-8 start",
    "Illegal UTF-8 continuation",
    "Illegal UTF-8 sequence"
    @test _sy_codes(UInt8[0xc0, 0x80, 0x41]) == [(0xfffd, seq), (0x41, nothing)]
    @test _sy_codes(UInt8[0xc1, 0xbf]) == [(0xfffd, seq)]                       # 0x7f in two bytes
    @test _sy_codes(UInt8[0xc2, 0x80]) == [(0x80, nothing)]
    @test _sy_codes(UInt8[0xe0, 0x9f, 0xbf]) == [(0xfffd, seq)]                 # 0x7ff in three
    @test _sy_codes(UInt8[0xe0, 0xa0, 0x80]) == [(0x800, nothing)]
    @test _sy_codes(UInt8[0xf0, 0x8f, 0xbf, 0xbf]) == [(0xfffd, seq)]           # 0xffff in four
    @test _sy_codes(UInt8[0xf0, 0x90, 0x80, 0x80]) == [(0x10000, nothing)]
    @test _sy_codes(UInt8[0xf4, 0x8f, 0xbf, 0xbf]) == [(0x10ffff, nothing)]
    @test _sy_codes(UInt8[0xf4, 0x90, 0x80, 0x80]) == [(0xfffd, seq)]           # 0x110000
    @test _sy_codes(UInt8[0xf8, 0x41]) == [(0xfffd, start), (0x41, nothing)]
    @test _sy_codes(UInt8[0x80, 0x41]) == [(0xfffd, start), (0x41, nothing)]
    @test _sy_codes(UInt8[0xe6, 0xbc]) == [(0xfffd, cont)]                      # EOF is not pushed back
    @test _sy_codes(UInt8[0x7f, 0x80, 0x81], LK.ENC_ASCII) ==
        [(0x7f, nothing), (0x80, "non-ASCII character"), (0x81, "non-ASCII character")]
end

@testset "st07 _PL__utf8_code_point and the skip functions agree" begin
    # (bytes, characters, the first code point, its length or -1)
    for (b, n, cp, len) in (
        (UInt8[0xc3, 0xa9], 1, 0xe9, 2),
        (UInt8[0xc0, 0xaf], 2, 0xc0, -1),                          # an overlong "/"
        (UInt8[0xf4, 0x90, 0x80, 0x80], 4, 0xf4, -1),
        (UInt8[0xf8, 0x88, 0x80, 0x80, 0x80], 5, 0xf8, -1),
        (UInt8[0x41, 0x80, 0x80], 3, 0x41, 1),                     # the continuation bytes are characters
        (UInt8[0xe6, 0xbc], 2, 0xe6, -1),
        (UInt8[0xed, 0xa0, 0x80], 1, 0xfffd, -1)                   # a surrogate is one character
    )
        e = length(b) + 1
        got, next, c = LK._PL__utf8_code_point(b, 1, e)
        @test (got, c) == (len, cp)
        @test LK.utf8_skip_char_e(b, 1, e) == next == LK.utf8_skip_char(b, 1)
        @test LK.utf8_strlen(b, 1, length(b)) == n
    end
end
