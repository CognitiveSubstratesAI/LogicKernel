# ORIGINAL: white-box rows of the pl-rec.c functions that changed between swipl 10.1.20 and 10.1.21; no swipl-devel counterpart.
using Test, LogicKernel
const LK = LogicKernel

# test/db/test_sync10121_rec.jl — pl-rec.c of 10.1.21 (tag V10.1.21): external records from an untrusted source.
#   `check_external` and its readers, `recorded_external`, `PL_recorded_external_len`, `read_record_body`, the errors of `fast_read/2`,
#   `resortDict` (pl-dict.c) on the dicts of a decoded record.
# Expected values: the VALID records are swipl's bytes (`fast_term_serialized/2` of 10.1.20: the form of the record did not change). The
# verdict on each whole record below was asked of swipl 11.1.0 (`fast_read/2` of the same bytes, 2026-12-24); `fast_read/2` reads no prefix and
# no extension of a record, so those rows, and the limit of eight bytes for an integer, are read from the C of 10.1.21.
# Mutation-tested by tools/mutants/SYNC10121C.py. NOTHING was run when this was written.

# TERM TYPES PER CHUNK: ALL — src/pl-rec.jl, src/pl-dict.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SR_CTX = LK.foreign_context{_SR}(LK.FRG_FIRST_CALL, UInt(0), nothing)
function _sr_engine()
    ld = LK.PL_local_data{_SR}(LK.PL_global_data{_SR}())
    LK.PL_open_foreign_frame(ld)
    return ld
end
_sr_ok(rec) = LK.check_external(rec, length(rec))
_u(xs...) = UInt8[x for y in xs for x in y]

# swipl's bytes
const _SR_F15 = _u(114, 14, 5, 13, 1, 11, 1, 102, 14, 0, 0, 0, 0, 0, 0, 248, 63)                           # f(1.5)
const _SR_CYC = _u(114, 12, 6, 13, 2, 11, 1, 102, 6, 3, 66, 97, 98, 17, 0)                                 # X = f("ab", X)
const _SR_CYC2 =                                                                                           # Y = g(1.5, Y, f(Z, Z))
_u(
    98,
    25,
    10,
    1,
    13,
    3,
    11,
    1,
    103,
    14,
    0,
    0,
    0,
    0,
    0,
    0,
    248,
    63,
    17,
    0,
    13,
    2,
    11,
    1,
    102,
    1,
    0,
    1,
    0
)
const _SR_BIG = _u(114, 19, 7, 13, 1, 11, 1, 102, 18, 0, 0, 0, 9, 1, 0, 0, 0, 0, 0, 0, 0, 1)               # f(2^64+1)
const _SR_RAT = _u(114, 16, 8, 13, 1, 11, 1, 102, 19, 0, 0, 0, 1, 0, 0, 0, 1, 1, 3)                        # f(1r3)
const _SR_WSTR = _u(
    114, 19, 6, 13, 1, 11, 1, 102, 6, 12, 87, 0, 0, 0, 172, 32, 0, 0, 120, 0, 0, 0
)        # f("€x")

"`rec` with the byte at `i` replaced."
function _sr_set(rec, i, b)
    r = copy(rec)
    r[i] = b
    return r
end

