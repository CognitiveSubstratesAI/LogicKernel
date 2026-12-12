# ORIGINAL: white-box rows of the class-B functions of pl-qlf.c that QLFB ported on the QLF2A base: savedXR, savedXRConstant, savedXRPointer,
# saveXRBlobType, sourceMark, writeSourceMarks, writeWicTrailer, qlfSaveFileName, freeXRSymbol and the XR_* codes, with XRNullPointer. No
# swipl-devel counterpart for a static C function of pl-qlf.c (swipl cannot be asked for one), so a row calls the Julia function; the expected
# bytes are computed from the C text at the pin 18168e62 (src/pl-qlf.c), a comment per row naming the line's logic, never from this kernel's output.
# test/core_lang/test_qlfb.jl — the varints, from pl-qlf.c:2355-2367 and the C text of qlfPutUInt32: qlfPutUInt32(1) is the byte 0x81 (the value in
# 7-bit groups, 0x80 on the LAST byte); a string's length goes through qlfPutInt64, the zig-zag of the length (7 -> 14 = 0x8e, 5 -> 10 = 0x8a).
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-qlf.jl: the rows that hold atoms (qlfSaveFileName, the source of a state) use the term type under test
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "rules_common.jl"))        # `_R`, `_rs`, `_rf`, `_rnil`, `_RDB_unbooted`, `_radd!`

"The atom `name` of the term type `T`."
_qb_atom(::Type{T}, name::String) where {T} = lk_sym(T, Symbol(name))

"A fresh unbooted database and its engine, of the term type `T`."
function _qb_db(::Type{T}) where {T}
    gd = LK.setupProlog(T)
    return gd, LK.PL_local_data{T}(gd)
end

"What `f(w)` answers and the bytes it wrote to a memory stream (`setup(w)` runs first, on the open stream)."
function _qb_written(f; setup=w -> nothing)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    setup(w)
    r = f(w)
    LK.Sclose(w)
    return (r, sizep[] == 0 ? UInt8[] : bufp[][1:sizep[]])
end

"A state of the term type `_R` writing to `w`, with the writer's XR administration started."
function _qb_state(w)
    st = LK.wic_state{_R}()
    st.wicFd = w
    LK.initXR(st)
    return st
end

@testset "XR_* (pl-qlf.c:198-212): the codes of the entries, 0 to 14" begin
    codes = (
        LK.XR_REF, LK.XR_NIL, LK.XR_CONS, LK.XR_ATOM, LK.XR_FUNCTOR, LK.XR_PRED, LK.XR_INT, LK.XR_FLOAT,
        LK.XR_STRING, LK.XR_FILE, LK.XR_MODULE, LK.XR_BLOB, LK.XR_BLOB_TYPE, LK.XR_STRING_UTF8, LK.XR_NULL
    )
    @test collect(codes) == collect(0:14)                       # #define XR_REF 0 ... XR_NULL 14, in this order
end

@testset "freeXRSymbol (pl-qlf.c:2408): releases an atom's registration, nothing here" begin
    @test LK.freeXRSymbol(UInt64(0x1235), UInt64(1)) === nothing    # w&1 and an atom: PL_unregister_atom, a no-op without atom GC
    @test LK.freeXRSymbol(UInt64(0x1234), UInt64(1)) === nothing    # not a constant (w&1 == 0): nothing
end

@testset "savedXR (pl-qlf.c:2459): first time false and an id, next time a reference XR_REF + the id" begin
    gd, ld = _qb_db(_R)
    r, bytes = _qb_written() do w
        st = _qb_state(w)
        first_a = LK.savedXR(ld, st, UInt64(0x1000))        # unknown: id = ++savedXRTableId = 1, added, false
        ids1 = st.savedXRTableId
        first_b = LK.savedXR(ld, st, UInt64(0x2000))        # unknown: id 2
        again_a = LK.savedXR(ld, st, UInt64(0x1000))        # known (id 1): Sputc(XR_REF), qlfPutUInt32(1), true
        again_b = LK.savedXR(ld, st, UInt64(0x2000))        # known (id 2)
        (first_a, ids1, first_b, st.savedXRTableId, again_a, again_b,
            LK.lookupHTable(st.savedXRTable, UInt64(0x2000)))
    end
    @test r == (false, 1, false, 2, true, true, UInt64(2))
    # XR_REF = 0, then qlfPutUInt32(1) = 0x81 (one 7-bit group, 0x80 on the last byte), XR_REF, qlfPutUInt32(2) = 0x82
    @test bytes == UInt8[0x00, 0x81, 0x00, 0x82]
end

