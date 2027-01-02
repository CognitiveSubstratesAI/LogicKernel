# ORIGINAL: white-box rows of the class-B functions of pl-qlf.c that QLFB ported on the QLF2A base: savedXR, savedXRConstant, savedXRPointer,
# saveXRBlobType, sourceMark, writeSourceMarks, writeWicTrailer, qlfSaveFileName, freeXRSymbol and the XR_* codes, with XRNullPointer. No
# swipl-devel counterpart for a static C function of pl-qlf.c (swipl cannot be asked for one), so a row calls the Julia function; the expected
# bytes are computed from the C text at the pin 18168e62 (src/pl-qlf.c), a comment per row naming the line's logic, never from this kernel's output.
# test/core_lang/test_qlfb.jl — the varints, from pl-qlf.c:2355-2367 and the C text of qlfPutUInt32: qlfPutUInt32(1) is the byte 0x81 (the value in
# 7-bit groups, 0x80 on the LAST byte); a string's length goes through qlfPutInt64, the zig-zag of the length (7 -> 14 = 0x8e, 5 -> 10 = 0x8a).
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))      # `fatal_text`: the process end, behind the halt seam
include(joinpath(@__DIR__, "..", "qlf_error_text.jl"))  # `qlf_error_text`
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
        LK.XR_REF, LK.XR_NIL, LK.XR_CONS, LK.XR_ATOM, LK.XR_FUNCTOR, LK.XR_PRED, LK.XR_INT,
        LK.XR_FLOAT,
        LK.XR_STRING, LK.XR_FILE, LK.XR_MODULE, LK.XR_BLOB, LK.XR_BLOB_TYPE,
        LK.XR_STRING_UTF8, LK.XR_NULL
    )
    @test collect(codes) == collect(0:14)                       # #define XR_REF 0 ... XR_NULL 14, in this order
end

@testset "freeXRSymbol (pl-qlf.c:2408): nothing is released" begin
    @test LK.freeXRSymbol(UInt64(0x1235), UInt64(1)) === nothing    # w&1: the key with bit 0 cleared is no atom word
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
        (
            LK.savedXRConstant(ld, st, UInt64(0x1235)),
            LK.savedXRConstant(ld, st, UInt64(0x1235))
        )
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
    _, ld = _qb_db(_R)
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
        rc = LK.writeSourceMarks(ld, st)
        (shape, rc, st.source_mark_head, st.source_mark_tail)
    end
    @test r == ((3, true, 5, nothing), true, nothing, nothing)
    # the five stream bytes, then qlfPut4BytesInt(3), qlfPut4BytesInt(5) (big endian), the count qlfPut4BytesInt(2)
    @test bytes == vcat(codeunits("aaabb"), UInt8[0, 0, 0, 3, 0, 0, 0, 5, 0, 0, 0, 2])
    # no marks: just the count 0
    r, bytes = _qb_written() do w
        st = _qb_state(w)
        LK.initSourceMarks(st)
        LK.writeSourceMarks(ld, st)
    end
    @test r === true && bytes == UInt8[0, 0, 0, 0]
end

@testset "writeWicTrailer (pl-qlf.c:3199): 'X' for the predicate, 'X', 'T'; the stream and the file name forgotten" begin
    gd, ld = _qb_db(_R)
    def = LK.lookupProcedure(_qb_atom(_R, "qb_tr"), 0, LK.MODULE_user(gd)).definition
    r, bytes = _qb_written() do w
        st = _qb_state(w)
        st.wicFile = "qb.qlf"
        st.currentPred = def
        rc = LK.writeWicTrailer(ld, st)
        (rc, st.wicFd, st.wicFile, st.savedXRTable, st.currentPred)
    end
    @test r == (true, nothing, nothing, nothing, nothing)
    @test bytes == Vector{UInt8}("XXT")                          # closePredicateWic: X; Sputc('X'); Sputc('T')
    # no current predicate: the first X is not written
    r, bytes = _qb_written() do w
        st = _qb_state(w)
        LK.writeWicTrailer(ld, st)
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

"What `f(s)` answers and whether the stream then holds an error; the stream is closed."
_qb_short(f, bytes::Vector{UInt8}) = _qb_read(s -> (f(s), LK.Sferror(s) != 0), bytes)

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
    # the end of the file is a read error: 0, and the stream's error mark (qlfReadError)
    @test _qb_read(s -> (LK.qlfGetInt64(s), LK.Sferror(s) != 0), UInt8[]) == (0, true)
    @test _qb_read(s -> (LK.qlfGetInt64(s), LK.Sferror(s) != 0), UInt8[0x00]) == (0, true)
    @test rd(UInt8[0x8a, 0x8a]) == 5        # one value is read, the rest of the stream is left
    # a round trip with the writer of the same file, over the edges of the groups and of Int64
    for v in Int64[
        0,
        1,
        -1,
        63,
        -64,
        64,
        -65,
        8191,
        -8192,
        1 << 31,
        -(1 << 31),
        typemax(Int64),
        typemin(Int64)
    ]
        _, bytes = _qb_written(w -> LK.qlfPutInt64(v, w))
        @test rd(bytes) == v
    end
    # qlfGetInt32 is the low 32 bits of the same number, as a C int
    rd32(b) = _qb_read(LK.qlfGetInt32, b)
    @test rd32(UInt8[0x8a]) === Int32(5)
    @test rd32(UInt8[0x81]) === Int32(-1)
    _, big = _qb_written(w -> LK.qlfPutInt64((Int64(1) << 32) + 5, w))
    # 2^32 + 5 is neither an int nor an unsigned int: a read error
    @test _qb_read(s -> (LK.qlfGetInt32(s), LK.Sferror(s) != 0), big) == (0, true)
    _, big2 = _qb_written(w -> LK.qlfPutInt64(Int64(typemax(Int32)) + 1, w))
    @test rd32(big2) === typemin(Int32)     # 2^31 is an unsigned int: its bits
end

@testset "qlfGetUInt32 (pl-qlf.c:639-666): unsigned varints" begin
    rd(b) = _qb_read(LK.qlfGetUInt32, b)
    @test rd(UInt8[0x81]) === UInt32(1)
    @test rd(UInt8[0x80]) === UInt32(0)
    @test rd(UInt8[0x00, 0x81]) === UInt32(128)         # 0 | (1 << 7)
    @test rd(UInt8[0x7f, 0x7f, 0x7f, 0x7f, 0x8f]) === typemax(UInt32)    # 4 groups of 7 bits and the top 4 bits
    # the end of the file, and a fifth byte beyond 32 bits, are read errors: 0, and the stream's error mark
    err(b) = _qb_read(s -> (LK.qlfGetUInt32(s), LK.Sferror(s) != 0), b)
    @test err(UInt8[]) == (0, true)
    @test err(UInt8[0x7f, 0x7f, 0x7f, 0x7f, 0x90]) == (0, true)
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
    _, ld = _qb_db(_R)
    dbl = s -> LK.qlfGetDouble(ld, s)
    # 1.0 is 0x3ff0000000000000: the bytes come least significant first
    one = UInt8[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0x3f]
    @test _qb_read(dbl, one) === 1.0
    @test _qb_read(LK.PL_qlf_get_double, one) === (true, 1.0)
    # -2.5 is 0xc004000000000000
    @test _qb_read(
        dbl, UInt8[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0xc0]
    ) === -2.5
    for f in (0.0, -0.0, 1.5e300, 5.0e-324, Inf, -Inf)
        _, bytes = _qb_written(w -> LK.qlfPutDouble(f, w))
        @test length(bytes) == 8
        @test _qb_read(dbl, bytes) === f
    end
    @test isnan(_qb_read(dbl, UInt8[0, 0, 0, 0, 0, 0, 0xf8, 0x7f]))
    # an end of file inside the eight bytes: 0, and the error on the stream (`return qlfReadError(fd)`)
    @test _qb_short(dbl, one[1:7]) === (0.0, true)
    @test _qb_short(dbl, UInt8[]) === (0.0, true)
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
    # an end of file inside the string: NULL, and the error on the stream
    @test _qb_short(s -> LK.qlfGetString(ld, s, false), UInt8[0x86, 0x61]) ===
        (nothing, true)
end

@testset "the checked integer readers (pl-qlf.c, abf0a5006): the end of the file and a value outside int" begin
    @test _qb_short(LK.qlfGetInt64, UInt8[]) === (Int64(0), true)
    @test _qb_short(LK.qlfGetInt64, UInt8[0x01]) === (Int64(0), true)
    _, wide = _qb_written(w -> LK.qlfPutInt64(Int64(1) << 40, w))
    @test _qb_short(LK.qlfGetInt32, wide) === (Int32(0), true)
    @test _qb_short(LK.qlfGetInt32, UInt8[0x8a]) === (Int32(5), false)
end

@testset "qlfGetStringW (pl-qlf.c:496-523): a count, then that many UTF-8 code points" begin
    _, ld = _qb_db(_R)
    getw = s -> LK.qlfGetStringW(ld, s)
    # qlfPutInt64(3) = 0x86, then "a", U+20AC (e2 82 ac) and U+1F600 (f0 9f 98 80)
    bytes = UInt8[0x86, 0x61, 0xe2, 0x82, 0xac, 0xf0, 0x9f, 0x98, 0x80]
    @test _qb_read(getw, bytes) == UInt32[0x61, 0x20ac, 0x1f600]
    @test _qb_read(getw, UInt8[0x80]) == UInt32[]
    # the stream's encoding is kept (`fd->encoding = oenc`)
    s = _qb_in(bytes)
    enc = s.encoding
    getw(s)
    @test s.encoding == enc
    LK.Sclose(s)
    # the writer's bytes read back
    _, wb = _qb_written(w -> LK.qlfPutStringW(UInt32[0x61, 0x20ac, 0x1f600], UInt(3), w))
    @test wb == bytes
    @test _qb_read(getw, wb) == UInt32[0x61, 0x20ac, 0x1f600]
    # a count above the code points left: the code points read, and the error on the stream
    @test _qb_short(getw, UInt8[0x88, 0x61]) == (UInt32[0x61], true)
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

const _QB_MAGIC = vcat(
    codeunits("SWI-Prolog .qlf file\n\0"), UInt8[0x10, 0x81, 0x12, 0x32, 0x4e, 0x71, 0x91]
)

"The bytes of a state file saved as `savedas`, with source entries `(letter, name, hash)`."
function _qb_qlf(savedas::String, entries; version72::Bool=true)
    _, bytes = _qb_written() do w
        for b in _QB_MAGIC
            LK.Sputc(Int(b), w)
        end
        LK.qlfPutString(savedas, LK.STR_NOLEN, w)
        offs = UInt32[]
        for (c, name, hash) in entries
            push!(offs, UInt32(LK.Stell(w)))
            LK.Sputc(Int(c), w)
            LK.qlfPutString(name, LK.STR_NOLEN, w)
            version72 && LK.qlfPutInt64(reinterpret(Int64, hash), w)
        end
        for o in offs
            LK.qlfPut4BytesInt(o, w)
        end
        LK.qlfPut4BytesInt(UInt32(length(offs)), w)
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
        push!(
            out, (String(LK.sym_text(name)), String(LK.sym_text(LK.PL_get_atom(ld, a))), hv)
        )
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

@testset "atomFileContentHash (pl-qlf.c:1906-1918): the FNV-1a 64 of the file an atom names; 0 for a blob, for a missing file" begin
    mktempdir() do d0
        d = realpath(d0)
        f = joinpath(d, "h.pl")
        write(f, "a")
        # `get_atom_text` gives the text of a text atom, then fileContentHash: the published FNV-1a 64 vector of "a"
        @test LK.atomFileContentHash(_qb_atom(_R, f)) === 0xaf63dc4c8601ec8c
        # a file that cannot be opened: `hash` stays 0
        @test LK.atomFileContentHash(_qb_atom(_R, joinpath(d, "missing.pl"))) === UInt64(0)
        # QLFB5-E2: a blob has no text (`get_atom_text` fails, pl-qlf.c:1912), so the hash stays 0 and nothing is opened;
        # `sym_text` of a blob raises, which is what the row without the `is_blob` line would meet
        blob = LK.mk_blob(_R, UInt64(7), :stream, -1)
        @test LK.is_blob(blob)
        @test LK.atomFileContentHash(blob) === UInt64(0)
    end
end

# pl-qlf.c:1812 and 1817: the two atoms are `file_name_to_atom`'s, which decodes the bytes by LC_CTYPE (REP_FN is REP_MB but on Windows).
# The Latin-1 row runs where the host has such a locale. In "C" the byte 0xc3 is no character: upstream's atom is 0 there, ours has the bytes.
Sys.iswindows() ||
    @testset "qlfFixSourcePath decodes the names by the locale (pl-qlf.c:1782)" begin
        _, ld = _qb_db(_R)
        old, _ = LK._libc_setlocale(LK.LC_CTYPE, nothing)
        try
            seen = 0
            for (names, dec) in (
                (("C.utf8", "C.UTF-8"), "é"), (("C",), "é"),
                (("en_US.ISO-8859-1", "en_US.iso88591", "de_DE.iso88591"), "Ã©")
            )
                any(n -> first(LK._libc_setlocale(LK.LC_CTYPE, n)) !== nothing, names) ||
                    continue
                seen += 1
                st = _qb_reader(_qb_qlf(joinpath(_QB_DIR, "l.qlf"), []))
                @test LK.pushPathTranslation(ld, st, joinpath(_QB_DIR, "l.qlf"), 0)
                a = LK.qlfFixSourcePath(ld, st, "/a/./é.pl")
                @test String(LK.sym_text(a)) == "/a/$dec.pl"
                tr = st.load_state.translated
                @test String(LK.sym_text(tr.from)) == "/a/./$dec.pl"
                @test String(LK.sym_text(tr.to)) == "/a/$dec.pl"
                LK.Sclose(st.wicFd)
            end
            @test seen >= 1
        finally
            old === nothing || LK._libc_setlocale(LK.LC_CTYPE, old)
        end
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
        @test ls !== nothing && !ls.has_moved && ls.translated === nothing &&
            ls.previous === nothing
        a = LK.qlfFixSourcePath(ld, st, "/a/./b.pl")        # canonicalisePath removes the `.`
        @test String(LK.sym_text(a)) == "/a/b.pl"
        @test ls.translated !== nothing &&
            String(LK.sym_text(ls.translated.from)) == "/a/./b.pl" &&
            String(LK.sym_text(ls.translated.to)) == "/a/b.pl"
        c = LK.qlfFixSourcePath(ld, st, "/a/c.pl")          # already canonical: nothing recorded
        @test String(LK.sym_text(c)) == "/a/c.pl"
        @test ls.translated.next === nothing                # still the one record
        # QLFB-FX2: not moved, so save_dir and load_dir are "" and the else arm of pl-qlf.c:1810 measures
        # `strlen(raw) + 1 > PATH_MAX` (pl-qlf.c:1815): a name of PATH_MAX - 1 bytes fits, one of PATH_MAX bytes
        # does not (a qlf_format_error). The `has_moved` guard dropped would measure
        # `strlen(load_dir) + 1 + strlen(tail) + 1` (pl-qlf.c:1812), one byte more, and refuse the first name.
        @test !ls.has_moved && ls.save_dir == "" && ls.load_dir == ""
        edge = "/" * "x"^(LK.PATH_MAX - 2)
        @test ncodeunits(edge) == LK.PATH_MAX - 1
        e1 = LK.qlfFixSourcePath(ld, st, edge)
        @test String(LK.sym_text(e1)) == edge               # canonical already: no record
        @test ls.translated.next === nothing
        @test LK.qlfFixSourcePath(ld, st, edge * "x") === nothing
        @test startswith(qlf_error_text(ld), "Path name too long: ")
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
        @test ls.has_moved && ls.save_dir == "/old/" &&
            ls.load_dir == joinpath(d, "new") * "/"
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
        @test qlf_error_text(ld) == "bad string"
        LK.Sclose(st.wicFd)
        # loadFileName: the string, then the translation
        st = _qb_reader(_qb_qlf(file, []))
        LK.pushPathTranslation(ld, st, file, 0)
        LK.Sclose(st.wicFd)
        st.wicFd = _qb_in(
            _qb_written(w -> LK.qlfPutString("/q/./r.pl", LK.STR_NOLEN, w))[2]
        )
        @test String(LK.sym_text(LK.loadFileName(ld, st))) == "/q/r.pl"
        LK.Sclose(st.wicFd)
        st.wicFd = _qb_in(UInt8[0x8a])                      # length 5, then the end of the file
        @test LK.loadFileName(ld, st) === nothing
        @test qlf_error_text(ld) == "Invalid QLF file name"
        LK.Sclose(st.wicFd)
        st.wicFd = _qb_in(_qb_written(w -> LK.qlfPutInt64(Int64(LK.PATH_MAX) + 1, w))[2])
        @test LK.loadFileName(ld, st) === nothing
        @test qlf_error_text(ld) == "Invalid QLF file name"
        LK.Sclose(st.wicFd)
    end
