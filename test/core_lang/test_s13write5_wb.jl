# ORIGINAL: white-box rows for what S13WRITE5 repaired by reading src/pl-write.jl and src/os/pl-fmt.jl against pl-write.c and
# pl-fmt.c function by function.
# test/core_lang/test_s13write5_wb.jl
#   * UNVERIFIED on the kernel: written without a Julia run, the gate decides;
#   * swipl's answers are 10.1.20's (the pin); a row no Prolog program reaches is derived from the C by hand, and says so.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-write.jl, src/os/pl-fmt.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S5 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _s5_new(; traditional::Bool=false)
    gd = LK.setupProlog(_S5, traditional)
    gd.halt_exit = false
    ld = LK.PL_local_data{_S5}(gd)
    ld.GD = gd
    return gd, ld
end

"A term reference of `ld` that holds `x`."
function _s5_ref(ld, x::_S5)::Int
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, x)
    return t
end

"A stream that refuses the `n`th byte written to it and keeps the others."
mutable struct _S5Refuse <: LK.AbstractSfilter
    out::Vector{UInt8}
    calls::Int
    n::Int
end
function LK.Sfilter_write(h::_S5Refuse, mem::Vector{UInt8}, from::Int, size::Int)::Int
    h.calls += 1
    h.calls == h.n && return -1
    append!(h.out, view(mem, from:(from + size - 1)))
    return size
end
LK.Sfilter_close(::_S5Refuse)::Int = 0

"`writeTerm`'s answer for `x` on a stream without a buffer that refuses byte `n`, and the bytes it kept."
function _s5_refuse(gd, ld, x::_S5, n::Int)
    h = _S5Refuse(UInt8[], 0, n)
    s = LK.Snew(h, LK.SIO_OUTPUT | LK.SIO_NBUF, LK.Sfilterfunctions)
    s.encoding = LK.ENC_ISO_LATIN_1
    r = LK.writeTerm(_s5_ref(ld, x), 1200, LK.write_options(gd, ld, s), LK.W_TOP)
    return r, String(copy(h.out))
end

@testset "an operator as an operator's argument goes on as name() when a write fails (pl-write.c writeTerm2)" begin
    # swipl: writeq(-(-)) is `- (-)`. The rows with a refused byte are derived from the C: PutOpenBrace, writeAtom and PutCloseBrace
    # are joined by `&&` and only their success returns; after it PL_get_name_arity answers (-, 0) for the text atom, and
    # `functor(<args> ...)` writes `-`, `(`, `)`. A failed byte leaves `lastc` at EOF, so no space comes before the next token.
    gd, ld = _s5_new()
    minus = lk_sym(_S5, :-)
    x = LK.mk_expr(_S5, _S5[minus, minus])
    @test _s5_refuse(gd, ld, x, 0) == (true, "- (-)")
    @test _s5_refuse(gd, ld, x, 3) == (true, "- -()")       # the `(` is refused
    @test _s5_refuse(gd, ld, x, 5) == (true, "- (--()")     # the `)` is refused
    @test _s5_refuse(gd, ld, x, 1)[1] == false              # the operator itself: no such way out
end

@testset "%As asks allow_dot_in_atom of the calling task's engine (pl-write.c writeAtomText)" begin
    # swipl, flag on: writeq(['a.b','a..b']) is `[a.b,'a..b']`; off: both quoted. (Svfprintf's `%As` has no Prolog caller.)
    gd, ld = _s5_new()
    text(b) = begin
        bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
        sizep = Ref(0)
        s = LK.Sopenmem(ld, bufp, sizep, "w")
        s.encoding = LK.ENC_UTF8
        n = LK.writeAtomText(s, Vector{UInt8}(codeunits(b)), -1, LK.ENC_UTF8)
        LK.Sclose(s, ld)
        (n, String(bufp[][1:sizep[]]))
    end
    old = LK.GLOBAL_LD()
    mask = ld.prolog_flag_mask
    try
        LK.setPrologFlagMask!(ld, LK.PLFLAG_DOT_IN_ATOM)
        LK.TLD_set_LD(ld)
        @test text("a.b") == (3, "a.b")
        @test text("a..b") == (6, "'a..b'")
        LK.clearPrologFlagMask!(ld, LK.PLFLAG_DOT_IN_ATOM)
        @test text("a.b") == (5, "'a.b'")
        LK.setPrologFlagMask!(ld, LK.PLFLAG_DOT_IN_ATOM)
        LK.TLD_set_LD(nothing)                              # no engine to ask (the C has no such caller): off
        @test text("a.b") == (5, "'a.b'")
    finally
        LK.TLD_set_LD(old)
        ld.prolog_flag_mask = mask
    end
end

