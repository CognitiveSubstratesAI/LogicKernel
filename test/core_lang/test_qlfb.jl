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

# ---- QLFB4-2/3, the XR reader of the state file and `$qlf_module` (pl-qlf.c:349-417, 526-570, 710-905, 1936-1952, 2155-2227, 3410-3497) ------
# Every stream is built by hand from QLF2A's writers; the expected values are the C text's at the pin 18168e62 (a comment per row names the
# line's logic). An atom entry is XR_ATOM then `qlfPutString` (getAtom reads the length with qlfGetInt64, then the bytes).

"The bytes `f(w)` writes."
_qx_bytes(f) = _qb_written(f)[2]

"The XR entry XR_ATOM of `name`."
_qx_atom(name::String) = _qx_bytes(w -> (LK.Sputc(LK.XR_ATOM, w); LK.qlfPutString(name, LK.STR_NOLEN, w)))

"The XR entry XR_REF to `id` (qlfPutUInt32)."
_qx_ref(id::Integer) = _qx_bytes(w -> (LK.Sputc(LK.XR_REF, w); LK.qlfPutUInt32(UInt32(id), w)))

"A byte vector of the codes `cs` (Int or Char)."
_qx_code(cs...) = UInt8[UInt8(c) for c in cs]

"A state of `_R` reading `bytes`, with a load state that moved nothing and a fresh XR table."
function _qx_state(bytes::Vector{UInt8}; version::Int=72)
    st = LK.wic_state{_R}()
    st.wicFd = _qb_in(bytes)
    st.saved_version = version
    st.wicFile = "x.qlf"
    st.load_state = LK.qlf_state{_R}("", "", false, nothing, nothing)
    LK.pushXrIdTable(st)
    return st
end

"The text of the atom word `w`."
_qx_text(ld, w) = String(LK.sym_text(LK._atom_value(ld, w)))

"A term reference holding the word `w`."
function _qx_slot(ld, w)
    r = LK.PL_new_term_ref(ld)
    ld.slots[r + 1] = w
    return r
end

"The message of the exception `f()` throws."
function _qx_msg(f)
    try
        f()
    catch e
        return sprint(showerror, e)
    end
    return ""
end

@testset "pushXrIdTable / storeXrId / lookupXrId / popXrIdTable (pl-qlf.c:349-417): ids 1..7 in the preallocated block, then doubling blocks" begin
    st = LK.wic_state{_R}()
    LK.pushXrIdTable(st)
    t1 = st.XR
    @test t1.id == 0 && t1.previous === nothing
    for id in (1, 2, 3, 4, 7, 8, 15, 16, 40)           # the borders: MSB(id) = 0, 1, 1, 2, 2, 3, 3, 4, 5
        LK.storeXrId(st, UInt32(id), UInt64(1000 + id))
    end
    for id in (1, 2, 3, 4, 7, 8, 15, 16, 40)
        @test LK.lookupXrId(st, UInt32(id)) == UInt64(1000 + id)
    end
    @test t1.blocks[4] !== nothing && length(t1.blocks[4]) == 8      # block 3 holds the ids 8..15
    @test t1.blocks[5] !== nothing && length(t1.blocks[5]) == 16
    @test t1.blocks[6] !== nothing && length(t1.blocks[6]) == 32
    @test t1.blocks[7] === nothing                      # nothing above 40 was stored: the block is not made
    # a second table is pushed above the first, its ids are its own; the pop makes the first the table again
    LK.pushXrIdTable(st)
    t2 = st.XR
    @test t2 !== t1 && t2.previous === t1 && t2.id == 0
    LK.storeXrId(st, UInt32(1), UInt64(5))
    @test LK.lookupXrId(st, UInt32(1)) == UInt64(5)
    LK.popXrIdTable(st)
    @test st.XR === t1 && LK.lookupXrId(st, UInt32(1)) == UInt64(1001)
    LK.popXrIdTable(st)
    @test st.XR === nothing
end

@testset "_xr_ptr2word / _xr_word2ptr: a pointer is its key, NULL the word 0, the object comes back" begin
    st = LK.wic_state{_R}()
    LK.pushXrIdTable(st)
    @test LK._xr_ptr2word(st, nothing) == UInt64(0)
    @test LK._xr_word2ptr(st, UInt64(0)) === nothing
    p = Ref(1)
    w = LK._xr_ptr2word(st, p)
    @test w != 0 && (w & 3) == 0                        # not a constant word (savedXRConstant's `w & 3 != 0`)
    @test LK._xr_word2ptr(st, w) === p
    @test LK._xr_ptr2word(st, p) == w                   # the same object, the same word
    @test LK._xr_ptr2word(st, Ref(1)) != w              # another object, another word
    @test_throws KeyError LK._xr_word2ptr(st, w + 4)    # a word no entry made