@testset "savedXRConstant (pl-qlf.c:2480): a constant word (w & 3 != 0), else the assertion" begin
    gd, ld = _qb_db(_R)
    r, bytes = _qb_written() do w
        st = _qb_state(w)
        (LK.savedXRConstant(ld, st, UInt64(0x1235)), LK.savedXRConstant(ld, st, UInt64(0x1235)))
    end
    @test r == (false, true)
    @test bytes == UInt8[0x00, 0x81]                           # second call: XR_REF, id 1
    # w & 3 == 0 would conflict with a pointer: assert((w&0x3))
    _qb_written() do w
        st = _qb_state(w)
        @test_throws ErrorException LK.savedXRConstant(ld, st, UInt64(0x1234))
    end
end

@testset "savedXRPointer (pl-qlf.c:2513): an object by identity, NULL as XRNullPointer" begin
    gd, ld = _qb_db(_R)
    p, q = Ref(1), Ref(1)                                       # equal contents, two objects: two pointers
    r, bytes = _qb_written() do w
        st = _qb_state(w)
        a1 = LK.savedXRPointer(ld, st, p)                       # id 1, false
        b1 = LK.savedXRPointer(ld, st, q)                       # id 2, false: another pointer
        a2 = LK.savedXRPointer(ld, st, p)                       # XR_REF 1
        n1 = LK.savedXRPointer(ld, st, nothing)                 # savedXR(&XRNullPointer): id 3, false
        n2 = LK.savedXRPointer(ld, st, nothing)                 # XR_REF 3
        n3 = LK.savedXRPointer(ld, st, LK.XRNullPointer)        # the same key: XR_REF 3
        (a1, b1, a2, n1, n2, n3)
    end
    @test r == (false, false, true, false, true, true)
    @test bytes == UInt8[0x00, 0x81, 0x00, 0x83, 0x00, 0x83]
    @test LK._xr_pointer_key(p) & 0x3 == 0                     # a pointer's key never conflicts with a constant (w & 3 != 0)
    @test LK._xr_pointer_key(p) != LK._xr_pointer_key(q)
end

@testset "saveXRBlobType (pl-qlf.c:2578): the first time XR_BLOB_TYPE and the name, then a reference" begin
    gd, ld = _qb_db(_R)
    bt = LK.PL_blob_t(UInt32(0), "qb_blob")
    r, bytes = _qb_written() do w
        st = _qb_state(w)
        (LK.saveXRBlobType(ld, st, bt), LK.saveXRBlobType(ld, st, bt))
    end
    @test r == (nothing, nothing)
    # XR_BLOB_TYPE = 12 = 0x0c, qlfPutString("qb_blob", STR_NOLEN): qlfPutInt64(7) = zig-zag 14 = 0x8e (last byte, 0x80), the 7 bytes;
    # then the second call: XR_REF, qlfPutUInt32(1) = 0x81
    @test bytes == vcat(UInt8[0x0c, 0x8e], codeunits("qb_blob"), UInt8[0x00, 0x81])
end

@testset "sourceMark / writeSourceMarks (pl-qlf.c:3285, 3303): the stream position of each source, then 4-byte marks and their count" begin
    # no marks kept (has_source_marks false): nothing recorded
    r, _ = _qb_written() do w
        st = _qb_state(w)
        LK.Sputc(Int('a'), w)
        LK.sourceMark(st)
        (st.source_mark_head, st.source_mark_tail)
    end
    @test r == (nothing, nothing)
    # initSourceMarks: marks are kept; three bytes, a mark; two more, a mark
    r, bytes = _qb_written() do w
        st = _qb_state(w)
        LK.initSourceMarks(st)
        for _ in 1:3
            LK.Sputc(Int('a'), w)
        end
        LK.sourceMark(st)
        for _ in 1:2
            LK.Sputc(Int('b'), w)
        end
        LK.sourceMark(st)
        h, t = st.source_mark_head, st.source_mark_tail
        shape = (h.file_index, h.next === t, t.file_index, t.next)
        LK.writeSourceMarks(st)
        (shape, st.source_mark_head, st.source_mark_tail)
    end
    @test r == ((3, true, 5, nothing), nothing, nothing)
    # the five stream bytes, then qlfPut4BytesInt(3), qlfPut4BytesInt(5) (big endian), the count qlfPut4BytesInt(2)
    @test bytes == vcat(codeunits("aaabb"), UInt8[0, 0, 0, 3, 0, 0, 0, 5, 0, 0, 0, 2])
    # no marks: just the count 0
    _, bytes = _qb_written() do w
        st = _qb_state(w)
        LK.initSourceMarks(st)
        LK.writeSourceMarks(st)
    end
    @test bytes == UInt8[0, 0, 0, 0]
end

