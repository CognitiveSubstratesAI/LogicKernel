# ORIGINAL: the unit test of the ports of INDIR1: pl-indirect.c clean_block, bump_ref, allocate_indirect_block (src/pl-trie.jl) and the
# INDIRECT_* macros, with the table's reference counts and block flags (src/pl-incl.jl `indirect_table`) kept by `intern_indirect`.
# Expected values: the C text at the pin 18168e62 (src/pl-indirect.c: INDIRECT_STATE_MASK = 0x3 << (INTBITSIZE-2) with INTBITSIZE 32,
# RESERVED = 1 << 31, VALID = 1 << 30; a new indirect starts at `1 | VALID | RESERVED` (intern_indirect); `bump_ref` raises the count and
# answers false when the state has lost the VALID bit; block `i` holds the indirects numbered 2^i .. 2^(i+1)-1, MSB(32) = 5 blocks are
# preallocated (pl-indirect.h PREALLOCATED_INDIRECT_BLOCKS = 32, new_indirect_table); reserve_indirect calls allocate_indirect_block for
# `idx = MSB(index)`). Hand-worked: swipl cannot be asked about the internals of its indirect table (the Prolog level shows only that
# a trie keeps one entry per float, string or big integer, which test_trie_swipl.jl checks).
# test/core_lang/test_indir1.jl. NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _IND1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _IND1_VR = UInt32(0x40000000) | UInt32(0x80000000)   # VALID | RESERVED, written out

@testset "pl-indirect.c: the INDIRECT_* macros read the two state bits and the count" begin
    @test LK.INDIRECT_STATE_MASK == UInt32(0xC0000000)
    @test LK.INDIRECT_RESERVED_REFERENCE == UInt32(0x80000000)
    @test LK.INDIRECT_VALID_REFERENCE == UInt32(0x40000000)
    @test LK.INDIRECT_REF_COUNT_MASK == UInt32(0x3FFFFFFF)
    @test LK.MAX_INDIRECT_BLOCKS == 32 && LK.PREALLOCATED_INDIRECT_BLOCKS == 32
    @test LK.INDIRECT_IS_FREE(UInt32(0)) && LK.INDIRECT_IS_FREE(UInt32(7))      # the count alone is still free
    @test !LK.INDIRECT_IS_FREE(UInt32(0x40000000)) &&
        !LK.INDIRECT_IS_FREE(UInt32(0x80000000))
    @test LK.INDIRECT_IS_RESERVED(UInt32(0x80000001)) &&
        !LK.INDIRECT_IS_RESERVED(UInt32(0x40000001))
    @test LK.INDIRECT_IS_VALID(UInt32(0x40000001)) &&
        !LK.INDIRECT_IS_VALID(UInt32(0x80000001))
    @test LK.INDIRECT_REF_COUNT(_IND1_VR | UInt32(7)) == UInt32(7)
    @test LK.INDIRECT_REF_COUNT(UInt32(0xFFFFFFFF)) == UInt32(0x3FFFFFFF)
end