@testset "\$needs_quotes([]) with --traditional (pl-write.c atomType, a == ATOM_nil)" begin
    # swipl --traditional: '$needs_quotes'(X) fails for [], '[]', {} and abc, holds for 'A'; without it, it holds for '[]' and [].
    gd, ld = _s5_new(; traditional=true)
    needs(l, name) = LK.needs_quotes(l, _s5_ref(l, lk_sym(_S5, Symbol(name))))
    @test !LK.needs_quotes(ld, _s5_ref(ld, gd.atom_nil))
    @test !needs(ld, "[]")
    @test !needs(ld, "{}")
    @test !needs(ld, "abc")
    @test needs(ld, "A")
    gd, ld = _s5_new()
    @test LK.needs_quotes(ld, _s5_ref(ld, gd.atom_nil))
    @test needs(ld, "[]")
end

"`do_format`'s answer for the format `f` and the atom arguments `args` on a stream that refuses byte `n`, and the bytes it kept."
function _s5_format(gd, ld, f::String, args::Vector{String}, n::Int=0)
    h = _S5Refuse(UInt8[], 0, n)
    s = LK.Snew(h, LK.SIO_OUTPUT | LK.SIO_NBUF, LK.Sfilterfunctions)
    s.encoding = LK.ENC_ISO_LATIN_1
    argv = LK.PL_new_term_refs(ld, max(length(args), 1))
    for (i, a) in enumerate(args)
        LK.PL_put_atom(ld, argv + i - 1, lk_sym(_S5, Symbol(a)))
    end
    txt =
        LK.PL_get_text(ld, _s5_ref(ld, lk_sym(_S5, Symbol(f))), LK.CVT_ATOM)::LK.PL_chars_t
    r = LK.do_format(ld, s, txt, length(args), argv, LK.MODULE_user(gd).index)
    return r, String(copy(h.out))
end

@testset "~Ns: the padding is counted as an unsigned number (pl-fmt.c do_format)" begin
    gd, ld = _s5_new()
    # swipl: format("~0s|~2s|~5s|", [abc,abc,abc])
    # (the stream refuses byte 100: a padding below zero is written until a write fails)
    @test _s5_format(gd, ld, "~0s|~2s|~5s|", ["abc", "abc", "abc"], 100) ==
        (true, "|ab|abc  |")
    # swipl: format("~-1s|", ['']) is `|`
    @test _s5_format(gd, ld, "~-1s|", [""]) == (true, "|")
    # swipl: format("~-1s|", [abc]) writes `abc` and then spaces until a write fails; here the tenth byte is refused.
    @test _s5_format(gd, ld, "~-1s|", ["abc"], 10) == (false, "abc      ")
end

@testset "~Ne of a big number: the decimal point is one byte (pl-fmt.c formatFloat, print_mpz_e)" begin
    # Derived from the C: `*(out->base+1) = (char)locale->decimal_point[0]`. do_format passes `prolog_locale` (`.`) for `~e`, so no
    # Prolog program shows another locale's: U+066B gives the byte 0x6B.
    e(l) = begin
        out = UInt8[]
        LK._fmt_print_mpz_e!(out, l, big(123), Int('e'), 2, 2, true)
        String(out)
    end
    @test e(LK.PL_locale("\u066b", nothing, nothing)) == "-1k23e+02"
    @test e(LK.PL_locale(",", nothing, nothing)) == "-1,23e+02"
    @test e(LK.PL_locale("", nothing, nothing)) == "-1.23e+02"
end

@testset "pending 8-bit text is buffered as its bytes (pl-fmt.c outtext, outstring, emit_rubber)" begin
    # swipl: format(atom(X), F, A), atom_codes(X, L) for each row
    gd, ld = _s5_new()
    function codes(f::String, args::Vector{String})
        r, txt = _s5_format(gd, ld, f, args)
        @test r
        return Int.(codeunits(txt))
    end
    sp(n) = fill(32, n)
    two = "\u00c3\u00a9"                    # two characters; as bytes, the UTF-8 of one
    @test codes("~a~t~6||", [two]) == [195; 169; sp(4); 124]
    @test codes("~t~a~6||", [two]) == [sp(4); 233; 124]
    @test codes("~t~s~6||", [two]) == [sp(4); 233; 124]
    @test codes("~a~t~a~8||", [two, two]) == [195; 169; sp(4); 233; 124]
    @test codes("~t~a~6||", ["\u00e9"]) == [sp(5); 233; 124]
    @test codes("~t~a~6||", ["\u00e9b"]) == [sp(4); 233; 98; 124]
    @test codes("~t~w~6||", [two]) == [sp(4); 195; 169; 124]            # `~w` buffers UTF-8
    @test codes("~t$(two)~6||", String[]) == [sp(4); 195; 169; 124]     # the format's own text: outchr
    @test codes("~t~2s~6||", [two * "\u0101"]) == [sp(4); 195; 169; 124]  # wide as a whole: its first two characters too
end