@testset "writeWicTrailer (pl-qlf.c:3199): 'X' for the predicate, 'X', 'T'; the stream and the file name forgotten" begin
    gd, ld = _qb_db(_R)
    def = LK.lookupProcedure(_qb_atom(_R, "qb_tr"), 0, LK.MODULE_user(gd)).definition
    r, bytes = _qb_written() do w
        st = _qb_state(w)
        st.wicFile = "qb.qlf"
        st.currentPred = def
        rc = LK.writeWicTrailer(st)
        (rc, st.wicFd, st.wicFile, st.savedXRTable, st.currentPred)
    end
    @test r == (true, nothing, nothing, nothing, nothing)
    @test bytes == Vector{UInt8}("XXT")                          # closePredicateWic: X; Sputc('X'); Sputc('T')
    # no current predicate: the first X is not written
    r, bytes = _qb_written() do w
        st = _qb_state(w)
        LK.writeWicTrailer(st)
    end
    @test r === true && bytes == Vector{UInt8}("XT")
end

@testset "qlfSaveFileName (pl-qlf.c:3980): the name as a length-prefixed UTF-8 string" begin
    gd, ld = _qb_db(_R)
    # "ab.pl": qlfPutInt64(5) = zig-zag 10 = 0x8a, then the five bytes
    r, bytes = _qb_written() do w
        st = _qb_state(w)
        LK.qlfSaveFileName(st, _qb_atom(_R, "ab.pl"))
    end
    @test r === true && bytes == vcat(UInt8[0x8a], codeunits("ab.pl"))
    # "é.pl" is 4 characters and 5 bytes in UTF-8: PL_mb_text leaves text.length = 5 (pl-text.c:1169): qlfPutInt64(5) and the five bytes
    _, bytes = _qb_written() do w
        st = _qb_state(w)
        LK.qlfSaveFileName(st, _qb_atom(_R, "é.pl"))
    end
    @test bytes == vcat(UInt8[0x8a], codeunits("é.pl"))
    @test length(bytes) == 6
end

# ---- QLFB, the read side (pl-qlf.c:446-523, 596-692, 4924-4946) ---------------------------------------------------------------------------
# The expected values are computed from the C text at the pin 18168e62: a varint is 7 bits a byte, the LOW group first, 0x80 on the LAST
# byte; qlfGetInt64 undoes the zig-zag `(n >> 1) ^ -(n & 1)`; `Qgetc` answers -1 at the end, which has the 0x80 bit and the low bits 0x7f.

"A read stream over `bytes` (a memory stream)."
_qb_in(bytes::Vector{UInt8}) = LK.Sopen_string(copy(bytes), length(bytes), "r")

"What `f(s)` answers on a read stream over `bytes`; the stream is closed."
function _qb_read(f, bytes::Vector{UInt8})
    s = _qb_in(bytes)
    r = f(s)
    LK.Sclose(s)
    return r
end

@testset "qlfGetInt64 / qlfGetInt32 (pl-qlf.c:602-637): zig-zag varints" begin
    rd(b) = _qb_read(LK.qlfGetInt64, b)
    @test rd(UInt8[0x80]) == 0              # the 0x80 bit set at once: zigzag_decode(0)
    @test rd(UInt8[0x8a]) == 5              # zigzag_decode(10) = 5
    @test rd(UInt8[0x89]) == -5             # zigzag_decode(9) = (9 >> 1) ^ -1 = 4 ^ ~0 = -5
    @test rd(UInt8[0x81]) == -1
    @test rd(UInt8[0x00, 0x81]) == 64       # 0 | (1 << 7) = 128, zigzag_decode(128) = 64
    @test rd(UInt8[0x7f, 0x7f, 0x81]) == -16384   # 127 | 127 << 7 | 1 << 14 = 32767, zigzag_decode(32767) = 16383 ^ -1
    @test rd(UInt8[]) == -64                # EOF: c = -1, c & 0x7f = 127 = zigzag(-64)
    @test rd(UInt8[0x8a, 0x8a]) == 5        # one value is read, the rest of the stream is left
    # a round trip with the writer of the same file, over the edges of the groups and of Int64
    for v in Int64[0, 1, -1, 63, -64, 64, -65, 8191, -8192, 1 << 31, -(1 << 31), typemax(Int64), typemin(Int64)]
        _, bytes = _qb_written(w -> LK.qlfPutInt64(v, w))
        @test rd(bytes) == v
    end
    # qlfGetInt32 is the low 32 bits of the same number, as a C int
    rd32(b) = _qb_read(LK.qlfGetInt32, b)
    @test rd32(UInt8[0x8a]) === Int32(5)
    @test rd32(UInt8[0x81]) === Int32(-1)
    _, big = _qb_written(w -> LK.qlfPutInt64((Int64(1) << 32) + 5, w))
    @test rd32(big) === Int32(5)            # (int)(2^32 + 5)
    _, big2 = _qb_written(w -> LK.qlfPutInt64(Int64(typemax(Int32)) + 1, w))
    @test rd32(big2) === typemin(Int32)     # 2^31 wraps to INT_MIN
