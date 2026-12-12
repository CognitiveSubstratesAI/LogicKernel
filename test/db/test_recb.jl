# ORIGINAL: the unit test of the pl-rec.c functions of RECB (src/pl-rec.jl): `addUnalignedBuf`, `addFloat`, `addAtom`, `addFunctor`,
# `fetchOpCode`, `is_external`, `PL_erase_external`, `freeRecord`, `unallocRecordRef`, `unallocRecordList`, `free_recordlist_symbol`
# and `cleanupRecords`' call of the last.
# test/db/test_recb.jl — upstream's callers of the first group are the external record (`fast_term_serialized/2`, `fast_read/2`:
# not ported), so the functions are called directly and their bytes compared with swipl's. Expected values: swipl 10.1.20
# `fast_term_serialized/2` (measured 2026-12-12), the bytes after the header byte: abc [11,3,97,98,99], `[]` [9], `€x`
# [12,8,172,32,0,0,120,0,0,0], f(abc) [13,1,11,1,102, 11,3,97,98,99] (EXT_COMPOUND, arity, name atom, the argument), foo(bar,..)
# [13,2,11,3,102,111,111,...], a dict `_{a:1}` [13,3,10,...] (the reserved atom `dict` is the one byte 10), [a|b] [8,...], the floats 1.5
# [14,0,0,0,0,0,0,248,63], -0.0 [14,0,0,0,0,0,0,0,128], 1.5e300 [14,53,88,0,102,45,235,65,126]; a blob in a term raises
# `permission_error(fast_serialize, blob, B)`. The whole records for `is_external`: 5 [118,1,5], -5 [118,1,251], 1000 [118,2,3,232],
# 123456789012345 [118,6,112,72,134,13,223,121], abc [122,11,3,97,98,99], `[]` [122,9], `€x` [122,12,8,172,32,0,0,120,0,0,0], f(a)
# [114,8,2,13,1,11,1,102,11,1,97], f(X,Y,X) [98,11,4,2,13,3,11,1,102,1,0,1,1,1,0], a variable [98,2,0,1,1,0]. Hand values, with the
# reason: the non-external float and word bytes (the C's `memcpy` of the memory order, the machine's little endian), the
# `version_map` (the C's `v2_map`), the fall-through of `is_external` (the C has no `break` after the atom's switch), the freeing of
# the lists (no Prolog goal reads a record list after `PL_cleanup`).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-rec.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RB = lk_term_type(Union{Int64, Float64, String})
_rbs(::Type{T}, x) where {T} = lk_sym(T, Symbol(x))

"A fresh engine of the term type `T`."
_rb_engine(::Type{T}) where {T} = LK.PL_local_data{T}(LK.PL_global_data{T}())

"A fresh `compile_info` of the term type `T`."
_rb_info(::Type{T}) where {T} =
    LK.compile_info{T}(UInt8[], Int[], T[], Tuple{Int, LK.word}[], 0, 0)

"A copy state over the first byte of a code."
_rb_copy() = LK.copy_info(1, Int[], 0, 0)

"The 8 bytes of the word `w`, the least significant first (the C's `memcpy` of a word on the little endian machine)."
_rb_le(w::UInt64) = UInt8[(w >> (8 * i)) % UInt8 for i in 0:7]

"A record of the term type `T` with nothing in it."
_rb_record(::Type{T}) where {T} = LK.record{T}(0, 0, UInt8[], T[])

"The list of `key` in `gd`, with `n` references of empty records linked at its end."
function _rb_list(gd::LK.PL_global_data{T}, key::LK.word, n::Int) where {T}
    rl = LK.lookupRecordList(gd, key)
    refs = LK.RecordRef{T}[]
    for _ in 1:n
        r = LK.RecordRef{T}(_rb_record(T))
        r.list = rl
        r.prev = rl.lastRecord
        if rl.lastRecord === nothing
            rl.firstRecord = r
        else
            rl.lastRecord.next = r
        end
        rl.lastRecord = r
        push!(refs, r)
    end
    return rl, refs
end

