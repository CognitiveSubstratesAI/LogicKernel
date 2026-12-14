# ORIGINAL: the unit test of the pl-rec.c byte-code helpers of REC2 (src/pl-rec.jl): `addUintBuffer`, `addChars`, `addAtomValue`, `init_cycle`,
# `record_data`/`discard_record_data`, `rec_error`, `initRecords`, `cleanupRecords`, `readSizeInt`, `unregister_atom_rec`, `init_copy_vars`,
# `free_copy_vars`, `fetchFloat`, `fetchExtFloat`, `fetchChars`, `fetchAtom`, `fetchAtomW`, `skipAtom`, `skipSizeInt`, `skipLong`.
# test/db/test_rec_helpers.jl — upstream's callers of these are the external record (`fast_term_serialized/2`, `fast_read/2`: no code yet), so
# the functions are called directly. Expected values: swipl 10.1.20 `fast_term_serialized/2` (measured 2026-12-12) for the bytes — a size int
# of 3 is [3], of 201 [129,73], of 20001 [129,156,33], of 127 [127], of 128 [129,0], of 16383 [255,127], of 16384 [129,128,0]; the atom abc is
# [11,3,97,98,99] (EXT_ATOM, length, text), `€x` [12,8,172,32,0,0,120,0,0,0] (EXT_WATOM, length in bytes, UCS-4 little endian), the float 1.5
# [14,0,0,0,0,0,0,248,63] (header byte and opcode precede the payload). The syntax error of `readSizeInt` is the C text's own: swipl 10.1.20
# predates `readSizeInt` (it answers `syntax_error(fastrw_atom)` on the same bytes), the pin af9e2e7e raises `PL_syntax_error("fastrw_size", in)`.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-rec.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RH = lk_term_type(Union{Int64, Float64, String})
_rhs(::Type{T}, x) where {T} = lk_sym(T, Symbol(x))

"A fresh engine of the term type `T`."
_rh_engine(::Type{T}) where {T} = LK.PL_local_data{T}(LK.PL_global_data{T}())

"A fresh `compile_info` of the term type `T`."
_rh_info(::Type{T}) where {T} =
    LK.compile_info{T}(UInt8[], Int[], T[], Tuple{Int, LK.word}[], 0, 0)

"A copy state over the first byte of a code."
_rh_copy() = LK.copy_info(1, Int[], 0, 0)

"The formal of the pending `error(Formal, _)` of `ld`, or `nothing`."
function _rh_formal(ld)
    ld.exception_term == 0 && return nothing
    return child(lk_answer(ld, ld.exception_term), 2)
end

"The size int of `v`, as `addUintBuffer` writes it."
function _rh_size(v::UInt)
    b = UInt8[]
    LK.addUintBuffer(b, v)
    return b
end

"The code `addInt64` writes for `v`."
function _rh_int64(v::Int64)
    info = _rh_info(_RH)
    LK.addInt64(info, v)
    return info.code
end

"A string stream over `bytes`, to read from."
_rh_stream(bytes::Vector{UInt8}) = LK.Sopen_string(copy(bytes), length(bytes), "r")

@testset "pl-rec.c addUintBuffer, fetchSizeInt, skipSizeInt" begin
    # the bytes: swipl's (the length of an atom is a size int)
    rows = (
        (UInt(0), UInt8[0]),
        (UInt(3), UInt8[3]),
        (UInt(127), UInt8[127]),
        (UInt(128), UInt8[129, 0]),
        (UInt(201), UInt8[129, 73]),
        (UInt(16383), UInt8[255, 127]),
        (UInt(16384), UInt8[129, 128, 0]),
        (UInt(20001), UInt8[129, 156, 33])
    )
    for (v, bytes) in rows
        @test _rh_size(v) == bytes
        b = _rh_copy()
        @test LK.fetchSizeInt(bytes, b) == Int(v)
        @test b.data == length(bytes) + 1
        # skipSizeInt moves past the size and no further, whatever follows
        code = vcat(bytes, UInt8[0x7f, 0x7f])
        b = _rh_copy()
        LK.skipSizeInt(code, b)
        @test b.data == length(bytes) + 1
    end
    # the largest: 64 bits are one bit and nine more groups of 7 (the format's own: swipl's sizes never get here)
    @test _rh_size(typemax(UInt)) ==
        UInt8[0x81, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x7f]
    # `addSizeInt` is `addUintBuffer` on the code
    info = _rh_info(_RH)
    LK.addSizeInt(info, 201)
    @test info.code == UInt8[129, 73]