end

@testset "qlfSourceInfo / qlfFilesInfo (pl-qlf.c:3360, 3587): source/2, include/2, dependency/2 of the index" begin
    gd, ld = _qb_db(_R)
    mktempdir() do d0
        d = realpath(d0)
        file = joinpath(d, "x.qlf")
        big = typemax(UInt64)
        entries = [
            ('F', "/s/a.pl", UInt64(0x1234)),
            ('L', "/s/b.pl", UInt64(0)),
            ('D', "/s/c.pl", big)
        ]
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
        # a number of files no file holds (the bits of -1)
        neg = vcat(_QB_MAGIC, _qb_written(w -> LK.qlfPutString(file, LK.STR_NOLEN, w))[2],
            _qb_written(w -> LK.qlfPut4BytesInt(typemax(UInt32), w))[2])
        st = _qb_reader(neg)
        LK.pushPathTranslation(ld, st, file, 0)
        @test !LK.qlfFilesInfo(ld, st, LK.PL_new_term_ref(ld))
        LK.PL_clear_exception(ld)
        LK.Sclose(st.wicFd)
        # a count that seeks before the start of the file
        short = vcat(_QB_MAGIC, _qb_written(w -> LK.qlfPutString(file, LK.STR_NOLEN, w))[2],
            _qb_written(w -> LK.qlfPut4BytesInt(UInt32(1000), w))[2])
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
        # a file saved under another path (audit D-1583): qlfInfo pushes the translation with the file's load name, not as a directory
        # (flags 0, so the `y.qlf`/`x.qlf` of the two names do not stay in the directories), the source name is moved to where the file
        # is loaded from, and the pop reports the rewritten path to `$translated_source/2` (not defined in an unbooted database: a message)
        mkpath(joinpath(d, "new", "sub"))
        movedq = joinpath(d, "new", "sub", "x.qlf")
        write(movedq, _qb_qlf("/old/sub/y.qlf", [('F', "/old/sub/a.pl", UInt64(1))]))
        nmsg = length(ld.messages)
        l = LK.PL_new_term_ref(ld)
        @test LK.qlfInfo(ld, movedq, 0, 0, 0, 0, 0, l, Int(LK.Q_FILES))
        got, isnil = _qb_list(ld, l)
        @test isnil && length(got) == 1
        @test got[1][2] == joinpath(d, "new", "sub", "a.pl")
        @test length(ld.messages) > nmsg
        LK.PL_clear_exception(ld)
        # a header that is not compatible: false, an exception
        bad = joinpath(d, "bad.qlf")
        write(bad, codeunits("not a qlf file\n"))
        @test !LK.qlfInfo(ld, bad, 0, 0, 0, 0, 0, LK.PL_new_term_ref(ld), Int(LK.Q_FILES))
        LK.PL_clear_exception(ld)
        # an entry of a file saved before version 72 has no hash: 0
        old = vcat(
            codeunits("SWI-Prolog .qlf file\n\0"),
            UInt8[0x08, 0x81, 0x12, 0x32, 0x4e, 0x71, 0x91]
        )  # version 68
        _, rest = _qb_written() do w
            LK.qlfPutString(file, LK.STR_NOLEN, w)
            LK.Sputc(Int('F'), w)
            LK.qlfPutString("/s/o.pl", LK.STR_NOLEN, w)
        end
        body = vcat(old, rest)
        off = UInt32(
            length(old) +
            length(_qb_written(w -> LK.qlfPutString(file, LK.STR_NOLEN, w))[2])
        )
        full = vcat(
            body,
            _qb_written(
                w -> (LK.qlfPut4BytesInt(off, w); LK.qlfPut4BytesInt(UInt32(1), w))
            )[2]
        )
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
_qx_atom(name::String) =
    _qx_bytes(w -> (LK.Sputc(LK.XR_ATOM, w); LK.qlfPutString(name, LK.STR_NOLEN, w)))

"The XR entry XR_FUNCTOR of `name/arity`: the code, the atom of the name, the arity."
_qx_functor(name::String, arity::Integer) = vcat(
    UInt8[UInt8(LK.XR_FUNCTOR)], _qx_atom(name),
    _qx_bytes(w -> LK.qlfPutInt64(Int64(arity), w))
)

"The XR entry XR_REF to `id` (qlfPutUInt32)."
_qx_ref(id::Integer) =
    _qx_bytes(w -> (LK.Sputc(LK.XR_REF, w); LK.qlfPutUInt32(UInt32(id), w)))

"A byte vector of the codes `cs` (Int or Char)."
_qx_code(cs...) = UInt8[UInt8(c) for c in cs]

"A state of `_R` reading `bytes`, with a load state that moved nothing and a fresh XR table."
function _qx_state(bytes::Vector{UInt8}; version::Int=72)
    st = LK.wic_state{_R}()
    # a FILE stream, as the loader's own (Sopen_file "rbr", pl-qlf.c:1683): Stell of a Sopen_string stream is -1 upstream (no seek function, no position)
    path = joinpath(_QB_DIR, "x$(_QB_COUNT[] += 1).qlf")
    write(path, bytes)
    st.wicFd, _ = LK.Sopen_file(path, "rbr")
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

"The fatal error `f` ends the process with in the engine `ld` (`fatal_text`)."
_qx_msg(ld, f) = fatal_text(f, ld)

"The message of the `qlf_format_error` that `f` raises in `ld` (`qlf_error_text`)."
_qx_err(ld, f) = (f(); qlf_error_text(ld))

"A reader's state on the open stream `s`, for `getAtom`."
function _qx_on(s)
    st = LK.wic_state{_R}()
    st.wicFd = s
    st.wicFile = "x.qlf"
    return st
end

@testset "pushXrIdTable / storeXrId / lookupXrId / popXrIdTable (pl-qlf.c:349-417): ids 1..7 in the preallocated block, then doubling blocks" begin
    _, ld = _qb_db(_R)
    st = LK.wic_state{_R}()
    LK.pushXrIdTable(st)
    t1 = st.XR
    @test t1.id == 0 && t1.previous === nothing
    for id in (1, 2, 3, 4, 7, 8, 15, 16, 40)           # the borders: MSB(id) = 0, 1, 1, 2, 2, 3, 3, 4, 5
        LK.storeXrId(st, UInt32(id), UInt64(1000 + id))
    end
    for id in (1, 2, 3, 4, 7, 8, 15, 16, 40)
        @test LK.lookupXrId(ld, st, UInt32(id)) == UInt64(1000 + id)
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
    @test LK.lookupXrId(ld, st, UInt32(1)) == UInt64(5)
    LK.popXrIdTable(ld, st)
    @test st.XR === t1 && LK.lookupXrId(ld, st, UInt32(1)) == UInt64(1001)
    LK.popXrIdTable(ld, st)
    @test st.XR === nothing
end

@testset "_xr_ptr2word / _xr_word2ptr: a pointer is its key, NULL the word 0, the object comes back" begin
    st = LK.wic_state{_R}()
    LK.pushXrIdTable(st)
    @test LK._xr_ptr2word(st, nothing) == UInt64(0)
    @test LK._xr_word2ptr(st, UInt64(0)) === nothing
    p = LK.PL_blob_t(UInt32(0), "xr_a")                  # the table holds blob types, modules, procedures and source files
    w = LK._xr_ptr2word(st, p)
    @test w != 0 && (w & 3) == 0                        # not a constant word (savedXRConstant's `w & 3 != 0`)
    @test LK._xr_word2ptr(st, w) === p
    @test LK._xr_ptr2word(st, p) == w                   # the same object, the same word
    @test LK._xr_ptr2word(st, LK.PL_blob_t(UInt32(0), "xr_b")) != w   # another object, another word
    @test_throws KeyError LK._xr_word2ptr(st, w + 4)    # a word no entry made
end

@testset "qlfLoadError (pl-qlf.c): a qlf_format_error, `Invalid QLF record at N`" begin
    st = _qx_state(UInt8[1, 2, 3])
    LK.Sgetc(st.wicFd)
    LK.Sgetc(st.wicFd)
    _, ld = _qb_db(_R)
    @test !LK.qlfLoadError(ld, st)
    @test qlf_error_text(ld) == "Invalid QLF record at 2"           # Stell after two bytes
    @test st.read_error
end

@testset "getAtom / _qlf_record_atom! (pl-qlf.c:525-559): the length, the bytes, the text atom; its symbol is recorded" begin
    gd, ld = _qb_db(_R)
    s = _qb_in(_qx_bytes(w -> LK.qlfPutString("hello", LK.STR_NOLEN, w)))
    w = LK.getAtom(ld, _qx_on(s), nothing)
    @test w == LK.lookupAtom(ld.atoms, Vector{UInt8}(codeunits("hello")))       # one atom per text
    @test _qx_text(ld, w) == "hello"                    # the symbol was recorded for readers
    # the same text again: the same word
    s = _qb_in(_qx_bytes(w -> LK.qlfPutString("hello", LK.STR_NOLEN, w)))
    @test LK.getAtom(ld, _qx_on(s), nothing) == w
    # a text with the character 0 is an atom like any other: its symbol is recorded, the 0 escaped (NUL-ATOM-1)
    z = _qb_in(_qx_bytes(w -> LK.qlfPutString(UInt8[0x61, 0x00, 0x62], UInt(3), w)))
    wz = LK.getAtom(ld, _qx_on(z), nothing)
    @test _qx_text(ld, wz) == "a\0b"
    @test wz == LK.lookupAtom(ld.atoms, UInt8[0x61, 0x00, 0x62], 3)
    # the empty atom
    e = _qb_in(_qx_bytes(w -> LK.qlfPutString("", LK.STR_NOLEN, w)))
    @test _qx_text(ld, LK.getAtom(ld, _qx_on(e), nothing)) == ""
    # a stream that ends before its `len` bytes: the word 0 and the error
    short = _qb_in(_qx_bytes(w -> (LK.qlfPutInt64(Int64(5), w); LK.Sputc(Int('a'), w))))
    @test LK.getAtom(ld, _qx_on(short), nothing) == 0
    @test qlf_error_text(ld) == "Truncated QLF atom"
    # a blob type: the atom is of that type, not the text atom (the same bytes, another atom)
    b = _qb_in(_qx_bytes(w -> LK.qlfPutString("hello", LK.STR_NOLEN, w)))
    wb = LK.getAtom(ld, _qx_on(b), LK.ucs_atom)
    @test wb != w && LK.atomValue(ld.atoms, wb).type === LK.ucs_atom
end

@testset "getBlobType (pl-qlf.c:562-570): the registered type of that name, NULL otherwise" begin
    gd, ld = _qb_db(_R)
    s = _qb_in(_qx_bytes(w -> LK.qlfPutString("text", LK.STR_NOLEN, w)))
    @test LK.getBlobType(ld, s) === LK.text_atom
    s = _qb_in(_qx_bytes(w -> LK.qlfPutString("no_such_blob_type", LK.STR_NOLEN, w)))
    @test LK.getBlobType(ld, s) === nothing
    s = _qb_in(UInt8[])                                  # no string at all: NULL, the error on the stream
    @test LK.getBlobType(ld, s) === nothing && LK.Sferror(s) != 0
end

@testset "loadXR / loadXRc (pl-qlf.c:710-889): the entries, the ids they take, XR_REF" begin
    gd, ld = _qb_db(_R)
    # XR_ATOM takes the id 1; XR_REF 1 answers the same word with no new id
    st = _qx_state(vcat(_qx_atom("ab"), _qx_ref(1)))
    w = LK.loadXR(ld, st)
    @test _qx_text(ld, w) == "ab" && st.XR.id == 1 && LK.lookupXrId(ld, st, UInt32(1)) == w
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
    st = _qx_state(
        vcat(_qx_code(LK.XR_INT), _qx_bytes(w -> LK.qlfPutInt64(Int64(-5), w)),
            _qx_code(LK.XR_INT), _qx_bytes(w -> LK.qlfPutInt64(Int64(1) << 62, w)))
    )
    @test LK.PL_get_int64(ld, _qx_slot(ld, LK.loadXR(ld, st))) == -5
    @test LK.PL_get_int64(ld, _qx_slot(ld, LK.loadXR(ld, st))) == Int64(1) << 62
    @test st.XR.id == 0
    # XR_FLOAT: eight bytes, least significant first; a NaN of any payload is the canonical NaN (put_double)
    st = _qx_state(
        vcat(_qx_code(LK.XR_FLOAT), _qx_bytes(w -> LK.qlfPutDouble(2.5, w)),
            _qx_code(LK.XR_FLOAT),
            _qx_bytes(w -> LK.qlfPutDouble(reinterpret(Float64, 0x7ff8000000000001), w)))
    )
    @test LK.PL_get_float_ex(ld, _qx_slot(ld, LK.loadXR(ld, st))) == 2.5
    @test isnan(LK.PL_get_float_ex(ld, _qx_slot(ld, LK.loadXR(ld, st))))
    # put_double stores 1.5NaN for any NaN: a NaN of another payload or sign is read back with the very bits of the canonical NaN (audit D-1583)
    st = _qx_state(
        vcat(_qx_code(LK.XR_FLOAT), _qx_bytes(w -> LK.qlfPutDouble(NaN, w)),
            _qx_code(LK.XR_FLOAT),
            _qx_bytes(w -> LK.qlfPutDouble(reinterpret(Float64, 0x7ff8000000000001), w)),
            _qx_code(LK.XR_FLOAT),
            _qx_bytes(w -> LK.qlfPutDouble(reinterpret(Float64, 0xfff8000000000123), w)))
    )
    nanbits(st) =
        reinterpret(UInt64, LK.PL_get_float_ex(ld, _qx_slot(ld, LK.loadXR(ld, st))))
    canon = nanbits(st)
    @test canon == reinterpret(UInt64, LK.PL_nan())
    @test nanbits(st) == canon
    @test nanbits(st) == canon
    # XR_STRING: the length and the bytes as a Prolog string; XR_STRING_UTF8: a count of code points
    st = _qx_state(
        vcat(_qx_code(LK.XR_STRING),
            _qx_bytes(w -> LK.qlfPutString("abc", LK.STR_NOLEN, w)),
            _qx_code(LK.XR_STRING_UTF8),
            _qx_bytes(w -> LK.qlfPutStringW(UInt32[0x20ac, 0x61], UInt(2), w)))
    )
    @test LK.PL_get_string(ld, _qx_slot(ld, LK.loadXR(ld, st))) == codeunits("abc")
    # PL_get_string answers NULL for a wide string (getCharsString, pl-fli.c:2107-2122), and "€a" has U+20AC: read it as wide text
    @test LK.PL_get_string(ld, _qx_slot(ld, LK.loadXR(ld, st))) === nothing
    st = _qx_state(
        vcat(_qx_code(LK.XR_STRING_UTF8),
            _qx_bytes(w -> LK.qlfPutStringW(UInt32[0x20ac, 0x61], UInt(2), w)))
    )
    @test LK.PL_get_wchars(ld, _qx_slot(ld, LK.loadXR(ld, st)), UInt32(LK.CVT_STRING)) ==
        UInt32[0x20ac, 0x61]
    # XR_FUNCTOR takes its id BEFORE its name's entry: the functor is 1, the atom 2
    st = _qx_state(
        vcat(_qx_code(LK.XR_FUNCTOR), _qx_atom("foo"),
            _qx_bytes(w -> LK.qlfPutInt64(Int64(2), w)),
            _qx_ref(1), _qx_ref(2))
    )
    f = LK.loadXR(ld, st)
    @test _qx_text(ld, LK.nameFunctor(ld.functors, f)) == "foo" &&
        LK.arityFunctor(ld.functors, f) == 2
    @test LK.lookupXrId(ld, st, UInt32(1)) == f && st.XR.id == 2
    @test LK.loadXR(ld, st) == f
    @test _qx_text(ld, LK.loadXR(ld, st)) == "foo"
    # XR_MODULE: the module of that name (an entry of the table of the database), a pointer word
    st = _qx_state(vcat(_qx_code(LK.XR_MODULE), _qx_atom("qmod")))
    wm = LK.loadXR(ld, st)
    @test LK._xr_word2ptr(st, wm) ===
        LK.lookupModule(LK._query_gd(ld), LK.mk_sym(_R, :qmod))
    # XR_PRED: functor, then module; the procedure foo/2 of that module
    st = _qx_state(
        vcat(_qx_code(LK.XR_PRED, LK.XR_FUNCTOR), _qx_atom("foo"),
            _qx_bytes(w -> LK.qlfPutInt64(Int64(2), w)),
            _qx_code(LK.XR_MODULE), _qx_atom("qmod"))
    )
    wp = LK.loadXR(ld, st)
    m = LK.lookupModule(LK._query_gd(ld), LK.mk_sym(_R, :qmod))
    @test LK._xr_word2ptr(st, wp) === LK.lookupProcedure(LK.mk_sym(_R, :foo), 2, m)
    @test st.XR.id == 5                                     # pred 1, functor 2, atom foo 3, module 4, atom qmod 5