end

@testset "qlfGetUInt32 (pl-qlf.c:639-666): unsigned varints" begin
    rd(b) = _qb_read(LK.qlfGetUInt32, b)
    @test rd(UInt8[0x81]) === UInt32(1)
    @test rd(UInt8[0x80]) === UInt32(0)
    @test rd(UInt8[0x00, 0x81]) === UInt32(128)         # 0 | (1 << 7)
    @test rd(UInt8[0x7f, 0x7f, 0x7f, 0x7f, 0x8f]) === typemax(UInt32)    # 4 groups of 7 bits and the top 4 bits
    @test rd(UInt8[]) === UInt32(0x7f)                   # EOF reads as the unsigned -1: 0x80 set, value 0x7f
    for v in UInt32[0, 1, 127, 128, 16383, 16384, 0x7fffffff, 0x80000000, typemax(UInt32)]
        _, bytes = _qb_written(w -> LK.qlfPutUInt32(v, w))
        @test rd(bytes) === v
    end
    @test _qb_read(LK.PL_qlf_get_uint32, UInt8[0x81]) === (true, UInt32(1))
    r, bytes = _qb_written(w -> LK.PL_qlf_put_uint32(UInt32(1), w))
    @test r === true && bytes == UInt8[0x81]
end

@testset "PL_qlf_get_int64 / PL_qlf_get_int32 (pl-qlf.c:4924-4934): (ok, value)" begin
    @test _qb_read(LK.PL_qlf_get_int64, UInt8[0x8a]) === (true, Int64(5))
    @test _qb_read(LK.PL_qlf_get_int64, UInt8[0x81]) === (true, Int64(-1))
    @test _qb_read(LK.PL_qlf_get_int32, UInt8[0x8a]) === (true, Int32(5))
    @test _qb_read(LK.PL_qlf_get_int32, UInt8[0x00, 0x81]) === (true, Int32(64))
    # the write side's answer for the same value reads back
    _, bytes = _qb_written(w -> LK.PL_qlf_put_int64(Int64(-300), w))
    @test _qb_read(LK.PL_qlf_get_int64, bytes) === (true, Int64(-300))
    _, bytes = _qb_written(w -> LK.PL_qlf_put_int32(Int32(-300), w))
    @test _qb_read(LK.PL_qlf_get_int32, bytes) === (true, Int32(-300))
end

@testset "qlfGetDouble / PL_qlf_get_double (pl-qlf.c:675-692, 4942): eight bytes, the least significant first" begin
    # 1.0 is 0x3ff0000000000000: the bytes come least significant first
    one = UInt8[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0x3f]
    @test _qb_read(LK.qlfGetDouble, one) === 1.0
    @test _qb_read(LK.PL_qlf_get_double, one) === (true, 1.0)
    # -2.5 is 0xc004000000000000
    @test _qb_read(LK.qlfGetDouble, UInt8[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0xc0]) === -2.5
    for f in (0.0, -0.0, 1.5e300, 5.0e-324, Inf, -Inf)
        _, bytes = _qb_written(w -> LK.qlfPutDouble(f, w))
        @test length(bytes) == 8
        @test _qb_read(LK.qlfGetDouble, bytes) === f
    end
    @test isnan(_qb_read(LK.qlfGetDouble, UInt8[0, 0, 0, 0, 0, 0, 0xf8, 0x7f]))
    # an end of file inside the eight bytes is fatalError("Unexpected end-of-file in QLT file")
    @test_throws ErrorException _qb_read(LK.qlfGetDouble, one[1:7])
    @test_throws ErrorException _qb_read(LK.qlfGetDouble, UInt8[])
end

@testset "qlfGetString (pl-qlf.c:446-488): the length, then the bytes; NULL above the bound of the form" begin
    gd, ld = _qb_db(_R)
    gs(b, wl) = _qb_read(s -> LK.qlfGetString(ld, s, wl), b)
    @test gs(UInt8[0x86, 0x61, 0x62, 0x63], false) == codeunits("abc")     # qlfPutInt64(3) = 0x86
    @test gs(UInt8[0x80], false) == UInt8[]                                 # a length of 0: an empty string
    @test gs(UInt8[0x86, 0x61, 0x62, 0x63], true) == codeunits("abc")      # the same bytes for a saved term's string
    # a file name is at most PATH_MAX bytes (`!length && len > PATH_MAX`): PATH_MAX is read, PATH_MAX + 1 is NULL
    _, over = _qb_written(w -> LK.qlfPutInt64(Int64(LK.PATH_MAX) + 1, w))
    @test gs(over, false) === nothing
    _, atmax = _qb_written() do w
        LK.qlfPutInt64(Int64(LK.PATH_MAX), w)
        for _ in 1:LK.PATH_MAX
            LK.Sputc(Int('x'), w)
        end
    end
    @test length(gs(atmax, false)) == LK.PATH_MAX
    # the bound of a saved term's string is globalStackLimit() (`length && len > globalStackLimit()`), here in bytes
    lim = Int64(ld.stacks_limit) * 8
    _, toobig = _qb_written(w -> LK.qlfPutInt64(lim + 1, w))
    @test gs(toobig, true) === nothing
    # a length that is negative as an integer is huge as a size_t: NULL in both forms
    _, neg = _qb_written(w -> LK.qlfPutInt64(Int64(-1), w))
    @test gs(neg, false) === nothing && gs(neg, true) === nothing
    # an end of file inside the string is fatalError("Unexpected EOF on QLF file at offset %d")
    @test_throws ErrorException gs(UInt8[0x86, 0x61], false)
