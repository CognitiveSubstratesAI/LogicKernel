# ORIGINAL: the unit test of the pl-table.c port (src/os/pl-table.jl); the tables are not observable from Prolog, so no swipl row exists.
# test/core_lang/test_htable.jl — upstream's hash tables, word -> word (os/pl-table.c). UNTESTED when written (lane F, edit-only,
# nothing compiled). The expected values are DERIVED from upstream's algorithm, each with its derivation:
#   - `pointerHashValue(p, size)` is `((p >> 7) ⊻ (p >> 12) ⊻ p) & (size - 1)`, so for a key < 128 it is `key & (size - 1)`:
#     the bucket order of the keys used here is computable by hand;
#   - an insert reprobes (`stride 1`) from its bucket; a map of `len` buckets resizes when an insert has reprobed
#     `10 + (len >> 2)` times; the new length is `len << 1`, or `len << 2` once the table holds half its buckets (htable_resize).
# TERM TYPES PER CHUNK: REFERENCE — only the duplicate-add warning (`addNewHTable`) takes the local data; every type in CI and at milestones.
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _HT = lk_term_type(Union{Int64, Float64, String})

"Every live entry of `ht` through an enumerator, in enumeration order."
function _ht_entries(ht::LK.Table)::Vector{Tuple{UInt64, UInt64}}
    out = Tuple{UInt64, UInt64}[]
    e = LK.newTableEnum(ht)
    while true
        found, n, v = LK.advanceTableEnum(e)
        found || break
        push!(out, (n, v))
    end
    LK.freeTableEnum(e)
    return out
end

@testset "pl-table.c: put, get, add, delete, size" begin
    ht = LK.newHTable(16)
    @test ht.size == 0
    @test LK.lookupHTable(ht, UInt64(3)) == LK.NULL_VALUE
    @test LK.updateHTable(ht, UInt64(3), UInt64(30)) == UInt64(30)          # a new name: the new value
    @test LK.lookupHTable(ht, UInt64(3)) == UInt64(30)
    @test ht.size == 1
    @test LK.updateHTable(ht, UInt64(3), UInt64(31)) == UInt64(31)          # an old name: the new value (htable_put's `return value`, pl-table.c:415)
    @test LK.lookupHTable(ht, UInt64(3)) == UInt64(31)
    @test ht.size == 1
    @test LK.addHTable(ht, UInt64(3), UInt64(99)) == UInt64(31)             # add keeps the existing association
    @test LK.lookupHTable(ht, UInt64(3)) == UInt64(31)
    @test LK.addHTable(ht, UInt64(4), UInt64(40)) == UInt64(40)
    @test ht.size == 2
    @test LK.deleteHTable(ht, UInt64(3)) == UInt64(31)                      # the deleted value
    @test LK.lookupHTable(ht, UInt64(3)) == LK.NULL_VALUE
    @test LK.deleteHTable(ht, UInt64(3)) == LK.NULL_VALUE                   # nothing left to delete
    @test LK.deleteHTable(ht, UInt64(77)) == LK.NULL_VALUE                  # a name never there
    @test ht.size == 1
    @test LK.addHTable(ht, UInt64(3), UInt64(32)) == UInt64(32)             # a tombstoned name takes a value again
    @test ht.size == 2
    # white-box, from upstream's formula (sizeofTable: `sizeof(struct table)` + `sizeof(struct kvs)` + `len` symbols); `struct kvs` has
    # 48 bytes at swipl-devel af9e2e7e (the `int copied` after `resizing`; len 8, three ints 12 + 4 padding, next, prev, entries 24) and 40 at the pin
    @test LK.sizeofTable(LK.newHTable(16)) == 32 + 48 + 16 * 16
    @test LK.SIZEOF_KVS == 48
end