end

@testset "loadXRc XR_FILE (pl-qlf.c:853-885): 'u' 's' 'U' 'S' a source file, '-' none; the first sight sets mtime, system, isfile" begin
    gd, ld = _qb_db(_R)
    file(c, name, time) = vcat(
        _qx_code(LK.XR_FILE, c),
        _qx_atom(name),
        _qx_bytes(w -> LK.qlfPutDouble(time, w))
    )
    st = _qx_state(
        vcat(file('u', "/q/u.pl", 11.5), file('s', "/q/s.pl", 12.5),
            file('U', "/q/U.pl", 13.5),
            file('S', "/q/S.pl", 14.5), file('s', "/q/u.pl", 99.0),
            _qx_code(LK.XR_FILE, '-'))
    )
    sfs = [LK._xr_word2ptr(st, LK.loadXR(ld, st)) for _ in 1:4]
    # (system, isfile) = (c is s or S, c is s or u): the C text's two `!!(...)`
    @test [(sf.system, sf.isfile) for sf in sfs] ==
        [(false, true), (true, true), (false, false), (true, false)]
    @test [sf.mtime for sf in sfs] == [11.5, 12.5, 13.5, 14.5]
    @test [sf.count for sf in sfs] == [1, 1, 1, 1]
    # the file seen again: the same SourceFile, the count one more, the first mtime kept (it is no longer 0.0)
    again = LK._xr_word2ptr(st, LK.loadXR(ld, st))
    @test again === sfs[1] && again.count == 2 && again.mtime == 11.5 &&
        again.system == false
    # '-' is no file: the word 0
    @test LK.loadXR(ld, st) == UInt64(0)
    # any other byte: fatalError "Illegal XR file index N: c"
    st = _qx_state(_qx_code(LK.XR_FILE, 'z'))
    @test _qx_err(ld, () -> LK.loadXR(ld, st)) == "Invalid QLF source file tag 122"
end

@testset "loadXRc errors (pl-qlf.c:884-889): an unknown code, `Illegal XR entry at index N: code`" begin
    gd, ld = _qb_db(_R)
    st = _qx_state(_qx_code(99))
    @test _qx_err(ld, () -> LK.loadXR(ld, st)) == "Illegal QLF symbol tag 99"
    st = _qx_state(_qx_code(LK.XR_NULL + 1))                # the first code past the table
    @test _qx_err(ld, () -> LK.loadXR(ld, st)) == "Illegal QLF symbol tag 15"
end

@testset "XR_BLOB_TYPE / XR_BLOB / getBlob (pl-qlf.c:890-907): the type is an entry, the blob its data" begin
    gd, ld = _qb_db(_R)
    # a blob of the text type: getAtom with that type, the same atom as the text atom of the bytes
    st = _qx_state(
        vcat(_qx_code(LK.XR_BLOB_TYPE),
            _qx_bytes(w -> LK.qlfPutString("text", LK.STR_NOLEN, w)),
            _qx_code(LK.XR_BLOB), _qx_ref(1),
            _qx_bytes(w -> LK.qlfPutString("xyz", LK.STR_NOLEN, w)))
    )
    wt = LK.loadXR(ld, st)
    @test LK._xr_word2ptr(st, wt) === LK.text_atom
    wb = LK.loadXR(ld, st)
    @test wb == LK.lookupAtom(ld.atoms, Vector{UInt8}(codeunits("xyz"))) && st.XR.id == 2
    # a wide text blob: loadUCSAtom is qlfGetStringW then lookupUCSAtom
    ucs = LK.lookupUCSAtom(ld.atoms, UInt32[0x20ac, 0x42])       # registers the type
    st = _qx_state(
        vcat(_qx_code(LK.XR_BLOB_TYPE),
            _qx_bytes(w -> LK.qlfPutString("ucs_text", LK.STR_NOLEN, w)),
            _qx_code(LK.XR_BLOB), _qx_ref(1),
            _qx_bytes(w -> LK.qlfPutStringW(UInt32[0x20ac, 0x42], UInt(2), w)))
    )
    @test LK._xr_word2ptr(st, LK.loadXR(ld, st)) === LK.ucs_atom
    @test LK.loadXR(ld, st) == ucs
    # a blob type nobody registered is the NULL type (the word 0): a Julia error where upstream dereferences NULL
    st = _qx_state(
        vcat(_qx_code(LK.XR_BLOB_TYPE),
            _qx_bytes(w -> LK.qlfPutString("no_such_blob_type", LK.STR_NOLEN, w)),
            _qx_code(LK.XR_BLOB), _qx_ref(1))
    )
    @test LK.loadXR(ld, st) == UInt64(0)
    @test startswith(_qx_err(ld, () -> LK.loadXR(ld, st)), "Invalid QLF record at ")
end

@testset "qlfLoadSource (pl-qlf.c:1936-1952): name, hash (since 72), mtime, type -> (name, mtime, system, isfile)" begin
    gd, ld = _qb_db(_R)
    src(c; hash=true) = vcat(_qx_bytes(w -> LK.qlfPutString("/s/x.pl", LK.STR_NOLEN, w)),
        hash ? _qx_bytes(w -> LK.qlfPutInt64(Int64(77), w)) : UInt8[],
        _qx_bytes(w -> LK.qlfPutDouble(12.5, w)), _qx_code(c), _qx_code(0x55))
    for (c, sys, isf) in
        (('s', true, true), ('S', true, false), ('u', false, true), ('U', false, false))
        st = _qx_state(src(c))
        name, time, system, isfile = LK.qlfLoadSource(ld, st)
        @test String(LK.sym_text(name)) == "/s/x.pl" && time == 12.5 && system == sys &&
            isfile == isf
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
    new = vcat(s("/s/f.pl"), _qx_bytes(w -> LK.qlfPutInt64(Int64(5), w)), s("/s/o.pl"),
        s("/s/p.pl"),
        _qx_bytes(w -> LK.qlfPutInt32(Int32(42), w)),
        _qx_bytes(w -> LK.qlfPutDouble(1.5, w)))
    st = _qx_state(vcat(new, _qx_code(0x55)))
    @test LK.loadInclude(ld, st, true)
    @test LK.Sgetc(st.wicFd) == 0x55
    # version 68: owner, path, line, file are XR entries, the line between the path and the file
    old = vcat(_qx_atom("o"), _qx_atom("p"), _qx_bytes(w -> LK.qlfPutInt32(Int32(42), w)),
        _qx_atom("f"),
        _qx_bytes(w -> LK.qlfPutDouble(1.5, w)))
    st = _qx_state(vcat(old, _qx_code(0x55)); version=68)
    @test LK.loadInclude(ld, st, true)
    @test LK.Sgetc(st.wicFd) == 0x55 && st.XR.id == 3
    # version 70 is the first with file names (`saved_version >= 70`): the layout of the later versions without the hash that only 72 has
    new70 = vcat(s("/s/f.pl"), s("/s/o.pl"), s("/s/p.pl"),
        _qx_bytes(w -> LK.qlfPutInt32(Int32(42), w)),
        _qx_bytes(w -> LK.qlfPutDouble(1.5, w)))
    st = _qx_state(vcat(new70, _qx_code(0x55)); version=70)
    @test LK.loadInclude(ld, st, true)
    @test LK.Sgetc(st.wicFd) == 0x55 && st.XR.id == 0
    # without skip the `'$included'/4` fact is asserted: the testset of QLFB5 below runs that branch on a booted database
    # qlfLoadIncludes: 'L' and 'I' entries until 'Q'; with nothing before 'Q' it stops at once
    st = _qx_state(vcat(_qx_code('L'), new, _qx_code('L'), new, _qx_code('Q', 0x55)))
    @test LK.qlfLoadIncludes(ld, st, true)
    @test LK.Sgetc(st.wicFd) == 0x55
    st = _qx_state(vcat(_qx_code('Q', 0x55)))
    LK.qlfLoadIncludes(ld, st, true)
    @test LK.Sgetc(st.wicFd) == 0x55
    st = _qx_state(vcat(_qx_code('I'), old, _qx_code('Q', 0x55)); version=68)
    LK.qlfLoadIncludes(ld, st, true)
    @test LK.Sgetc(st.wicFd) == 0x55
    # any other byte is qlfLoadError
    st = _qx_state(_qx_code('Z'))
    @test occursin(
        "Invalid QLF record at 1", _qx_err(ld, () -> LK.qlfLoadIncludes(ld, st, true))
    )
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

"Whether the list `l` ends in `[]` (a list left open by its writer ends in an unbound tail)."
function _qx_closed(ld, l::Int)
    h = LK.PL_new_term_ref(ld)
    t = LK.PL_copy_term_ref(ld, l)
    while LK.PL_get_list(ld, t, h, t)
    end
    return LK.PL_get_nil(ld, t)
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
        _qx_code('S'), _qx_atom("sup"), ent(2; name="foo"), ent(3; name="bar"),
        _qx_code('X', 0x55))
    st = _qx_state(body)
    m = LK.PL_new_term_ref(ld)
    @test LK.qlfModuleInfo(ld, st, m)
    d, tag = _qx_dict(ld, m)
    @test Set(keys(d)) == Set(["module", "class", "exports"])          # no source: dlen 3, no `file` key
    @test tag == LK._atom_word!(ld, LK.mk_sym(_R, Symbol("#")))        # ATOM_dyndict is the text `#`
    @test String(LK.sym_text(LK.PL_get_atom(ld, d["module"]))) == "mm"
    @test String(LK.sym_text(LK.PL_get_atom(ld, d["class"]))) == "system"
    @test _qx_pis(ld, d["exports"]) == [("/", "foo", 2), ("/", "bar", 3)]
    @test _qx_closed(ld, d["exports"])                                  # PL_unify_nil(extail): the export list ends in []
    @test LK.Sgetc(st.wicFd) == 0x55                                    # read up to and with the 'X'
    # a source ('F': name, hash, mtime, type, then the line) adds `file`; class and exports absent: an unbound class, `[]` exports
    src = vcat(_qx_bytes(w -> LK.qlfPutString("/s/m.pl", LK.STR_NOLEN, w)),
        _qx_bytes(w -> LK.qlfPutInt64(Int64(9), w)),
        _qx_bytes(w -> LK.qlfPutDouble(3.5, w)), _qx_code('s'),
        _qx_bytes(w -> LK.qlfPutInt32(Int32(7), w)))
    st = _qx_state(
        vcat(_qx_code('Q', 'M'), _qx_atom("mm"), _qx_code('F'), src, _qx_code('X'))
    )
    m = LK.PL_new_term_ref(ld)
    @test LK.qlfModuleInfo(ld, st, m)
    d, _ = _qx_dict(ld, m)
    @test Set(keys(d)) == Set(["module", "class", "exports", "file"])
    @test String(LK.sym_text(LK.PL_get_atom(ld, d["file"]))) == "/s/m.pl"
    @test LK.PL_is_variable(ld, d["class"]) &&
        _qx_pis(ld, d["exports"]) == Tuple{String, String, Int}[]
    @test _qx_closed(ld, d["exports"])                                  # no export: `[]`, not an unbound variable
    # includes before the module are skipped: 'L' entries, then 'Q'
    inc = vcat(_qx_bytes(w -> LK.qlfPutString("/s/f.pl", LK.STR_NOLEN, w)),
        _qx_bytes(w -> LK.qlfPutInt64(Int64(5), w)),
        _qx_bytes(w -> LK.qlfPutString("/s/o.pl", LK.STR_NOLEN, w)),
        _qx_bytes(w -> LK.qlfPutString("/s/p.pl", LK.STR_NOLEN, w)),
        _qx_bytes(w -> LK.qlfPutInt32(Int32(42), w)),
        _qx_bytes(w -> LK.qlfPutDouble(1.5, w)))
    st = _qx_state(
        vcat(_qx_code('L'), inc, _qx_code('Q', 'M'), _qx_atom("mm"), _qx_code('-', 'X'))
    )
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
    for bad in
        (_qx_code('Q', 'Z'), vcat(_qx_code('Q', 'M'), _qx_atom("mm"), _qx_code('Z')),
        vcat(_qx_code('Q', 'M'), _qx_atom("mm"), _qx_code('-', 'Z')))
        st = _qx_state(bad)
        @test occursin(
            "Invalid QLF record at ",
            _qx_err(ld, () -> LK.qlfModuleInfo(ld, st, LK.PL_new_term_ref(ld)))
        )
    end
    # through qlfInfo with Q_MODULE: the header is checked, the saved path read, the XR table pushed and popped, the stream closed
    mktempdir() do d0
        dir = realpath(d0)
        file = joinpath(dir, "m.qlf")
        write(
            file,
            vcat(_QB_MAGIC, _qx_bytes(w -> LK.qlfPutString(file, LK.STR_NOLEN, w)), body)
        )
        mi = LK.PL_new_term_ref(ld)
        @test LK.qlfInfo(ld, file, 0, 0, 0, 0, 0, 0, Int(LK.Q_MODULE), mi)
        d, _ = _qx_dict(ld, mi)
        @test Set(keys(d)) == Set(["module", "class", "exports"])
        @test String(LK.sym_text(LK.PL_get_atom(ld, d["module"]))) == "mm"
        # a file with a source and no module: false
        write(
            file,
            vcat(
                _QB_MAGIC,
                _qx_bytes(w -> LK.qlfPutString(file, LK.STR_NOLEN, w)),
                _qx_code('Q', 'F')
            )
        )
        @test !LK.qlfInfo(
            ld, file, 0, 0, 0, 0, 0, 0, Int(LK.Q_MODULE), LK.PL_new_term_ref(ld)
        )
        # not a QLF file: false, an exception
        write(file, codeunits("not a qlf file\n"))
        @test !LK.qlfInfo(
            ld, file, 0, 0, 0, 0, 0, 0, Int(LK.Q_MODULE), LK.PL_new_term_ref(ld)
        )
        LK.PL_clear_exception(ld)
    end
