# ORIGINAL: MISCGAP1 — the four pl-write.c functions that had no function of their own (write_wchars, writeBlob, var_name_ptr, mpz_get_str_ex)
# test/core_text/test_miscgap1.jl — what they write, and the callers that now go through them:
#   * THE EXPECTED TEXT comes from swipl 10.1.20 where it can answer: evidence/MISCGAP1/probe_miscgap1.pl, its answers stored in
#     probe_miscgap1.out (read here), and run live when `swipl` is on PATH (LOGICKERNEL_NO_SWIPL=1 skips it, LOGICKERNEL_REQUIRE_SWIPL=1
#     makes its absence an error). Four big integers (writeMPZ over mpz_get_str_ex), a fresh variable (`_` and digits, varName over
#     var_name_ptr) and the text writeq/1 puts between an atom's quotes (write_chars over write_wchars).
#   * WHAT SWIPL CANNOT ANSWER, hand-written with the C: `var_name_ptr` names a cell by its address, `(p - gBase)*2`
#     (pl-write.c:205-218 at the pin 18168e629eab), so its rows pin the kernel's own cell numbers; `writeBlob` is the text of a blob type
#     that has no `write` (`<#` and each payload byte as two lowercase hex digits, `>`: pl-write.c:1092-1112) — no blob swipl has
#     answers that from Prolog, and a PL_BLOB_NOCOPY blob prints its handle (the kernel's DIVERGES: `0x` and the word in hex, where upstream
#     prints the C pointer); `mpz_get_str_ex` answers false when `EXCEPTION_GUARDED` caught a throw (the kernel: an OutOfMemoryError)
#     and ignores its `base` (pl-write.c:1765-1776: `mpz_get_str(buf, 10, mpz)`).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _MG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _MG_GD = LK.PL_global_data{_MG}()
const _MG_LD = LK.PL_local_data{_MG}(_MG_GD)
const _MG_PROBE = joinpath(
    @__DIR__, "..", "..", "evidence", "MISCGAP1", "probe_miscgap1.pl"
)
const _MG_OUT = joinpath(@__DIR__, "..", "..", "evidence", "MISCGAP1", "probe_miscgap1.out")
const _MG_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)
const _MG_SWIPL_REQUIRED = get(ENV, "LOGICKERNEL_REQUIRE_SWIPL", "") == "1"

# swipl's answers: lines 1-4 the big integers, 5 `var_ok`, 6-8 the text between an atom's quotes
const _MG_ANS = readlines(_MG_OUT)

"A big integer whose digits cannot be produced: `string` throws the out-of-memory error `EXCEPTION_GUARDED` catches."
struct _MGOom <: Integer end
Base.string(::_MGOom; base::Integer=10, pad::Integer=1) = throw(OutOfMemoryError())
"A big integer whose digits fail for another reason: that error is not swallowed."
struct _MGBad <: Integer end
Base.string(::_MGBad; base::Integer=10, pad::Integer=1) =
    throw(ErrorException("not memory"))

"Run `f(options)` over a memory stream: `(its answer, the text written)`."
function _mg_out(f)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    o = LK.write_options(_MG_GD, _MG_LD, s)
    rc = f(o)
    LK.Sclose(s)
    return rc, (sizep[] == 0 ? "" : String(bufp[][1:sizep[]]))
end

"`PL_write_term` of `t` with `flags` to a memory stream: its text."
function _mg_write(t, flags::Int)::String
    fid = LK.PL_open_foreign_frame(_MG_LD)
    r = LK.PL_new_term_refs(_MG_LD, 1)
    LK.putSlotValue!(_MG_LD, r + 1, t)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    LK.PL_write_term(_MG_GD, _MG_LD, s, r, 1200, flags)
    LK.Sclose(s)
    LK.PL_close_foreign_frame(_MG_LD, fid)
    return sizep[] == 0 ? "" : String(bufp[][1:sizep[]])
end

const _MG_Q = LK.PL_WRT_QUOTED | LK.PL_WRT_NUMBERVARS

@testset "the stored swipl answers are swipl's own (live, where swipl runs)" begin
    @test length(_MG_ANS) == 8
    @test _MG_ANS[1] == "1267650600228229401496703205376"
    @test _MG_ANS[5] == "var_ok"
    if _MG_SWIPL !== nothing
        live = readlines(
            pipeline(`$(_MG_SWIPL) -g main -t halt $(_MG_PROBE)`; stderr=devnull)
        )
        @test live == _MG_ANS
    else
        @test !_MG_SWIPL_REQUIRED
    end
end

@testset "mpz_get_str_ex: the decimal digits, false (nothing) on the memory error" begin
    @test LK.mpz_get_str_ex(10, BigInt(2)^100) == _MG_ANS[1]
    @test LK.mpz_get_str_ex(10, -(BigInt(2)^100)) == _MG_ANS[2]
    @test LK.mpz_get_str_ex(10, BigInt(10)^40) == _MG_ANS[3]
    @test LK.mpz_get_str_ex(10, BigInt(2)^64 - 1) == _MG_ANS[4]
    @test LK.mpz_get_str_ex(10, BigInt(0)) == "0"
    # upstream passes 10 whatever `base` says
    @test LK.mpz_get_str_ex(16, BigInt(255)) == "255"
    @test LK.mpz_get_str_ex(2, BigInt(5)) == "5"
    @test LK.mpz_get_str_ex(10, _MGOom()) === nothing
    @test_throws ErrorException LK.mpz_get_str_ex(10, _MGBad())