end

@testset "qlfLoadError (pl-qlf.c:426-434): `File: QLF format error at index = N` and the load ends" begin
    st = _qx_state(UInt8[1, 2, 3])
    LK.Sgetc(st.wicFd)
    LK.Sgetc(st.wicFd)
    @test_throws Exception LK.qlfLoadError(st)
    msg = _qx_msg(() -> LK.qlfLoadError(st))
    @test occursin("x.qlf: QLF format error at index = 2", msg)       # Stell after two bytes
end

@testset "getAtom / _qlf_record_atom! (pl-qlf.c:525-559): the length, the bytes, the text atom; its symbol is recorded" begin
    gd, ld = _qb_db(_R)
    s = _qb_in(_qx_bytes(w -> LK.qlfPutString("hello", LK.STR_NOLEN, w)))
    w = LK.getAtom(ld, s, nothing)
    @test w == LK.lookupAtom(ld.atoms, Vector{UInt8}(codeunits("hello")))       # one atom per text
    @test _qx_text(ld, w) == "hello"                    # the symbol was recorded for readers
    # the same text again: the same word
    s = _qb_in(_qx_bytes(w -> LK.qlfPutString("hello", LK.STR_NOLEN, w)))
    @test LK.getAtom(ld, s, nothing) == w
    # a text with the character 0 is an atom of the table with no symbol (`AtomNotRepresentableError` to a reader)
    z = _qb_in(_qx_bytes(w -> LK.qlfPutString(UInt8[0x61, 0x00, 0x62], UInt(3), w)))
    wz = LK.getAtom(ld, z, nothing)
    @test LK.atomSymbol(ld.atom_symbols, LK.indexAtom(wz)) === nothing
    @test wz == LK.lookupAtom(ld.atoms, UInt8[0x61, 0x00, 0x62], 3)
    # the empty atom
    e = _qb_in(_qx_bytes(w -> LK.qlfPutString("", LK.STR_NOLEN, w)))
    @test _qx_text(ld, LK.getAtom(ld, e, nothing)) == ""
    # a stream that ends before its `len` bytes: fatalError "Unexpected EOF on intermediate code file at offset N"
    short = _qb_in(_qx_bytes(w -> (LK.qlfPutInt64(Int64(5), w); LK.Sputc(Int('a'), w))))
    @test occursin("Unexpected EOF on intermediate code file at offset", _qx_msg(() -> LK.getAtom(ld, short, nothing)))
    # a blob type: the atom is of that type, not the text atom (the same bytes, another atom)
    b = _qb_in(_qx_bytes(w -> LK.qlfPutString("hello", LK.STR_NOLEN, w)))
    wb = LK.getAtom(ld, b, LK.ucs_atom)
    @test wb != w && LK.atomValue(ld.atoms, wb).type === LK.ucs_atom
end

@testset "getBlobType (pl-qlf.c:562-570): the registered type of that name, NULL otherwise" begin
    gd, ld = _qb_db(_R)
    s = _qb_in(_qx_bytes(w -> LK.qlfPutString("text", LK.STR_NOLEN, w)))
    @test LK.getBlobType(ld, s) === LK.text_atom
    s = _qb_in(_qx_bytes(w -> LK.qlfPutString("no_such_blob_type", LK.STR_NOLEN, w)))
    @test LK.getBlobType(ld, s) === nothing
    s = _qb_in(UInt8[])                                  # no string at all: fatalError "Invalid blob type in QLF"
    @test occursin("Invalid blob type in QLF", _qx_msg(() -> LK.getBlobType(ld, s)))
end