end

# ---- QLFB5, the load side of pl-qlf.c (1029-1167, 1407-1421, 1771-1779, 1975-2227, 914-990) and pl-proc.c importDefinitionModule -------------
# A state file is built by hand from QLF2A's writers; the expected values are the C text's at the pin 18168e62, a comment per row naming the
# logic. UNVERIFIED on the kernel: the gate decides (nothing here was run when it was written). Rows that run a directive, a part, an include
# or a warning use the BOOTED database (`$run_initialization/2`, `print_message/2` and `'$included'/4` come from boot/init.pl).

_q5_i32(n) = _qx_bytes(w -> LK.qlfPutInt32(Int32(n), w))
_q5_u32(n) = _qx_bytes(w -> LK.qlfPutUInt32(UInt32(n), w))
_q5_i64(n) = _qx_bytes(w -> LK.qlfPutInt64(Int64(n), w))
"An XR_INT entry."
_q5_int(n) = vcat(_qx_code(LK.XR_INT), _q5_i64(n))
"An XR_FUNCTOR entry (always a new id: no XR_REF is used with these rows)."
_q5_func(name, ar) = vcat(_qx_code(LK.XR_FUNCTOR), _qx_atom(name), _q5_i64(ar))
"A compound term of the state file: `t`, the functor entry, the arguments."
_q5_cmp(name, args...) = vcat(_qx_code('t'), _q5_func(name, length(args)), args...)
"""An XR_FUNCTOR entry dict/N: its name is the reserved symbol `dict` (an XR_BLOB of the type `reserved_symbol`, as pl-qlf.c saves `ATOM_dict`;
a TEXT atom `dict` is another atom, and `resort_dicts_in_term` and the CA1_FUNC operand look for `ATOM_dict`)."""
_q5_dictfunc(ar) =
    vcat(
        _qx_code(LK.XR_FUNCTOR),
        _qx_code(LK.XR_BLOB),
        _qx_code(LK.XR_BLOB_TYPE),
        _qx_bytes(w -> LK.qlfPutString("reserved_symbol", LK.STR_NOLEN, w)),
        _qx_bytes(w -> LK.qlfPutString("dict", LK.STR_NOLEN, w)),
        _q5_i64(ar)
    )
"A dict term of the state file: `t`, the functor dict/N, the arguments."
_q5_dict(args...) = vcat(_qx_code('t'), _q5_dictfunc(length(args)), args...)
"A variable of the term: `v` and its number."
_q5_var(i) = vcat(_qx_code('v'), _q5_i32(i))
"The term record of a directive or a clause: the variable count, then the term."
_q5_term(nvars, body) = vcat(_q5_i32(nvars), body)
"A directive statement: `D`, the line, the term."
_q5_dir(line, term) = vcat(_qx_code('D'), _q5_i32(line), term)
"A source entry (qlfLoadSource): name, hash (version 72), mtime 12.5, the type letter `c`."
_q5_src(name, c) = vcat(_qx_bytes(w -> LK.qlfPutString(name, LK.STR_NOLEN, w)), _q5_i64(0),
    _qx_bytes(w -> LK.qlfPutDouble(12.5, w)), _qx_code(c))
"An XR_PRED entry of `name/ar` in the module `mod`."
_q5_pred(name, ar, mod) =
    vcat(_qx_code(LK.XR_PRED), _q5_func(name, ar), _qx_code(LK.XR_MODULE), _qx_atom(mod))
"The directive `assertz(qd_ran(n))`."
_q5_assertz(n) = _q5_term(0, _q5_cmp("assertz", _q5_cmp("qd_ran", _q5_int(n))))
"The header of a state file saved as `path`: the state magic, a NUL, the version and the VM signature of `_QB_MAGIC`, the saved path."
_q5_hdr(path) = vcat(
    codeunits(LK.saveMagic),
    UInt8[0],
    _QB_MAGIC[23:end],
    _qx_bytes(w -> LK.qlfPutString(path, LK.STR_NOLEN, w))
)
_q5_atom(s) = LK.mk_sym(_R, Symbol(s))
"Terms are compared through the interface, never with `==` (the alternative term types refuse it)."
_q5_same(a, b) = LK.compareStandard(a, b, true) == 0
_q5_same(a::AbstractVector, b::AbstractVector) =
    length(a) == length(b) && all(_q5_same(x, y) for (x, y) in zip(a, b))
_q5_text(w) = String(LK.sym_text(w))

"A BOOTED database whose `qd_ran/1` is dynamic, with the message collector installed and an open foreign frame."
function _q5_db()
    db = _RDB()
    LK.setDynamicDefinition!(LK.lookupProcedure(_rs(:qd_ran), 1, db.user).definition, true)
    # else a warning switches the tracer on, as in swipl, and it reads its command from the process's standard input
    LK.clearPrologFlagMask!(db.ld, LK.PLFLAG_DEBUG_ON_ERROR)
    LK.PL_open_foreign_frame(db.ld)
    lk_install_message_collector!(db.gd, db.ld)
    lk_take_messages!(db.ld)
    return db
end
"The `qd_ran(N)` facts the directives asserted, as canonical texts, sorted."
_q5_ran(db) = sort!([t for (t, _) in _rcall(db, _rf("qd_ran", _rv(1)))])
"The canonical texts of the messages collected since the last call."
_q5_msgs(ld) = [_rcanonical(t) for (_, t) in lk_take_messages!(ld)]

"The words of the dict term reference `t`: the tag, then each value and key (pl-dict.c layout)."
function _q5_dictwords(ld, t::Int)
    _, w, _ = LK._deref_loc(ld, -(t + 1))
    f = LK.valPtr(w)
    return [ld.gstack[f + i] for i in 1:LK.arityFunctor(ld.functors, ld.gstack[f])]
end

@testset "loadQlfTerm / do_load_qlf_term (pl-qlf.c:914-990): variables shared by number, compounds, atomic entries, dicts resorted" begin
    gd, ld = _qb_db(_R)
    atomof(r) = _q5_text(LK.PL_get_atom(ld, r))
    arg(n, t) = (a=LK.PL_new_term_ref(ld); LK._PL_get_arg(ld, n, t, a); a)
    # f(A, A, a, 7, g(A)), one variable: `v 0` first puts the variable, the later ones unify with it
    body = _q5_cmp(
        "f", _q5_var(0), _q5_var(0), _qx_atom("a"), _q5_int(7), _q5_cmp("g", _q5_var(0))
    )
    st = _qx_state(vcat(_q5_term(1, body), _qx_code(0x55)))
    t = LK.PL_new_term_ref(ld)
    @test LK.loadQlfTerm(ld, st, t)
    name, arity = LK.PL_get_name_arity(ld, t)
    @test _q5_text(name) == "f" && arity == 5
    @test LK.Sgetc(st.wicFd) == 0x55                        # exactly the record was read
    @test atomof(arg(3, t)) == "a" && LK.PL_get_int64(ld, arg(4, t)) == 7
    @test LK.PL_unify_atom(ld, arg(1, t), _q5_atom(:zz))
    @test atomof(arg(2, t)) == "zz"                         # the second `v 0` is the same variable
    @test atomof(arg(1, arg(5, t))) == "zz"                 # and so is the one inside g
    # f(A, B, B), two variables: the first argument is independent of the other two
    st = _qx_state(_q5_term(2, _q5_cmp("f", _q5_var(0), _q5_var(1), _q5_var(1))))
    t = LK.PL_new_term_ref(ld)
    @test LK.loadQlfTerm(ld, st, t)
    @test LK.PL_unify_atom(ld, arg(2, t), _q5_atom(:qq))
    @test atomof(arg(3, t)) == "qq" && LK.PL_is_variable(ld, arg(1, t))
    # an atomic entry alone is the term; XR_NULL as the atomic entry, or as the functor of a compound, is false
    st = _qx_state(_q5_term(0, _q5_int(7)))
    t = LK.PL_new_term_ref(ld)
    @test LK.loadQlfTerm(ld, st, t) && LK.PL_get_int64(ld, t) == 7
    st = _qx_state(_q5_term(0, _qx_code(LK.XR_NULL)))
    @test !LK.loadQlfTerm(ld, st, LK.PL_new_term_ref(ld))
    st = _qx_state(_q5_term(0, _qx_code('t', LK.XR_NULL)))
    @test !LK.loadQlfTerm(ld, st, LK.PL_new_term_ref(ld))
    # a dict saved with its keys in the other order is resorted: both streams give the same words (dict/5: tag, value, key, value, key)
    da = _q5_term(
        0,
        _q5_dict(_qx_atom("tg"), _q5_int(1), _qx_atom("ka"), _q5_int(2), _qx_atom("kb"))
    )
    db_ = _q5_term(
        0,
        _q5_dict(_qx_atom("tg"), _q5_int(2), _qx_atom("kb"), _q5_int(1), _qx_atom("ka"))
    )
    ta, tb = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.loadQlfTerm(ld, _qx_state(da), ta) && LK.loadQlfTerm(ld, _qx_state(db_), tb)
    @test _q5_dictwords(ld, ta) == _q5_dictwords(ld, tb)
    d, _ = _qx_dict(ld, tb)
    @test LK.PL_get_int64(ld, d["ka"]) == 1 && LK.PL_get_int64(ld, d["kb"]) == 2
end

@testset "loadPredicateFlags / loadClauseFlags (pl-qlf.c:1152-1172, 1407-1421): each bit of the state file's flags to its flag" begin
    db = _RDB_unbooted()
    gd, ld = db.gd, db.ld
    mask =
        LK.P_LOCKED | LK.HIDE_CHILDS | LK.P_DET | LK.P_NON_TERMINAL | LK.P_DYNAMIC |
        LK.P_TRANSACT | LK.P_MULTIFILE
    defn(n) = (
        d=LK.lookupProcedure(_q5_atom(n), 0, db.user).definition;
        d.flags &= ~mask;
        d.flags |= LK.P_AUTOLOAD;
        d
    )
    cases = [(0x01, LK.P_LOCKED), (0x02, LK.HIDE_CHILDS), (0x04, LK.P_DET),
        (0x08, LK.P_MULTIFILE),
        (0x10, LK.P_DYNAMIC | LK.P_TRANSACT), (0x20, LK.P_NON_TERMINAL)]
    for (i, (bit, expect)) in enumerate(cases)
        def = defn("pf$i")
        others = def.flags & ~mask                          # P_AUTOLOAD, and TRACE_ME that a new procedure of a user module gets (resetProcedure)
        @test (others & LK.P_AUTOLOAD) != 0
        st = _qx_state(vcat(_q5_u32(bit), _qx_code(0x55)))
        LK.loadPredicateFlags(ld, st, def, false)
        @test (def.flags & mask) == expect
        @test (def.flags & ~mask) == others                 # the flags are OR-ed in (`set(def, lflags)`), the others stay
        @test LK.Sgetc(st.wicFd) == 0x55
    end
    def = defn("pfall")
    LK.loadPredicateFlags(ld, _qx_state(_q5_u32(0x3f)), def, false)
    @test (def.flags & mask) == mask
    # a definition that has clauses takes neither DYNAMIC nor MULTIFILE (pl-qlf.c:1166-1170), the other four bits as before
    _radd!(db, _q5_atom("pfcl"))
    def = defn("pfcl")
    LK.loadPredicateFlags(ld, _qx_state(_q5_u32(0x3f)), def, false)
    @test (def.flags & mask) ==
        (LK.P_LOCKED | LK.HIDE_CHILDS | LK.P_DET | LK.P_NON_TERMINAL)
    # skip reads the bytes and sets nothing
    def = defn("pfskip")
    st = _qx_state(vcat(_q5_u32(0x3f), _qx_code(0x55)))
    LK.loadPredicateFlags(ld, st, def, true)
    @test (def.flags & mask) == 0 && LK.Sgetc(st.wicFd) == 0x55
    # the clause flags REPLACE the clause's flags (`cl->flags = lflags`)
    cl = _radd!(db, _q5_atom("cfx"))
    for (bit, expect) in (
        (0x01, LK.UNIT_CLAUSE),
        (0x02, LK.SSU_COMMIT_CLAUSE),
        (0x04, LK.SSU_CHOICE_CLAUSE),
        (0x08, LK.CL_HEAD_TERMS)
    )
        cl.flags = UInt32(0xffff)
        st = _qx_state(vcat(_q5_u32(bit), _qx_code(0x55)))
        LK.loadClauseFlags(st, cl, false)
        @test cl.flags == expect && LK.Sgetc(st.wicFd) == 0x55
    end
    cl.flags = UInt32(0xffff)
    LK.loadClauseFlags(_qx_state(_q5_u32(0x0f)), cl, true)
    @test cl.flags == 0xffff
end

@testset "loadInclude non-skip (pl-qlf.c:2155-2203): `'\$included'(Path, Line, File, Time)` asserted in `system`, owned by the owner" begin
    db = _q5_db()
    gd, ld = db.gd, db.ld
    s(x) = _qx_bytes(w -> LK.qlfPutString(x, LK.STR_NOLEN, w))
    new = vcat(
        s("/s/f.pl"),
        _q5_i64(5),
        s("/s/o.pl"),
        s("/s/p.pl"),
        _q5_i32(42),
        _qx_bytes(w -> LK.qlfPutDouble(1.5, w))
    )
    old = vcat(
        _qx_atom("o"),
        _qx_atom("p"),
        _q5_i32(42),
        _qx_atom("f"),
        _qx_bytes(w -> LK.qlfPutDouble(1.5, w))
    )
    # called in the module `system` (the `user` slot of `_rcall` is the module it resolves in: `:/2` is no procedure of `user` here)
    sysdb = _RDB(gd, ld, LK.MODULE_system(gd))
    incl() =
        [t for (t, _) in _rcall(sysdb, _rf("\$included", _rv(1), _rv(2), _rv(3), _rv(4)))]
    n0 = length(incl())
    st = _qx_state(vcat(new, _qx_code(0x55)))
    @test LK.loadInclude(ld, st, false) && LK.Sgetc(st.wicFd) == 0x55
    r = incl()
    @test length(r) == n0 + 1 && any(occursin("'/s/p.pl',42,'/s/f.pl',1.5", x) for x in r)   # path, line, file, time
    st = _qx_state(vcat(old, _qx_code(0x55)); version=68)    # version 68: owner, path, line, file
    @test LK.loadInclude(ld, st, false)
    r = incl()
    @test length(r) == n0 + 2 && any(occursin("p,42,f,1.5", x) for x in r)
    st = _qx_state(new)                                      # skip: nothing asserted
    @test LK.loadInclude(ld, st, true)
    @test length(incl()) == n0 + 2
end

@testset "loadImport / loadInModule (pl-qlf.c:1771-1779, 2132-2153): the import goes into the source module; the source module is restored" begin
    db = _q5_db()
    gd, ld = db.gd, db.ld
    qa = LK.lookupModule(gd, _q5_atom(:qa))
    def = LK.lookupProcedure(_q5_atom(:qld), 2, qa).definition
    key = (def.functor_name, def.arity)
    lm = LK.lookupModule(gd, _q5_atom(:lmod))
    ld.modules_source = lm.index
    st = _qx_state(vcat(_q5_pred("qld", 2, "qa"), _q5_i32(1)))
    @test LK.loadImport(ld, st, true)
    @test !haskey(lm.procedures, key)                        # skip: read, not imported
    st = _qx_state(vcat(_q5_pred("qld", 2, "qa"), _q5_i32(1)))
    @test LK.loadImport(ld, st, false)
    @test lm.procedures[key].definition === def &&
        (@atomic lm.procedures[key].flags) == LK.PROC_WEAK | LK.PROC_PINNED
    # loadInModule: the atom of the module, statements up to X; the import lands in `lmod2`, the source module is `user` again
    ld.modules_source = db.user.index
    st = _qx_state(
        vcat(
            _qx_atom("lmod2"),
            _qx_code('I'),
            _q5_pred("qld", 2, "qa"),
            _q5_i32(0),
            _qx_code('X')
        )
    )
    @test LK.loadInModule(ld, st, false)
    lm2 = LK.lookupModule(gd, _q5_atom(:lmod2))
    @test lm2.procedures[key].definition === def
    @test ld.modules_source == db.user.index