end

@testset "pl-rec.c skipLong" begin
    for v in (Int64(0), Int64(1), Int64(-5), Int64(201), typemax(Int64), typemin(Int64))
        bytes = _rh_int64(v)
        code = vcat(bytes, UInt8[0x55])
        b = _rh_copy()
        LK.skipLong(code, b)
        @test b.data == length(bytes) + 1       # past the byte count and its bytes: at the 0x55
        b = _rh_copy()
        @test LK.fetchInt64(bytes, b) == v      # the same bytes read back
        @test b.data == length(bytes) + 1
    end
end

@testset "pl-rec.c addChars, addAtomValue, fetchAtom, skipAtom" begin
    # swipl: abc -> [11,3,97,98,99]: the code of the helpers is [3,97,98,99]
    ld = _rh_engine(_RH)
    info = _rh_info(_RH)
    LK.addChars(info, 3, UInt8[97, 98, 99, 100])             # the first 3 bytes only
    @test info.code == UInt8[3, 97, 98, 99]
    # an atom made from the bytes has its interface symbol, and is the atom `_atom_word!` makes of the symbol
    b = _rh_copy()
    w = LK.fetchAtom(ld, UInt8[3, 97, 98, 99], b)
    @test b.data == 5
    @test lk_name(LK._atom_value(ld, w)) == :abc            # the symbol was recorded by fetchAtom
    @test w == LK._atom_word!(ld, _rhs(_RH, :abc))
    # addAtomValue gives the same bytes back
    info = _rh_info(_RH)
    LK.addAtomValue(info, LK.atomValue(ld.atoms, w))
    @test info.code == UInt8[3, 97, 98, 99]
    # an atom the engine has not met: made by the bytes alone, then the term side finds it
    b = _rh_copy()
    w2 = LK.fetchAtom(ld, UInt8[7, 0x66, 0x72, 0x65, 0x73, 0x68, 0x65, 0x72], b)
    @test lk_name(LK._atom_value(ld, w2)) == :fresher
    @test w2 == LK._atom_word!(ld, _rhs(_RH, :fresher))
    # skipAtom: past the length and the text, 4 bytes for abc
    b = _rh_copy()
    LK.skipAtom(UInt8[3, 97, 98, 99, 0x7f], b)
    @test b.data == 5
    b = _rh_copy()
    LK.skipAtom(UInt8[0, 0x7f], b)                           # the empty text
    @test b.data == 2
end

@testset "pl-rec.c addAtomValue, fetchAtomW (wide text)" begin
    # swipl: '€x' -> [12,8,172,32,0,0,120,0,0,0]: opcode 12 (EXT_WATOM), the length in bytes, two UCS-4 code points
    bytes = UInt8[8, 172, 32, 0, 0, 120, 0, 0, 0]
    ld = _rh_engine(_RH)
    b = _rh_copy()
    w = LK.fetchAtomW(ld, bytes, b)
    @test b.data == length(bytes) + 1
    @test w == LK.lookupUCSAtom(ld.atoms, UInt32[0x20ac, 0x78])
    @test lk_name(LK._atom_value(ld, w)) == Symbol("€x")   # its interface symbol is recorded
    @test w == LK._atom_word!(ld, _rhs(_RH, "€x"))
    info = _rh_info(_RH)
    LK.addAtomValue(info, LK.atomValue(ld.atoms, w))
    @test info.code == bytes
    # skipAtom steps over a wide text as it does over a narrow one
    b = _rh_copy()
    LK.skipAtom(vcat(bytes, UInt8[0x7f]), b)
    @test b.data == length(bytes) + 1
