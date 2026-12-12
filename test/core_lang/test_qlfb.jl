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