end

@testset "loadModuleProperties (pl-qlf.c:1975-2034): class, super, export; skipped: a warning for an export the module lacks" begin
    db = _q5_db()
    gd, ld = db.gd, db.ld
    ent(name, ar) = vcat(_qx_code('E', LK.XR_FUNCTOR), _qx_atom(name), _q5_i64(ar))
    props = vcat(
        _qx_code('C'),
        _qx_atom("library"),
        _qx_code('S'),
        _qx_atom("qsup"),
        ent("foo", 2),
        _qx_code('X', 0x55)
    )
    m = LK.lookupModule(gd, _q5_atom(:qpm))
    ld.modules_source = m.index
    st = _qx_state(props)
    @test LK.loadModuleProperties(ld, st, m, false)
    @test _q5_text(m.class) == "library"
    @test [_q5_text(gd.modules[i].atom) for i in (@atomic :acquire m.supers)] == ["qsup"]      # the old supers cleared, the new one added
    @test haskey(m.public_, (LK.sym_key(_q5_atom(:foo)), 2))
    @test LK.Sgetc(st.wicFd) == 0x55
    # skip: nothing is set, the export the module lacks is warned about
    m2 = LK.lookupModule(gd, _q5_atom(:qpm2))
    ld.modules_source = m2.index
    class0, supers0 = m2.class, copy((@atomic :acquire m2.supers))
    lk_take_messages!(ld)
    st = _qx_state(props)
    @test LK.loadModuleProperties(ld, st, m2, true)
    @test _q5_same(m2.class, class0) && (@atomic :acquire m2.supers) == supers0 &&
        !haskey(m2.public_, (LK.sym_key(_q5_atom(:foo)), 2))
    msgs = _q5_msgs(ld)
    @test any(
        x == "qlf(missing_export('x.qlf',qpm2,/(foo,2)))"
        for x in msgs
    )
    @test LK.Sgetc(st.wicFd) == 0x55
    # a byte that is none of C S E X
    st = _qx_state(_qx_code('Z'))
    @test occursin(
        "Invalid QLF record at ",
        _qx_err(ld, () -> LK.loadModuleProperties(ld, st, m, false))
    )
end

@testset "loadPart (pl-qlf.c:2036-2130): a module part, a module already loaded from another file (skipped), a source part, the restore" begin
    db = _q5_db()
    gd, ld = db.gd, db.ld
    ref = Ref{Union{Nothing, LK.module_t{_R}}}(nothing)
    ld.modules_source = db.user.index
    # 'M' name 'F' source line, properties up to X, a directive, X
    part1 = vcat(_qx_code('M'), _qx_atom("pm2"), _qx_code('F'), _q5_src("/s/pm2.pl", 'u'),
        _q5_i32(9),
        _qx_code('C'), _qx_atom("library"), _qx_code('X'), _q5_dir(3, _q5_assertz(1)),
        _qx_code('X', 0x55))
    st = _qx_state(part1)
    @test LK.loadPart(ld, st, ref, false)
    m = ref[]
    @test m !== nothing && _q5_text(m.atom) == "pm2" && m.line_no == 9
    @test m.file != 0 && _q5_text(gd.files_array[m.file].name) == "/s/pm2.pl"
    @test _q5_text(m.class) == "library"
    @test _q5_ran(db) == ["qd_ran(1)"]
    @test ld.modules_source == db.user.index && st.currentSource === nothing     # restored at the X
    @test LK.Sgetc(st.wicFd) == 0x55
    # the same module from another file: the warning, the properties and the directive skipped, the module is still pm2's
    lk_take_messages!(ld)
    part2 = vcat(_qx_code('M'), _qx_atom("pm2"), _qx_code('F'), _q5_src("/s/other.pl", 'u'),
        _q5_i32(11),
        _qx_code('C'), _qx_atom("system"), _qx_code('X'), _q5_dir(4, _q5_assertz(2)),
        _qx_code('X'))
    ref2 = Ref{Union{Nothing, LK.module_t{_R}}}(nothing)
    st = _qx_state(part2)
    @test LK.loadPart(ld, st, ref2, false)
    msgs = _q5_msgs(ld)
    @test any(x == "qlf(module_conflict('x.qlf',pm2,'/s/pm2.pl'))" for x in msgs)
    @test ref2[] === m && _q5_text(m.class) == "library" && m.line_no == 9
    @test _q5_ran(db) == ["qd_ran(1)"]
    # a source part ('F'): the source file is known with the mtime, type and the module out-parameter is nothing
    ref3 = Ref{Union{Nothing, LK.module_t{_R}}}(m)
    st = _qx_state(vcat(_qx_code('F'), _q5_src("/s/plain.pl", 's'), _qx_code('X')))
    @test LK.loadPart(ld, st, ref3, false)
    sf = LK.lookupSourceFile(gd, _q5_atom("/s/plain.pl"), false)
    @test sf !== nothing && sf.mtime == 12.5 && sf.system && sf.isfile && ref3[] === nothing
    # 'M' with no source: the source module is that module while the part runs and `ld.modules_source` is restored
    st = _qx_state(
        vcat(_qx_code('M'), _qx_atom("pm3"), _qx_code('-'), _qx_code('X'), _qx_code('X'))
    )
    @test LK.loadPart(ld, st, nothing, false) && ld.modules_source == db.user.index
    # a first byte that is neither M nor F
    st = _qx_state(_qx_code('Z'))
    @test occursin(
        "Invalid QLF record at ", _qx_err(ld, () -> LK.loadPart(ld, st, nothing, false))
    )
end

@testset "loadStatement (pl-qlf.c:1069-1150): D runs the directive, a failed one warns; Q, M, I dispatch; the read position is restored" begin
    db = _q5_db()
    gd, ld = db.gd, db.ld
    sf = LK.lookupSourceFile(gd, _q5_atom("/s/dd.pl"), true)
    ld.read_source.file = nothing
    ld.read_source.position.lineno = 7
    st = _qx_state(vcat(_q5_i32(33), _q5_assertz(1), _qx_code(0x55)))
    st.currentSource = sf
    @test LK.loadStatement(ld, st, Int('D'), false)
    @test _q5_ran(db) == ["qd_ran(1)"] && LK.Sgetc(st.wicFd) == 0x55
    @test ld.read_source.file === nothing && ld.read_source.position.lineno == 7
    # skip: the term is read (marker follows), nothing runs, no message
    lk_take_messages!(ld)
    st = _qx_state(vcat(_q5_i32(34), _q5_assertz(2), _qx_code(0x55)))
    @test LK.loadStatement(ld, st, Int('D'), true) && LK.Sgetc(st.wicFd) == 0x55
    @test _q5_ran(db) == ["qd_ran(1)"] && isempty(_q5_msgs(ld))
    # a goal that fails: true, and the warning goal_failed(directive, Goal)
    st = _qx_state(vcat(_q5_i32(35), _q5_term(0, _qx_atom("fail"))))
    @test LK.loadStatement(ld, st, Int('D'), false)
    @test any(occursin("goal_failed(directive,fail)", x) for x in _q5_msgs(ld))
    # Q: a nested part, the nesting depth back to 0; M dispatches to loadInModule; I to loadImport; the predicate record is the next piece
    st = _qx_state(vcat(_qx_code('M'), _qx_atom("pq"), _qx_code('-', 'X', 'X', 0x55)))
    @test LK.loadStatement(ld, st, Int('Q'), false) && st.load_nesting == 0 &&
        LK.Sgetc(st.wicFd) == 0x55
    qa = LK.lookupModule(gd, _q5_atom(:qa))
    def = LK.lookupProcedure(_q5_atom(:qst), 1, qa).definition
    st = _qx_state(vcat(_qx_atom("lmod3"), _qx_code('X', 0x55)))
    @test LK.loadStatement(ld, st, Int('M'), false) && LK.Sgetc(st.wicFd) == 0x55
    ld.modules_source = LK.lookupModule(gd, _q5_atom(:lmod4)).index
    st = _qx_state(vcat(_q5_pred("qst", 1, "qa"), _q5_i32(0)))
    @test LK.loadStatement(ld, st, Int('I'), false)
    @test LK.lookupModule(gd, _q5_atom(:lmod4)).procedures[(def.functor_name, 1)].definition ===
        def
    # P: the predicate record (its functor, the predicate flags, 'X'): the procedure is created in the source module and the load goes on
    ld.modules_source = LK.lookupModule(gd, _q5_atom(:lmod4)).index
    st = _qx_state(vcat(_q5_func("qlp6d", 0), _q5_u32(0), _qx_code('X', 0x55)))
    @test LK.loadStatement(ld, st, Int('P'), false) && LK.Sgetc(st.wicFd) == 0x55
    @test LK.isCurrentProcedure(
        LK.sym_key(_q5_atom("qlp6d")), 0, LK.lookupModule(gd, _q5_atom(:lmod4))
    ) !== nothing
    @test occursin(
        "Invalid QLF record at ",
        _qx_err(ld, () -> LK.loadStatement(ld, _qx_state(UInt8[]), Int('Z'), false))
    )
end

@testset "loadWicFd / loadWicFromStream / loadWicFile (pl-qlf.c:996-1067): header, statements, trailer, nested W" begin
    db = _q5_db()
    gd, ld = db.gd, db.ld
    gd.defaults_home = "/qh"
    # statements, an X (ignored by the loop), the trailer T
    st = _qx_state(vcat(_q5_hdr("/qh"), _q5_dir(1, _q5_assertz(1)), _qx_code('X', 'T')))
    @test LK.loadWicFd(ld, st)
    @test _q5_ran(db) == ["qd_ran(1)"]
    # the end of the file ends the load like T
    st = _qx_state(vcat(_q5_hdr("/qh"), _q5_dir(2, _q5_assertz(2))))
    @test LK.loadWicFd(ld, st)
    @test _q5_ran(db) == ["qd_ran(1)", "qd_ran(2)"]
    mktempdir() do d0
        dir = realpath(d0)
        inner = joinpath(dir, "inner.qlf")
        write(inner, vcat(_q5_hdr("/qh"), _q5_dir(3, _q5_assertz(3)), _qx_code('T')))
        # W: a string (dropped), then the file name of another state file, loaded in turn
        s(x) = _qx_bytes(w -> LK.qlfPutString(x, LK.STR_NOLEN, w))
        st = _qx_state(
            vcat(_q5_hdr("/qh"), _qx_code('W'), s("ignored"), s(inner), _qx_code('T'))
        )
        @test LK.loadWicFd(ld, st)
        @test _q5_ran(db) == ["qd_ran(1)", "qd_ran(2)", "qd_ran(3)"]
        # pl-qlf.c:1054: a file name longer than PATH_MAX is no string
        st = _qx_state(
            vcat(
                _q5_hdr("/qh"), _qx_code('W'), s("ignored"),
                _qx_bytes(w -> LK.qlfPutInt64(Int64(LK.PATH_MAX + 1), w))
            )
        )
        @test !LK.loadWicFd(ld, st)
        @test qlf_error_text(ld) == "Invalid WIC file name"
        # loadWicFile of that file loads it again; of a path with no file it warns and answers false
        write(inner, vcat(_q5_hdr("/qh"), _q5_dir(4, _q5_assertz(4)), _qx_code('T')))
        @test LK.loadWicFile(ld, inner)
        @test "qd_ran(4)" in _q5_ran(db)
        lk_take_messages!(ld)
        @test !LK.loadWicFile(ld, joinpath(dir, "nofile.qlf"))
        @test any(occursin("Cannot open Quick Load File", x) for x in _q5_msgs(ld))
    end
    # loadWicFromStream: the stream is read, the XR table pushed and popped
    bytes = vcat(_q5_hdr("/qh"), _q5_dir(5, _q5_assertz(5)), _qx_code('T'))
    @test LK.loadWicFromStream(ld, "rc/x.qlf", _qb_in(bytes))
    @test "qd_ran(5)" in _q5_ran(db)
    # a .qlf file where a state is expected: false (the format error is raised as a Prolog exception)
    st = _qx_state(vcat(_QB_MAGIC, _qx_bytes(w -> LK.qlfPutString("/qh", LK.STR_NOLEN, w))))
    @test !LK.loadWicFd(ld, st)
    LK.PL_clear_exception(ld)
end

@testset "importDefinitionModule (pl-proc.c:344-380) and declareModule with NULL class and super (pl-modul.c): new, replaced, defined" begin
    db = _q5_db()
    gd, ld = db.gd, db.ld
    qa = LK.lookupModule(gd, _q5_atom(:qa))
    def = LK.lookupProcedure(_q5_atom(:qimp), 1, qa).definition
    key = (def.functor_name, def.arity)
    # a module with no such procedure gets a new one: the definition shared, the flags as given
    m1 = LK.lookupModule(gd, _q5_atom(:qm1))
    s0 = def.shared
    @test LK.importDefinitionModule(gd, ld, m1, def, Int(LK.PROC_WEAK))
    @test m1.procedures[key].definition === def &&
        (@atomic m1.procedures[key].flags) == LK.PROC_WEAK | LK.PROC_PINNED &&
        def.shared == s0 + 1
    # the same definition again: true, nothing shared again
    @test LK.importDefinitionModule(gd, ld, m1, def, 0) && def.shared == s0 + 1
    # an undefined procedure of the module takes the definition, the old one is unshared
    m2 = LK.lookupModule(gd, _q5_atom(:qm2))
    p2 = LK.lookupProcedure(_q5_atom(:qimp), 1, m2)
    odef = p2.definition
    o0 = odef.shared
    @test LK.importDefinitionModule(gd, ld, m2, def, 0)
    @test p2.definition === def && odef.shared == o0 - 1 && def.shared == s0 + 2
    # a defined procedure is left: the warning `Failed to import ... into user` unless the import is weak
    _radd!(db, _rf("qimp", _rg(1)))
    udef = LK.lookupProcedure(_q5_atom(:qimp), 1, db.user).definition
    lk_take_messages!(ld)
    @test !LK.importDefinitionModule(gd, ld, db.user, def, 0)
    @test any(
        occursin("Failed to import", x) && occursin("qimp/1", x) &&
            occursin("into user", x) for x in _q5_msgs(ld)
    )
    @test LK.lookupProcedure(_q5_atom(:qimp), 1, db.user).definition === udef
    @test LK.importDefinitionModule(gd, ld, db.user, def, Int(LK.PROC_WEAK)) &&
        isempty(_q5_msgs(ld))
    @test LK.lookupProcedure(_q5_atom(:qimp), 1, db.user).definition === udef
    # declareModule(nothing, nothing, ...): class and supers kept, the file and line set, the source module is the module
    dm = LK.lookupModule(gd, _q5_atom(:qdm))
    class0, supers0 = dm.class, copy((@atomic :acquire dm.supers))
    sf = LK.lookupSourceFile(gd, _q5_atom("/s/dm.pl"), true)
    @test LK.declareModule(gd, ld, _q5_atom(:qdm), nothing, nothing, sf, 17, false)
    @test _q5_same(dm.class, class0) && (@atomic :acquire dm.supers) == supers0 &&
        dm.file == sf.index &&
        dm.line_no == 17 && ld.modules_source == dm.index
    # with a class and a super: the class replaced, the super the only one
    sup = LK.lookupModule(gd, _q5_atom(:qdsup))
    @test LK.declareModule(
        gd, ld, _q5_atom(:qdm), _q5_atom(:library), _q5_atom(:qdsup), sf, 18, false
    )
    @test _q5_text(dm.class) == "library" && (@atomic :acquire dm.supers) == [sup.index] &&
        dm.line_no == 18
