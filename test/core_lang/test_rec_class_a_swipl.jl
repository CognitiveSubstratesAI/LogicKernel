# ORIGINAL: PORT-Q4 — the pl-rec.c functions the port queue listed without a counted marker: addChars,
# addAtomValue, init_cycle, discard_record_data, readSizeInt, init_copy_vars, free_copy_vars, fetchFloat,
# fetchChars, skipAtom, skipLong, unregister_atom_rec, initRecords and cleanupRecords. Upstream's own tests of
# records are run when plunit runs (R2), so this file shadows no upstream path.
# test/core_lang/test_rec_class_a_swipl.jl — on every term type, white box (these are the internals of the
# record's byte code; swipl cannot be queried for them, so every expected value is hand-written from
# pl-rec.c at the pin, the opcode layout being `addSizeInt`'s: 7 bits per byte, the last byte without bit 8):
#   * the code written: addChars and addAtomValue (a size, then the bytes; the atom's `length`, not the
#     length of its name vector), the one-byte and two-byte size;
#   * the code read back: fetchFloat (bytes of `addWord`), fetchChars, skipAtom and skipLong over what
#     addChars and addInt64 wrote, each with the position it leaves;
#   * the state: init_cycle empties the marks, discard_record_data empties the code and, unless simple,
#     the header; init_copy_vars makes the zeroed table, free_copy_vars drops it, and copyRecordToGlobal
#     (findall/3's copy) still puts a record back with them;
#   * readSizeInt on a memory stream: one byte, two bytes, a size of 11 bytes (nothing), the end of the
#     stream (the syntax error `fastrw_size`, nothing);
#   * initRecords and cleanupRecords on the recorded database; unregister_atom_rec.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones: src/pl-rec.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"A fresh compilation state."
_rca_info() = LK.compile_info{_R}(UInt8[], Int[], _R[], Tuple{Int, LK.word}[], 0, 0)

"An atom whose text is the first `len` bytes of `name` (the rest of the vector is not the atom's)."
_rca_atom(name::Vector{UInt8}, len::Int) =
    LK.atom(nothing, UInt64(0), UInt32(0), UInt32(0), LK.ATOM_TYPE_INVALID, len, name)

@testset "addChars and addAtomValue: the size, then the bytes" begin
    info = _rca_info()
    LK.addChars(info, 3, UInt8[0x61, 0x62, 0x63, 0x7a, 0x7a])      # only the first 3 bytes
    @test info.code == UInt8[0x03, 0x61, 0x62, 0x63]
    info = _rca_info()
    LK.addChars(info, 0, UInt8[0x61])
    @test info.code == UInt8[0x00]
    info = _rca_info()
    LK.addChars(info, 200, fill(0x41, 200))                         # 200 = 1*128 + 72: 0x81, 0x48
    @test info.code[1:2] == UInt8[0x81, 0x48]
    @test length(info.code) == 202 && all(==(0x41), info.code[3:end])
    info = _rca_info()
    LK.addAtomValue(info, _rca_atom(Vector{UInt8}(codeunits("hello!")), 5))   # length 5, name of 6
    @test info.code == UInt8[0x05, 0x68, 0x65, 0x6c, 0x6c, 0x6f]
    # appended to the code already there, as the other add* functions
    LK.addOpCode(info, LK.PL_TYPE_ATOM)
    LK.addChars(info, 1, UInt8[0x7a])
    @test info.code[end - 2:end] == UInt8[LK.PL_TYPE_ATOM, 0x01, 0x7a]
end

@testset "init_cycle and discard_record_data" begin
    info = _rca_info()
    push!(info.marks, (3, UInt64(7)))
    push!(info.marks, (9, UInt64(8)))
    LK.init_cycle(info)
    @test isempty(info.marks)
    # a compilation still finds its marks after init_cycle: compileTermToHeap calls it first
    ld = LK.PL_local_data{_R}(LK.PL_global_data{_R}())
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, _rf("f", _rv(1), _rv(1)))
    r = LK.compileTermToHeap(ld, t)
    @test r.nvars == 1

    i1 = _rca_info()
    append!(i1.code, UInt8[1, 2, 3])
    d1 = LK.record_data{_R}(true, i1, UInt8[9, 9])
    LK.discard_record_data(d1)
    @test isempty(d1.info.code)
    @test d1.hdr == UInt8[9, 9]                                     # simple: no header to drop
    i2 = _rca_info()
    append!(i2.code, UInt8[1, 2, 3])
    d2 = LK.record_data{_R}(false, i2, UInt8[9, 9])
    LK.discard_record_data(d2)
    @test isempty(d2.info.code)
    @test isempty(d2.hdr)