@testset "loadXR / loadXRc (pl-qlf.c:710-889): the entries, the ids they take, XR_REF" begin
    gd, ld = _qb_db(_R)
    # XR_ATOM takes the id 1; XR_REF 1 answers the same word with no new id
    st = _qx_state(vcat(_qx_atom("ab"), _qx_ref(1)))
    w = LK.loadXR(ld, st)
    @test _qx_text(ld, w) == "ab" && st.XR.id == 1 && LK.lookupXrId(st, UInt32(1)) == w
    @test LK.loadXR(ld, st) == w && st.XR.id == 1
    # nine atoms: the ids 1..9 cross the preallocated blocks and the block of 8 (the first doubling block above them)
    names = ["a$i" for i in 1:9]
    st = _qx_state(vcat((_qx_atom(n) for n in names)..., (_qx_ref(i) for i in 1:9)...))
    ws = [LK.loadXR(ld, st) for _ in 1:9]
    @test st.XR.id == 9 && [_qx_text(ld, x) for x in ws] == names
    @test [LK.loadXR(ld, st) for _ in 1:9] == ws
    # XR_NIL and XR_CONS are the built-in words and take no id
    st = _qx_state(vcat(_qx_code(LK.XR_NIL, LK.XR_CONS), _qx_atom("q"), _qx_ref(1)))
    @test LK.loadXR(ld, st) == LK._atom_word!(ld, LK.mk_nil(_R))
    @test LK.loadXR(ld, st) == LK._atom_word!(ld, LK.mk_sym(_R, LK.LIST_CONS_NAME))
    @test st.XR.id == 0
    wq = LK.loadXR(ld, st)
    @test st.XR.id == 1 && LK.loadXR(ld, st) == wq
    # XR_NULL is the word 0, no id
    st = _qx_state(_qx_code(LK.XR_NULL))
    @test LK.loadXR(ld, st) == UInt64(0) && st.XR.id == 0
    # XR_INT: the zig-zag number as a Prolog integer (small: tagged; 2^62: not), no id
    st = _qx_state(vcat(_qx_code(LK.XR_INT), _qx_bytes(w -> LK.qlfPutInt64(Int64(-5), w)),
        _qx_code(LK.XR_INT), _qx_bytes(w -> LK.qlfPutInt64(Int64(1) << 62, w))))
    @test LK.PL_get_int64(ld, _qx_slot(ld, LK.loadXR(ld, st))) == -5
    @test LK.PL_get_int64(ld, _qx_slot(ld, LK.loadXR(ld, st))) == Int64(1) << 62
    @test st.XR.id == 0
    # XR_FLOAT: eight bytes, least significant first; a NaN of any payload is the canonical NaN (put_double)
    st = _qx_state(vcat(_qx_code(LK.XR_FLOAT), _qx_bytes(w -> LK.qlfPutDouble(2.5, w)),
        _qx_code(LK.XR_FLOAT), _qx_bytes(w -> LK.qlfPutDouble(reinterpret(Float64, 0x7ff8000000000001), w))))
    @test LK.PL_get_float_ex(ld, _qx_slot(ld, LK.loadXR(ld, st))) == 2.5
    @test isnan(LK.PL_get_float_ex(ld, _qx_slot(ld, LK.loadXR(ld, st))))
    # XR_STRING: the length and the bytes as a Prolog string; XR_STRING_UTF8: a count of code points
    st = _qx_state(vcat(_qx_code(LK.XR_STRING), _qx_bytes(w -> LK.qlfPutString("abc", LK.STR_NOLEN, w)),
        _qx_code(LK.XR_STRING_UTF8), _qx_bytes(w -> LK.qlfPutStringW(UInt32[0x20ac, 0x61], UInt(2), w))))
    @test LK.PL_get_string(ld, _qx_slot(ld, LK.loadXR(ld, st))) == codeunits("abc")
    @test String(LK.PL_get_string(ld, _qx_slot(ld, LK.loadXR(ld, st)))) == "€a"
    # XR_FUNCTOR takes its id BEFORE its name's entry: the functor is 1, the atom 2
    st = _qx_state(vcat(_qx_code(LK.XR_FUNCTOR), _qx_atom("foo"), _qx_bytes(w -> LK.qlfPutInt64(Int64(2), w)),
        _qx_ref(1), _qx_ref(2)))
    f = LK.loadXR(ld, st)
    @test _qx_text(ld, LK.nameFunctor(ld.functors, f)) == "foo" && LK.arityFunctor(ld.functors, f) == 2
    @test LK.lookupXrId(st, UInt32(1)) == f && st.XR.id == 2
    @test LK.loadXR(ld, st) == f
    @test _qx_text(ld, LK.loadXR(ld, st)) == "foo"
    # XR_MODULE: the module of that name (an entry of the table of the database), a pointer word
    st = _qx_state(vcat(_qx_code(LK.XR_MODULE), _qx_atom("qmod")))
    wm = LK.loadXR(ld, st)
    @test LK._xr_word2ptr(st, wm) === LK.lookupModule(LK._query_gd(ld), LK.mk_sym(_R, :qmod))
    # XR_PRED: functor, then module; the procedure foo/2 of that module
    st = _qx_state(vcat(_qx_code(LK.XR_PRED, LK.XR_FUNCTOR), _qx_atom("foo"), _qx_bytes(w -> LK.qlfPutInt64(Int64(2), w)),
        _qx_code(LK.XR_MODULE), _qx_atom("qmod")))
    wp = LK.loadXR(ld, st)
    m = LK.lookupModule(LK._query_gd(ld), LK.mk_sym(_R, :qmod))
    @test LK._xr_word2ptr(st, wp) === LK.lookupProcedure(LK.mk_sym(_R, :foo), 2, m)
    @test st.XR.id == 5                                     # pred 1, functor 2, atom foo 3, module 4, atom qmod 5
