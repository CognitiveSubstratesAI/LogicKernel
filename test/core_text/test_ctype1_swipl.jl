# ORIGINAL: LK-ONLY — CTYPE1 of pl-ctype.c: `mkctype`, `initUnicodeAtoms`, `initEncoding`, `initCharTypes`, `iswctype`, `modify_case_latin_1_to_wide`. The expected values come FROM swipl 10.1.20 where it can answer (the case maps, probed 2026-12-13: evidence/CTYPE1/probe_case.pl and probe_case.out); the rest is written by hand from the C source (pin 18168e62) with the reason in a comment.
# allow-new-artifact: CTYPE1, the test of the six functions pl-ctype.c still lacked (evidence/CTYPE1/handoff.md)
# test/core_text/test_ctype1_swipl.jl — what CTYPE1 added, checked on the code (pin 18168e62):
#   * `@mkctype` (pl-ctype.c:88-91): the macro's expansion agrees with the written-out `f_is_*` (src/os/pl-ctype-pred.jl);
#   * `initUnicodeAtoms` (pl-ctype.c:1040-1048): the default `S_UATOMS_ACCEPT`;
#   * `initEncoding`, `initCharTypes` (pl-ctype.c:1018-1054): the encoding of the process locale, found once;
#   * `iswctype/2` (pl-ctype.c:508-522, `#if 0` upstream, so swipl cannot answer): libc's classes, ASCII only;
#   * `modify_case_latin_1_to_wide` (pl-ctype.c:553-578): the mapped text of a Latin-1 text whose mapping leaves Latin-1,
#     directly and through upcase_atom/2, downcase_atom/2 and string_upper/2.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
# UNTESTED when written (CTYPE1, edit-only): the kernel's side was never run.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_sym(name::Symbol) = LK.mk_sym(_P, name)
_v() = LK.mk_var(_P, LK.fresh_var_keys!(1))
_atom_of(codes::AbstractVector{<:Integer}) = _sym(Symbol(String(Char.(codes))))
_codes_of(t::_P) = Int[Int(c) for c in String(LK.sym_text(t))]

# a database and an engine with an open foreign frame
function _db()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

# `n` consecutive term references holding the terms `xs`
function _refs(ld, xs::_P...)::Int
    a = LK.PL_new_term_refs(ld, length(xs))
    for (i, x) in enumerate(xs)
        LK.putSlotValue!(ld, a + i, x)
    end
    return a
end