end

@testset "init_copy_vars and free_copy_vars; copyRecordToGlobal with them" begin
    b = LK.copy_info(1, LK._NO_COPY_VARS, 1, 1)
    @test LK.init_copy_vars(b, 3)
    @test b.vars == [0, 0, 0]
    b.vars[2] = 17
    @test LK.init_copy_vars(b, 3)                                   # a new table: nothing met
    @test b.vars == [0, 0, 0]
    @test LK.init_copy_vars(b, 0)
    @test isempty(b.vars)
    @test LK.init_copy_vars(b, 2)
    @test LK.free_copy_vars(b) === nothing
    @test isempty(b.vars)
    # the shared empty table is never written to
    @test isempty(LK._NO_COPY_VARS)
    # the copy: f(X, Y, X) back with X fresh, twice (a second copy has its own table)
    ld = LK.PL_local_data{_R}(LK.PL_global_data{_R}())
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, _rf("f", _rv(1), _rv(2), _rv(1)))
    r = LK.compileTermToHeap(ld, t)
    @test r.nvars == 2
    for _ in 1:2
        c = LK.PL_new_term_ref(ld)
        @test LK.copyRecordToGlobal(ld, c, r)
        out = lk_answer(ld, c)
        @test kind(out) === EXPR && nchildren(out) == 4
        @test LK.compareStandard(child(out, 2), child(out, 4), true) == 0
        @test LK.compareStandard(child(out, 2), child(out, 3), true) != 0
    end
end

@testset "fetchFloat, fetchChars, skipAtom and skipLong read what was written" begin
    for x in (1.5, -0.0, Inf, 2.0^-1074, -123456.789)
        info = _rca_info()
        LK.addWord(info, reinterpret(UInt64, x))                    # a double's bytes: addWord's order
        b = LK.copy_info(1, Int[], 1, 1)
        y = LK.fetchFloat(info.code, b)
        @test reinterpret(UInt64, y) == reinterpret(UInt64, x)
        @test b.data == 9
    end
    # a float read after an opcode, from where the copy stands
    info = _rca_info()
    LK.addOpCode(info, 0x05)
    LK.addWord(info, reinterpret(UInt64, 0.25))
    b = LK.copy_info(2, Int[], 1, 1)
    @test LK.fetchFloat(info.code, b) == 0.25
    @test b.data == 10

    # addChars, read: the size, then fetchChars into the buffer; the position after the text
    info = _rca_info()
    LK.addChars(info, 4, UInt8[0x6a, 0x75, 0x6c, 0x69])
    LK.addOpCode(info, 0x77)                                        # what follows the text
    b = LK.copy_info(1, Int[], 1, 1)
    len = LK.fetchSizeInt(info.code, b)
    @test len == 4
    to = fill(0x00, 6)
    LK.fetchChars(info.code, b, len, to)
    @test to == UInt8[0x6a, 0x75, 0x6c, 0x69, 0x00, 0x00]
    @test b.data == 6
    @test info.code[b.data] == 0x77
    LK.fetchChars(info.code, b, 0, to)                              # nothing to fetch, nothing moves
    @test b.data == 6 && to[1] == 0x6a

    # skipAtom: the size and the text, in one and in two size bytes
    for n in (0, 1, 127, 128, 300)
        info = _rca_info()
        LK.addChars(info, n, fill(0x41, n))
        LK.addOpCode(info, 0x77)
        b = LK.copy_info(1, Int[], 1, 1)
        LK.skipAtom(info.code, b)
        @test info.code[b.data] == 0x77
        @test b.data == length(info.code)
    end

    # skipLong: the byte count of addInt64, then the bytes
    for v in (Int64(0), Int64(1), Int64(-1), Int64(255), Int64(-256), Int64(2)^40, typemin(Int64), typemax(Int64))
        info = _rca_info()
        LK.addInt64(info, v)
        LK.addOpCode(info, 0x77)
        b = LK.copy_info(1, Int[], 1, 1)
        LK.skipLong(info.code, b)
        @test info.code[b.data] == 0x77
        @test b.data == length(info.code)
        b2 = LK.copy_info(1, Int[], 1, 1)
        @test LK.fetchInt64(info.code, b2) == v                     # the same position as a read
        @test b2.data == b.data
    end