end

@testset "loadXRc XR_FILE (pl-qlf.c:853-885): 'u' 's' 'U' 'S' a source file, '-' none; the first sight sets mtime, system, isfile" begin
    gd, ld = _qb_db(_R)
    file(c, name, time) = vcat(_qx_code(LK.XR_FILE, c), _qx_atom(name), _qx_bytes(w -> LK.qlfPutDouble(time, w)))
    st = _qx_state(vcat(file('u', "/q/u.pl", 11.5), file('s', "/q/s.pl", 12.5), file('U', "/q/U.pl", 13.5),
        file('S', "/q/S.pl", 14.5), file('s', "/q/u.pl", 99.0), _qx_code(LK.XR_FILE, '-')))
    sfs = [LK._xr_word2ptr(st, LK.loadXR(ld, st)) for _ in 1:4]
    # (system, isfile) = (c is s or S, c is s or u): the C text's two `!!(...)`
    @test [(sf.system, sf.isfile) for sf in sfs] == [(false, true), (true, true), (false, false), (true, false)]
    @test [sf.mtime for sf in sfs] == [11.5, 12.5, 13.5, 14.5]
    @test [sf.count for sf in sfs] == [1, 1, 1, 1]
    # the file seen again: the same SourceFile, the count one more, the first mtime kept (it is no longer 0.0)
    again = LK._xr_word2ptr(st, LK.loadXR(ld, st))
    @test again === sfs[1] && again.count == 2 && again.mtime == 11.5 && again.system == false
    # '-' is no file: the word 0
    @test LK.loadXR(ld, st) == UInt64(0)
    # any other byte: fatalError "Illegal XR file index N: c"
    st = _qx_state(_qx_code(LK.XR_FILE, 'z'))
    @test occursin("Illegal XR file index 1: z", _qx_msg(() -> LK.loadXR(ld, st)))
end

@testset "loadXRc errors (pl-qlf.c:884-889): an unknown code, `Illegal XR entry at index N: code`" begin
    gd, ld = _qb_db(_R)
    st = _qx_state(_qx_code(99))
    @test _qx_msg(() -> LK.loadXR(ld, st)) == "Illegal XR entry at index 0: 99"
    st = _qx_state(_qx_code(LK.XR_NULL + 1))                # the first code past the table
    @test occursin("Illegal XR entry at index 0: 15", _qx_msg(() -> LK.loadXR(ld, st)))
end