@testset "pl-rec.c addUnalignedBuf" begin
    b = UInt8[9]
    @test LK.addUnalignedBuf(b, UInt8[1, 2, 3, 4], 3) === nothing
    @test b == UInt8[9, 1, 2, 3]                            # the first `bytes` bytes only
    LK.addUnalignedBuf(b, UInt8[7, 7], 0)
    @test b == UInt8[9, 1, 2, 3]
    LK.addUnalignedBuf(b, UInt8[5], 1)
    @test b == UInt8[9, 1, 2, 3, 5]
end

@testset "pl-rec.c addFloat" begin
    # swipl: 1.5 -> [14,0,0,0,0,0,0,248,63]; -0.0 -> [14,0,0,0,0,0,0,0,128]; 1.5e300 -> [14,53,88,0,102,45,235,65,126]
    rows = (
        (1.5, UInt8[0, 0, 0, 0, 0, 0, 248, 63]),
        (-0.0, UInt8[0, 0, 0, 0, 0, 0, 0, 128]),
        (1.5e300, UInt8[53, 88, 0, 102, 45, 235, 65, 126])
    )
    for (v, bytes) in rows
        info = _rb_info(_RB)
        @test !info.external                                # the six-argument constructor: not external
        @test LK.addFloat(info, v) === nothing
        @test info.code == vcat(UInt8(5), bytes)            # PL_TYPE_FLOAT, the double's memory order (hand: the C's memcpy)
        b = _rb_copy()
        b.data = 2
        @test LK.fetchFloat(info.code, b) === v
        info = _rb_info(_RB)
        info.external = true
        LK.addFloat(info, v)
        @test info.code == vcat(UInt8(14), bytes)           # PL_TYPE_EXT_FLOAT, swipl's bytes
        b = _rb_copy()
        b.data = 2
        @test LK.fetchExtFloat(info.code, b) === v
        @test b.data == 10
    end
    @test LK.PL_TYPE_FLOAT == 5
    @test LK.PL_TYPE_EXT_FLOAT == 14
end

@testset "pl-rec.c addAtom" begin
    ld = _rb_engine(_RB)
    # `[]` and the reserved atom `dict`: one opcode each, external or not (swipl: `[]` -> [9], the dict's name -> [10])
    for external in (false, true)
        info = _rb_info(_RB)
        info.external = external
        @test LK.addAtom(ld, info, LK.ATOM_nil) === true
        @test info.code == UInt8[9]
        info = _rb_info(_RB)
        info.external = external
        @test LK.addAtom(ld, info, LK.ATOM_dict) === true
        @test info.code == UInt8[10]
    end
    # a text atom: the opcode and the word, or (external) the opcode, the length and the text (swipl: abc -> [11,3,97,98,99])
    w = LK._atom_word!(ld, _rbs(_RB, :abc))
    info = _rb_info(_RB)
    @test LK.addAtom(ld, info, w) === true
    @test info.code == vcat(UInt8(2), _rb_le(w))            # PL_TYPE_ATOM, the word (hand: the C's memcpy)
    info = _rb_info(_RB)
    info.external = true
    @test LK.addAtom(ld, info, w) === true
    @test info.code == UInt8[11, 3, 97, 98, 99]
    # a wide text atom: swipl '€x' -> [12,8,172,32,0,0,120,0,0,0]
    ww = LK._atom_word!(ld, _rbs(_RB, "€x"))
    info = _rb_info(_RB)
    info.external = true
    @test LK.addAtom(ld, info, ww) === true
    @test info.code == UInt8[12, 8, 172, 32, 0, 0, 120, 0, 0, 0]
    # a blob that is no text: written by its word, but not in the external form (swipl: `permission_error(fast_serialize, blob, B)`)
    ty = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "recb_blob")
    wb = first(LK.lookupBlob(ld.atoms, UInt8[1, 2, 3], 3, ty))
    info = _rb_info(_RB)
    @test LK.addAtom(ld, info, wb) === true
    @test info.code == vcat(UInt8(2), _rb_le(wb))
    @test info.error == LK.ENONE
    info = _rb_info(_RB)
    info.external = true
    @test LK.addAtom(ld, info, wb) === false
    @test info.error == LK.EFAST_SERIALIZE
    @test info.econtext[1] == wb                            # the atom the error names
    @test isempty(info.code)                                # nothing was added
    # the opcodes of the external form are upstream's numbers
    @test LK.PL_TYPE_DICT == 10
    @test LK.PL_TYPE_EXT_ATOM == 11
    @test LK.PL_TYPE_EXT_WATOM == 12
    @test LK.PL_TYPE_EXT_COMPOUND == 13