function _ind1_rows(::Type{T}) where {T}
    # new_indirect_table: the MSB(32) = 5 preallocated blocks (0 .. 4) are there, the others are not
    tab = LK.new_indirect_table(T)
    @test tab.blocks == vcat(fill(true, 5), fill(false, 27))
    @test isempty(tab.references) && isempty(tab.values)

    # intern_indirect keeps the count: a new indirect starts at 1 | VALID | RESERVED, every find (also without `create`) adds 1
    h = LK.intern_indirect(tab, lk_gnd(T, 3.5), true)
    @test LK.valTagged(h) == 1 && tab.references == UInt32[_IND1_VR | UInt32(1)]
    @test LK.intern_indirect(tab, lk_gnd(T, 3.5), true) == h
    @test LK.intern_indirect(tab, lk_gnd(T, 3.5), false) == h
    @test tab.references[1] == _IND1_VR | UInt32(3)
    @test LK.intern_indirect(tab, lk_gnd(T, 4.5), false) == 0 && length(tab.references) == 1     # not found: nothing made, nothing counted
    h2 = LK.intern_indirect(tab, lk_gnd(T, "s"), true)
    @test LK.valTagged(h2) == 2 &&
        tab.references == UInt32[_IND1_VR | UInt32(3), _IND1_VR | UInt32(1)]

    # bump_ref: the count of indirect i goes up by one; a stale `refs` is re-read (the retry) and still counts
    @test LK.bump_ref(tab, 2, tab.references[2]) &&
        tab.references[2] == _IND1_VR | UInt32(2)
    @test LK.bump_ref(tab, 2, UInt32(0)) && tab.references[2] == _IND1_VR | UInt32(3)           # stale 0: the C re-reads, finds it VALID
    # a state that has lost VALID answers false and is left as it is
    tab.references[2] = UInt32(0x80000000) | UInt32(5)
    @test !LK.bump_ref(tab, 2, UInt32(4)) &&
        tab.references[2] == UInt32(0x80000000) | UInt32(5)
    tab.references[2] = UInt32(0)
    @test !LK.bump_ref(tab, 2, UInt32(9)) && tab.references[2] == UInt32(0)
    # a found indirect that is not VALID is not answered (the C tests INDIRECT_IS_VALID(ref) first)
    tab.references[1] = UInt32(0x80000000) | UInt32(3)
    @test LK.intern_indirect(tab, lk_gnd(T, 3.5), false) == 0 &&
        tab.references[1] == UInt32(0x80000000) | UInt32(3)

    # allocate_indirect_block: sets the flag of block idx once, makes no entry
    tab = LK.new_indirect_table(T)
    @test !tab.blocks[6]
    @test LK.allocate_indirect_block(tab, 5) === nothing && tab.blocks[6]
    @test count(tab.blocks) == 6 && isempty(tab.values) && isempty(tab.references)
    @test LK.allocate_indirect_block(tab, 5) === nothing && count(tab.blocks) == 6              # already there: no second one
    # the last block (2^31 entries upstream) is opened by its flag alone: no entry is made, no memory is taken for its extent
    @test LK.allocate_indirect_block(tab, 31) === nothing && tab.blocks[32] &&
        count(tab.blocks) == 7 && isempty(tab.values) && isempty(tab.references)

    # reserve_indirect's rule: the first indirect of block idx = MSB(index) allocates it (numbers 32, 64, 128 open blocks 5, 6, 7)
    tab = LK.new_indirect_table(T)
    flags = Bool[]
    for i in 1:130
        LK.intern_indirect(tab, lk_gnd(T, Int64(i)), true)
        i in (31, 32, 63, 64, 127, 128, 130) &&
            push!(flags, tab.blocks[6], tab.blocks[7], tab.blocks[8])
    end
    @test flags == Bool[
        false, false, false,    # 31: blocks 0 .. 4 only
        true, false, false,     # 32: block 5
        true, false, false,     # 63
        true, true, false,      # 64: block 6
        true, true, false,      # 127
        true, true, true,       # 128: block 7
        true, true, true        # 130
    ]
    @test !tab.blocks[9] && length(tab.references) == 130 &&
        all(==(_IND1_VR | UInt32(1)), tab.references)

    # clean_block: the indirects with data in the block of `size` slots from number `first`; 130 are held, numbers 1 .. 130
    @test LK.clean_block(tab, 0, 32) == 31                  # the preallocated array: slot 0 holds none
    @test LK.clean_block(tab, 32, 32) == 32 && LK.clean_block(tab, 64, 64) == 64
    @test LK.clean_block(tab, 128, 128) == 3                # block 7: 128, 129, 130 of its 128 slots
    @test LK.clean_block(tab, 256, 256) == 0 && LK.clean_block(tab, 10, 0) == 0
    @test LK.clean_block(tab, 0, 1) == 0 && LK.clean_block(tab, 1, 1) == 1
    @test LK.clean_block(LK.new_indirect_table(T), 0, 32) == 0

    # destroy_indirect_table: every value, bucket and count is dropped, the trie keeps no table, the next one starts over at 1
    tr = LK.trie_create(T)
    for i in 1:70
        LK.trie_intern_indirect(tr, lk_gnd(T, Int64(i)), true)
    end
    tab = tr.indirects::LK.indirect_table{T}
    @test length(tab.values) == 70 && count(tab.blocks) == 7
    LK.destroy_indirect_table(tr)
    @test tr.indirects === nothing
    @test isempty(tab.values) && isempty(tab.buckets) && isempty(tab.wild) &&
        isempty(tab.references)
    @test !any(tab.blocks)
    @test LK.destroy_indirect_table(tr) === nothing         # no table: nothing to do
    w = LK.trie_intern_indirect(tr, lk_gnd(T, Int64(70)), true)
    @test LK.valTagged(w) == 1 && length(tr.indirects.references) == 1

    # clearing a trie destroys its table (pl-trie.c clear_nodes calls destroy_indirect_table), through empty_trie as test_trie_swipl.jl does
    gd = LK.PL_global_data{T}()
    tr = LK.trie_create(T)
    for i in 1:40
        LK.trie_intern_indirect(tr, lk_gnd(T, Int64(i)), true)
    end
    tab = tr.indirects::LK.indirect_table{T}
    @test length(tab.values) == 40
    @test LK.empty_trie(gd, tr, v -> nothing)
    @test tr.indirects === nothing && isempty(tab.values) && isempty(tab.references) &&
        !any(tab.blocks)
    return nothing
end

@testset "pl-indirect.c: reference counts, bump_ref, allocate_indirect_block, clean_block, destroy" begin
    _ind1_rows(_IND1)
end