end

# QLFB6 — the numbers of a clause's code: qlf_mpz_load / qlf_mpq_load (pl-qlf.c:1202-1333). The bytes are the C text's: the header size
# (qlfPutInt64, the sign is its sign), then ABS(hdrsize) bytes by Qgetc, most significant first (`mpz_import(..., 1, 1, 1, 0, buf)`: order 1,
# size 1, endian 1).
@testset "qlf_mpz_load (pl-qlf.c:1202): the header size with the sign, then the magnitude's bytes, most significant first" begin
    _, ld = _qb_db(_R)
    mpz(hdr, bytes...) = vcat(_q5_i64(hdr), UInt8[bytes...], _qx_code(0x55))
    function rd(b)
        s = _qb_in(b)
        v = LK.qlf_mpz_load(ld, s)
        next = LK.Sgetc(s)
        LK.Sclose(s)
        return (v, next)
    end
    @test rd(mpz(0)) == (nothing, 0x55)                    # a header of 0 is none (qlf_mp_size)
    @test rd(mpz(1, 0x07)) == (7, 0x55)
    @test rd(mpz(2, 0x01, 0x00)) == (256, 0x55)            # most significant byte first
    @test rd(mpz(-2, 0x01, 0x00)) == (-256, 0x55)          # the sign is the header size's
    @test rd(mpz(9, 0x01, 0, 0, 0, 0, 0, 0, 0, 0)) == (BigInt(2)^64, 0x55)   # more than a limb
    @test rd(mpz(-9, 0x01, 0, 0, 0, 0, 0, 0, 0, 0)) == (-BigInt(2)^64, 0x55)
    # the bytes are the stored magnitude and no more: the rest of the stream is left
    @test rd(mpz(3, 0xff, 0xff, 0xff)) == (2^24 - 1, 0x55)
    # a short stream, and a magnitude with a leading 0 byte, are no number
    @test _qb_read(s -> LK.qlf_mpz_load(ld, s), vcat(_q5_i64(2), UInt8[0x01])) === nothing
    @test rd(mpz(2, 0x00, 0x01))[1] === nothing
    # a round trip: the bytes of a big integer, as the writer of the same file writes them (put_mpz_bits is a later piece), by hand
    big = BigInt(2)^130 + 12345
    mag = hex2bytes(lpad(string(big; base=16), 34, '0'))
    @test rd(mpz(length(mag), mag...)) == (big, 0x55)
end