end

@testset "writeMPZ: the digits as a token, false when they cannot be made" begin
    rc, txt = _mg_out(o -> LK.writeMPZ(BigInt(2)^100, o))
    @test rc === true
    @test txt == _MG_ANS[1]
    rc, txt = _mg_out(o -> LK.writeMPZ(_MGOom(), o))
    @test rc === false
    @test txt == ""
    @test_throws ErrorException _mg_out(o -> LK.writeMPZ(_MGBad(), o))
end

@testset "write/1 of a big integer reaches writeMPZ (swipl's text)" begin
    @test _mg_write(lk_gnd(_MG, BigInt(2)^100), _MG_Q) == _MG_ANS[1]
    @test _mg_write(lk_gnd(_MG, -(BigInt(2)^100)), _MG_Q) == _MG_ANS[2]
    @test _mg_write(lk_gnd(_MG, BigInt(10)^40), _MG_Q) == _MG_ANS[3]
    @test _mg_write(lk_gnd(_MG, BigInt(2)^64 - 1), _MG_Q) == _MG_ANS[4]
end

@testset "var_name_ptr: a global cell is named by its position, `(p - gBase)*2`" begin
    # swipl names a cell by its address (no oracle value); the kernel's first cell is gBase
    @test LK.var_name_ptr(1) == "_0"
    @test LK.var_name_ptr(2) == "_2"
    @test LK.var_name_ptr(50) == "_98"
    @test LK.var_name_ptr(1000) == "_1998"
end

@testset "varName: a fresh variable is `_` and the even number var_name_ptr gives (swipl: `_` and digits)" begin
    v = mk_var(_MG, LK.fresh_var_keys!(1))
    txt = _mg_write(v, _MG_Q)
    @test startswith(txt, "_")
    n = tryparse(Int, txt[2:end])
    @test n !== nothing
    @test iseven(n)
    # (the cell's number is the kernel's own: no oracle, and a relation to var_name_ptr would hold for any mutation of it)
end

@testset "write_wchars: unquoted text as it is, quoted text through putQuoted (swipl's escapes)" begin
    qflags = LK.PL_WRT_QUOTED | LK.PL_WRT_CHARESCAPES
    qc = Int('\'')
    # the raw atoms of the probe's lines 6-8; their text between the quotes is swipl's
    raws = ("a\nb'c", "tab\there", "back\\slash")
    for (i, raw) in enumerate(raws)
        cs = collect(raw)
        rc, txt = _mg_out(o -> (o.flags=qflags; LK.write_wchars(cs, 1, length(cs), qc, o)))
        @test rc === true
        @test txt == _MG_ANS[5 + i]
        # write_chars is write_wchars
        rc2, txt2 = _mg_out(o -> (o.flags=qflags; LK.write_chars(cs, 1, length(cs), qc, o)))
        @test rc2 === true
        @test txt2 == txt
    end
    # unquoted: the characters as they are, `n` of them from `from`
    cs = collect("abcdefgh")
    rc, txt = _mg_out(o -> LK.write_wchars(cs, 1, 8, 0, o))
    @test rc === true
    @test txt == "abcdefgh"
    rc, txt = _mg_out(o -> LK.write_wchars(cs, 3, 4, 0, o))
    @test txt == "cdef"
    rc, txt = _mg_out(o -> LK.write_chars(cs, 6, 3, 0, o))
    @test txt == "fgh"
    rc, txt = _mg_out(o -> LK.write_wchars(cs, 4, 0, 0, o))
    @test rc === true
    @test txt == ""
    # a quote character inside is escaped only when quoted
    rc, txt = _mg_out(o -> LK.write_wchars(collect("it's"), 1, 4, 0, o))
    @test txt == "it's"
end

@testset "writeBlob: <# and the payload in hexadecimal, > (a blob type with no write)" begin
    atoms = _MG_GD.atoms
    ty = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "miscgap1")
    a, isnew = LK.lookupBlob(atoms, UInt8[0x01, 0xab, 0x7f, 0x00, 0xff], 5, ty)
    @test isnew
    rc, txt = _mg_out(o -> LK.writeBlob(a, o))
    @test rc === true
    @test txt == "<#01ab7f00ff>"
    # the length is the atom's, not the payload vector's
    b, _ = LK.lookupBlob(atoms, UInt8[0x10, 0x20, 0x30], 2, ty)
    rc, txt = _mg_out(o -> LK.writeBlob(b, o))
    @test txt == "<#1020>"
    c, _ = LK.lookupBlob(atoms, UInt8[], 0, ty)
    rc, txt = _mg_out(o -> LK.writeBlob(c, o))
    @test rc === true
    @test txt == "<#>"
    # every nibble value has its digit
    d, _ = LK.lookupBlob(
        atoms, UInt8[0x01, 0x23, 0x45, 0x67, 0x89, 0xab, 0xcd, 0xef], 8, ty
    )
    rc, txt = _mg_out(o -> LK.writeBlob(d, o))
    @test txt == "<#0123456789abcdef>"
    # a PL_BLOB_NOCOPY blob prints its handle, not its bytes
    nty = LK.PL_blob_t(LK.PL_BLOB_UNIQUE | LK.PL_BLOB_NOCOPY, "miscgap1nocopy")
    n, _ = LK.lookupBlob(atoms, UInt8[0x01, 0x02], 2, nty)
    rc, txt = _mg_out(o -> LK.writeBlob(n, o))
    @test rc === true
    @test txt == "<#0x" * string(n; base=16) * ">"
end