@testset "pl-table.c: the enumeration order is the bucket order, with reprobing" begin
    ht = LK.newHTable(16)
    for k in (UInt64(1), UInt64(17), UInt64(2))     # 17 collides with 1 (bucket 1), takes bucket 2; 2 then takes bucket 3
        LK.updateHTable(ht, k, k * 10)
    end
    @test _ht_entries(ht) ==
        [(UInt64(1), UInt64(10)), (UInt64(17), UInt64(170)), (UInt64(2), UInt64(20))]
    ht2 = LK.newHTable(16)
    for k in UInt64(8):-1:UInt64(1)                  # inserted in reverse: still bucket order
        LK.updateHTable(ht2, k, k + 100)
    end
    @test [n for (n, _) in _ht_entries(ht2)] == collect(UInt64(1):UInt64(8))
    LK.deleteHTable(ht2, UInt64(4))
    @test [n for (n, _) in _ht_entries(ht2)] == [UInt64(1), 2, 3, 5, 6, 7, 8]   # a tombstone is skipped
    ht3 = LK.newHTable(16)                           # a tombstone in the LAST bucket ends an enumeration: nothing is found
    LK.updateHTable(ht3, UInt64(15), UInt64(150))
    LK.deleteHTable(ht3, UInt64(15))
    @test _ht_entries(ht3) == Tuple{UInt64, UInt64}[]
    e = LK.newTableEnum(ht2)                         # an enumerator counts as an access of its map until it is freed
    @test ht2.kvs.accesses == 1
    LK.freeTableEnum(e)
    @test ht2.kvs.accesses == 0
    LK.freeTableEnum(nothing)                        # a NULL enumerator is ignored
    a1 = LK.htable_alloc_kvs(4)                      # forgetting a map unlinks the map after it
    b1 = LK.htable_alloc_kvs(4)
    a1.next = b1
    b1.prev = a1
    LK.htable_free_kvs(a1)
    @test b1.prev === nothing
    @test LK.htable_cas_name(b1, 0, UInt64(0), UInt64(7)) &&
        LK.htable_name(b1, 0) == UInt64(7)
    @test !LK.htable_cas_name(b1, 0, UInt64(0), UInt64(8)) &&
        LK.htable_name(b1, 0) == UInt64(7)
    c1 = LK.htable_alloc_kvs(4)
    @test !LK.htable_cas_new_kvs(a1, c1) && a1.next === b1                       # a map that has a next one keeps it
    @test LK.htable_cas_new_kvs(c1, a1) && c1.next === a1                        # one that has none takes the new one
end

@testset "pl-table.h: pointerHashValue shifts by the literal PTR_HASH_SHIFT 7, not by LMASK_BITS (TAG1 C8)" begin
    # EVERY NUMBER BELOW IS DERIVED BY python3 FROM THE C TEXT of os/pl-table.h at 18168e629eab (line 333-337), no oracle and not from the Julia:
    #   ((p >> 7) ^ (p >> 12) ^ p) & (size - 1)
    # Each key is >= 128, where the shift of 8 (LMASK_BITS since TAG1 C1) gives another bucket: the shift-8 buckets are in the last column of
    # the comment, so a row that reads the other shift fails.   key: (size 16, size 64)   shift-8 answers
    @test LK.PTR_HASH_SHIFT == 7
    for (p, b16, b64) in (
        (128, 1, 1),         # shift 8: 0, 0
        (256, 2, 2),         # shift 8: 1, 1
        (384, 3, 3),         # shift 8: 1, 1
        (640, 5, 5),         # shift 8: 2, 2
        (300, 14, 46),       # shift 8: 13, 45
        (1000, 15, 47),      # shift 8: 11, 43
        (4096, 1, 33),       # shift 8: 0, 16
        (4660, 1, 17),       # shift 8: 6, 38
        (5000, 14, 46),      # shift 8: 11, 27
        (65666, 3, 19)      # shift 8: 10, 10
    )
        @test LK.pointerHashValue(UInt64(p), 16) == b16
        @test LK.pointerHashValue(UInt64(p), 64) == b64
    end
    @test LK.pointerHashValue(UInt64(127), 16) == 127 & 15    # a key below 128 is its own bucket under either shift
    # The enumeration order of a table keyed by such words is its bucket order: insertion 4096, 1000, 300, 4660 into a 16-bucket table
    # (python3 simulation of the reprobe: stride 1, wrapping): 4096 -> 1, 4660 wants 1 and takes 2, 300 -> 14, 1000 -> 15.
    # With the shift of 8 the order would be 4096 (0), 4660 (6), 1000 (11), 300 (13).
    ht = LK.newHTable(16)
    for k in (4096, 1000, 300, 4660)
        LK.updateHTable(ht, UInt64(k), UInt64(k + 1))
    end
    @test _ht_entries(ht) == [(UInt64(k), UInt64(k + 1)) for k in (4096, 4660, 300, 1000)]