end

@testset "pl-rec.c fetchFloat, fetchExtFloat, fetchChars" begin
    # swipl: 1.5 -> [14,0,0,0,0,0,0,248,63]: the double's 8 bytes after the opcode, the least significant byte first
    bytes = UInt8[0, 0, 0, 0, 0, 0, 248, 63]
    b = _rh_copy()
    @test LK.fetchFloat(bytes, b) === 1.5
    @test b.data == 9
    b = _rh_copy()
    @test LK.fetchExtFloat(bytes, b) === 1.5
    @test b.data == 9
    @test LK.double_byte_order == (0, 1, 2, 3, 4, 5, 6, 7)
    # `addWord` of the bits and `fetchFloat` are inverses; so is the external form
    for v in (1.5, -0.0, 2.5e-300, Inf, -1.0e300)
        info = _rh_info(_RH)
        LK.addWord(info, reinterpret(UInt64, v))
        b = _rh_copy()
        @test LK.fetchFloat(info.code, b) === v
        b = _rh_copy()
        @test LK.fetchExtFloat(info.code, b) === v
    end
    # fetchChars: `len` bytes into `to`, the rest of `to` untouched
    code = UInt8[9, 10, 11, 12, 13]
    b = _rh_copy()
    b.data = 2
    to = zeros(UInt8, 5)
    LK.fetchChars(code, b, 3, to)
    @test to == UInt8[10, 11, 12, 0, 0]
    @test b.data == 5
end

@testset "pl-rec.c init_copy_vars, free_copy_vars, init_cycle" begin
    b = _rh_copy()
    @test LK.init_copy_vars(b, 3) === true
    @test b.vars == [0, 0, 0]                                # none met yet
    b.vars[2] = 17
    @test LK.init_copy_vars(b, 2) === true                   # sized again, cleared
    @test b.vars == [0, 0]
    @test LK.init_copy_vars(b, 0) === true
    @test isempty(b.vars)
    LK.init_copy_vars(b, 4)
    @test LK.free_copy_vars(b) === nothing
    @test isempty(b.vars)
    @test LK.init_cycle(_rh_engine(_RH)) === nothing
end

@testset "pl-rec.c record_data, discard_record_data" begin
    for simple in (true, false)
        info = _rh_info(_RH)
        append!(info.code, UInt8[1, 2, 3])
        data = LK.record_data{_RH}(simple, info, UInt8[9, 9])
        @test LK.discard_record_data(data) === nothing
        @test isempty(data.info.code)
        # a simple record has no header: upstream leaves it alone
        @test data.hdr == (simple ? UInt8[9, 9] : UInt8[])
    end
end

@testset "pl-rec.c rec_error" begin
    ld = _rh_engine(_RH)
    info = _rh_info(_RH)
    @test info.error == LK.ENONE                              # the six-argument constructor: no error, two zero words
    @test info.econtext == (LK.word(0), LK.word(0))
    info.error = LK.EFAST_SERIALIZE
    info.econtext = (LK._atom_word!(ld, _rhs(_RH, :some_blob)), info.econtext[2])
    @test LK.rec_error(ld, info) === false
    @test lk_eq(
        _rh_formal(ld),
        mk_expr(
            _RH,
            _RH[
                _rhs(_RH, :permission_error), _rhs(_RH, :fast_serialize), _rhs(_RH, :blob),
                _rhs(_RH, :some_blob)
            ]
        )
    )
    # upstream's `assert(0)` for a code it does not have
    ld = _rh_engine(_RH)
    info = _rh_info(_RH)
    @test_throws ErrorException LK.rec_error(ld, info)       # ENONE
    info.error = 99
    @test_throws ErrorException LK.rec_error(ld, info)
    @test ld.exception_term == 0