@testset "XR_BLOB_TYPE / XR_BLOB / getBlob (pl-qlf.c:890-907): the type is an entry, the blob its data" begin
    gd, ld = _qb_db(_R)
    # a blob of the text type: getAtom with that type, the same atom as the text atom of the bytes
    st = _qx_state(vcat(_qx_code(LK.XR_BLOB_TYPE), _qx_bytes(w -> LK.qlfPutString("text", LK.STR_NOLEN, w)),
        _qx_code(LK.XR_BLOB), _qx_ref(1), _qx_bytes(w -> LK.qlfPutString("xyz", LK.STR_NOLEN, w))))
    wt = LK.loadXR(ld, st)
    @test LK._xr_word2ptr(st, wt) === LK.text_atom
    wb = LK.loadXR(ld, st)
    @test wb == LK.lookupAtom(ld.atoms, Vector{UInt8}(codeunits("xyz"))) && st.XR.id == 2
    # a wide text blob: loadUCSAtom is qlfGetStringW then lookupUCSAtom
    ucs = LK.lookupUCSAtom(ld.atoms, UInt32[0x20ac, 0x42])       # registers the type
    st = _qx_state(vcat(_qx_code(LK.XR_BLOB_TYPE), _qx_bytes(w -> LK.qlfPutString("ucs_text", LK.STR_NOLEN, w)),
        _qx_code(LK.XR_BLOB), _qx_ref(1), _qx_bytes(w -> LK.qlfPutStringW(UInt32[0x20ac, 0x42], UInt(2), w))))
    @test LK._xr_word2ptr(st, LK.loadXR(ld, st)) === LK.ucs_atom
    @test LK.loadXR(ld, st) == ucs
    # a blob type nobody registered is the NULL type (the word 0): a Julia error where upstream dereferences NULL
    st = _qx_state(vcat(_qx_code(LK.XR_BLOB_TYPE), _qx_bytes(w -> LK.qlfPutString("no_such_blob_type", LK.STR_NOLEN, w)),
        _qx_code(LK.XR_BLOB), _qx_ref(1)))
    @test LK.loadXR(ld, st) == UInt64(0)
    @test occursin("QLF blob of an unknown type", _qx_msg(() -> LK.loadXR(ld, st)))
end

@testset "qlfLoadSource (pl-qlf.c:1936-1952): name, hash (since 72), mtime, type -> (name, mtime, system, isfile)" begin
    gd, ld = _qb_db(_R)
    src(c; hash=true) = vcat(_qx_bytes(w -> LK.qlfPutString("/s/x.pl", LK.STR_NOLEN, w)),
        hash ? _qx_bytes(w -> LK.qlfPutInt64(Int64(77), w)) : UInt8[],
        _qx_bytes(w -> LK.qlfPutDouble(12.5, w)), _qx_code(c), _qx_code(0x55))
    for (c, sys, isf) in (('s', true, true), ('S', true, false), ('u', false, true), ('U', false, false))
        st = _qx_state(src(c))
        name, time, system, isfile = LK.qlfLoadSource(ld, st)
        @test String(LK.sym_text(name)) == "/s/x.pl" && time == 12.5 && system == sys && isfile == isf
        @test LK.Sgetc(st.wicFd) == 0x55                    # exactly the entry was read
    end
    st = _qx_state(src('u'; hash=false); version=71)         # before version 72 no hash follows the name
    name, time, system, isfile = LK.qlfLoadSource(ld, st)
    @test time == 12.5 && !system && isfile && LK.Sgetc(st.wicFd) == 0x55
end

@testset "loadInclude / qlfLoadIncludes (pl-qlf.c:2155-2227): an include entry is read whole; 'Q' ends the run" begin
    gd, ld = _qb_db(_R)
    s(x) = _qx_bytes(w -> LK.qlfPutString(x, LK.STR_NOLEN, w))
    # version >= 70: file, hash, owner, path, line (int), time
    new = vcat(s("/s/f.pl"), _qx_bytes(w -> LK.qlfPutInt64(Int64(5), w)), s("/s/o.pl"), s("/s/p.pl"),
        _qx_bytes(w -> LK.qlfPutInt32(Int32(42), w)), _qx_bytes(w -> LK.qlfPutDouble(1.5, w)))
    st = _qx_state(vcat(new, _qx_code(0x55)))
    @test LK.loadInclude(ld, st, true)
    @test LK.Sgetc(st.wicFd) == 0x55
    # version 68: owner, path, line, file are XR entries, the line between the path and the file
    old = vcat(_qx_atom("o"), _qx_atom("p"), _qx_bytes(w -> LK.qlfPutInt32(Int32(42), w)), _qx_atom("f"),
        _qx_bytes(w -> LK.qlfPutDouble(1.5, w)))
    st = _qx_state(vcat(old, _qx_code(0x55)); version=68)
    @test LK.loadInclude(ld, st, true)
    @test LK.Sgetc(st.wicFd) == 0x55 && st.XR.id == 3
    # without skip the `'$included'/4` fact is asserted upstream; that branch raises NotPortedError here
    st = _qx_state(new)
    @test_throws LK.NotPortedError LK.loadInclude(ld, st, false)
    # qlfLoadIncludes: 'L' and 'I' entries until 'Q'; with nothing before 'Q' it stops at once
    st = _qx_state(vcat(_qx_code('L'), new, _qx_code('L'), new, _qx_code('Q', 0x55)))
    @test LK.qlfLoadIncludes(ld, st, true) === nothing
    @test LK.Sgetc(st.wicFd) == 0x55
    st = _qx_state(vcat(_qx_code('Q', 0x55)))
    LK.qlfLoadIncludes(ld, st, true)
    @test LK.Sgetc(st.wicFd) == 0x55
    st = _qx_state(vcat(_qx_code('I'), old, _qx_code('Q', 0x55)); version=68)
    LK.qlfLoadIncludes(ld, st, true)
    @test LK.Sgetc(st.wicFd) == 0x55
    # any other byte is qlfLoadError
    st = _qx_state(_qx_code('Z'))
    @test occursin("QLF format error at index = 1", _qx_msg(() -> LK.qlfLoadIncludes(ld, st, true)))