end

@testset "pl-table.c: a resize moves every entry into a map four times as long" begin
    ht = LK.newHTable(4)
    for k in UInt64(1):UInt64(4)
        LK.updateHTable(ht, k, k * 10)
    end
    @test ht.kvs.len == 4                            # four entries fit in four buckets
    old = ht.kvs
    LK.updateHTable(ht, UInt64(5), UInt64(50))       # reprobes 10 + (4 >> 2) = 11 times, then resizes: size 4 >= 4 >> 1: 4 << 2
    @test ht.kvs.len == 16
    @test ht.kvs.prev === old                        # the predecessor stays (htable_maybe_free_kvs keeps ht->kvs->prev)
    @test ht.size == 5
    for k in UInt64(1):UInt64(5)
        @test LK.lookupHTable(ht, k) == k * 10
    end
    @test LK.htable_value(old, 1) == LK.HTABLE_SENTINEL     # key 1 (bucket 1) moved: its old entry is dead (<K,SENTINEL>)
    @test _ht_entries(ht) == [(k, k * 10) for k in UInt64(1):UInt64(5)]
    @test LK.lookupHTable(ht, UInt64(6)) == LK.NULL_VALUE
    @test LK.htable_get(ht, old, UInt64(1)) == UInt64(10)     # asked of the OLD map: its dead entry sends the lookup to the next map
    e = LK.newTableEnum(ht)                                    # an enumerator holds the map it was made on (weakly consistent)
    LK.updateHTable(ht, UInt64(6), UInt64(60))
    @test ht.kvs.len == 16 && e.kvs === ht.kvs
    LK.freeTableEnum(e)
    ht4 = LK.newHTable(4)
    for k in UInt64(1):UInt64(4)
        LK.updateHTable(ht4, k, k * 10)
    end
    e4 = LK.newTableEnum(ht4)                                  # made on the 4-bucket map, then the table resizes under it
    LK.updateHTable(ht4, UInt64(5), UInt64(50))
    @test e4.kvs.len == 4 && ht4.kvs.len == 16
    got = Tuple{UInt64, UInt64}[]
    while true
        found, n, v = LK.advanceTableEnum(e4)
        found || break
        push!(got, (n, v))
    end
    @test sort(got) == [(k, k * 10) for k in UInt64(1):UInt64(4)]   # old-map bucket order is 4,1,2,3; its dead entries are read through the new map
    LK.freeTableEnum(e4)
end

@testset "pl-table.c: a resize marks the old map copied; htable_advance_kvs moves ht.kvs to the first map not copied (TAG1 C9, af9e2e7e)" begin
    # os/pl-table.h af9e2e7e: `int copied; /* all entries are in next */`; htable_resize sets `kvs->copied = true` after
    # htable_copy_kvs and calls htable_advance_kvs(ht), `while ( (kvs=ht->kvs)->copied ) CAS(&ht->kvs, kvs, kvs->next)`.
    ht = LK.newHTable(4)
    @test !ht.kvs.copied                                       # a fresh map is not copied
    old = ht.kvs
    for k in UInt64(1):UInt64(5)                               # the fifth insert resizes (see the testset above)
        LK.updateHTable(ht, k, k * 10)
    end
    @test old.copied                                           # the map the entries were moved out of
    @test ht.kvs !== old && ht.kvs === old.next && ht.kvs.len == 16
    @test !ht.kvs.copied                                       # ht->kvs is the first map NOT completely copied
    # a chain built by hand: k1 -> k2 -> k3
    ht2 = LK.newHTable(4)
    k1 = ht2.kvs
    k2 = LK.htable_alloc_kvs(8)
    k3 = LK.htable_alloc_kvs(16)
    k1.next = k2
    k2.prev = k1
    k2.next = k3
    k3.prev = k2
    LK.htable_advance_kvs(ht2)
    @test ht2.kvs === k1                                       # k1 is not copied: ht->kvs stays
    k1.copied = true
    LK.htable_advance_kvs(ht2)
    @test ht2.kvs === k2                                       # one step: k2 is not copied
    k2.copied = true
    LK.htable_advance_kvs(ht2)
    @test ht2.kvs === k3                                       # k3 is the last map and not copied
    LK.htable_advance_kvs(ht2)
    @test ht2.kvs === k3                                       # a second call stays
    # two maps copied at once (a nested resize finished first): one call walks past both
    ht3 = LK.newHTable(4)
    j1 = ht3.kvs
    j2 = LK.htable_alloc_kvs(8)
    j3 = LK.htable_alloc_kvs(16)
    j1.next = j2
    j2.prev = j1
    j2.next = j3
    j3.prev = j2
    j2.copied = true                                           # j1 still copying: ht->kvs may not advance past it
    LK.htable_advance_kvs(ht3)
    @test ht3.kvs === j1
    j1.copied = true
    LK.htable_advance_kvs(ht3)
    @test ht3.kvs === j3