end

@testset "qlfGetStringW (pl-qlf.c:496-523): a count, then that many UTF-8 code points" begin
    # qlfPutInt64(3) = 0x86, then "a", U+20AC (e2 82 ac) and U+1F600 (f0 9f 98 80)
    bytes = UInt8[0x86, 0x61, 0xe2, 0x82, 0xac, 0xf0, 0x9f, 0x98, 0x80]
    @test _qb_read(LK.qlfGetStringW, bytes) == UInt32[0x61, 0x20ac, 0x1f600]
    @test _qb_read(LK.qlfGetStringW, UInt8[0x80]) == UInt32[]
    # the stream's encoding is kept (`fd->encoding = oenc`)
    s = _qb_in(bytes)
    enc = s.encoding
    LK.qlfGetStringW(s)
    @test s.encoding == enc
    LK.Sclose(s)
    # the writer's bytes read back
    _, wb = _qb_written(w -> LK.qlfPutStringW(UInt32[0x61, 0x20ac, 0x1f600], UInt(3), w))
    @test wb == bytes
    @test _qb_read(LK.qlfGetStringW, wb) == UInt32[0x61, 0x20ac, 0x1f600]
    # a count above the code points left: fatalError("Unexpected EOF in UCS atom")
    @test_throws ErrorException _qb_read(LK.qlfGetStringW, UInt8[0x88, 0x61])
end

@testset "PL_put_uint64 (pl-fli.c:3244): an integer, a big integer above typemax(Int64)" begin
    gd, ld = _qb_db(_R)
    t = LK.PL_new_term_ref(ld)
    # the values of (int64_t)i >= 0: the word of the integer itself
    for i in (UInt64(0), UInt64(1), UInt64(1) << 40, UInt64(typemax(Int64)))
        @test LK.PL_put_uint64(ld, t, i)
        @test LK.PL_is_integer(ld, t)
        @test LK.PL_get_int64(ld, t) == Int(i)
    end
    # above typemax(Int64): a big integer, out of PL_get_int64's range, equal to its unsigned value (put_uint64: the mpz of the value)
    for i in (UInt64(typemax(Int64)) + 1, typemax(UInt64))
        @test LK.PL_put_uint64(ld, t, i)               # a reference that held an integer before is overwritten
        @test LK.PL_is_integer(ld, t)
        @test LK.PL_get_int64(ld, t) === nothing
        @test LK.PL_unify_uint64(ld, t, i)             # equal by value
        @test !LK.PL_unify_uint64(ld, t, i - 1)        # another value
    end
    # a small value after a big one: the reference holds the small integer again
    @test LK.PL_put_uint64(ld, t, UInt64(7))
    @test LK.PL_get_int64(ld, t) == 7
end

# ---- QLFB, `$qlf_sources` and the path translation (pl-qlf.c:1782-1853, 1927-1933, 3360-3395, 3532-3631, 3686-3695, 3818-3912) ------------
# A state file is built from QLF2A's writers: the header bytes (magic, NUL, version 72, the signature of the pinned swipl: the same 29
# bytes test/files/test_qlf_swipl.jl reads), the path the file was saved as (pushPathTranslation's qlfGetString), the source entries (a
# letter, the file name, the hash as qlfPutInt64), then the index: the 4-byte offset of every entry and their count last.

const _QB_MAGIC = vcat(codeunits("SWI-Prolog .qlf file\n\0"), UInt8[0x10, 0x81, 0x18, 0x44, 0x70, 0x5e, 0x9c])