end

@testset "pl-rec.c initRecords, cleanupRecords" begin
    gd = LK.PL_global_data{_RH}()
    key = LK.consInt(5)
    l = LK.lookupRecordList(gd, key)
    @test !isempty(gd.record_lists)
    @test length(gd.record_lists_order) == 1
    @test LK.lookupRecordList(gd, key) === l
    @test LK.cleanupRecords(gd) === nothing
    @test isempty(gd.record_lists)
    @test isempty(gd.record_lists_order)
    @test LK.lookupRecordList(gd, key) !== l                   # a new list: the old one is gone
    LK.lookupRecordList(gd, LK.consInt(6))
    @test length(gd.record_lists_order) == 2
    @test LK.initRecords(gd) === nothing
    @test isempty(gd.record_lists)
    @test isempty(gd.record_lists_order)
end

@testset "pl-rec.c readSizeInt" begin
    to = zeros(UInt8, 11)
    # the size ints of swipl (see the first testset): bytes read and the size; the bytes are copied to `to`
    ld = _rh_engine(_RH)
    rows = (
        (UInt(3), UInt8[3]), (UInt(201), UInt8[129, 73]), (UInt(20001), UInt8[129, 156, 33])
    )
    for (v, bytes) in rows
        fill!(to, 0)
        r = LK.readSizeInt(ld, _rh_stream(vcat(bytes, UInt8[0x7f])), to)
        @test r == (length(bytes), v)
        @test to[1:length(bytes)] == bytes
    end
    # it stops after the byte whose 8th bit is clear: the next one stays in the stream
    s = _rh_stream(UInt8[129, 73, 0x55])
    @test LK.readSizeInt(ld, s, to) == (2, UInt(201))
    @test LK.Sgetc(s) == 0x55
    # the largest size, 10 bytes
    big = _rh_size(typemax(UInt))
    @test LK.readSizeInt(ld, _rh_stream(big), to) == (10, typemax(UInt))
    @test to[1:10] == big
    @test ld.exception_term == 0
    # swipl's `PL_syntax_error("fastrw_size", in)` (pl-rec.c at the pin af9e2e7e; 10.1.20 has no readSizeInt, see the header), each from a fresh engine:
    # the stream ends inside the number; 11 bytes with the 8th bit set (`t-to > 10`); a value that would overflow 64 bits (`r > (SIZE_MAX>>7)`)
    for bytes in (
        UInt8[],
        UInt8[0x81, 0x81],
        fill(0x81, 11),
        vcat(fill(0xff, 9), UInt8[0x7f])
    )
        ld = _rh_engine(_RH)
        @test LK.readSizeInt(ld, _rh_stream(bytes), zeros(UInt8, 11)) === nothing
        @test lk_eq(
            _rh_formal(ld),
            mk_expr(_RH, _RH[_rhs(_RH, :syntax_error), _rhs(_RH, :fastrw_size)])
        )
    end
end

@testset "pl-rec.c unregister_atom_rec" begin
    # compiled upstream only with O_DEBUG_ATOMGC; it is PL_unregister_atom, which the kernel refuses by name (no atom GC)
    ld = _rh_engine(_RH)
    @test_throws LK.NotPortedError LK.unregister_atom_rec(ld, _rhs(_RH, :abc))
    err = try
        LK.unregister_atom_rec(ld, _rhs(_RH, :abc))
        nothing
    catch e
        e
    end
    @test err isa LK.NotPortedError
    @test occursin("PL_unregister_atom", err.what)
end

# init_cycle, init_copy_vars and free_copy_vars are called by compileTermToHeap and copyRecordToGlobal: test/db/test_record_swipl.jl,
# test/core_lang/test_findall_swipl.jl and test/core_lang/test_slot_indirects.jl run those two end to end.