end

@testset "pl-table.c: clear, free_symbol, copy, copy_symbol" begin
    freed = Tuple{UInt64, UInt64}[]
    ht = LK.newHTable(16, (n, v) -> v * 2, (n, v) -> push!(freed, (n, v)))   # the hooks are fixed at construction
    for k in UInt64(1):UInt64(3)
        LK.updateHTable(ht, k, k + 5)
    end
    LK.deleteHTable(ht, UInt64(2))
    @test isempty(freed)                             # a delete does not call free_symbol
    cp = LK.copyHTable(ht)
    @test cp.free_symbol === ht.free_symbol && cp.copy_symbol === ht.copy_symbol
    @test _ht_entries(cp) == [(UInt64(1), UInt64(12)), (UInt64(3), UInt64(16))]   # copy_symbol rewrote each live value
    @test cp.size == 2
    @test LK.lookupHTable(ht, UInt64(1)) == UInt64(6)                              # the source is as it was
    LK.PL_clear_hash_table(ht)
    @test sort(freed) == [(UInt64(1), UInt64(6)), (UInt64(3), UInt64(8))]          # the live entries, once each
    @test ht.size == 0
    @test _ht_entries(ht) == Tuple{UInt64, UInt64}[]
    @test LK.lookupHTable(ht, UInt64(1)) == LK.NULL_VALUE
    LK.updateHTable(ht, UInt64(9), UInt64(90))
    empty!(freed)
    @test LK.PL_free_hash_table(ht)
    @test freed == [(UInt64(9), UInt64(90))]
end

@testset "pl-table.c: addNewHTable warns about a name the table has, then updates" begin
    gd = LK.PL_global_data{_HT}()
    ld = LK.PL_local_data{_HT}(gd)
    ht = LK.newHTable(16)
    n0 = length(ld.messages)
    @test LK.PL_add_hash_table(ld, ht, UInt64(5), UInt64(50), LK.PL_HT_NEW) == UInt64(50)
    @test length(ld.messages) == n0                  # a new name: no warning
    @test LK.PL_add_hash_table(ld, ht, UInt64(5), UInt64(51), LK.PL_HT_NEW) == UInt64(51)    # updateHTable answers the new value
    @test length(ld.messages) == n0 + 2             # the warning, then print_backtrace_named's fallback message
    @test occursin("Race condition detected", String(lk_name(ld.messages[end - 1][2])))
    @test occursin("C-stack dumps are not supported", String(lk_name(ld.messages[end][2])))
    @test LK.lookupHTable(ht, UInt64(5)) == UInt64(51)
    @test LK.PL_add_hash_table(ld, ht, UInt64(5), UInt64(52), LK.PL_HT_UPDATE) == UInt64(52)
    @test LK.PL_add_hash_table(ld, ht, UInt64(5), UInt64(53), 0) == UInt64(52)               # no flag: add keeps the old value
    @test LK.lookupHTable(ht, UInt64(5)) == UInt64(52)
end
