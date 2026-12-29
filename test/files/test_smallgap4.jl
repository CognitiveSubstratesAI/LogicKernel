# ORIGINAL: SMALLGAP4 white-box rows of the two functions written in this step — pl-util.c `string_summary` (:120 at the pin 18168e629eab, with
# the quoting argument of `text_summary` (:63) that it uses; src/pl-modul.jl) and os/pl-files.c `PL_get_file_nameW` (:560;
# src/os/pl-files.jl). Both are C-internal / C-API functions swipl 10.1.20 cannot be asked for, so the expected values are HAND-WRITTEN from
# the C text:
#     text_summary(txt, q, maxlen): with q: maxlen -= 2, q is put first and last, and the as-it-is shortcut (ISO-Latin-1 ASCII shorter than
#         maxlen) is skipped; the character with index maxlen-6 is followed by "..." and the loop restarts at index length-3.
#     string_summary: NULL (here `nothing`) when the word is no string, else text_summary(txt, '"', maxlen).
#     PL_get_file_nameW: get_file_name (the error terms are those of PL_get_file_name) then the UTF-8 name as one `wchar_t` per code point and a
#         final 0 (wchar_t is 32 bits on Linux).
# What swipl 10.1.20 does answer is the error terms of the shared `get_file_name` (evidence/SMALLGAP4/probe_file_name_w.pl and .out:
# exists_file(_) -> instantiation_error, f(x) -> type_error(string, f(x)), a 0-code -> representation_error(nul_terminated_string(..)), 4096 characters ->
# representation_error(max_path_length)); the rows below read the same four through the exception term.
# test/files/test_smallgap4.jl — NOT RUN when written (edit-only lane). Mutation-tested by tools/mutants/SMALLGAP4.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S4T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_s4a(x) = lk_sym(_S4T, Symbol(x))
_s4s(x::String) = lk_gnd(_S4T, x)

# 60 distinct-by-position characters: a-z a-z a-h
const _S4_TXT = String([Char('a' + (i % 26)) for i in 0:59])

@testset "string_summary (pl-util.c:120, quoting text_summary:63) ($(LK_TERM_IMPL))" begin
    q(s) = "\"" * s * "\""
    # a short ASCII string is still quoted: the as-it-is shortcut needs `!q`
    @test LK.string_summary(_s4s("abc"), 30) == q("abc")
    @test LK.string_summary(_s4s(""), 30) == q("")
    @test LK.string_summary(_s4s("é"), 30) == q("é")
    # maxlen 30 with q: maxlen 28, the trap at index 22: 23 characters, "...", the last three, both quotes
    long30 = LK.string_summary(_s4s(_S4_TXT), 30)
    @test long30 == q(_S4_TXT[1:23] * "..." * _S4_TXT[58:60])
    @test length(long30) == 1 + 23 + 3 + 3 + 1                        # non-vacuity: the cut text is not the whole
    # maxlen 50 (pl-util.c's own callers pass 30): maxlen 48, the trap at index 48 - 6 = 42: 43 characters, "...", the last three
    @test LK.string_summary(_s4s(_S4_TXT), 50) == q(_S4_TXT[1:43] * "..." * _S4_TXT[58:60])
    # length 27 < 30 would take the as-it-is shortcut unquoted, but q skips the shortcut and maxlen is 28: the trap at index 22 is
    # inside the string, so it is cut after 23 characters (the last three are characters 25..27) although it is shorter than 30
    s27 = _S4_TXT[1:27]
    @test LK.string_summary(_s4s(s27), 30) == q(s27[1:23] * "..." * s27[25:27])
    s22 = _S4_TXT[1:22]                                                # no index 22 (the loop ends at 21): whole, quoted
    @test LK.string_summary(_s4s(s22), 30) == q(s22)
    # not a string: `nothing` (get_string_text() fails)
    @test LK.string_summary(_s4a("abc"), 30) === nothing
    @test LK.string_summary(lk_gnd(_S4T, 5), 30) === nothing
    @test LK.string_summary(lk_gnd(_S4T, 1.5), 30) === nothing
    @test LK.string_summary(mk_nil(_S4T), 30) === nothing
    # text_summary without q is what it was: ASCII shorter than maxlen as it is, the cut at maxlen-6 otherwise
    @test LK._text_summary("abc", 30) == "abc"
    @test LK._text_summary(_S4_TXT, 30) == _S4_TXT[1:25] * "..." * _S4_TXT[58:60]
    @test LK._text_summary(_S4_TXT, 30, nothing) == LK._text_summary(_S4_TXT, 30)
    @test LK._text_summary("abc", 30, '"') == "\"abc\""
    @test LK._text_summary("abc", 30, '\'') == "'abc'"                 # q is the argument, not a fixed character
    # a non-ASCII text shorter than maxlen is NOT taken as it is (the shortcut needs ISO-Latin-1 ASCII): 48 characters at maxlen 50 are cut
    # at index 44 (45 characters), "...", the last three (kills SG4-T4 and SG4-T5)
    cj = collect("é" * "a"^47)
    @test LK._text_summary(String(cj), 50) == String(cj[1:45]) * "..." * String(cj[46:48])
