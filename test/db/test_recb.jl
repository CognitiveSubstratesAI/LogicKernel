# ORIGINAL: the unit test of the pl-rec.c functions of RECB and RECB4 (src/pl-rec.jl, src/pl-gmp.jl): `addUnalignedBuf`, `addFloat`,
# `addAtom`, `addFunctor`, `fetchOpCode`, `is_external`, `PL_erase_external`, `freeRecord`, `unallocRecordRef`, `unallocRecordList`,
# `free_recordlist_symbol` and `cleanupRecords`' call of the last; then (RECB4) the external record: the WRITE side
# (`compile_external_record`, `PL_record_external`, `fast_term_serialized/2` with A2 unbound, `fast_write/2`, the four functions of
# pl-gmp.jl) and the READ side (`copy_record` over the `PL_TYPE_EXT_*`, MPZ, MPQ, string and dict opcodes, `PL_recorded_external`,
# `fast_term_serialized/2` with A2 bound, `fast_read/2`).
# test/db/test_recb.jl — the first group's callers are the external record, so those functions are called directly and their bytes
# compared with swipl's. Expected values: swipl 10.1.20 `fast_term_serialized/2` (measured 2026-12-12), the bytes after the header
# byte: abc [11,3,97,98,99], `[]` [9], `€x`
# [12,8,172,32,0,0,120,0,0,0], f(abc) [13,1,11,1,102, 11,3,97,98,99] (EXT_COMPOUND, arity, name atom, the argument), foo(bar,..)
# [13,2,11,3,102,111,111,...], a dict `_{a:1}` [13,3,10,...] (the reserved atom `dict` is the one byte 10), [a|b] [8,...], the floats 1.5
# [14,0,0,0,0,0,0,248,63], -0.0 [14,0,0,0,0,0,0,0,128], 1.5e300 [14,53,88,0,102,45,235,65,126]; a blob in a term raises
# `permission_error(fast_serialize, blob, B)`. The whole records for `is_external`: 5 [118,1,5], -5 [118,1,251], 1000 [118,2,3,232],
# 123456789012345 [118,6,112,72,134,13,223,121], abc [122,11,3,97,98,99], `[]` [122,9], `€x` [122,12,8,172,32,0,0,120,0,0,0], f(a)
# [114,8,2,13,1,11,1,102,11,1,97], f(X,Y,X) [98,11,4,2,13,3,11,1,102,1,0,1,1,1,0], a variable [98,2,0,1,1,0]. Hand values, with the
# reason: the non-external float and word bytes (the C's `memcpy` of the memory order, the machine's little endian), the
# `version_map` (the C's `v2_map`), the fall-through of `is_external` (the C has no `break` after the atom's switch), the freeing of
# the lists (no Prolog goal reads a record list after `PL_cleanup`).
# RECB4's records are swipl's whole records too (same measurement), except for ONE byte: the global-stack size byte of a record with an
# indirect (a float, string, big integer or rational), where this kernel counts one cell per indirect and swipl `n + 2` words
# (src/pl-rec.jl `compile_term_to_heap`): those rows say "ours" in their comment and the swipl size where it is known. Every other
# byte, the code included, is swipl's. Hand values with their reason: the round trips (write, read, write: the same bytes), the
# header bytes that no swipl version of this word size writes (a 32-bit word, an unknown version), the version 2 integer record,
# the stream errors of `fast_read/2` (the syntax errors' texts are upstream's `PL_syntax_error` strings).
# UNVERIFIED on the kernel when it was written: the gate decides (RECB4-3 ran nothing). Mutation-tested by tools/mutants/RECB.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-rec.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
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
_rb_record(::Type{T}) where {T} = LK.record{T}(0, 0, LK.R_NOLOCK, UInt8[], T[])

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
    v2 = (0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 20, 14, 15, 16, 17, 18)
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
    gd = LK.PL_global_data{_RB}()
    rec = _rb_record(_RB)
    @test LK.freeRecord(gd, rec) === true
    _, refs = _rb_list(gd, LK.consInt(1), 1)
    r = refs[1]
    @test LK.unallocRecordRef(r) === nothing
    @test r.record !== nothing                              # the reference is left as it is
    @test r.flags == UInt32(0)
    @test LK.PL_erase_external(UInt8[1, 2, 3]) === true
    # freeRecordRef calls freeRecord and drops the record
    LK.freeRecordRef(gd, r)
    @test r.record === nothing
end

@testset "pl-rec.c unallocRecordList, free_recordlist_symbol, cleanupRecords" begin
    gd = LK.PL_global_data{_RB}()
    key = LK.consInt(1)
    rl, refs = _rb_list(gd, key, 3)
    refs[2].flags |= LK.R_ERASED
    refs[3].flags |= LK.R_DBREF
    @test all(r -> r.record !== nothing && (r.flags & LK.R_NOLOCK) == 0, refs)
    @test LK.unallocRecordList(gd, rl) === nothing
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
    @test LK.unallocRecordList(gd, empty_list) === nothing
    # free_recordlist_symbol is unallocRecordList on the table's value
    rl, refs = _rb_list(gd, key, 2)
    @test LK.free_recordlist_symbol(gd, key, rl) === nothing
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