"The bytes of a state file saved as `savedas`, with source entries `(letter, name, hash)`."
function _qb_qlf(savedas::String, entries; version72::Bool=true)
    _, bytes = _qb_written() do w
        for b in _QB_MAGIC
            LK.Sputc(Int(b), w)
        end
        LK.qlfPutString(savedas, LK.STR_NOLEN, w)
        offs = Int32[]
        for (c, name, hash) in entries
            push!(offs, Int32(LK.Stell(w)))
            LK.Sputc(Int(c), w)
            LK.qlfPutString(name, LK.STR_NOLEN, w)
            version72 && LK.qlfPutInt64(reinterpret(Int64, hash), w)
        end
        for o in offs
            LK.qlfPut4BytesInt(o, w)
        end
        LK.qlfPut4BytesInt(Int32(length(offs)), w)
    end
    return bytes
end

const _QB_DIR = mktempdir()
atexit(() -> rm(_QB_DIR; recursive=true, force=true))
const _QB_COUNT = Ref(0)

"A `wic_state` of `_R` reading a FILE with the contents `bytes` (the index is read with a seek from the end), positioned after the header."
function _qb_reader(bytes::Vector{UInt8}; skip::Int=length(_QB_MAGIC), version::Int=72)
    st = LK.wic_state{_R}()
    path = joinpath(_QB_DIR, "r$(_QB_COUNT[] += 1).qlf")
    write(path, bytes)
    st.wicFd, _ = LK.Sopen_file(path, "rbr")
    st.saved_version = version
    for _ in 1:skip
        LK.Sgetc(st.wicFd)
    end
    return st
end

"The `(functor, file, hash ref)` of each element of the list `l`, and whether it ends in `[]`."
function _qb_list(ld, l::Int)
    out = Tuple{String, String, Int}[]
    h = LK.PL_new_term_ref(ld)
    a = LK.PL_new_term_ref(ld)
    b = LK.PL_new_term_ref(ld)
    t = LK.PL_copy_term_ref(ld, l)
    while LK.PL_get_list(ld, t, h, t)
        name, arity = LK.PL_get_name_arity(ld, h)
        arity == 2 || error("not a two-argument entry")
        LK._PL_get_arg(ld, 1, h, a)
        LK._PL_get_arg(ld, 2, h, b)
        hv = LK.PL_new_term_ref(ld)
        LK.PL_put_term(ld, hv, b)
        push!(out, (String(LK.sym_text(name)), String(LK.sym_text(LK.PL_get_atom(ld, a))), hv))
    end
    return out, LK.PL_get_nil(ld, t)
end

@testset "qlfLoadFileHash (pl-qlf.c:1927): the hash follows the name since version 72, else 0" begin
    bytes = vcat(_qb_written(w -> LK.qlfPutInt64(Int64(0x1234), w))[2], UInt8[0x55])
    st = LK.wic_state{_R}()
    st.wicFd = _qb_in(bytes)
    st.saved_version = 72
    @test LK.qlfLoadFileHash(st) === UInt64(0x1234)
    @test LK.Sgetc(st.wicFd) == 0x55                       # exactly one number was read
    st.wicFd = _qb_in(bytes)
    st.saved_version = 71
    @test LK.qlfLoadFileHash(st) === UInt64(0)             # a version before 72: nothing is read
    @test LK.Sgetc(st.wicFd) == bytes[1]
    st.wicFd = _qb_in(_qb_written(w -> LK.qlfPutInt64(Int64(-1), w))[2])
    st.saved_version = 72
    @test LK.qlfLoadFileHash(st) === typemax(UInt64)       # (uint64_t)qlfGetInt64: -1 is all ones
end