end

@testset "PL_get_file_nameW (pl-files.c:560) ($(LK_TERM_IMPL))" begin
    gd = LK.PL_global_data{_S4T}()
    ld = LK.PL_local_data{_S4T}(gd)
    "`(result, error raised)` of PL_get_file_nameW(x, flags), the exception cleared."
    function name_w(x::_S4T, flags::Int=0)
        fid = LK.PL_open_foreign_frame(ld)
        t = LK.PL_new_term_refs(ld, 1)
        LK.putSlotValue!(ld, t + 1, x, LK.PutVarMap())
        r = LK.PL_get_file_nameW(ld, t, flags)
        ex = ld.exception_term != 0
        ex && LK.PL_clear_exception(ld)
        LK.PL_close_foreign_frame(ld, fid)
        return r, ex
    end
    W(s) = push!(Cwchar_t[Cwchar_t(UInt32(c)) for c in s], Cwchar_t(0))   # the expected buffer: one wchar per code point, NUL last

    r, ex = name_w(_s4a("a/b"))
    @test r == Cwchar_t[97, 47, 98, 0] && !ex
    @test r isa Vector{Cwchar_t}
    @test name_w(_s4s("c/d")) == (W("c/d"), false)
    @test name_w(_s4s("é")) == (Cwchar_t[233, 0], false)               # U+00E9: one wchar, not its two UTF-8 bytes
    # a C predicate over PL_get_file_nameW, swipl 10.1.20: a character above 0xFF is representation_error(encoding), and ISO Latin-1
    # characters that are the bytes of a UTF-8 sequence are its ONE character
    @test name_w(_s4s("日本")) == (nothing, true)
    @test name_w(_s4s("a😀b")) == (nothing, true)
    @test name_w(_s4s("\u00e6\u0097\u00a5")) == (Cwchar_t[0x65e5, 0], false)
    @test name_w(_s4s("")) == (Cwchar_t[0], false)                     # the empty name: just the terminator
    codes233 = mk_expr(_S4T, _S4T[_s4a("[|]"), lk_gnd(_S4T, 233), mk_nil(_S4T)])
    @test name_w(codes233) == (Cwchar_t[233, 0], false)               # a code list: its characters
    # the errors of get_file_name, through the exception term, the buffer `nothing`
    @test name_w(_s4s("x\0y")) == (nothing, true)                      # representation_error(nul_terminated_string(..)) (10.1.21, pl-files.c); 10.1.20: domain_error(file_name, ..)
    @test name_w(mk_expr(_S4T, _S4T[_s4a("f"), _s4a("x")])) == (nothing, true)     # type_error(string, f(x)) (swipl probe)
    @test name_w(_s4s("a"^4095)) == (W("a"^4095), false)
    @test name_w(_s4s("a"^4096)) == (nothing, true)                    # representation_error(max_path_length) (swipl probe)
    fid = LK.PL_open_foreign_frame(ld)
    r = LK.PL_get_file_nameW(ld, LK.PL_new_term_ref(ld), 0)            # unbound: instantiation_error (swipl probe)
    @test r === nothing && ld.exception_term != 0
    ld.exception_term != 0 && LK.PL_clear_exception(ld)
    LK.PL_close_foreign_frame(ld, fid)
    # the flags are those of PL_get_file_name: PL_FILE_OSPATH is the identity on Unix, PL_FILE_ABSOLUTE makes the name absolute
    @test name_w(_s4a("a/b"), Int(LK.PL_FILE_OSPATH)) == (Cwchar_t[97, 47, 98, 0], false)
    ra, exa = name_w(_s4a("a/b"), Int(LK.PL_FILE_ABSOLUTE))
    abs_name = let fid = LK.PL_open_foreign_frame(ld)
        t = LK.PL_new_term_refs(ld, 1)
        LK.putSlotValue!(ld, t + 1, _s4a("a/b"), LK.PutVarMap())
        n = LK.PL_get_file_name(ld, t, Int(LK.PL_FILE_ABSOLUTE))
        LK.PL_close_foreign_frame(ld, fid)
        n
    end
    @test !exa && abs_name isa String && startswith(abs_name, "/") &&
        endswith(abs_name, "/a/b")
    @test ra == W(abs_name)                                            # the same name as PL_get_file_name's, as wide characters
    @test length(ra) == length(abs_name) + 1 > 4                       # non-vacuity: longer than the relative "a/b"
    # PL_FILE_EXIST on a name that is no file: existence_error, buffer `nothing`
    @test name_w(_s4a("no/such/file/smallgap4"), Int(LK.PL_FILE_EXIST)) == (nothing, true)
    # PL_FILE_NOERRORS: the existence is not checked
    @test name_w(
        _s4a("no/such/file/smallgap4"), Int(LK.PL_FILE_EXIST | LK.PL_FILE_NOERRORS)
    )[1] == W("no/such/file/smallgap4")
end