end

@testset "pl-rec.c addFunctor" begin
    ld = _rb_engine(_RB)
    # the list cell: one opcode, external or not (swipl: [a|b] -> [8, ...])
    for external in (false, true)
        info = _rb_info(_RB)
        info.external = external
        @test LK.addFunctor(ld, info, LK.FUNCTOR_dot2) === true
        @test info.code == UInt8[8]
    end
    wf = LK._atom_word!(ld, _rbs(_RB, :f))
    f1 = LK.lookupFunctorDef(ld.functors, wf, 1)
    info = _rb_info(_RB)
    @test LK.addFunctor(ld, info, f1) === true
    @test info.code == vcat(UInt8(7), _rb_le(f1))           # PL_TYPE_COMPOUND, the functor word (hand: the C's memcpy)
    # external: the opcode, the arity, the name atom. swipl: f(abc) -> [13,1,11,1,102, 11,3,97,98,99]
    info = _rb_info(_RB)
    info.external = true
    @test LK.addFunctor(ld, info, f1) === true
    @test info.code == UInt8[13, 1, 11, 1, 102]
    @test LK.addAtom(ld, info, LK._atom_word!(ld, _rbs(_RB, :abc))) === true
    @test info.code == UInt8[13, 1, 11, 1, 102, 11, 3, 97, 98, 99]
    # swipl: foo(bar, ...) -> [13,2,11,3,102,111,111, ...]
    foo2 = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _rbs(_RB, :foo)), 2)
    info = _rb_info(_RB)
    info.external = true
    @test LK.addFunctor(ld, info, foo2) === true
    @test info.code == UInt8[13, 2, 11, 3, 102, 111, 111]
    # the dict's functor: swipl `_{a:1}` -> [13,3,10, ...]
    dict3 = LK.lookupFunctorDef(ld.functors, LK.ATOM_dict, 3)
    info = _rb_info(_RB)
    info.external = true
    @test LK.addFunctor(ld, info, dict3) === true
    @test info.code == UInt8[13, 3, 10]
    # a functor whose name is no text: the opcode and the arity are in, the name fails
    ty = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "recb_blob")
    wb = first(LK.lookupBlob(ld.atoms, UInt8[1, 2, 3], 3, ty))
    fb = LK.lookupFunctorDef(ld.functors, wb, 1)
    info = _rb_info(_RB)
    info.external = true
    @test LK.addFunctor(ld, info, fb) === false
    @test info.error == LK.EFAST_SERIALIZE
    @test info.econtext[1] == wb
    @test info.code == UInt8[13, 1]
end

@testset "pl-rec.c fetchOpCode" begin
    code = UInt8[12, 13, 10, 9]
    b = _rb_copy()
    @test b.version_map === nothing
    @test LK.fetchOpCode(code, b) === 12                    # no map: the tag
    @test b.data == 2
    @test LK.fetchOpCode(code, b) === 13
    @test b.data == 3
    # a version map: `v2_map` of pl-rec.c (hand: the C's table), indexed by the tag PLUS ONE
    v2 = Int[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 20, 14, 15, 16, 17, 18]
    b = LK.copy_info(1, Int[], 0, 0, v2)
    @test b.version_map === v2
    @test LK.fetchOpCode(code, b) === 20                    # tag 12 is PL_TYPE_EXT_COMPOUND_V2
    @test LK.fetchOpCode(code, b) === 14                    # 13 -> 14
    @test LK.fetchOpCode(code, b) === 11                    # 10 -> 11
    @test LK.fetchOpCode(code, b) === 9
    @test b.data == 5
end