@testset "pushPathTranslation / qlfFixSourcePath / loadFileName / popPathTranslation (pl-qlf.c:3818, 1782, 1837, 3871)" begin
    gd, ld = _qb_db(_R)
    mktempdir() do d0
        d = realpath(d0)
        mkpath(joinpath(d, "new", "sub"))
        file = joinpath(d, "new", "sub", "x.qlf")
        # not moved: the saved path is the load name; a name is canonicalised and no translation is recorded
        st = _qb_reader(_qb_qlf(file, []); skip=length(_QB_MAGIC))
        @test LK.pushPathTranslation(ld, st, file, 0)
        ls = st.load_state
        @test ls !== nothing && !ls.has_moved && ls.translated === nothing && ls.previous === nothing
        a = LK.qlfFixSourcePath(ld, st, "/a/./b.pl")        # canonicalisePath removes the `.`
        @test String(LK.sym_text(a)) == "/a/b.pl"
        @test ls.translated !== nothing && String(LK.sym_text(ls.translated.from)) == "/a/./b.pl" &&
            String(LK.sym_text(ls.translated.to)) == "/a/b.pl"
        c = LK.qlfFixSourcePath(ld, st, "/a/c.pl")          # already canonical: nothing recorded
        @test String(LK.sym_text(c)) == "/a/c.pl"
        @test ls.translated.next === nothing                # still the one record
        nmsg = length(ld.messages)
        @test LK.popPathTranslation(ld, st) === nothing     # no move: no `$translated_source/2` call
        @test length(ld.messages) == nmsg
        @test st.load_state === nothing
        LK.Sclose(st.wicFd)
        # a second pop with no state is nothing
        @test LK.popPathTranslation(ld, st) === nothing
        # moved: saved as /old/sub/x.qlf, loaded from <d>/new/sub/x.qlf: the common tail `sub/` is kept out of both directories
        st = _qb_reader(_qb_qlf("/old/sub/x.qlf", []))
        @test LK.pushPathTranslation(ld, st, file, 0)
        ls = st.load_state
        @test ls.has_moved && ls.save_dir == "/old/" && ls.load_dir == joinpath(d, "new") * "/"
        moved = LK.qlfFixSourcePath(ld, st, "/old/sub/a.pl")
        @test String(LK.sym_text(moved)) == joinpath(d, "new", "sub", "a.pl")
        other = LK.qlfFixSourcePath(ld, st, "/elsewhere/b.pl")   # not under the saved directory: kept
        @test String(LK.sym_text(other)) == "/elsewhere/b.pl"
        @test String(LK.sym_text(ls.translated.from)) == "/old/sub/a.pl"
        @test String(LK.sym_text(ls.translated.to)) == joinpath(d, "new", "sub", "a.pl")
        @test ls.translated.next === nothing                # "/elsewhere/b.pl" was canonical: one record
        nmsg = length(ld.messages)
        # `$translated_source/2` is not defined in an unbooted database: the call fails and the failure is reported (one message)
        @test LK.popPathTranslation(ld, st) === nothing
        @test length(ld.messages) > nmsg
        @test st.load_state === nothing
        LK.Sclose(st.wicFd)
        # PATH_ISDIR: the load name is the directory itself
        st = _qb_reader(_qb_qlf("/old/sub", []))
        @test LK.pushPathTranslation(ld, st, joinpath(d, "new", "sub"), LK.PATH_ISDIR)
        @test st.load_state.has_moved && st.load_state.save_dir == "/old/"
        LK.Sclose(st.wicFd)
        # two nested pushes: previous is kept and popped back
        st = _qb_reader(_qb_qlf(file, []))
        @test LK.pushPathTranslation(ld, st, file, 0)
        inner = st.load_state
        st.wicFd = _qb_in(_qb_qlf(file, []))
        for _ in 1:length(_QB_MAGIC)
            LK.Sgetc(st.wicFd)
        end
        @test LK.pushPathTranslation(ld, st, file, 0)
        @test st.load_state.previous === inner
        LK.popPathTranslation(ld, st)
        @test st.load_state === inner
        LK.popPathTranslation(ld, st)
        @test st.load_state === nothing
        LK.Sclose(st.wicFd)
        # a too long saved path: the path is above PATH_MAX, so the stream string reader answers NULL: qlfError, false
        st = _qb_reader(_qb_qlf("/" * "x"^(LK.PATH_MAX + 1), []))
        @test !LK.pushPathTranslation(ld, st, file, 0)
        LK.Sclose(st.wicFd)
        # loadFileName: the string, then the translation
        st = _qb_reader(_qb_qlf(file, []))
        LK.pushPathTranslation(ld, st, file, 0)
        LK.Sclose(st.wicFd)
        st.wicFd = _qb_in(_qb_written(w -> LK.qlfPutString("/q/./r.pl", LK.STR_NOLEN, w))[2])
        @test String(LK.sym_text(LK.loadFileName(ld, st))) == "/q/r.pl"
        LK.Sclose(st.wicFd)
        st.wicFd = _qb_in(UInt8[0x8a])                      # length 5, then the end of the file
        @test_throws ErrorException LK.loadFileName(ld, st)
        LK.Sclose(st.wicFd)
        st.wicFd = _qb_in(_qb_written(w -> LK.qlfPutInt64(Int64(LK.PATH_MAX) + 1, w))[2])
        @test_throws ErrorException LK.loadFileName(ld, st)     # "Invalid QLF: illegal string"
        LK.Sclose(st.wicFd)
    end
end