end

"A memory stream on the bytes."
_rca_stream(bytes::Vector{UInt8}) = LK.Sopen_string(bytes, length(bytes), "r")

@testset "readSizeInt" begin
    ld = LK.PL_local_data{_R}(LK.PL_global_data{_R}())
    sz = Ref(-1)
    to = fill(0x00, 16)
    # one byte
    s = _rca_stream(UInt8[0x05, 0x99])
    @test LK.readSizeInt(ld, s, to, sz) == 2                        # the index after the byte written
    @test sz[] == 5 && to[1] == 0x05
    @test LK.Sgetc(s) == 0x99                                       # nothing more was read
    # two bytes: 200 = 0x81 0x48
    s = _rca_stream(UInt8[0x81, 0x48, 0x01])
    @test LK.readSizeInt(ld, s, to, sz) == 3
    @test sz[] == 200 && to[1:2] == UInt8[0x81, 0x48]
    # what addSizeInt wrote
    for n in (0, 1, 127, 128, 16383, 16384, 123456789, typemax(Int) >> 1)
        info = _rca_info()
        LK.addSizeInt(info, n)
        s = _rca_stream(copy(info.code))
        @test LK.readSizeInt(ld, s, to, sz) == length(info.code) + 1
        @test sz[] == n
        @test to[1:length(info.code)] == info.code
    end
    # ten bytes with the continuation bit set and an eleventh: more than 10 bytes read is NULL
    s = _rca_stream(vcat(fill(0x81, 10), UInt8[0x01]))
    @test LK.readSizeInt(ld, s, to, sz) === nothing
    @test LK.PL_exception(ld, 0) == 0                               # no error, only NULL
    # ten bytes in all is still a size: the last one without the continuation bit
    s = _rca_stream(vcat(fill(0x81, 9), UInt8[0x01]))
    @test LK.readSizeInt(ld, s, to, sz) == 11
    # the end of the stream before the last byte: the syntax error fastrw_size
    sz[] = -1
    s = _rca_stream(UInt8[0x81])
    @test LK.readSizeInt(ld, s, to, sz) === nothing
    @test sz[] == -1                                                # not written
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    s = _rca_stream(UInt8[])
    @test LK.readSizeInt(ld, s, to, sz) === nothing
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
end

@testset "initRecords, cleanupRecords on the recorded database" begin
    gd = LK.PL_global_data{_R}()
    @test isempty(gd.record_lists) && isempty(gd.record_lists_order)
    l1 = LK.lookupRecordList(gd, UInt64(0x1234))
    l2 = LK.lookupRecordList(gd, UInt64(0x5678))
    @test length(gd.record_lists) == 2 && length(gd.record_lists_order) == 2
    @test LK.lookupRecordList(gd, UInt64(0x1234)) === l1
    @test LK.cleanupRecords(gd) === nothing
    @test isempty(gd.record_lists) && isempty(gd.record_lists_order)
    @test LK.lookupRecordList(gd, UInt64(0x1234)) !== l1             # a new list: the old is gone
    @test LK.initRecords(gd) === nothing
    @test isempty(gd.record_lists) && isempty(gd.record_lists_order)
    @test LK.initRecords(gd) === nothing                            # an empty database stays empty
    @test LK.cleanupRecords(gd) === nothing
    @test l2.key == UInt64(0x5678)
end

@testset "unregister_atom_rec" begin
    @test LK.unregister_atom_rec(UInt64(0x1234)) === nothing
end