# ───────────────────────────────────────── RECB4: the external record, write and read ─────────────────────────────────────────
const _RBX = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A byte vector from integers and vectors of integers, in order."
_u8(xs...) = UInt8[Iterators.flatten(x isa Integer ? (x,) : x for x in xs)...]

_rbx_a(::Type{T}, s) where {T} = lk_sym(T, Symbol(s))
_rbx_g(::Type{T}, v) where {T} = lk_gnd(T, v)
_rbx_v(::Type{T}, k::Integer) where {T} = lk_var(T, UInt64(k))
_rbx_f(::Type{T}, name, xs::T...) where {T} = mk_expr(T, T[lk_sym(T, Symbol(name)), xs...])
_rbx_nil(::Type{T}) where {T} = LK.mk_nil(T)

"A fresh engine of the term type `T` with a foreign frame open."
function _rbx_engine(::Type{T}) where {T}
    ld = _rb_engine(T)
    LK.PL_open_foreign_frame(ld)
    return ld
end

"The control argument of a foreign predicate's first call."
_rbx_ctx(::Type{T}) where {T} = LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)

"A new term reference holding the term `v` (one `putSlotValue!`: a variable met twice in `v` is one variable)."
function _rbx_put(ld::LK.PL_local_data{T}, v::T) where {T}
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, v)
    return t
end