@testset "qlfSourceInfo / qlfFilesInfo (pl-qlf.c:3360, 3587): source/2, include/2, dependency/2 of the index" begin
    gd, ld = _qb_db(_R)
    mktempdir() do d0
        d = realpath(d0)
        file = joinpath(d, "x.qlf")
        big = typemax(UInt64)
        entries = [('F', "/s/a.pl", UInt64(0x1234)), ('L', "/s/b.pl", UInt64(0)), ('D', "/s/c.pl", big)]
        bytes = _qb_qlf(file, entries)
        write(file, bytes)
        # qlfFilesInfo reads the index at the end of the file
        st = _qb_reader(bytes)
        LK.pushPathTranslation(ld, st, file, 0)
        l = LK.PL_new_term_ref(ld)
        @test LK.qlfFilesInfo(ld, st, l)
        got, isnil = _qb_list(ld, l)
        @test isnil
        @test [(f, n) for (f, n, _) in got] ==
            [("source", "/s/a.pl"), ("include", "/s/b.pl"), ("dependency", "/s/c.pl")]
        @test LK.PL_unify_uint64(ld, got[1][3], UInt64(0x1234))
        @test LK.PL_unify_uint64(ld, got[2][3], UInt64(0))
        @test LK.PL_unify_uint64(ld, got[3][3], big)
        @test !LK.PL_unify_uint64(ld, got[3][3], big - 1)
        LK.Sclose(st.wicFd)
        # no entries: the empty list
        st = _qb_reader(_qb_qlf(file, []))
        LK.pushPathTranslation(ld, st, file, 0)
        l = LK.PL_new_term_ref(ld)
        @test LK.qlfFilesInfo(ld, st, l)
        @test _qb_list(ld, l) == (Tuple{String, String, Int}[], true)
        LK.Sclose(st.wicFd)
        # an entry that is none of F, L, D: qlfError (an exception is raised, the answer false)
        st = _qb_reader(_qb_qlf(file, [('Z', "/s/a.pl", UInt64(1))]))
        LK.pushPathTranslation(ld, st, file, 0)
        l = LK.PL_new_term_ref(ld)
        @test !LK.qlfFilesInfo(ld, st, l)
        LK.PL_clear_exception(ld)
        LK.Sclose(st.wicFd)
        # a negative number of files
        neg = vcat(_QB_MAGIC, _qb_written(w -> LK.qlfPutString(file, LK.STR_NOLEN, w))[2],
            _qb_written(w -> LK.qlfPut4BytesInt(Int32(-1), w))[2])
        st = _qb_reader(neg)
        LK.pushPathTranslation(ld, st, file, 0)
        @test !LK.qlfFilesInfo(ld, st, LK.PL_new_term_ref(ld))
        LK.PL_clear_exception(ld)
        LK.Sclose(st.wicFd)
        # a count that seeks before the start of the file
        short = vcat(_QB_MAGIC, _qb_written(w -> LK.qlfPutString(file, LK.STR_NOLEN, w))[2],
            _qb_written(w -> LK.qlfPut4BytesInt(Int32(1000), w))[2])
        st = _qb_reader(short)
        LK.pushPathTranslation(ld, st, file, 0)
        @test !LK.qlfFilesInfo(ld, st, LK.PL_new_term_ref(ld))
        LK.PL_clear_exception(ld)
        LK.Sclose(st.wicFd)
        # qlfInfo with Q_FILES opens the file, checks it, lists the sources and pops the translation
        l = LK.PL_new_term_ref(ld)
        @test LK.qlfInfo(ld, file, 0, 0, 0, 0, 0, l, Int(LK.Q_FILES))
        got, isnil = _qb_list(ld, l)
        @test isnil && length(got) == 3 && got[1][2] == "/s/a.pl"
        # a header that is not compatible: false, an exception
        bad = joinpath(d, "bad.qlf")
        write(bad, codeunits("not a qlf file\n"))
        @test !LK.qlfInfo(ld, bad, 0, 0, 0, 0, 0, LK.PL_new_term_ref(ld), Int(LK.Q_FILES))
        LK.PL_clear_exception(ld)
        # an entry of a file saved before version 72 has no hash: 0
        old = vcat(codeunits("SWI-Prolog .qlf file\n\0"), UInt8[0x08, 0x81, 0x18, 0x44, 0x70, 0x5e, 0x9c])  # version 68
        _, rest = _qb_written() do w
            LK.qlfPutString(file, LK.STR_NOLEN, w)
            LK.Sputc(Int('F'), w)
            LK.qlfPutString("/s/o.pl", LK.STR_NOLEN, w)
        end
        body = vcat(old, rest)
        off = Int32(length(old) + length(_qb_written(w -> LK.qlfPutString(file, LK.STR_NOLEN, w))[2]))
        full = vcat(body, _qb_written(w -> (LK.qlfPut4BytesInt(off, w); LK.qlfPut4BytesInt(Int32(1), w)))[2])
        oldfile = joinpath(d, "old.qlf")
        write(oldfile, full)
        l = LK.PL_new_term_ref(ld)
        @test LK.qlfInfo(ld, oldfile, 0, 0, 0, 0, 0, l, Int(LK.Q_FILES))
        got, isnil = _qb_list(ld, l)
        @test isnil && [(f, n) for (f, n, _) in got] == [("source", "/s/o.pl")]
        @test LK.PL_unify_uint64(ld, got[1][3], UInt64(0))
    end
end
