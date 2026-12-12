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