# the formal part of the pending exception as texts, the exception cleared (nothing: none pending)
function _formal(ld)::Union{Nothing, Vector{String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.child(lk_answer(ld, ex), 2)
    out = String[]
    if LK.kind(f) === LK.SYM
        push!(out, LK.sym_text(f))
    else
        for i in 1:LK.nchildren(f)
            c = LK.child(f, i)
            push!(out, LK.kind(c) === LK.SYM ? LK.sym_text(c) : "<other>")
        end
    end
    LK.PL_clear_exception(ld)
    return out
end

# `@mkctype` writes its function into the module that calls it, so it runs in a module of its own, with the names
# its expansion reads (`PL_ctype_flags`, the masks) imported from the kernel.
module _CtypeMk1
import LogicKernel as LK
const PL_ctype_flags = LK.PL_ctype_flags
const PL_CTYPE_ALNUM = LK.PL_CTYPE_ALNUM
const PL_CTYPE_ALPHA = LK.PL_CTYPE_ALPHA
const PL_CTYPE_BLANK = LK.PL_CTYPE_BLANK
const PL_CTYPE_CNTRL = LK.PL_CTYPE_CNTRL
const PL_CTYPE_DIGIT = LK.PL_CTYPE_DIGIT
const PL_CTYPE_EOL = LK.PL_CTYPE_EOL
const PL_CTYPE_GRAPH = LK.PL_CTYPE_GRAPH
const PL_CTYPE_LOWER = LK.PL_CTYPE_LOWER
const PL_CTYPE_PRINT = LK.PL_CTYPE_PRINT
const PL_CTYPE_PUNCT = LK.PL_CTYPE_PUNCT
const PL_CTYPE_SPACE = LK.PL_CTYPE_SPACE
const PL_CTYPE_STERM = LK.PL_CTYPE_STERM
const PL_CTYPE_UPPER = LK.PL_CTYPE_UPPER
LK.@mkctype alnum PL_CTYPE_ALNUM
LK.@mkctype alpha PL_CTYPE_ALPHA
LK.@mkctype blank PL_CTYPE_BLANK
LK.@mkctype cntrl PL_CTYPE_CNTRL
LK.@mkctype digit PL_CTYPE_DIGIT
LK.@mkctype eol PL_CTYPE_EOL
LK.@mkctype graph PL_CTYPE_GRAPH
LK.@mkctype lower PL_CTYPE_LOWER
LK.@mkctype print PL_CTYPE_PRINT
LK.@mkctype punct PL_CTYPE_PUNCT
LK.@mkctype space PL_CTYPE_SPACE
LK.@mkctype sterm PL_CTYPE_STERM
LK.@mkctype upper PL_CTYPE_UPPER
# two masks that no written-out test has: none, and a union
LK.@mkctype nomask 0
LK.@mkctype alnum_or_punct PL_CTYPE_ALNUM | PL_CTYPE_PUNCT
end

# the code points the class tests are compared over: Latin-1 and its neighbours, the Greek and Arabic-Indic digit
# blocks, a CJK ideograph, a non-BMP letter and a non-BMP emoji
const _SAMPLE = vcat(
    collect(0:0x2ff),
    [0x3a3, 0x3c3, 0x661, 0x2003, 0x4e2d, 0x1d400, 0x1f600, 0xffff, 0x10ffff]
)

@testset "CTYPE1 c01: @mkctype (pl-ctype.c:88-91)" begin
    # the thirteen lines `mkctype(name, PL_CTYPE_NAME)` (pl-ctype.c:93-105) generate the thirteen written-out tests:
    # the same answer on every sample, and the sample holds both answers for each (so neither side can be a constant)
    for (name, mine, upstream) in (
        ("alnum", _CtypeMk1.f_is_alnum, LK.f_is_alnum),
        ("alpha", _CtypeMk1.f_is_alpha, LK.f_is_alpha),
        ("blank", _CtypeMk1.f_is_blank, LK.f_is_blank),
        ("cntrl", _CtypeMk1.f_is_cntrl, LK.f_is_cntrl),
        ("digit", _CtypeMk1.f_is_digit, LK.f_is_digit),
        ("eol", _CtypeMk1.f_is_eol, LK.f_is_eol),
        ("graph", _CtypeMk1.f_is_graph, LK.f_is_graph),
        ("lower", _CtypeMk1.f_is_lower, LK.f_is_lower),
        ("print", _CtypeMk1.f_is_print, LK.f_is_print),
        ("punct", _CtypeMk1.f_is_punct, LK.f_is_punct),
        ("space", _CtypeMk1.f_is_space, LK.f_is_space),
        ("sterm", _CtypeMk1.f_is_sterm, LK.f_is_sterm),
        ("upper", _CtypeMk1.f_is_upper, LK.f_is_upper)
    )
        got = [mine(c) for c in _SAMPLE]
        @test got == [upstream(c) for c in _SAMPLE]
        @test any(got) && !all(got)     # (a guard on both sides: a class that holds nowhere or everywhere proves nothing)
    end
    # the expansion is `(flags & mask) != 0`: no mask holds nowhere, a union holds where either class does
    @test !any(_CtypeMk1.f_is_nomask(c) for c in _SAMPLE)
    @test [_CtypeMk1.f_is_alnum_or_punct(c) for c in _SAMPLE] ==
        [LK.f_is_alnum(c) || LK.f_is_punct(c) for c in _SAMPLE]
    # spot values (swipl 10.1.20: code_type(0'a, alnum), code_type(0'_, alnum) fails, code_type(0'-, punct) holds)
    @test _CtypeMk1.f_is_alnum(Int('a')) && !_CtypeMk1.f_is_alnum(Int('_')) &&
        _CtypeMk1.f_is_punct(Int('-'))
    # the result is a Bool (upstream: `int`, 0 or 1)
    @test _CtypeMk1.f_is_digit(Int('7')) === true &&
        _CtypeMk1.f_is_digit(Int('x')) === false
end

@testset "CTYPE1 c02: initUnicodeAtoms (pl-ctype.c:1040-1048)" begin
    before = LK.GLOBAL_LD()
    _, ld = _db()
    try
        # without local data upstream answers S_UATOMS_ACCEPT
        LK.TLD_set_LD(nothing)
        @test LK.initUnicodeAtoms() === LK.S_UATOMS_ACCEPT
        # swipl 10.1.20: current_prolog_flag(unicode_atoms, accept) is the stream default the answer stands for
        # (probed in evidence/CTYPE1/probe_case.out)
        @test lk_eq(
            LK.unicode_atoms_to_atom(_P, LK.initUnicodeAtoms())::_P, _sym(:accept)
        )
        LK.TLD_set_LD(ld)                                       # HAS_LD: LD->unicode_atoms
        @test LK.initUnicodeAtoms() === LK.S_UATOMS_ACCEPT
        ld.unicode_atoms = LK.S_UATOMS_REJECT
        @test LK.initUnicodeAtoms() === LK.S_UATOMS_REJECT
    finally
        LK.TLD_set_LD(before)
    end
end

@testset "CTYPE1 c03: initEncoding, initCharTypes (pl-ctype.c:1018-1054)" begin
    # the process locale is changed by `init_locale` (LC_CTYPE, LC_TIME, LC_COLLATE): save and restore all three
    saved = [
        (c, LK._libc_setlocale(c, nothing)[1]) for
        c in (LK.LC_CTYPE, LK.LC_TIME, LK.LC_COLLATE)
    ]
    before = LK.GLOBAL_LD()
    _, ld = _db()
    try
        # a task with no engine: the process's default (upstream: ENC_ANSI)
        LK.TLD_set_LD(nothing)
        @test LK.initEncoding() === LK.process_encoding()
        LK.TLD_set_LD(ld)
        @test LK.initEncoding() === LK.process_encoding()       # the local data's start value
        ld.encoding = LK.ENC_UNKNOWN
        # first call: the encoding `init_locale` finds, kept in LD->encoding
        e1 = LK.initEncoding()
        @test e1 isa LK.IOENC
        @test e1 === ld.encoding
        @test e1 === LK.init_locale()                           # the same environment, the same answer
        # the answer follows the locale: in the C locale the codeset is none of `enc_map`'s, `ENC_ANSI` (the C locale is
        # what `LC_ALL=C` selects, whatever the host's own environment says)
        ld.encoding = LK.ENC_UNKNOWN
        withenv("LC_ALL" => "C") do
            @test LK.initEncoding() === LK.ENC_ANSI
            @test ld.encoding === LK.ENC_ANSI
        end
        # …and in a UTF-8 locale `ENC_UTF8`; a host without the locale makes `setlocale` fail, which `init_locale`
        # answers with `ENC_ISO_LATIN_1` (so the test names both)
        ld.encoding = LK.ENC_UNKNOWN
        withenv("LC_ALL" => "C.UTF-8") do
            @test LK.initEncoding() in (LK.ENC_UTF8, LK.ENC_ISO_LATIN_1)
            @test LK.initEncoding() === ld.encoding
        end
        # a cell that is not ENC_UNKNOWN is returned as it is: `if ( !LD->encoding )` calls `init_locale` only once
        ld.encoding = LK.ENC_OCTET
        @test LK.initEncoding() === LK.ENC_OCTET
        @test ld.encoding === LK.ENC_OCTET
        # initCharTypes is `initEncoding()` and nothing else: it fills the cell, and answers nothing
        ld.encoding = LK.ENC_UNKNOWN
        @test LK.initCharTypes() === nothing
        @test ld.encoding === e1
        ld.encoding = LK.ENC_OCTET                              # …and with the cell set it leaves it alone
        @test LK.initCharTypes() === nothing
        @test ld.encoding === LK.ENC_OCTET
    finally
        LK.TLD_set_LD(before)
        for (c, old) in saved
            old === nothing || LK._libc_setlocale(c, old)
        end
    end
end

@testset "CTYPE1 c04: iswctype/2 (pl-ctype.c:508-522, #if 0 upstream)" begin
    gd, ld = _db()
    ctx = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    # upstream compiles this predicate out, so swipl cannot answer it: the expected values are glibc's classes for ASCII,
    # which no locale changes (the C, POSIX and every UTF-8 locale agree on 0..127)
    call(chr::_P, cls::_P) = LK.pl_iswctype2_va(ld, _refs(ld, chr, cls), 2, ctx)
    ch(c::Char) = lk_gnd(_P, Int(c))
    @test call(ch('a'), _sym(:alpha)) == LK.FTRUE
    @test call(ch('1'), _sym(:alpha)) == LK.FFALSE
    @test call(ch('1'), _sym(:digit)) == LK.FTRUE
    @test call(ch('A'), _sym(:upper)) == LK.FTRUE
    @test call(ch('a'), _sym(:upper)) == LK.FFALSE
    @test call(ch('a'), _sym(:lower)) == LK.FTRUE
    @test call(ch(' '), _sym(:space)) == LK.FTRUE
    @test call(ch('-'), _sym(:punct)) == LK.FTRUE
    @test call(ch('f'), _sym(:xdigit)) == LK.FTRUE
    @test call(ch('g'), _sym(:xdigit)) == LK.FFALSE
    @test _formal(ld) === nothing
    # the character is a one-char atom as well (PL_get_char_ex)
    @test call(_sym(:z), _sym(:alpha)) == LK.FTRUE
    # an unknown class: `wctype` answers 0, `existence_error(type, Class)` (as `ERR_EXISTENCE, ATOM_type, A2`)
    @test call(ch('a'), _sym(:no_such_class)) == LK.FFALSE
    @test _formal(ld) == ["existence_error", "type", "no_such_class"]
    # a class name with a character above 0xff cannot be a C string: representation_error(encoding)
    @test call(ch('a'), _atom_of([0x3a3])) == LK.FFALSE
    @test _formal(ld) == ["representation_error", "encoding"]
    # not a character: type_error(character, ab) (swipl 10.1.20 raises it for char_type(ab, alpha))
    @test call(_sym(:ab), _sym(:alpha)) == LK.FFALSE
    @test _formal(ld) == ["type_error", "character", "ab"]
    # not an atom: type_error(atom, 12) (swipl 10.1.20: setlocale(all, _, 12), the same `PL_get_chars` call)
    @test call(ch('a'), lk_gnd(_P, 12)) == LK.FFALSE
    @test _formal(ld) == ["type_error", "atom", "<other>"]
    # unbound class: instantiation_error
    @test call(ch('a'), _v()) == LK.FFALSE
    @test _formal(ld) == ["instantiation_error"]
end

# swipl 10.1.20, evidence/CTYPE1/probe_case.out: upcase_atom/downcase_atom of Latin-1 characters whose map leaves Latin-1
@testset "CTYPE1 c05: modify_case_latin_1_to_wide (pl-ctype.c:553-578)" begin
    codes(t) = LK._text_code_points(t)
    mix = Int[0xb5, 0x41, 0xff, 0x42]       # µ A ÿ B (Int: modify_case_latin_1_to_wide takes Vector{Int})
    # downcase: 0xB5 stays (swipl: down=[181]), 0xFF stays (255)
    d = LK.modify_case_latin_1_to_wide(mix, true)
    @test codes(d) == [0xb5, 0x61, 0xff, 0x62]
    # upcase: 0xB5 -> 0x39C, 0xFF -> 0x178 (swipl: [924,65,376,66])
    u = LK.modify_case_latin_1_to_wide(mix, false)
    @test codes(u) == [0x39c, 0x41, 0x178, 0x42]
    # the result's length is its number of characters, in UTF-8, not canonical (PL_unify_text canonicalises)
    @test u.length == 4 && d.length == 4
    @test u.encoding === LK.ENC_UTF8 && d.encoding === LK.ENC_UTF8
    @test u.canonical === false && d.canonical === false
    # one wide character of the mapped text takes more than one byte of the UTF-8 buffer: the buffer is the mapped text
    @test length(u.text) > u.length
    # the characters of Latin-1 whose map stays inside it (swipl: e9 up=[201]; c9 down=[233]; df up=[223])
    @test codes(LK.modify_case_latin_1_to_wide(Int[0xe9], false)) == [0xc9]
    @test codes(LK.modify_case_latin_1_to_wide(Int[0xc9], true)) == [0xe9]
    @test codes(LK.modify_case_latin_1_to_wide(Int[0xdf], false)) == [0xdf]
    # a character above Latin-1 is mapped too, and by the same table (swipl: 3a3 down=[963]; 1c5 up=[452])
    @test codes(LK.modify_case_latin_1_to_wide(Int[0x3a3], true)) == [0x3c3]
    @test codes(LK.modify_case_latin_1_to_wide(Int[0x1c5], false)) == [0x1c4]
    # the empty text
    e = LK.modify_case_latin_1_to_wide(Int[], false)
    @test e.length == 0 && isempty(codes(e))
end

@testset "CTYPE1 c06: the case predicates over the function (pl-ctype.c:581-690)" begin
    gd, ld = _db()
    ctx = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    go(f, x::_P) = (a=_refs(ld, x, _v()); (f(ld, a, 2, ctx), lk_answer(ld, a + 1)))
    mix = _atom_of([0xb5, 0x41, 0xff, 0x42])
    # upcase_atom('µAÿB', X): swipl [924,65,376,66]; downcase_atom: [181,97,255,98]
    rc, out = go(LK.pl_upcase_atom2_va, mix)
    @test rc == LK.FTRUE && _codes_of(out) == [924, 65, 376, 66]
    rc, out = go(LK.pl_downcase_atom2_va, mix)
    @test rc == LK.FTRUE && _codes_of(out) == [181, 97, 255, 98]
    # a Latin-1 text whose map stays in Latin-1 comes back as the Latin-1 atom (swipl: é up [201], É down [233])
    rc, out = go(LK.pl_upcase_atom2_va, _atom_of([0xe9]))
    @test rc == LK.FTRUE && _codes_of(out) == [0xc9]
    rc, out = go(LK.pl_downcase_atom2_va, _atom_of([0xc9]))
    @test rc == LK.FTRUE && _codes_of(out) == [0xe9]
    # swipl: string_upper("µx", S) gives the string [924,88]
    rc, out = go(LK.pl_string_upper2_va, lk_gnd(_P, "µx"))
    @test rc == LK.FTRUE && Int[Int(c) for c in String(lk_value(out))] == [924, 88]
    # the empty atom (swipl: upcase_atom('', E) gives '')
    rc, out = go(LK.pl_upcase_atom2_va, _sym(Symbol("")))
    @test rc == LK.FTRUE && _codes_of(out) == Int[]
    # a bound output is compared, character by character (the branch that does not call the function)
    a = _refs(ld, _atom_of([0xb5]), _atom_of([0x39c]))
    @test LK.pl_upcase_atom2_va(ld, a, 2, ctx) == LK.FTRUE
    a = _refs(ld, _atom_of([0xb5]), _atom_of([0xb5]))
    @test LK.pl_upcase_atom2_va(ld, a, 2, ctx) == LK.FFALSE
    # an output that is neither text nor unbound: type_error(atom, f(x)) (swipl: upcase_atom(a, f(x)))
    a = _refs(ld, _sym(:a), LK.mk_expr(_P, _P[_sym(:f), _sym(:x)]))
    @test LK.pl_upcase_atom2_va(ld, a, 2, ctx) == LK.FFALSE
    @test _formal(ld) == ["type_error", "atom", "<other>"]
end