@testset "qlf_mpq_load (pl-qlf.c:1251): both header sizes first, then the numerator's bytes, then the denominator's" begin
    _, ld = _qb_db(_R)
    mpq(nh, dh, bytes...) = vcat(_q5_i64(nh), _q5_i64(dh), UInt8[bytes...], _qx_code(0x55))
    function rd(b)
        s = _qb_in(b)
        v = LK.qlf_mpq_load(ld, s)
        next = LK.Sgetc(s)
        LK.Sclose(s)
        return (v, next)
    end
    @test rd(mpq(1, 1, 0x02, 0x03)) == (2 // 3, 0x55)       # nbuf = [02], dbuf = nbuf + num_bytes = [03]
    @test rd(mpq(-1, 1, 0x05, 0x07)) == (-5 // 7, 0x55)     # the numerator's header is the signed one
    @test rd(mpq(2, 1, 0x01, 0x00, 0x03)) == (256 // 3, 0x55)
    @test rd(mpq(1, 2, 0x01, 0x01, 0x00)) == (1 // 256, 0x55)
    @test rd(mpq(9, 1, 0x01, 0, 0, 0, 0, 0, 0, 0, 0, 0x03)) == (BigInt(2)^64 // 3, 0x55)
    # the values are of the type the kernel keeps for a rational literal
    @test LK.qlf_mpq_load(ld, _qb_in(vcat(_q5_i64(1), _q5_i64(1), UInt8[0x01, 0x02]))) isa
        Rational{BigInt}
    @test LK.qlf_mpz_load(ld, _qb_in(vcat(_q5_i64(1), UInt8[0x01]))) isa BigInt
end

# QLFB6b — the instruction numbers of a state file: the 239 VMI lines (src/pl-vmi.c at V10.1.21, in file order, from 0) against the kernel's table.
# The positions below were counted on `git show V10.1.21:src/pl-vmi.c | grep '^VMI('`.
_q6_op(name::Symbol) = UInt32(findfirst(==(name), LK._PIN_VMI_NAMES) - 1)       # the pin's number of an instruction, from 0

@testset "the pin's instruction numbers (pl-vmi.c at V10.1.21) map by name to the kernel's opcodes" begin
    N = LK._PIN_VMI_NAMES
    @test length(N) == 239 && length(unique(N)) == 239
    for (i, n) in
        ((0, :D_BREAK), (1, :I_NOP), (2, :H_ATOM), (3, :H_SMALLINT), (15, :H_FUNCTOR),
        (42, :B_UNIFY_FC), (61, :I_ENTER),
        (62, :I_CONTEXT), (63, :I_CALL), (67, :I_EXIT), (68, :I_EXITFACT), (71, :L_NOLCO),
        (82, :C_JMP), (135, :A_INTEGER),
        (147, :A_FUNC), (159, :A_CMP_VV), (195, :B_THROW), (199, :I_CALLM),
        (238, :T_CHECKWAKEUP))
        @test N[i + 1] === n
    end
    # every instruction has a kernel opcode
    none = ()
    @test Set(N[i] for i in eachindex(N) if LK._PIN_KERNEL_OPS[i] < 0) == Set(none)
    for i in 0:238
        N[i + 1] in none && continue
        k = LK._pin_kernel_op(i)
        @test k isa LK.code && LK.codeTable(k).name === N[i + 1]
    end
    # every kernel instruction is one a state file can name
    @test Set(ci.name for ci in LK._CODE_TABLE) ⊆ Set(N)
    @test length(LK._CODE_TABLE) == 239
    # the kernel's opcodes of a few (the kernel's own numbers differ from the pin's: I_ENTER is 61 in the pin)
    @test LK._pin_kernel_op(2) == LK.H_ATOM && LK._pin_kernel_op(68) == LK.I_EXITFACT &&
        LK._pin_kernel_op(67) == LK.I_EXIT
    @test LK._pin_kernel_op(63) == LK.I_CALL && LK._pin_kernel_op(199) == LK.I_CALLM &&
        LK._pin_kernel_op(147) == LK.A_FUNC
    @test LK._pin_kernel_op(0) == LK.D_BREAK && LK._pin_kernel_op(195) == LK.B_THROW
    @test LK._pin_kernel_index(:I_NOP) == 2 && LK._pin_kernel_index(:H_ATOM) == 3 &&
        LK._pin_kernel_index(:D_BREAK) == 1 && LK._pin_kernel_index(:B_THROW) > 0
    # the trie instructions and the supervisors' wrappers have a kernel opcode, and the saver a pin number for it
    @test all(
        (
        :T_ATOM,
        :T_TRY_ATOM,
        :T_FUNCTOR,
        :T_DELAY,
        :T_POP,
        :T_CHECKWAKEUP,
        :S_CALLWRAPPER,
        :S_TABLED
    )
    ) do n
        i = LK._pin_kernel_index(n)
        i > 0 && LK._KERNEL_PIN_OPS[i] == _q6_op(n)
    end
end

# QLFB6b — resolve_rlabel (pl-qlf.c:1360-1405). Offsets are the C's 0-based entry counts; the value written is `&base[state->soi] - stepPC(&base[top->soi])`,
# stepPC being 1 + the instruction's operand words in the kernel's table (C_JMP 1, C_IFTHENELSE 2).
@testset "resolve_rlabel (pl-qlf.c:1360): the distance from the end of the jumping instruction to the label, the buffer after" begin
    c(x) = LK.code(x)
    mk(ids_soi_off) = begin
        st = LK.vm_rlabel_state()
        for (id, soi, off) in ids_soi_off
            st.soi = soi
            LK.push_rlabel(st, UInt32(id), off)
        end
        st
    end
    # one jump: [C_JMP 5 I_NOP | label here at 3]: the instruction ends at 2, the label is at 3: 1
    st = mk([(5, 0, 1)])
    base = LK.code[LK.C_JMP, c(5), LK.I_NOP, LK.I_NOP]
    st.soi = 3
    LK.resolve_rlabel(st, UInt32(5), base)
    @test base[2] == c(1) && base[1] == LK.C_JMP && base[3] == LK.I_NOP
    @test [e.id for e in st.buf] == [5]                     # no larger id below it: the loop ends without shrinking the buffer
    # a two-operand instruction ends one word later: [C_IFTHENELSE chp 6 NOP NOP | label at 4]: end 3, distance 1; the chp operand is untouched
    st = mk([(6, 0, 2)])
    base = LK.code[LK.C_IFTHENELSE, c(9), c(6), LK.I_NOP, LK.I_NOP]
    st.soi = 4
    LK.resolve_rlabel(st, UInt32(6), base)
    @test base[3] == c(1) && base[2] == c(9)
    # two jumps to one label, a distance each
    st = mk([(5, 0, 1), (5, 2, 3)])
    base = LK.code[LK.C_JMP, c(5), LK.C_JMP, c(5), LK.I_NOP, LK.I_NOP]
    st.soi = 5
    LK.resolve_rlabel(st, UInt32(5), base)
    @test base[2] == c(3) && base[4] == c(1)
    # a label no jump waits for alters nothing
    st = mk([(5, 0, 1)])
    base = LK.code[LK.C_JMP, c(5), LK.I_NOP]
    st.soi = 2
    LK.resolve_rlabel(st, UInt32(4), base)
    @test base[2] == c(5) && [e.id for e in st.buf] == [5]
    # the buffer is in descending order of ids (the top is the smallest); resolving the middle one drops it and keeps larger below, smaller after
    st = mk([(7, 0, 1), (5, 2, 3), (2, 4, 5)])
    @test [e.id for e in st.buf] == [7, 5, 2]
    base = LK.code[LK.C_JMP, c(7), LK.C_JMP, c(5), LK.C_JMP, c(2), LK.I_NOP]
    st.soi = 6
    LK.resolve_rlabel(st, UInt32(5), base)
    @test base[4] == c(2) && base[2] == c(7) && base[6] == c(2)
    @test [e.id for e in st.buf] == [7, 2]
    # nothing larger below it: upstream's loop ends without shrinking the buffer, the resolved entry stays (bug for bug)
    st = mk([(5, 0, 1), (3, 2, 3)])
    base = LK.code[LK.C_JMP, c(5), LK.C_JMP, c(3), LK.I_NOP]
    st.soi = 4
    LK.resolve_rlabel(st, UInt32(5), base)
    @test base[2] == c(2) && base[4] == c(3) && [e.id for e in st.buf] == [5, 3]
    # the entry that is the largest of those left goes with the larger-below rule
    st = mk([(5, 0, 1), (3, 2, 3)])
    base = LK.code[LK.C_JMP, c(5), LK.C_JMP, c(3), LK.I_NOP]
    st.soi = 4
    LK.resolve_rlabel(st, UInt32(3), base)
    @test base[4] == c(0) && base[2] == c(5) && [e.id for e in st.buf] == [5]
end

# QLFB6c, piece A — the operands of a clause's code (pl-qlf.c:1460-1693): each kind's builder and each refusal. The streams are built by hand
# (the operand bytes of the kind, as the C text reads them); the expected code words are the kernel's compiler's (pl-comp.jl), a comment per row.
_q6_mpz(n::Integer, bytes...) = vcat(_q5_i64(n), UInt8[bytes...])
_q6_str(l, marker::Char, bytes::Vector{UInt8}) = vcat(_q5_i64(l), _qx_code(marker), bytes)

"A fresh clause being loaded in `user`, a database and a state reading `bytes`; the instruction `name` is read; the result (the done flag) and the clause."
function _q6_run(
    name::Symbol,
    bytes::Vector{UInt8};
    skip::Bool=false,
    version::Int=72,
    db=_RDB_unbooted(),
    b=nothing
)
    st = _qx_state(bytes; version=version)
    b === nothing && (b = LK.qlf_clause_code(db.user, skip))
    r = LK._qlf_instruction!(db.ld, st, b, _q6_op(name))
    return (r, b, st, db)
end

@testset "_qlf_instruction! (pl-qlf.c:1460-1553): the instruction's op number and its end" begin
    for (name, kop) in ((:I_NOP, LK.I_NOP), (:I_ENTER, LK.I_ENTER))
        r, b, = _q6_run(name, UInt8[])
        @test !r && b.codes == [kop]                        # no operand, not the last
    end
    for (name, kop) in ((:I_EXIT, LK.I_EXIT), (:I_EXITFACT, LK.I_EXITFACT))
        r, b, = _q6_run(name, UInt8[])
        @test r && b.codes == [kop]                         # `case I_EXITFACT: case I_EXIT: goto done`
    end
    # lstate.soi is the count of code words before the instruction
    r, b, st, db = _q6_run(:I_NOP, UInt8[])
    LK._qlf_instruction!(db.ld, st, b, _q6_op(:I_ENTER))
    @test b.lstate.soi == 1 && b.codes == [LK.I_NOP, LK.I_ENTER]
    # an op from I_HIGHEST up: fatalError
    db = _RDB_unbooted()
    bad(op) =
        LK._qlf_instruction!(
            db.ld,
            _qx_state(UInt8[]),
            LK.qlf_clause_code(db.user, false),
            UInt32(op)
        ) === nothing
    @test LK._PIN_I_HIGHEST == 239
    @test bad(239)                                          # goto bad_clause
    @test bad(400)
    # B_THROW is an instruction as any other
    r, b, = _q6_run(:B_THROW, UInt8[])
    @test !r && b.codes == [LK.B_THROW]
end

@testset "_qlf_instruction! (pl-qlf.c:1472-1489, 1491-1497): V_LABEL and the three V_*_INTEGER pseudo ops" begin
    @test (LK.V_LABEL, LK.V_H_INTEGER, LK.V_B_INTEGER, LK.V_A_INTEGER) ==
        (256, 257, 258, 259)
    c(n) = LK.code(n)
    db = _RDB_unbooted()
    run(op, bytes) = (
        b=LK.qlf_clause_code(db.user, false);
        r=LK._qlf_instruction!(db.ld, _qx_state(bytes), b, UInt32(op));
        (r, b)
    )
    r, b = run(LK.V_H_INTEGER, _q5_i64(7))
    @test !r && b.codes == [LK.H_SMALLINT, LK.consInt(Int64(7))]                  # the operand is the tagged word
    r, b = run(LK.V_B_INTEGER, _q5_i64(-7))
    @test b.codes == [LK.B_SMALLINT, LK.consInt(Int64(-7))]
    r, b = run(LK.V_A_INTEGER, _q5_i64(-3))
    @test b.codes == [LK.A_INTEGER, reinterpret(LK.code, Int64(-3))]               # A_INTEGER's operand is the integer as a code
    big = Int64(1) << 60                                                            # beyond PLMAXTAGGEDINT: H_MPZ with a literal
    r, b = run(LK.V_H_INTEGER, _q5_i64(big))
    @test b.codes == [LK.H_MPZ, c(1)] &&
        LK.gnd_equal(b.literals[1], LK.mk_gnd(_R, BigInt(big)))
    r, b = run(LK.V_B_INTEGER, _q5_i64(-big))
    @test b.codes == [LK.B_MPZ, c(1)] &&
        LK.gnd_equal(b.literals[1], LK.mk_gnd(_R, BigInt(-big)))
    r, b = run(LK.V_A_INTEGER, _q5_i64(big))
    @test b.codes == [LK.A_INTEGER, reinterpret(LK.code, big)] && isempty(b.literals)   # an A_INTEGER is a whole code, never a literal
    # the bounds of the tagged range
    r, b = run(LK.V_H_INTEGER, _q5_i64(LK.PLMAXTAGGEDINT))
    @test b.codes[1] == LK.H_SMALLINT
    r, b = run(LK.V_H_INTEGER, _q5_i64(LK.PLMAXTAGGEDINT + 1))
    @test b.codes[1] == LK.H_MPZ
    r, b = run(LK.V_H_INTEGER, _q5_i64(LK.PLMINTAGGEDINT))
    @test b.codes[1] == LK.H_SMALLINT
    r, b = run(LK.V_H_INTEGER, _q5_i64(LK.PLMINTAGGEDINT - 1))
    @test b.codes[1] == LK.H_MPZ
    # the pin's own H_SMALLINT / B_SMALLINT (a file of a 64-bit build) is read the same way
    r, b, = _q6_run(:H_SMALLINT, _q5_i64(5))
    @test b.codes == [LK.H_SMALLINT, LK.consInt(Int64(5))]
    r, b, = _q6_run(:B_SMALLINT, _q5_i64(big))
    @test b.codes[1] == LK.B_MPZ
    # a label resolves the jump that waits for it: C_JMP 7, I_NOP, label 7: the jump goes over the I_NOP (distance 1)
    st = _qx_state(vcat(_q5_u32(7), _q5_u32(7)))
    b = LK.qlf_clause_code(db.user, false)
    LK._qlf_instruction!(db.ld, st, b, _q6_op(:C_JMP))
    @test b.codes == [LK.C_JMP, c(7)] && length(b.lstate.buf) == 1
    LK._qlf_instruction!(db.ld, st, b, _q6_op(:I_NOP))
    LK._qlf_instruction!(db.ld, st, b, UInt32(LK.V_LABEL))
    @test b.codes == [LK.C_JMP, c(1), LK.I_NOP]                                     # the label adds no code
    # a label nothing waits for adds nothing and alters nothing
    st = _qx_state(_q5_u32(9))
    LK._qlf_instruction!(db.ld, st, b, UInt32(LK.V_LABEL))
    @test b.codes == [LK.C_JMP, c(1), LK.I_NOP]
end

@testset "_qlf_operand! (pl-qlf.c:1554-1693): the integer, variable, float, string and number kinds" begin
    c(n) = LK.code(n)
    r, b, = _q6_run(:H_VOID_N, _q5_i64(-5))
    @test b.codes == [LK.H_VOID_N, reinterpret(LK.code, Int64(-5))]               # CA1_INTEGER: the integer as a signed code
    r, b, = _q6_run(:H_VAR, _q5_i64(3))
    @test b.codes == [LK.H_VAR, LK.VAROFFSET(3)]                                   # CA1_VAR: OFFSET_VAR(n)
    r, b, = _q6_run(:H_FIRSTVAR, _q5_i64(2))
    @test b.codes == [LK.H_FIRSTVAR, LK.VAROFFSET(2)]                              # CA1_FVAR
    r, b, = _q6_run(:C_IFTHENELSE, vcat(_q5_i64(4), _q5_u32(9)))
    @test b.codes == [LK.C_IFTHENELSE, LK.VAROFFSET(4), c(9)]                      # CA1_CHP, then the label as the jump
    @test length(b.lstate.buf) == 1 && b.lstate.buf[1].offset == 2 &&
        b.lstate.buf[1].id == 9    # the jump is the operand at offset 2
    r, b, = _q6_run(:L_SMALLINT, vcat(_q5_i64(1), _q5_i64(8)))
    @test b.codes == [LK.L_SMALLINT, LK.VAROFFSET(1), LK.consInt(Int64(8))]       # L_SMALLINT's second operand is the tagged word
    # LK-ONLY: a number no writer puts there is not checked (pl-qlf.c CA1_INTEGER has no test): the operand is still a tagged integer
    r, b, = _q6_run(:L_SMALLINT, vcat(_q5_i64(1), _q5_i64(Int64(1) << 60)))
    @test b.codes == [LK.L_SMALLINT, LK.VAROFFSET(1), LK.consInt(Int64(1) << 60)]
    # a float: one literal, the operand is its index
    r, b, = _q6_run(:H_FLOAT, _qx_bytes(w -> LK.qlfPutDouble(1.5, w)))
    @test b.codes == [LK.H_FLOAT, c(1)] && LK.gnd_equal(b.literals[1], LK.mk_gnd(_R, 1.5))
    # big numbers: the saved header size and magnitude bytes
    r, b, = _q6_run(:H_MPZ, _q6_mpz(2, 0x01, 0x00))
    @test b.codes == [LK.H_MPZ, c(1)] &&
        LK.gnd_equal(b.literals[1], LK.mk_gnd(_R, BigInt(256)))
    r, b, = _q6_run(:B_MPQ, vcat(_q5_i64(1), _q5_i64(1), UInt8[0x02, 0x03]))
    @test b.codes == [LK.B_MPQ, c(1)] &&
        LK.gnd_equal(b.literals[1], LK.mk_gnd(_R, Rational{BigInt}(2, 3)))
    # strings: 'B' counts its marker in the length and holds Latin-1 bytes; 'W' counts code points and holds UTF-8
    r, b, = _q6_run(:H_STRING, _q6_str(4, 'B', UInt8[0x61, 0x62, 0xe9]))
    @test b.codes == [LK.H_STRING, c(1)] &&
        LK.gnd_equal(b.literals[1], LK.mk_gnd(_R, "abé"))
    st = _qx_state(
        vcat(_q6_str(2, 'W', UInt8[0xc3, 0xa9, 0xe2, 0x82, 0xac]), _qx_code(0x55))
    )
    oenc = st.wicFd.encoding
    wdb = _RDB_unbooted()
    b = LK.qlf_clause_code(wdb.user, false)
    LK._qlf_instruction!(wdb.ld, st, b, _q6_op(:B_STRING))
    @test b.codes == [LK.B_STRING, c(1)] &&
        LK.gnd_equal(b.literals[1], LK.mk_gnd(_R, "é€")) && LK.Sgetc(st.wicFd) == 0x55
    @test st.wicFd.encoding === oenc                                                # the stream's encoding is restored
    @test LK.gnd_equal(
        _q6_run(:H_STRING, _q6_str(1, 'B', UInt8[]))[2].literals[1], LK.mk_gnd(_R, "")
    )
    @test _q6_run(:H_STRING, _q6_str(1, 'Z', UInt8[]))[1] === nothing      # bad_clause
end

@testset "_qlf_operand! (pl-qlf.c:1554-1693): atom, data, functor and arithmetic-function operands" begin
    c(n) = LK.code(n)
    db = _RDB_unbooted()
    ld = db.ld
    foo = _q5_atom("qfoo")
    # H_ATOM / B_ATOM / L_ATOM: atom_operand(literal, atom word)
    r, b, = _q6_run(:H_ATOM, _qx_atom("qfoo"); db=db)
    @test b.codes == [LK.H_ATOM, LK.atom_operand(c(1), LK._atom_word!(ld, foo))] &&
        _q5_same(b.literals, [foo])
    @test LK.atom_literal(b.codes[2]) == 1 &&
        LK.atom_operand_word(b.codes[2]) == LK._atom_word!(ld, foo)
    r, b, = _q6_run(:B_ATOM, _qx_atom("qfoo"); db=db)
    @test b.codes[1] == LK.B_ATOM && LK.atom_literal(b.codes[2]) == 1
    r, b, = _q6_run(:L_ATOM, vcat(_q5_i64(2), _qx_atom("qfoo")); db=db)
    @test b.codes ==
        [LK.L_ATOM, LK.VAROFFSET(2), LK.atom_operand(c(1), LK._atom_word!(ld, foo))]
    # B_UNIFY_FC / B_UNIFY_VC / B_EQ_VC / B_NEQ_VC: the plain literal index, an atom or an integer constant
    r, b, = _q6_run(:B_UNIFY_FC, vcat(_q5_i64(1), _qx_atom("qfoo")); db=db)
    @test b.codes == [LK.B_UNIFY_FC, LK.VAROFFSET(1), c(1)] && _q5_same(b.literals, [foo])
    r, b, = _q6_run(:B_UNIFY_VC, vcat(_q5_i64(2), _q5_int(7)); db=db)
    @test b.codes == [LK.B_UNIFY_VC, LK.VAROFFSET(2), c(1)] &&
        LK.gnd_equal(b.literals[1], LK.mk_gnd(_R, 7))
    r, b, = _q6_run(:B_EQ_VC, vcat(_q5_i64(2), _q5_int(7)); db=db)
    @test b.codes == [LK.B_EQ_VC, LK.VAROFFSET(2), c(1)]
    r, b, = _q6_run(:B_NEQ_VC, vcat(_q5_i64(2), _qx_atom("qfoo")); db=db)
    @test b.codes == [LK.B_NEQ_VC, LK.VAROFFSET(2), c(1)]
    # a literal is added each time (the second operand of a clause is literal 2)
    b2 = LK.qlf_clause_code(db.user, false)
    LK._qlf_instruction!(ld, _qx_state(_qx_atom("qfoo")), b2, _q6_op(:H_ATOM))
    LK._qlf_instruction!(ld, _qx_state(_qx_atom("qbar")), b2, _q6_op(:H_ATOM))
    @test length(b2.literals) == 2 && LK.atom_literal(b2.codes[4]) == 2
    # a functor: the literal of its name, its arity, its word
    r, b, = _q6_run(:H_FUNCTOR, _q5_func("qfoo", 2); db=db)
    f = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, foo), 2)
    @test b.codes == [LK.H_FUNCTOR, LK.functor_operand(c(1), 2, f)] &&
        _q5_same(b.literals, [foo])
    @test LK.functor_literal(b.codes[2]) == 1 && LK.functor_arity(b.codes[2]) == 2 &&
        LK.functor_operand_word(b.codes[2]) == f
    # `$expr/n` has no literal: the literal 0
    st = _qx_state(vcat(_qx_code(LK.XR_FUNCTOR), _qx_ref(5), _q5_i64(3)))
    LK.storeXrId(st, UInt32(5), ld.atom_dexpr)
    st.XR.id = UInt32(5)                                    # the last id given out: a reference above it is a load error
    b = LK.qlf_clause_code(db.user, false)
    LK._qlf_instruction!(ld, st, b, _q6_op(:B_FUNCTOR))
    @test isempty(b.literals) && LK.functor_literal(b.codes[2]) == 0 &&
        LK.functor_arity(b.codes[2]) == 3
    # a dict functor is counted, kept or skipped (has_dicts: loadPredicate then calls resortDictsInClause)
    for skip in (false, true)
        r, b, = _q6_run(:H_FUNCTOR, _q5_dictfunc(3); db=db, skip=skip)
        @test LK.functor_arity(b.codes[2]) == 3 && b.has_dicts == 1
    end
    # an arithmetic function: the index in ar_funcdefs (0-based); A_FUNC has the arity as its second operand
    r, b, = _q6_run(:A_FUNC2, _q5_func("+", 2); db=db)
    @test b.codes ==
        [LK.A_FUNC2, LK.code(LK.indexArithFunction(_R, LK.sym_key(_q5_atom("+")), 2))]
    r, b, = _q6_run(:A_FUNC, vcat(_q5_func("+", 2), _q5_i64(2)); db=db)
    @test b.codes[1] == LK.A_FUNC && length(b.codes) == 3 && b.codes[3] == c(2)
    @test _q6_run(:A_FUNC2, _q5_func("qnofun", 2); db=db)[1] === nothing   # bad_clause
end

@testset "_qlf_operand! (pl-qlf.c:1554-1693): procedure and module operands" begin
    c(n) = LK.code(n)
    db = _RDB_unbooted()
    ld = db.ld
    gd = db.gd
    callee = LK.lookupProcedure(_q5_atom("qcallee"), 1, db.user)
    # CA1_LPROC, version >= 71: looked up by functor in the context module
    r, b, = _q6_run(:I_CALL, _q5_func("qcallee", 1); db=db)
    @test b.codes == [LK.I_CALL, c(1)] && b.procedures == [callee]
    # ... in the system module first when its procedure is ISO
    sysp = LK.lookupProcedure(_q5_atom("qisoproc"), 1, LK.MODULE_system(gd))
    r, b, = _q6_run(:I_CALL, _q5_func("qisoproc", 1); db=db)
    @test b.procedures[1] !== sysp                                                 # not ISO: a procedure of the context module
    sysp.definition.flags |= LK.P_ISO
    r, b, = _q6_run(:I_CALL, _q5_func("qisoproc", 1); db=db)
    @test b.procedures[1] === sysp
    # the context module is the one the clause's I_CONTEXT named
    qa = LK.lookupModule(gd, _q5_atom("qa6"))
    bc = LK.qlf_clause_code(qa, false)
    LK._qlf_instruction!(ld, _qx_state(_q5_func("qcallee", 1)), bc, _q6_op(:I_CALL))
    @test bc.procedures[1] === LK.lookupProcedure(_q5_atom("qcallee"), 1, qa) &&
        bc.procedures[1] !== callee
    # before version 71 a CA1_LPROC is the XR procedure entry
    r, b, = _q6_run(:I_CALL, _q5_pred("qcallee", 1, "user"); db=db, version=70)
    @test b.codes == [LK.I_CALL, c(1)] && b.procedures == [callee]
    # CA1_PROC of I_CALLM: module index then the procedure entry
    r, b, = _q6_run(
        :I_CALLM,
        vcat(_qx_code(LK.XR_MODULE), _qx_atom("qa6"), _q5_pred("qcallee", 1, "user"));
        db=db
    )
    @test b.codes == [LK.I_CALLM, c(qa.index), c(1)] && b.procedures == [callee] &&
        b.ctx === db.user   # only I_CONTEXT alters the context
    # the NULL module word of I_CALLATM is the module index 0
    r, b, = _q6_run(
        :I_CALLATM,
        vcat(
            _qx_code(LK.XR_NULL),
            _qx_code(LK.XR_MODULE),
            _qx_atom("qa6"),
            _q5_pred("qcallee", 1, "user")
        );
        db=db
    )
    @test b.codes == [LK.I_CALLATM, c(0), c(qa.index), c(1)]
    # I_CONTEXT: the module's index, the new context, the clause's flag is to be set
    r, b, = _q6_run(:I_CONTEXT, vcat(_qx_code(LK.XR_MODULE), _qx_atom("qa6")); db=db)
    @test b.codes == [LK.I_CONTEXT, c(qa.index)] && b.ctx === qa && b.body_context
    r, b, = _q6_run(
        :I_CALLM,
        vcat(_qx_code(LK.XR_MODULE), _qx_atom("qa6"), _q5_pred("qcallee", 1, "user"));
        db=db
    )
    @test !b.body_context
end

@testset "_qlf_operand! / _qlf_instruction! (pl-qlf.c:1693): the operands upstream's loader has no case for, and the trie instructions" begin
    db = _RDB_unbooted()
    ld = db.ld
    # CA1_FOREIGN and CA1_CLAUSEREF: loadPredicate's `default: goto bad_clause`
    @test _q6_run(:I_FCALLDET0, UInt8[]; db=db)[1] === nothing
    @test _q6_run(:S_TRUSTME, UInt8[]; db=db)[1] === nothing
    st = _qx_state(UInt8[])
    @test !LK._qlf_operand!(
        ld, st, LK.qlf_clause_code(db.user, false), :T_DELAY, LK.CA1_TRIE_NODE, 3
    )
    # CA1_WORD: the 64 bits of the file are the operand (pl-qlf.c:1619-1624)
    r, b, = _q6_run(:B_SMALLINTW, _q5_i64(-7); db=db)
    @test !r && b.codes == [LK.B_SMALLINTW, reinterpret(LK.code, Int64(-7))]
    r, b, = _q6_run(:L_SMALLINTW, vcat(_q5_i64(1), _q5_i64(Int64(1) << 60)); db=db)
    @test b.codes == [LK.L_SMALLINTW, LK.VAROFFSET(1), LK.code(1) << 60]
    # S_CALLWRAPPER and S_TABLED: their first operand is a CA1_CLAUSEREF, the C's `bad_clause`; T_DELAY's is a CA1_TRIE_NODE
    for name in (:S_CALLWRAPPER, :S_TABLED, :T_DELAY)
        @test _q6_run(name, UInt8[]; db=db)[1] === nothing
    end
    # the other trie instructions load by their operand kinds: T_ATOM's CA1_DATA is packed as H_ATOM's
    foo = _q5_atom("qfoo")
    r, b, = _q6_run(:T_ATOM, _qx_atom("qfoo"); db=db)
    @test !r && b.codes == [LK.T_ATOM, LK.atom_operand(LK.code(1), LK._atom_word!(ld, foo))]
    @test _q5_same(b.literals, [foo])                  # no `==` on terms: the second term type refuses it
    r, b, = _q6_run(:T_TRY_ATOM, vcat(_q5_u32(9), _qx_atom("qfoo")); db=db)
    @test b.codes ==
        [LK.T_TRY_ATOM, LK.code(9), LK.atom_operand(LK.code(1), LK._atom_word!(ld, foo))]
    r, b, = _q6_run(:T_POP, UInt8[]; db=db)
    @test !r && b.codes == [LK.T_POP]
    # T_FUNCTOR's operand is the functor word itself, no literal (the run loop's `functor_t f = (functor_t)*PC++`)
    fw = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, foo), 2)
    r, b, = _q6_run(:T_FUNCTOR, _qx_functor("qfoo", 2); db=db)
    @test !r && b.codes == [LK.T_FUNCTOR, LK.code(fw)] && isempty(b.literals)
    r, b, = _q6_run(:T_TRY_FUNCTOR, vcat(_q5_u32(9), _qx_functor("qfoo", 2)); db=db)
    @test b.codes == [LK.T_TRY_FUNCTOR, LK.code(9), LK.code(fw)] && isempty(b.literals)
    # T_SMALLINT's is the tagged word of the integer in the file
    r, b, = _q6_run(:T_SMALLINT, _q5_i64(-8); db=db)
    @test b.codes == [LK.T_SMALLINT, LK.consInt(Int64(-8))]
    r, b, = _q6_run(:T_TRY_SMALLINT, vcat(_q5_u32(9), _q5_i64(8)); db=db)
    @test b.codes == [LK.T_TRY_SMALLINT, LK.code(9), LK.consInt(Int64(8))]
    # S_TRIE_GEN has no operand
    r, b, = _q6_run(:S_TRIE_GEN, UInt8[]; db=db)
    @test b.codes == [LK.S_TRIE_GEN]
end

# QLFB6d, piece B — loadPredicate (pl-qlf.c:1424-1745): the record of a predicate, its clauses' VM code and header. The streams are built by hand:
# the predicate's functor, its flags, then `C` clauses (line, the two source-file words, prolog_vars, variables, flags, the instructions of the pin's
# numbers: `_q6_op`), `L` includes, `X`. The expected code words are the kernel's. UNRUN (edit-only step).
@testset "loadPredicate (pl-qlf.c:1424-1745): the clauses of a predicate record land in the procedure" begin
    db = _q5_db()
    gd, ld = db.gd, db.ld
    ld.modules_source = db.user.index
    nul = _qx_code(LK.XR_NULL)
    ins(name) = _q5_u32(_q6_op(name))
    rec(name, ar, items...; pf=0) =
        vcat(_q5_func(name, ar), _q5_u32(pf), items..., _qx_code('X'))
    cls(line, of, sf, pv, nv, cf, items...) = vcat(
        _qx_code('C'),
        _q5_u32(line),
        of,
        sf,
        _q5_u32(pv),
        _q5_u32(nv),
        _q5_u32(cf),
        items...
    )
    defof(name, ar) =
        LK.isCurrentProcedure(LK.sym_key(_q5_atom(name)), ar, db.user).definition
    first_clause(def) = def.impl_clauses.first_clause.clause

    # a fact: header, flags and code; the stream is left after `X`
    st = _qx_state(
        vcat(
            rec(
                "qlpa",
                1,
                cls(
                    7,
                    nul,
                    nul,
                    1,
                    2,
                    LK.CLAUSE_UNIT_CLAUSE,
                    ins(:H_ATOM),
                    _qx_atom("qfoo"),
                    ins(:I_EXITFACT)
                );
                pf=LK.PRED_MULTIFILE
            ),
            _qx_code(0x55)
        )
    )
    @test LK.loadPredicate(ld, st, false) && LK.Sgetc(st.wicFd) == 0x55
    def = defof("qlpa", 1)
    cl = first_clause(def)
    @test cl.predicate === def && cl.line_no == 7 && cl.prolog_vars == 1 &&
        cl.variables == 2
    @test (cl.flags & LK.UNIT_CLAUSE) != 0 && cl.owner_no == 0 && cl.source_no == 0
    @test length(cl.codes) == 3 && cl.codes[1] == LK.H_ATOM &&
        cl.codes[3] == LK.I_EXITFACT && length(cl.literals) == 1
    @test def.impl_clauses.first_clause.next === nothing &&
        (def.flags & LK.P_MULTIFILE) != 0     # the predicate's flags are applied

    # skip: the clause is read to its end and dropped; the procedure exists, without a clause
    st = _qx_state(
        vcat(
            rec(
                "qlpb",
                1,
                cls(7, nul, nul, 1, 2, 0, ins(:H_ATOM), _qx_atom("qfoo"), ins(:I_EXITFACT));
                pf=LK.PRED_MULTIFILE
            ),
            _qx_code(0x55)
        )
    )
    @test LK.loadPredicate(ld, st, true) && LK.Sgetc(st.wicFd) == 0x55
    @test defof("qlpb", 1).impl_clauses.first_clause === nothing &&
        (defof("qlpb", 1).flags & LK.P_MULTIFILE) == 0   # skipped: no flags either

    # two clauses, an unknown byte between them (the C's `switch` has no default: it reads on), and an `L` include record (old format, version 68)
    old = vcat(
        _qx_atom("o"),
        _qx_atom("p"),
        _q5_i32(42),
        _qx_atom("f"),
        _qx_bytes(w -> LK.qlfPutDouble(1.5, w))
    )
    st = _qx_state(
        vcat(
            rec("qlpc", 0,
                cls(1, nul, nul, 0, 0, 0, ins(:I_EXITFACT)), _qx_code('L'), old,
                cls(2, nul, nul, 0, 0, 0, ins(:I_ENTER), ins(:I_EXIT))), _qx_code(0x55)); version=68)
    @test LK.loadPredicate(ld, st, false) && LK.Sgetc(st.wicFd) == 0x55
    # an op number past the table: `goto bad_clause`, the half-read clause is not installed
    bad = _qx_state(rec("qlpbad", 0, cls(1, nul, nul, 0, 0, 0, _q5_u32(400))); version=68)
    @test !LK.loadPredicate(ld, bad, false)
    @test startswith(qlf_error_text(ld), "Invalid or truncated QLF clause at ")
    @test defof("qlpbad", 0).impl_clauses.first_clause === nothing
    ref = defof("qlpc", 0).impl_clauses.first_clause
    @test ref.clause.line_no == 1 && ref.next.clause.line_no == 2 &&
        ref.next.clause.codes == [LK.I_ENTER, LK.I_EXIT]

    # a forward jump: I_ENTER (argKey of assertDefinition accepts only a head instruction, I_ENTER and the like first: pl-comp.c:6150; a body starts
    # after I_ENTER), C_IFTHENELSE var 4, label 9, then I_NOP, V_LABEL 9: the distance is the one word of I_NOP
    st = _qx_state(
        vcat(
            rec(
                "qlpd",
                0,
                cls(3, nul, nul, 0, 5, 0,
                    ins(:I_ENTER), ins(:C_IFTHENELSE), _q5_i64(4), _q5_u32(9), ins(:I_NOP),
                    _q5_u32(LK.V_LABEL), _q5_u32(9), ins(:I_EXITFACT))
            )
        )
    )
    @test LK.loadPredicate(ld, st, false)
    cl = first_clause(defof("qlpd", 0))
    @test cl.codes == [
        LK.I_ENTER,
        LK.C_IFTHENELSE,
        LK.VAROFFSET(4),
        reinterpret(LK.code, Int64(1)),
        LK.I_NOP,
        LK.I_EXITFACT
    ]

    # I_CONTEXT: the clause is a body-context clause and the predicate is a meta-predicate-context one (P_MFCONTEXT)
    st = _qx_state(
        vcat(
            rec(
                "qlpe",
                0,
                cls(4, nul, nul, 0, 0, 0,
                    ins(:I_ENTER), ins(:I_CONTEXT), _qx_code(LK.XR_MODULE),
                    _qx_atom("qa6d"),
                    ins(:I_EXITFACT))
            )
        )
    )
    @test LK.loadPredicate(ld, st, false)
    def = defof("qlpe", 0)
    @test (first_clause(def).flags & LK.CL_BODY_CONTEXT) != 0 &&
        (def.flags & LK.P_MFCONTEXT) != 0
    @test (defof("qlpa", 1).flags & LK.P_MFCONTEXT) == 0

    # source files: owner and source of the clause are the files' indexes (the same file read twice is one object)
    sfw(path) = vcat(
        _qx_code(LK.XR_FILE, 'u'),
        _qx_atom(path),
        _qx_bytes(w -> LK.qlfPutDouble(12.5, w))
    )
    st = _qx_state(
        vcat(
            rec(
                "qlpf",
                0,
                cls(5, sfw("/qlfb6d/o.pl"), sfw("/qlfb6d/f.pl"), 0, 0, 0, ins(:I_EXITFACT))
            )
        )
    )
    st.currentSource = LK.lookupSourceFile(gd, _q5_atom("/qlfb6d/cur.pl"), true)
    @test LK.loadPredicate(ld, st, false)
    cl = first_clause(defof("qlpf", 0))
    @test cl.source_no != 0 && cl.owner_no != 0 && cl.source_no != cl.owner_no      # the owner word is read first, the source second
    @test cl.source_no != st.currentSource.index && cl.owner_no != st.currentSource.index
    sfs = [p for p in values(st.XR.pointers) if p isa LK.SourceFile]
    owner = only(p for p in sfs if p.index == cl.owner_no)
    @test owner.current_procedure ===
        LK.isCurrentProcedure(LK.sym_key(_q5_atom("qlpf")), 0, db.user)   # csf->current_procedure = proc

    # a clause with trie instructions loads (pl-qlf.c:1583-1610, by operand kind)
    st = _qx_state(
        rec(
            "qlpg",
            0,
            cls(
                1, nul, nul, 0, 0, 0,
                ins(:I_ENTER), ins(:T_ATOM), _qx_atom("qfoo"), ins(:T_POP), ins(:I_EXIT)
            )
        )
    )
    @test LK.loadPredicate(ld, st, false)
    foo = _q5_atom("qfoo")
    @test first_clause(defof("qlpg", 0)).codes == [
        LK.I_ENTER, LK.T_ATOM, LK.atom_operand(LK.code(1), LK._atom_word!(ld, foo)),
        LK.T_POP, LK.I_EXIT
    ]
    # a dict in a clause (pl-qlf.c:1640-1697 and its `resortDictsInClause`): skipped, it asserts nothing; kept, the clause is there
    bytes = rec(
        "qlph",
        0,
        cls(
            1, nul, nul, 0, 0, 0,
            ins(:H_FUNCTOR), _q5_dictfunc(3), ins(:H_VOID), ins(:H_SMALLINT), _q5_i64(1),
            ins(:H_ATOM), _qx_atom("ka"), ins(:H_POP), ins(:I_EXITFACT)
        )
    )
    @test LK.loadPredicate(ld, _qx_state(bytes), true)
    @test defof("qlph", 0).impl_clauses.first_clause === nothing
    @test LK.loadPredicate(ld, _qx_state(bytes), false)
    loaded = first_clause(defof("qlph", 0)).codes
    @test length(loaded) == 9 && loaded[1] == LK.H_FUNCTOR && loaded[3] == LK.H_VOID &&
        loaded[end] == LK.I_EXITFACT
    # a byte that is no `case` of the switch is a format error (`default: return qlfLoadError(state)`), the end of the file too
    st = _qx_state(vcat(_q5_func("qlpi", 0), _q5_u32(0), UInt8['Z', 0x00, 'X', 0x55]))
    @test !LK.loadPredicate(ld, st, false)
    @test startswith(qlf_error_text(ld), "Invalid QLF record at ")
    st = _qx_state(vcat(_q5_func("qlpi", 0), _q5_u32(0)))
    @test !LK.loadPredicate(ld, st, false)
    @test startswith(qlf_error_text(ld), "Invalid QLF record at ")
end

@testset "_qlf_operand! CA1_LPROC: a state file of version 71 holds the functor of the procedure (pl-qlf.c:1580)" begin
    r, b, = _q6_run(:I_CALL, _q5_func("qcallee71", 1); version=71)
    @test length(b.procedures) == 1 && b.codes == [LK.I_CALL, LK.code(1)]
end

# KILL3 row for QLFB6b-P1 (`loadPredicate` does not read an `L` include record). pl-qlf.c:1457-1459: inside a predicate record `case 'L': loadInclude(state, false); continue;`
# reads the entry whole AND asserts `system:'$included'(Path, Line, File, Time)` (skip is false whatever the record's own skip). The existing loadPredicate testset
# reads a version 68 `L` entry, but a mutant that leaves the entry's bytes to the loop (the C `switch` has no default: it reads on) passes it, as no row there reads
# the fact. Here the entry is the version 72 form and the fact is read back; the stream position after `X` and the second clause's line are read too.
@testset "KILL3 loadPredicate: an `L` entry inside the record asserts its `\$included/4` fact (pl-qlf.c:1457-1459; QLFB6b-P1)" begin
    db = _q5_db()
    gd, ld = db.gd, db.ld
    ld.modules_source = db.user.index
    nul = _qx_code(LK.XR_NULL)
    ins(name) = _q5_u32(_q6_op(name))
    s(x) = _qx_bytes(w -> LK.qlfPutString(x, LK.STR_NOLEN, w))
    cls(line, items...) = vcat(
        _qx_code('C'), _q5_u32(line), nul, nul, _q5_u32(0), _q5_u32(0), _q5_u32(0),
        items...
    )
    new = vcat(
        s("/s/kf.pl"),
        _q5_i64(5),
        s("/s/ko.pl"),
        s("/s/kp.pl"),
        _q5_i32(77),
        _qx_bytes(w -> LK.qlfPutDouble(2.25, w))
    )
    sysdb = _RDB(gd, ld, LK.MODULE_system(gd))
    incl() =
        [t for (t, _) in _rcall(sysdb, _rf("\$included", _rv(1), _rv(2), _rv(3), _rv(4)))]
    n0 = length(incl())
    st = _qx_state(
        vcat(
            _q5_func("qk3p", 0), _q5_u32(0),
            cls(1, ins(:I_EXITFACT)),
            _qx_code('L'), new,
            cls(2, ins(:I_ENTER), ins(:I_EXIT)),
            _qx_code('X'), _qx_code(0x55)
        )
    )
    @test LK.loadPredicate(ld, st, false) && LK.Sgetc(st.wicFd) == 0x55
    r = incl()
    @test length(r) == n0 + 1
    @test any(occursin("'/s/kp.pl',77,'/s/kf.pl',2.25", x) for x in r)        # path, line, file, time
    def = LK.isCurrentProcedure(LK.sym_key(_q5_atom("qk3p")), 0, db.user).definition
    ref = def.impl_clauses.first_clause
    @test ref.clause.line_no == 1 && ref.next.clause.line_no == 2
    @test ref.next.clause.codes == [LK.I_ENTER, LK.I_EXIT]
end