end

"The values of the dict term reference `t`, by key text: a term reference of each value (pl-dict.c layout: tag, then value and key pairs)."
function _qx_dict(ld, t::Int)
    _, w, _ = LK._deref_loc(ld, -(t + 1))
    f = LK.valPtr(w)
    n = LK.arityFunctor(ld.functors, ld.gstack[f]) ÷ 2
    d = Dict{String, Int}()
    for i in 0:(n - 1)
        r = LK.PL_new_term_ref(ld)
        ld.slots[r + 1] = ld.gstack[f + 2 + 2i]
        d[String(LK.sym_text(LK._atom_value(ld, ld.gstack[f + 3 + 2i])))] = r
    end
    return d, ld.gstack[f + 1]
end

"The `Name/Arity` of each element of the list `l`."
function _qx_pis(ld, l::Int)
    out = Tuple{String, String, Int}[]
    h = LK.PL_new_term_ref(ld)
    a = LK.PL_new_term_ref(ld)
    t = LK.PL_copy_term_ref(ld, l)
    while LK.PL_get_list(ld, t, h, t)
        name, arity = LK.PL_get_name_arity(ld, h)
        LK._PL_get_arg(ld, 1, h, a)
        n = String(LK.sym_text(LK.PL_get_atom(ld, a)))
        LK._PL_get_arg(ld, 2, h, a)
        push!(out, (String(LK.sym_text(name)), n, LK.PL_get_int64(ld, a)))
    end
    return out
end