"The pending exception's formal as `(name, first argument text)`, and clear the exception (as test_file_leftrows11.jl's)."
function _rbx_formal(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return ("none", "")
    f = LK.PL_new_term_refs(ld, 2)
    LK._PL_get_arg(ld, 1, ex, f) || return ("noformal", "")
    na = LK.PL_get_name_arity(ld, f)
    na === nothing && return ("noname", "")
    name = String(lk_name(na[1]))
    a1 = ""
    if na[2] >= 1 && LK._PL_get_arg(ld, 1, f, f + 1)
        a = LK.PL_get_atom(ld, f + 1)
        a === nothing || (a1 = String(lk_name(a)))
    end
    LK.PL_clear_exception(ld)
    return name, a1
end

"A ground record's bytes: the header byte, the code size, the global stack size, the code."
_rbx_rec(gsize::Integer, code::Vector{UInt8}) = _u8(114, length(code), gsize, code)
"A record with variables: as `_rbx_rec`, with the number of variables after the global stack size."
_rbx_recv(gsize::Integer, nvars::Integer, code::Vector{UInt8}) =
    _u8(98, length(code), gsize, nvars, code)

"The code of f(<one argument>): EXT_COMPOUND, arity 1, the atom `f`."
const _RBX_F1 = UInt8[13, 1, 11, 1, 102]

# The magnitude bytes of the big integers, after the opcode (swipl 10.1.20, measured 2026-12-12; see the header).
const _RBX_GMP = (
    (big(2)^64 + 1, _u8(0, 0, 0, 9, 1, fill(0, 7), 1)),
    (-big(2)^64, _u8(255, 255, 255, 247, 1, fill(0, 8))),
    (big(2)^62, _u8(0, 0, 0, 8, 64, fill(0, 7))),
    (-big(2)^62 - 5, _u8(255, 255, 255, 248, 64, fill(0, 6), 5)),
    (big(typemax(Int64)), _u8(0, 0, 0, 8, 127, fill(255, 7)))
)
const _RBX_MPQ = (
    (big(1) // big(3), _u8(0, 0, 0, 1, 0, 0, 0, 1, 1, 3)),
    (big(-2) // big(3), _u8(255, 255, 255, 255, 0, 0, 0, 1, 2, 3))
)

"""
`(label, term, bytes)`: terms whose external record swipl 10.1.20 writes as `bytes`. Where the term has an indirect, the size
byte is this kernel's (ONE cell per indirect; swipl's `n + 2` is in the comment), every other byte swipl's.
"""
function _rbx_rows(::Type{T}) where {T}
    a(s) = _rbx_a(T, s)
    g(v) = _rbx_g(T, v)
    x(k) = _rbx_v(T, k)
    f(name, xs::T...) = _rbx_f(T, name, xs...)
    cons(h::T, t::T) = f("[|]", h, t)
    nil = _rbx_nil(T)
    rows = Tuple{String, T, Vector{UInt8}}[
        ("5", g(Int64(5)), UInt8[118, 1, 5]),
        ("-5", g(Int64(-5)), UInt8[118, 1, 251]),
        ("10^12", g(Int64(10)^12), UInt8[118, 6, 0, 232, 212, 165, 16, 0]),
        ("abc", a("abc"), UInt8[122, 11, 3, 97, 98, 99]),
        ("[]", nil, UInt8[122, 9]),
        ("a variable", x(1), UInt8[98, 2, 0, 1, 1, 0]),
        ("f(a)", f("f", a("a")), UInt8[114, 8, 2, 13, 1, 11, 1, 102, 11, 1, 97]),
        ("f(X,X)", f("f", x(1), x(1)), UInt8[98, 9, 3, 1, 13, 2, 11, 1, 102, 1, 0, 1, 0]),
        ("f(_)", f("f", x(1)), UInt8[98, 7, 2, 1, 13, 1, 11, 1, 102, 1, 0]),
        ("[a|b]", cons(a("a"), a("b")), UInt8[114, 7, 3, 8, 11, 1, 97, 11, 1, 98]),
        (
            "f(a,[b,c])",
            f("f", a("a"), cons(a("b"), cons(a("c"), nil))),
            UInt8[114, 17, 9, 13, 2, 11, 1, 102, 11, 1, 97, 8, 11, 1, 98, 8, 11, 1, 99, 9]
        ),
        (
            "g(a,b,7)",
            f("g", a("a"), a("b"), g(Int64(7))),
            UInt8[114, 14, 4, 13, 3, 11, 1, 103, 11, 1, 97, 11, 1, 98, 4, 1, 7]
        ),
        # an indirect: ours is size 3 (swipl 5)
        (
            "f(1.5)",
            f("f", g(1.5)),
            _rbx_rec(3, _u8(_RBX_F1, 14, 0, 0, 0, 0, 0, 0, 248, 63))
        ),
        # f(a,1.5): ours 4 (swipl 6)
        (
            "f(a,1.5)",
            f("f", a("a"), g(1.5)),
            _rbx_rec(4, _u8(13, 2, 11, 1, 102, 11, 1, 97, 14, 0, 0, 0, 0, 0, 0, 248, 63))
        ),
        # f(0.5,"a"): ours 5 (swipl 9); the code is 18 bytes
        (
            "f(0.5,\"a\")",
            f("f", g(0.5), g("a")),
            _rbx_rec(
                5, _u8(13, 2, 11, 1, 102, 14, 0, 0, 0, 0, 0, 0, 224, 63, 6, 2, 66, 97)
            )
        ),
        # strings: the string cell's bytes, 'B' + Latin-1 or 'W' + three zero bytes + UCS-4 little endian; ours 3 (swipl 5 for "abc")
        ("f(\"abc\")", f("f", g("abc")), _rbx_rec(3, _u8(_RBX_F1, 6, 4, 66, 97, 98, 99))),
        ("f(\"\")", f("f", g("")), _rbx_rec(3, _u8(_RBX_F1, 6, 1, 66))),
        ("f(\"é\")", f("f", g("é")), _rbx_rec(3, _u8(_RBX_F1, 6, 2, 66, 233))),
        (
            "f(\"€x\")",
            f("f", g("€x")),
            _rbx_rec(3, _u8(_RBX_F1, 6, 12, 87, 0, 0, 0, 172, 32, 0, 0, 120, 0, 0, 0))
        ),
        # big integers, past the tagged range: PL_REC_MPZ (18) whatever their size, typemax(Int64) included; rationals PL_REC_MPQ (19)
        (
            "f(2^64+1)",
            f("f", g(big(2)^64 + 1)),
            _rbx_rec(3, _u8(_RBX_F1, 18, _RBX_GMP[1][2]))
        ),
        ("f(-2^64)", f("f", g(-big(2)^64)), _rbx_rec(3, _u8(_RBX_F1, 18, _RBX_GMP[2][2]))),
        ("f(2^62)", f("f", g(Int64(2)^62)), _rbx_rec(3, _u8(_RBX_F1, 18, _RBX_GMP[3][2]))),
        (
            "f(typemax(Int64))",
            f("f", g(typemax(Int64))),
            _rbx_rec(3, _u8(_RBX_F1, 18, _RBX_GMP[5][2]))
        ),
        (
            "f(1r3)",
            f("f", g(big(1) // big(3))),
            _rbx_rec(3, _u8(_RBX_F1, 19, _RBX_MPQ[1][2]))
        ),
        (
            "f(-2r3)",
            f("f", g(big(-2) // big(3))),
            _rbx_rec(3, _u8(_RBX_F1, 19, _RBX_MPQ[2][2]))
        )
    ]
    return rows
end

"""
The term references of the two terms laid out by hand through the C interface (a compound met twice, a cycle), and swipl's
whole record of each: `H = h(_), g(H, H)` and `C = f(C)` (swipl 10.1.20, measured 2026-12-12).
"""
function _rbx_shared_rows(ld::LK.PL_local_data{T}) where {T}
    fd(name, n) = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _rbx_a(T, name)), n)
    hv = LK.PL_new_term_ref(ld)
    LK.PL_put_variable(ld, hv)
    h = LK.PL_new_term_ref(ld)
    LK.PL_cons_functor(ld, h, fd("h", 1), hv)
    g = LK.PL_new_term_ref(ld)
    LK.PL_cons_functor(ld, g, fd("g", 2), h, h)                 # the SAME compound twice
    c = LK.PL_new_term_ref(ld)
    LK.PL_put_variable(ld, c)
    fc = LK.PL_new_term_ref(ld)
    LK.PL_cons_functor(ld, fc, fd("f", 1), c)
    LK.PL_unify(ld, c, fc)                                      # C = f(C): a cycle
    return Tuple{String, Int, Vector{UInt8}}[
        (
            "H=h(_), g(H,H)",
            g,
            UInt8[98, 14, 5, 1, 13, 2, 11, 1, 103, 13, 1, 11, 1, 104, 1, 0, 17, 3]
        ),
        ("C=f(C)", c, UInt8[114, 7, 2, 13, 1, 11, 1, 102, 17, 0])
    ]
end

@testset "pl-gmp.c addMPZToBuffer, addMPQToBuffer: swipl's bytes" begin
    for (z, bytes) in _RBX_GMP
        b = UInt8[]
        @test LK.addMPZToBuffer(b, z) === nothing
        @test b == bytes
    end
    for (q, bytes) in _RBX_MPQ
        b = UInt8[]
        @test LK.addMPQToBuffer(b, q) === nothing
        @test b == bytes
    end
    b = UInt8[7]                                            # appended, nothing before it touched
    LK.addMPZToBuffer(b, big(2)^64 + 1)
    @test b == vcat(UInt8[7], _RBX_GMP[1][2])
    # the sign and the size count apart: -2^64 is the count -9, 2^64 the count 9 (hand: the same magnitude, the sign of the count)
    pos = UInt8[]
    LK.addMPZToBuffer(pos, big(2)^64)
    neg = UInt8[]
    LK.addMPZToBuffer(neg, -big(2)^64)
    @test pos[1:4] == UInt8[0, 0, 0, 9]
    @test neg[1:4] == UInt8[255, 255, 255, 247]
    @test pos[5:end] == neg[5:end]
    # the count's four bytes each apart (RECB-G2): swipl 10.1.20 writes 2^524288 (65537 magnitude bytes) as the count [0,1,0,1] and
    # -2^524288 as [255,254,255,255] (measured 2026-12-14, `fast_term_serialized/2`); the first byte is the count's bits 24..31 (hand)
    big_pos = UInt8[]
    LK.addMPZToBuffer(big_pos, big(2)^524288)
    @test big_pos[1:4] == UInt8[0, 1, 0, 1] && length(big_pos) == 4 + 65537
    big_neg = UInt8[]
    LK.addMPZToBuffer(big_neg, -big(2)^524288)
    @test big_neg[1:4] == UInt8[255, 254, 255, 255]
    for (neg, size, bytes) in (
        (false, 16777216, UInt8[1, 0, 0, 0]),              # hand: 2^24, the first byte alone
        (true, 16777216, UInt8[255, 0, 0, 0]),
        (false, 2^31 - 1, UInt8[127, 255, 255, 255]),
        (false, 65536, UInt8[0, 1, 0, 0]),
        (false, 258, UInt8[0, 0, 1, 2])
    )
        b = UInt8[]
        @test LK.add_mpz_size_buffer(b, neg, size) === nothing
        @test b == bytes
    end
end

@testset "pl-gmp.c loadMPZFromCharp, loadMPQFromCharp: round trips at a position" begin
    for (z, bytes) in _RBX_GMP
        v = vcat(UInt8[9, 9], bytes, UInt8[7])              # at position 3 of a larger vector
        @test LK.loadMPZFromCharp(v, 3) == (z, 3 + length(bytes))
        @test LK.loadMPZFromCharp(bytes, 1) == (z, length(bytes) + 1)
        b = UInt8[]
        LK.addMPZToBuffer(b, z)
        @test LK.loadMPZFromCharp(b, 1) == (z, length(b) + 1)   # write, read
    end
    for (q, bytes) in _RBX_MPQ
        v = vcat(UInt8[9, 9, 9], bytes, UInt8[7, 7])
        @test LK.loadMPQFromCharp(v, 4) == (q, 4 + length(bytes))
        b = UInt8[]
        LK.addMPQToBuffer(b, q)
        @test LK.loadMPQFromCharp(b, 1) == (q, length(b) + 1)
    end
    # the pieces: the four byte big endian signed count, then the magnitude (hand: the C's `load_mpz_size`)
    @test LK.load_mpz_size(UInt8[0, 0, 0, 9], 1) == (9, 5)
    @test LK.load_mpz_size(UInt8[255, 255, 255, 247], 1) == (-9, 5)
end

@testset "pl-rec.c _string_cell_bytes, _string_from_cell_bytes" begin
    for (s, cell) in (
        ("abc", UInt8[66, 97, 98, 99]),
        ("", UInt8[66]),
        ("é", UInt8[66, 233]),
        ("€x", UInt8[87, 0, 0, 0, 172, 32, 0, 0, 120, 0, 0, 0]),
        ("a€", UInt8[87, 0, 0, 0, 97, 0, 0, 0, 172, 32, 0, 0])
    )
        @test LK._string_cell_bytes(s) == cell
        @test LK._string_from_cell_bytes(cell) == s
    end
    # a wide cell whose length is not a multiple of 4 (RECB-SR2): the count of code points is the integer division
    # `(len - 4) / 4` (hand: pl-rec.c's `(size - sizeof(wchar_t)) / sizeof(wchar_t)`), a partial last code point is not read
    @test LK._string_from_cell_bytes(UInt8[87, 0, 0, 0, 65, 0, 0, 0, 66, 0, 0]) == "A"
    @test LK.REC_COMPAT(98) && LK.REC_COMPAT(122) && LK.REC_COMPAT(118) &&
        LK.REC_COMPAT(114)
    @test !LK.REC_COMPAT(97)                                # the word size 32 (REC_32), version 3
    @test !LK.REC_COMPAT(66)                                # version 2
    @test !LK.REC_COMPAT(130)                               # version 4
    @test !LK.REC_COMPAT(0)
end

@testset "pl-rec.c PL_record_external, compile_external_record: swipl's records" begin
    T = _RBX
    ld = _rbx_engine(T)
    for (label, term, bytes) in _rbx_rows(T)
        t = _rbx_put(ld, term)
        rec = LK.PL_record_external(ld, t)
        @test rec == bytes
        rec === nothing || @test LK.is_external(rec, length(rec))
        data = LK._new_record_data(T)
        @test LK.compile_external_record(ld, t, data)
        @test LK._external_record_bytes(data) == bytes
        @test data.simple == (bytes[1] != 98 && bytes[1] != 114)   # the integer-only and atom-only forms
    end
    for (label, t, bytes) in _rbx_shared_rows(ld)
        @test LK.PL_record_external(ld, t) == bytes
    end
end

@testset "pl-rec.c compile_external_record: a blob without text" begin
    T = _RBX
    ld = _rbx_engine(T)
    ty = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "recb_blob")
    wb = LK.PL_new_blob(ld, UInt8[1, 2, 3], 3, ty)     # the kernel's way: the blob TERM, its symbol recorded (`_blob_term!`)
    tb = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, tb, wb)
    # a root blob: false, the error recorded in `info`, nothing raised (upstream: `addAtom` fails, `rec_error` is not called)
    data = LK._new_record_data(T)
    @test !LK.compile_external_record(ld, tb, data)
    @test data.info.error == LK.EFAST_SERIALIZE
    @test LK.PL_record_external(ld, tb) === nothing
    # a blob inside g(X, blob): `permission_error(fast_serialize, blob, B)`, the cells of the term restored
    x = LK.PL_new_term_ref(ld)
    LK.PL_put_variable(ld, x)
    g = LK.PL_new_term_ref(ld)
    gfd = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _rbx_a(T, "g")), 2)
    LK.PL_cons_functor(ld, g, gfd, x, tb)
    @test LK.PL_record_external(ld, g) === nothing
    @test _rbx_formal(ld) == ("permission_error", "fast_serialize")
    @test LK.PL_is_variable(ld, x)
    out = lk_answer(ld, g)
    @test kind(out) === EXPR && nchildren(out) == 3
    # the same through fast_term_serialized/2
    a = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_term(ld, a, g)
    LK.PL_put_variable(ld, a + 1)
    @test LK.pl_fast_term_serialized2_va(ld, a, 2, _rbx_ctx(T)) == LK.FFALSE
    @test _rbx_formal(ld)[1] == "permission_error"
end

@testset "pl-rec.c fast_term_serialized/2, write direction: the record as a string" begin
    T = _RBX
    ld = _rbx_engine(T)
    for (label, term, bytes) in _rbx_rows(T)
        a = LK.PL_new_term_refs(ld, 2)
        LK.putSlotValue!(ld, a + 1, term)                   # A1: the term (term reference a, slot a + 1)
        LK.PL_put_variable(ld, a + 1)                       # A2: unbound
        @test LK.pl_fast_term_serialized2_va(ld, a, 2, _rbx_ctx(T)) == LK.FTRUE
        ans = lk_answer(ld, a + 1)
        @test lk_value(ans) == String(Char.(bytes))         # one character per byte (ISO Latin-1)
    end
end

"`fast_write(Stream, Term)` of the term reference `t` on a fresh memory stream: `(result, the bytes written)`. `enc` is the stream's encoding."
function _rbx_fast_write(ld::LK.PL_local_data{T}, t::Int, enc=LK.ENC_OCTET) where {T}
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    s.encoding = enc                                        # Ssetenc is refused on a memory stream (pl-stream.c Scontrol_memfile)
    a = LK.PL_new_term_refs(ld, 2)
    LK.PL_unify_stream(ld, a, s)
    LK.PL_put_term(ld, a + 1, t)
    rc = LK.pl_fast_write2_va(ld, a, 2, _rbx_ctx(T))
    LK.Sclose(s)
    return rc, (sizep[] == 0 ? UInt8[] : bufp[][1:sizep[]])
end

"`fast_read(Stream, Term)` over a memory stream holding `bytes`, `n` times: the results and the term references of A2."
function _rbx_fast_read(
    ld::LK.PL_local_data{T}, bytes::Vector{UInt8}, n::Int=1, enc=LK.ENC_OCTET
) where {T}
    s = LK.Sopenmem(
        Ref{Union{Nothing, Vector{UInt8}}}(copy(bytes)), Ref(length(bytes)), "r"
    )
    s.encoding = enc                                        # Ssetenc is refused on a memory stream (pl-stream.c Scontrol_memfile)
    results = typeof(LK.FTRUE)[]
    refs = Int[]
    for _ in 1:n
        a = LK.PL_new_term_refs(ld, 2)
        LK.PL_unify_stream(ld, a, s)
        push!(results, LK.pl_fast_read2_va(ld, a, 2, _rbx_ctx(T)))
        push!(refs, a + 1)
        results[end] == LK.FTRUE || break
    end
    LK.Sclose(s)
    return results, refs
end

"The term reference holding the term of the record `bytes`, or `nothing` where `PL_recorded_external` says false."
function _rbx_read(ld::LK.PL_local_data{T}, bytes::Vector{UInt8}) where {T}
    t = LK.PL_new_term_ref(ld)
    return LK.PL_recorded_external(ld, bytes, t) ? t : nothing
end

@testset "pl-rec.c PL_recorded_external: what was written reads back, and writes again as the same bytes" begin
    T = _RBX
    ld = _rbx_engine(T)
    for (label, term, bytes) in _rbx_rows(T)
        t = _rbx_read(ld, bytes)
        @test t !== nothing
        t === nothing || @test LK.PL_record_external(ld, t) == bytes
    end
    for (label, t, bytes) in _rbx_shared_rows(ld)
        t2 = _rbx_read(ld, bytes)
        @test t2 !== nothing
        t2 === nothing || @test LK.PL_record_external(ld, t2) == bytes
    end
    # the shapes: a compound met twice is ONE compound after the read (swipl: `same_term/2`), a cycle is a cycle
    shared = _rbx_read(
        ld, UInt8[98, 14, 5, 1, 13, 2, 11, 1, 103, 13, 1, 11, 1, 104, 1, 0, 17, 3]
    )
    p = LK.PL_new_term_refs(ld, 2)
    @test LK._PL_get_arg(ld, 1, shared, p) && LK._PL_get_arg(ld, 2, shared, p + 1)
    @test LK.PL_is_compound(ld, p)
    @test LK.PL_same_compound(ld, p, p + 1)
    cyc = _rbx_read(ld, UInt8[114, 7, 2, 13, 1, 11, 1, 102, 17, 0])
    q = LK.PL_new_term_ref(ld)
    @test LK._PL_get_arg(ld, 1, cyc, q)
    @test LK.PL_same_compound(ld, q, cyc)
    # the bare variable record and the variables of f(X,X), f(_)
    v = _rbx_read(ld, UInt8[98, 2, 0, 1, 1, 0])
    @test v !== nothing && LK.PL_is_variable(ld, v)
    xx = _rbx_read(ld, UInt8[98, 9, 3, 1, 13, 2, 11, 1, 102, 1, 0, 1, 0])
    out = lk_answer(ld, xx)
    @test kind(out) === EXPR && nchildren(out) == 3
    @test kind(child(out, 2)) === VAR && kind(child(out, 3)) === VAR
    @test LK.compareStandard(child(out, 2), child(out, 3), true) == 0      # one variable
end

@testset "pl-rec.c PL_recorded_external: the values" begin
    T = _RBX
    ld = _rbx_engine(T)
    arg2(bytes) = lk_value(child(lk_answer(ld, _rbx_read(ld, bytes)), 2))
    @test arg2(_rbx_rec(3, _u8(_RBX_F1, 14, 0, 0, 0, 0, 0, 0, 248, 63))) === 1.5
    @test arg2(_rbx_rec(3, _u8(_RBX_F1, 6, 4, 66, 97, 98, 99))) == "abc"
    @test arg2(_rbx_rec(3, _u8(_RBX_F1, 6, 1, 66))) == ""
    @test arg2(_rbx_rec(3, _u8(_RBX_F1, 6, 2, 66, 233))) == "é"
    @test arg2(
        _rbx_rec(3, _u8(_RBX_F1, 6, 12, 87, 0, 0, 0, 172, 32, 0, 0, 120, 0, 0, 0))
    ) == "€x"
    for (i, want) in
        ((1, big(2)^64 + 1), (2, -big(2)^64), (3, big(2)^62), (5, big(typemax(Int64))))
        @test arg2(_rbx_rec(3, _u8(_RBX_F1, 18, _RBX_GMP[i][2]))) == want
    end
    @test arg2(_rbx_rec(3, _u8(_RBX_F1, 19, _RBX_MPQ[1][2]))) == big(1) // big(3)
    @test arg2(_rbx_rec(3, _u8(_RBX_F1, 19, _RBX_MPQ[2][2]))) == big(-2) // big(3)
    # the opcodes the kernel never writes but swipl's reader accepts: PL_TYPE_INTEGER (3) with the 8 bytes of an int64 (hand: the
    # C's `fetchInt64`: a length byte, then that many bytes, most significant first and sign extended (`int64_from_bytes`): 8 bytes, 2^60), PL_TYPE_FLOAT (5) with the 8 bytes of a double (PL_TYPE_EXT_FLOAT (14) is read by swipl's own
    # f(1.5) bytes above), PL_TYPE_TAGGED_INTEGER (4)
    @test arg2(_rbx_rec(3, _u8(_RBX_F1, 3, 8, 16, 0, 0, 0, 0, 0, 0, 0))) == Int64(2)^60
    @test arg2(_rbx_rec(3, _u8(_RBX_F1, 5, 0, 0, 0, 0, 0, 0, 248, 63))) === 1.5
    @test arg2(_rbx_rec(3, _u8(_RBX_F1, 4, 1, 7))) == 7
    # the primitive records: an integer, an atom, `[]`, the reserved atom `dict`
    t = _rbx_read(ld, UInt8[118, 1, 251])
    @test LK.PL_get_int64(ld, t) == -5
    t = _rbx_read(ld, UInt8[118, 6, 0, 232, 212, 165, 16, 0])
    @test LK.PL_get_int64(ld, t) == Int64(10)^12
    t = _rbx_read(ld, UInt8[122, 9])
    @test lk_name(lk_answer(ld, t)) == lk_name(_rbx_nil(T))
    for bytes in (
        UInt8[122, 10],
        UInt8[122, 12, 8, 172, 32, 0, 0, 120, 0, 0, 0],
        UInt8[122, 11, 3, 97, 98, 99]
    )
        @test LK.PL_record_external(ld, _rbx_read(ld, bytes)) == bytes
    end
    @test String(lk_name(lk_answer(ld, _rbx_read(ld, UInt8[122, 11, 3, 97, 98, 99])))) ==
        "abc"
    @test String(
        lk_name(
            lk_answer(ld, _rbx_read(ld, UInt8[122, 12, 8, 172, 32, 0, 0, 120, 0, 0, 0]))
        )
    ) == "€x"
end

@testset "pl-rec.c PL_recorded_external: records swipl wrote, with its larger global stack size" begin
    # swipl's size byte is n + 2 words per indirect where this kernel needs one cell: the read takes the cells the record says and
    # leaves the rest unbound (`b.gstore <= gTop`); written again, the record has OUR size byte and every other byte swipl's
    T = _RBX
    ld = _rbx_engine(T)
    swipl = (
        (
            _u8(114, 14, 5, _RBX_F1, 14, 0, 0, 0, 0, 0, 0, 248, 63),               # f(1.5): swipl 5
            _rbx_rec(3, _u8(_RBX_F1, 14, 0, 0, 0, 0, 0, 0, 248, 63))
        ),
        (
            _u8(114, 17, 6, 13, 2, 11, 1, 102, 11, 1, 97, 14, 0, 0, 0, 0, 0, 0, 248, 63),   # f(a,1.5): swipl 6
            _rbx_rec(4, _u8(13, 2, 11, 1, 102, 11, 1, 97, 14, 0, 0, 0, 0, 0, 0, 248, 63))
        ),
        (
            _u8(114, 18, 9, 13, 2, 11, 1, 102, 14, 0, 0, 0, 0, 0, 0, 224, 63, 6, 2, 66, 97),   # f(0.5,"a"): swipl 9
            _rbx_rec(
                5, _u8(13, 2, 11, 1, 102, 14, 0, 0, 0, 0, 0, 0, 224, 63, 6, 2, 66, 97)
            )
        ),
        (
            _u8(114, 11, 5, _RBX_F1, 6, 4, 66, 97, 98, 99),                          # f("abc"): swipl 5
            _rbx_rec(3, _u8(_RBX_F1, 6, 4, 66, 97, 98, 99))
        )
    )
    for (theirs, ours) in swipl
        @test LK.is_external(theirs, length(theirs))
        t = _rbx_read(ld, theirs)
        @test t !== nothing
        t === nothing || @test LK.PL_record_external(ld, t) == ours
    end
end

@testset "pl-rec.c PL_recorded_external: records it does not understand" begin
    T = _RBX
    ld = _rbx_engine(T)
    @test _rbx_read(ld, UInt8[97, 1, 5]) === nothing        # REC_32: a 32-bit word (hand: no swipl of this word size writes it)
    @test _rbx_read(ld, UInt8[130, 1, 5]) === nothing       # version 4 (hand: the future's)
    # version 2 records: the opcodes go through `v2_map`; an integer record is the same bytes (hand: 86 = version 2, int64, ground)
    t = _rbx_read(ld, UInt8[86, 1, 5])
    @test t !== nothing && LK.PL_get_int64(ld, t) == 5
end

@testset "pl-rec.c fast_term_serialized/2, read direction" begin
    T = _RBX
    ld = _rbx_engine(T)
    all_rows = vcat(
        Tuple{String, Vector{UInt8}}[(l, b) for (l, _, b) in _rbx_rows(T)],
        Tuple{String, Vector{UInt8}}[(l, b) for (l, _, b) in _rbx_shared_rows(ld)]
    )
    for (label, bytes) in all_rows
        a = LK.PL_new_term_refs(ld, 2)
        LK.PL_put_variable(ld, a)
        LK.putSlotValue!(ld, a + 2, _rbx_g(T, String(Char.(bytes))))
        @test LK.pl_fast_term_serialized2_va(ld, a, 2, _rbx_ctx(T)) == LK.FTRUE
        @test LK.PL_record_external(ld, a) == bytes
    end
    # a string that is no whole record: the call fails, nothing is raised (hand: `is_external` false: [118,1] says one byte, has none)
    a = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_variable(ld, a)
    LK.putSlotValue!(ld, a + 2, _rbx_g(T, String(Char.(UInt8[118, 1]))))
    @test LK.pl_fast_term_serialized2_va(ld, a, 2, _rbx_ctx(T)) == LK.FFALSE
    @test LK.PL_exception(ld, 0) == 0
    # a wide string cannot hold bytes: representation_error (hand: upstream's `PL_mb_text` for ISO Latin-1)
    a = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_variable(ld, a)
    LK.putSlotValue!(ld, a + 2, _rbx_g(T, "€"))
    @test LK.pl_fast_term_serialized2_va(ld, a, 2, _rbx_ctx(T)) == LK.FFALSE
    @test _rbx_formal(ld)[1] == "representation_error"
    # a bound term and a bound string: the string is read and unified with the term
    a = LK.PL_new_term_refs(ld, 2)
    LK.putSlotValue!(ld, a + 1, _rbx_f(T, "f", _rbx_a(T, "a")))
    LK.putSlotValue!(
        ld, a + 2, _rbx_g(T, String(Char.(UInt8[114, 8, 2, 13, 1, 11, 1, 102, 11, 1, 97])))
    )
    @test LK.pl_fast_term_serialized2_va(ld, a, 2, _rbx_ctx(T)) == LK.FTRUE
    a = LK.PL_new_term_refs(ld, 2)
    LK.putSlotValue!(ld, a + 1, _rbx_f(T, "f", _rbx_a(T, "b")))
    LK.putSlotValue!(
        ld, a + 2, _rbx_g(T, String(Char.(UInt8[114, 8, 2, 13, 1, 11, 1, 102, 11, 1, 97])))
    )
    @test LK.pl_fast_term_serialized2_va(ld, a, 2, _rbx_ctx(T)) == LK.FFALSE
end

@testset "pl-rec.c fast_write/2, fast_read/2: through a binary memory stream" begin
    T = _RBX
    ld = _rbx_engine(T)
    for (label, term, bytes) in _rbx_rows(T)
        t = _rbx_put(ld, term)
        rc, written = _rbx_fast_write(ld, t)
        @test rc == LK.FTRUE
        @test written == bytes
        results, refs = _rbx_fast_read(ld, bytes)
        @test results == [LK.FTRUE]
        results == [LK.FTRUE] && @test LK.PL_record_external(ld, refs[1]) == bytes
    end
    for (label, t, bytes) in _rbx_shared_rows(ld)
        rc, written = _rbx_fast_write(ld, t)
        @test rc == LK.FTRUE && written == bytes
        results, refs = _rbx_fast_read(ld, bytes)
        @test results == [LK.FTRUE]
        results == [LK.FTRUE] && @test LK.PL_record_external(ld, refs[1]) == bytes
    end
    # several records on one stream, then the end of the file: `end_of_file`
    recs = [
        UInt8[118, 1, 5],
        UInt8[122, 9],
        UInt8[122, 10],
        UInt8[98, 2, 0, 1, 1, 0],
        UInt8[114, 8, 2, 13, 1, 11, 1, 102, 11, 1, 97],
        UInt8[118, 8, 64, 0, 0, 0, 0, 0, 0, 0],             # swipl's 2^62 and -2^62: an integer record of 8 bytes (RECB-RF5)
        UInt8[118, 8, 192, 0, 0, 0, 0, 0, 0, 0]
    ]
    results, refs = _rbx_fast_read(ld, reduce(vcat, recs), length(recs) + 1)
    @test results == fill(LK.FTRUE, length(recs) + 1)
    for (i, rec) in enumerate(recs)
        i <= length(refs) && @test LK.PL_record_external(ld, refs[i]) == rec
    end
    @test String(lk_name(lk_answer(ld, refs[end]))) == "end_of_file"
    results, refs = _rbx_fast_read(ld, UInt8[])
    @test results == [LK.FTRUE]
    @test String(lk_name(lk_answer(ld, refs[1]))) == "end_of_file"
end

@testset "pl-rec.c fast_write/2, fast_read/2: a text stream, and what is no record" begin
    T = _RBX
    ld = _rbx_engine(T)
    # a stream that is not binary: permission_error(fast_write, stream, S), nothing written
    rc, written = _rbx_fast_write(ld, _rbx_put(ld, _rbx_g(T, Int64(5))), LK.ENC_UTF8)
    @test rc == LK.FFALSE
    @test isempty(written)
    @test _rbx_formal(ld) == ("permission_error", "fast_write")
    results, refs = _rbx_fast_read(ld, UInt8[118, 1, 5], 1, LK.ENC_UTF8)
    @test results == [LK.FFALSE]
    @test _rbx_formal(ld) == ("permission_error", "fast_read")
    # the syntax errors, one per kind of damage (upstream's messages, `PL_syntax_error(msg, NULL)`)
    for (bytes, msg) in (
        (UInt8[85, 0], "fastrw_magic_expected"),               # a first byte that is no header
        (UInt8[118, 3, 1, 2], "fastrw_integer"),               # an integer record cut short
        (UInt8[118, 9, 1, 2, 3, 4, 5, 6, 7, 8, 9], "fastrw_integer"),   # more than 8 bytes of integer
        (UInt8[122, 99], "fastrw_atom_type"),                  # an atom record with an opcode that is none
        (UInt8[122, 11, 5, 97], "fastrw_atom"),                # an atom's text cut short
        (UInt8[114, 10, 3, 13, 1], "fastrw_term"),             # a term's code cut short
        (UInt8[98, 10, 3, 1, 13, 1], "fastrw_term")            # as above, with the number of variables
    )
        results, refs = _rbx_fast_read(ld, bytes)
        @test results == [LK.FFALSE]
        @test _rbx_formal(ld) == ("syntax_error", msg)
    end
end