"The name of the syntax error of the pending exception, which is cleared; \"\" when there is none."
function _sr_syntax(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return ""
    f = LK.child(lk_answer(ld, ex), 2)
    LK.PL_clear_exception(ld)
    LK.kind(f) === LK.SYM && return "<symbol>"
    LK.sym_text(LK.child(f, 1)) == "syntax_error" || return "<other>"
    return LK.sym_text(LK.child(f, 2))
end

"`fast_read/2` of `bytes`: the result and the syntax error."
function _sr_read(bytes)
    ld = _sr_engine()
    s = LK.Sopenmem(
        Ref{Union{Nothing, Vector{UInt8}}}(copy(bytes)), Ref(length(bytes)), "rb"       # Ssetenc() fails on a memory stream
    )
    a = LK.PL_new_term_refs(ld, 2)
    LK.PL_unify_stream(ld, a, s)
    rc = LK.pl_fast_read2_va(ld, a, 2, _SR_CTX)
    msg = _sr_syntax(ld)
    LK.Sclose(s)
    return rc == LK.FTRUE, msg
end

@testset "check_external: swipl's own records are valid, any prefix or extension is not" begin
    for rec in (_SR_F15, _SR_CYC, _SR_CYC2, _SR_BIG, _SR_RAT, _SR_WSTR)
        @test _sr_ok(rec)
        @test !any(n -> LK.check_external(rec, n), 0:(length(rec) - 1))
        @test !_sr_ok(vcat(rec, 0x09))
    end
end

@testset "check_external: the header" begin
    @test !_sr_ok(_sr_set(_SR_F15, 3, 4))                   # a global stack size too small
    @test !_sr_ok(_sr_set(_SR_F15, 3, 6))                   # too large
    @test !_sr_ok(_sr_set(_SR_F15, 2, 13))                  # the code size
    @test !_sr_ok(_u(98, 2, 0, 0, 1, 0))                    # variables, but none counted
    @test _sr_ok(_u(98, 2, 0, 1, 1, 0))
    @test !_sr_ok(_u(98, 2, 0, 2, 1, 0))                    # a variable needs two bytes
    @test !_sr_ok(_u(82, 3, 3, 8, 9, 9))                    # version 2 is not the current one
    @test !_sr_ok(_u(118, 0))                               # an integer of no bytes
    @test !_sr_ok(_u(118, 9, 1, 2, 3, 4, 5, 6, 7, 8, 9))    # of more than eight
    @test !_sr_ok(_u(122, 99))                              # an atom record of no atom opcode
    @test _sr_ok(_u(122, 10))
end

@testset "check_external: the opcodes" begin
    f(code...) = _u(114, length(code) + 5, 2, 13, 1, 11, 1, 102, code)
    @test _sr_ok(f(9))
    @test _sr_ok(f(4, 1, 7))
    @test !_sr_ok(f(2, 0, 0, 0, 0, 0, 0, 0, 0))             # PL_TYPE_ATOM: a word of this process
    @test !_sr_ok(f(7, 0, 0, 0, 0, 0, 0, 0, 0))             # PL_TYPE_COMPOUND: as well
    @test !_sr_ok(f(1, 0))                                  # a variable in a ground record
    @test !_sr_ok(_u(98, 7, 2, 1, 13, 1, 11, 1, 102, 1, 1)) # a variable number not below the count
    @test _sr_ok(_u(98, 7, 2, 1, 13, 1, 11, 1, 102, 1, 0))
    @test !_sr_ok(f(4, 8, 127, 255, 255, 255, 255, 255, 255, 255))      # not a tagged integer
    @test !_sr_ok(_u(114, 15, 5, 13, 1, 11, 1, 102, 3, 8, 16, 0, 0, 0, 0, 0, 0, 0))   # PL_TYPE_INTEGER, as with O_BIGNUM
    @test !_sr_ok(_u(114, 4, 4, 13, 3, 9, 9))               # a compound with more arguments than bytes left
    @test !_sr_ok(_u(114, 4, 2, 13, 1, 4, 9))               # a functor name that is no atom
end

@testset "check_external: a cycle refers to a compound already met" begin
    @test !_sr_ok(_sr_set(_SR_CYC, length(_SR_CYC), 1))
    @test !_sr_ok(_sr_set(_SR_CYC, length(_SR_CYC), 6))
    # g(1.5, Y, f(Z, Z)): the second compound is at 7 (4 cells and the float's 3); a cycle to it before it is met is refused
    @test !_sr_ok(_sr_set(_SR_CYC2, 20, 7))
end

@testset "check_external: texts" begin
    @test _sr_ok(_u(122, 12, 4, 255, 255, 16, 0))           # U+10FFFF
    @test !_sr_ok(_u(122, 12, 4, 0, 0, 17, 0))              # above it
    @test !_sr_ok(_u(122, 12, 3, 97, 0, 0))                 # no whole wide character
    s(n, bytes...) =
        _u(114, length(bytes) + 7, n, 13, 1, 11, 1, 102, 6, length(bytes), bytes)
    @test _sr_ok(s(5, 66))
    @test !_sr_ok(s(5, 67))                                 # neither 'B' nor 'W'
    @test !_sr_ok(s(5))                                     # no marker
    @test !_sr_ok(s(5, 87, 0, 0))                           # a wide string of no whole character
    @test !_sr_ok(s(6, 87, 0, 0, 0, 0, 0, 17, 0))           # a character above U+10FFFF
end

@testset "recorded_external: a cycle after an indirect, the offsets are upstream's" begin
    ld = _sr_engine()
    for rec in (_SR_CYC, _SR_CYC2, _SR_BIG, _SR_RAT, _SR_WSTR)
        t = LK.PL_new_term_ref(ld)
        top = ld.gTop
        @test LK.PL_recorded_external_len(ld, rec, length(rec), t)
        @test ld.gTop - top == rec[3]                       # the cells the header names
        @test LK.PL_record_external(ld, t) == rec
    end
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_recorded_external(ld, _SR_CYC, t)
    a = LK.PL_new_term_ref(ld)
    @test LK._PL_get_arg(ld, 2, t, a)
    @test LK._deref_loc(ld, -(t + 1))[2] == LK._deref_loc(ld, -(a + 1))[2]       # the second argument is the term itself
end

@testset "PL_recorded_external_len: false and no exception for bad data" begin
    ld = _sr_engine()
    t = LK.PL_new_term_ref(ld)
    @test !LK.PL_recorded_external_len(ld, _SR_F15, 0, t)
    @test !LK.PL_recorded_external_len(ld, _SR_F15, length(_SR_F15) - 1, t)
    @test !LK.PL_recorded_external_len(ld, _sr_set(_SR_F15, 3, 200), length(_SR_F15), t)
    @test LK.PL_exception(ld, 0) == 0
    @test LK.PL_recorded_external_len(ld, _SR_F15, length(_SR_F15), t)
end

@testset "fast_read/2: one error per kind of damage" begin
    @test _sr_read(_SR_F15) == (true, "")
    @test _sr_read(_sr_set(_SR_F15, 3, 4)) == (false, "illegal_fastrw_record")
    @test _sr_read(_u(118, 0)) == (false, "illegal_fastrw_record")
    @test _sr_read(_u(114, 128)) == (false, "fastrw_size")  # the end inside a size: no `fastrw_term` after it
    @test _sr_read(_u(122, 11, 128)) == (false, "fastrw_size")
    @test _sr_read(_u(114, 129, 128, 128, 0, 3, 9)) == (false, "fastrw_term")     # 2 MB promised, one byte there
    @test _sr_read(_u(122, 11, 129, 255, 255, 255, 255, 255, 255, 255, 127, 97)) ==
        (false, "fastrw_atom")
end

@testset "read_record_body: a body of more than one chunk" begin
    for n in (400, 512, 65536, 65537, 200_000)
        size = if n < 16384
            _u(128 | (n >> 7), n & 127)
        else
            _u(128 | (n >> 14), 128 | ((n >> 7) & 127), n & 127)
        end
        bytes = _u(122, 11, size, fill(97, n))
        @test _sr_read(bytes) == (true, "")
        @test _sr_read(bytes[1:(end - 1)]) == (false, "fastrw_atom")
    end
end

@testset "recorded_external: the dicts of the record are in order after it" begin
    # _{k1: 1, k2: 2} with the pairs in both orders: the order of the key words is this process's, so one of the two needs the re-sort
    d(k, l) = _u(114, 18, 6, 13, 5, 10, 9, 4, 1, 1, 11, 2, 107, k, 4, 1, 2, 11, 2, 107, l)
    ld = _sr_engine()
    for rec in (d(0x31, 0x32), d(0x32, 0x31))
        t = LK.PL_new_term_ref(ld)
        gbase = ld.gTop + 1
        @test LK.PL_recorded_external_len(ld, rec, length(rec), t)
        @test LK.dict_ordered(ld, gbase + 2, 2, Val(true))[1] == LK.PL_DICT_TRUE
    end
end