@testset "pl-rec.c is_external" begin
    # whole records of swipl (see the header): true for exactly their length, false for one byte more or less, or the first byte alone
    records = (
        UInt8[118, 1, 5],
        UInt8[118, 1, 251],
        UInt8[118, 2, 3, 232],
        UInt8[118, 6, 112, 72, 134, 13, 223, 121],
        UInt8[122, 11, 3, 97, 98, 99],
        UInt8[122, 9],
        UInt8[122, 12, 8, 172, 32, 0, 0, 120, 0, 0, 0],
        UInt8[114, 8, 2, 13, 1, 11, 1, 102, 11, 1, 97],
        UInt8[98, 11, 4, 2, 13, 3, 11, 1, 102, 1, 0, 1, 1, 1, 0],
        UInt8[98, 2, 0, 1, 1, 0]
    )
    for rec in records
        n = length(rec)
        @test LK.is_external(rec, n) === true
        @test LK.is_external(vcat(rec, UInt8[0]), n + 1) === false
        @test LK.is_external(rec, n - 1) === false
        @test LK.is_external(rec, 1) === false              # len < 2
    end
    @test LK.is_external(UInt8[], 0) === false
    @test LK.is_external(UInt8[118], 1) === false             # one byte: no size field to read
    # the first bytes are the header's: REC_HDR 98 with REC_INT 4, REC_ATOM 8, REC_GROUND 16
    @test (LK.REC_HDR, LK.REC_INT, LK.REC_ATOM, LK.REC_GROUND) == (98, 4, 8, 16)
    @test LK.PL_REC_VERSION == 3
    # an atom record with an opcode none of the four: the C falls into the compound's case (hand: no `break` after the inner switch):
    # the size fields are read after the opcode, here 5 code bytes, the stack size 1, so 4 bytes + 5
    fall = UInt8[122, 99, 5, 1, 0, 0, 0, 0, 0]
    @test LK.is_external(fall, 9) === true
    @test LK.is_external(fall, 8) === false
    # no header byte: upstream's `assert(0)`
    @test_throws ErrorException LK.is_external(UInt8[0x55, 0x00], 2)
end

@testset "pl-rec.c freeRecord, unallocRecordRef, PL_erase_external" begin
    rec = _rb_record(_RB)
    @test LK.freeRecord(rec) === true
    gd = LK.PL_global_data{_RB}()
    _, refs = _rb_list(gd, LK.consInt(1), 1)
    r = refs[1]
    @test LK.unallocRecordRef(r) === nothing
    @test r.record !== nothing                              # the reference is left as it is
    @test r.flags == UInt32(0)
    @test LK.PL_erase_external(UInt8[1, 2, 3]) === true
    # freeRecordRef calls freeRecord and drops the record
    LK.freeRecordRef(r)
    @test r.record === nothing
end

@testset "pl-rec.c unallocRecordList, free_recordlist_symbol, cleanupRecords" begin
    gd = LK.PL_global_data{_RB}()
    key = LK.consInt(1)
    rl, refs = _rb_list(gd, key, 3)
    refs[2].flags |= LK.R_ERASED
    refs[3].flags |= LK.R_DBREF
    @test all(r -> r.record !== nothing && (r.flags & LK.R_NOLOCK) == 0, refs)
    @test LK.unallocRecordList(rl) === nothing
    for r in refs
        @test r.record === nothing                          # every record freed
        @test (r.flags & LK.R_NOLOCK) != 0                  # after R_NOLOCK was set
    end
    @test (refs[2].flags & LK.R_ERASED) != 0                # the other flags stay
    @test (refs[3].flags & LK.R_DBREF) != 0
    @test (refs[1].flags & (LK.R_ERASED | LK.R_DBREF)) == 0
    @test rl.firstRecord === refs[1]                        # none is unlinked
    @test refs[1].next === refs[2]
    @test refs[2].next === refs[3]
    # the empty list
    gd = LK.PL_global_data{_RB}()
    empty_list = LK.lookupRecordList(gd, LK.consInt(2))
    @test LK.unallocRecordList(empty_list) === nothing
    # free_recordlist_symbol is unallocRecordList on the table's value
    rl, refs = _rb_list(gd, key, 2)
    @test LK.free_recordlist_symbol(key, rl) === nothing
    @test all(r -> r.record === nothing && (r.flags & LK.R_NOLOCK) != 0, refs)
    # cleanupRecords gives every list to it, then drops the tables
    gd = LK.PL_global_data{_RB}()
    _, refs1 = _rb_list(gd, LK.consInt(1), 2)
    _, refs2 = _rb_list(gd, LK.consInt(2), 1)
    @test LK.cleanupRecords(gd) === nothing
    @test all(r -> r.record === nothing && (r.flags & LK.R_NOLOCK) != 0, vcat(refs1, refs2))
    @test isempty(gd.record_lists)
    @test isempty(gd.record_lists_order)
end