@testset "qlfModuleInfo / qlfInfo Q_MODULE / `\$qlf_module` (pl-qlf.c:3410-3497, 3532-3631, 3725): the module header as a dict" begin
    gd, ld = _qb_db(_R)
    ent(arity::Int; name) = vcat(_qx_code('E', LK.XR_FUNCTOR), _qx_atom(name),
        _qx_bytes(w -> LK.qlfPutInt64(Int64(arity), w)))
    # 'Q' ends the (here no) includes; 'M', the name, '-' no source, class, a super, two exports, 'X'
    body = vcat(_qx_code('Q', 'M'), _qx_atom("mm"), _qx_code('-', 'C'), _qx_atom("system"),
        _qx_code('S'), _qx_atom("sup"), ent(2; name="foo"), ent(3; name="bar"), _qx_code('X', 0x55))
    st = _qx_state(body)
    m = LK.PL_new_term_ref(ld)
    @test LK.qlfModuleInfo(ld, st, m)
    d, tag = _qx_dict(ld, m)
    @test Set(keys(d)) == Set(["module", "class", "exports"])          # no source: dlen 3, no `file` key
    @test tag == LK._atom_word!(ld, LK.mk_sym(_R, Symbol("#")))        # ATOM_dyndict is the text `#`
    @test String(LK.sym_text(LK.PL_get_atom(ld, d["module"]))) == "mm"
    @test String(LK.sym_text(LK.PL_get_atom(ld, d["class"]))) == "system"
    @test _qx_pis(ld, d["exports"]) == [("/", "foo", 2), ("/", "bar", 3)]
    @test LK.Sgetc(st.wicFd) == 0x55                                    # read up to and with the 'X'
    # a source ('F': name, hash, mtime, type, then the line) adds `file`; class and exports absent: an unbound class, `[]` exports
    src = vcat(_qx_bytes(w -> LK.qlfPutString("/s/m.pl", LK.STR_NOLEN, w)), _qx_bytes(w -> LK.qlfPutInt64(Int64(9), w)),
        _qx_bytes(w -> LK.qlfPutDouble(3.5, w)), _qx_code('s'), _qx_bytes(w -> LK.qlfPutInt32(Int32(7), w)))
    st = _qx_state(vcat(_qx_code('Q', 'M'), _qx_atom("mm"), _qx_code('F'), src, _qx_code('X')))
    m = LK.PL_new_term_ref(ld)
    @test LK.qlfModuleInfo(ld, st, m)
    d, _ = _qx_dict(ld, m)
    @test Set(keys(d)) == Set(["module", "class", "exports", "file"])
    @test String(LK.sym_text(LK.PL_get_atom(ld, d["file"]))) == "/s/m.pl"
    @test LK.PL_is_variable(ld, d["class"]) && _qx_pis(ld, d["exports"]) == Tuple{String, String, Int}[]
    # includes before the module are skipped: 'L' entries, then 'Q'
    inc = vcat(_qx_bytes(w -> LK.qlfPutString("/s/f.pl", LK.STR_NOLEN, w)), _qx_bytes(w -> LK.qlfPutInt64(Int64(5), w)),
        _qx_bytes(w -> LK.qlfPutString("/s/o.pl", LK.STR_NOLEN, w)), _qx_bytes(w -> LK.qlfPutString("/s/p.pl", LK.STR_NOLEN, w)),
        _qx_bytes(w -> LK.qlfPutInt32(Int32(42), w)), _qx_bytes(w -> LK.qlfPutDouble(1.5, w)))
    st = _qx_state(vcat(_qx_code('L'), inc, _qx_code('Q', 'M'), _qx_atom("mm"), _qx_code('-', 'X')))
    @test LK.qlfModuleInfo(ld, st, LK.PL_new_term_ref(ld))
    # 'F' where 'M' belongs: the file defines no module, the answer false (silently)
    st = _qx_state(_qx_code('Q', 'F'))
    @test !LK.qlfModuleInfo(ld, st, LK.PL_new_term_ref(ld))
    # an unbound `minfo` that is already bound to something else: the dict does not unify, false
    st = _qx_state(vcat(_qx_code('Q', 'M'), _qx_atom("mm"), _qx_code('-', 'X')))
    bound = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, bound, LK.mk_sym(_R, :nodict))
    @test !LK.qlfModuleInfo(ld, st, bound)
    # a byte that is neither 'M' nor 'F', a source that is neither '-' nor 'F', a property that is none: qlfLoadError
    for bad in (_qx_code('Q', 'Z'), vcat(_qx_code('Q', 'M'), _qx_atom("mm"), _qx_code('Z')),
        vcat(_qx_code('Q', 'M'), _qx_atom("mm"), _qx_code('-', 'Z')))
        st = _qx_state(bad)
        @test occursin("QLF format error", _qx_msg(() -> LK.qlfModuleInfo(ld, st, LK.PL_new_term_ref(ld))))
    end
    # through qlfInfo with Q_MODULE: the header is checked, the saved path read, the XR table pushed and popped, the stream closed
    mktempdir() do d0
        dir = realpath(d0)
        file = joinpath(dir, "m.qlf")
        write(file, vcat(_QB_MAGIC, _qx_bytes(w -> LK.qlfPutString(file, LK.STR_NOLEN, w)), body))
        mi = LK.PL_new_term_ref(ld)
        @test LK.qlfInfo(ld, file, 0, 0, 0, 0, 0, 0, Int(LK.Q_MODULE), mi)
        d, _ = _qx_dict(ld, mi)
        @test Set(keys(d)) == Set(["module", "class", "exports"])
        @test String(LK.sym_text(LK.PL_get_atom(ld, d["module"]))) == "mm"
        # a file with a source and no module: false
        write(file, vcat(_QB_MAGIC, _qx_bytes(w -> LK.qlfPutString(file, LK.STR_NOLEN, w)), _qx_code('Q', 'F')))
        @test !LK.qlfInfo(ld, file, 0, 0, 0, 0, 0, 0, Int(LK.Q_MODULE), LK.PL_new_term_ref(ld))
        # not a QLF file: false, an exception
        write(file, codeunits("not a qlf file\n"))
        @test !LK.qlfInfo(ld, file, 0, 0, 0, 0, 0, 0, Int(LK.Q_MODULE), LK.PL_new_term_ref(ld))
        LK.PL_clear_exception(ld)
    end
end
