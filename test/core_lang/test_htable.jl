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
const _HT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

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
    @test (@atomic ht.size) == 0
    @test LK.lookupHTable(ht, UInt64(3)) == LK.NULL_VALUE
    @test LK.updateHTable(ht, UInt64(3), UInt64(30)) == UInt64(30)          # a new name: the new value
    @test LK.lookupHTable(ht, UInt64(3)) == UInt64(30)
    @test (@atomic ht.size) == 1
    @test LK.updateHTable(ht, UInt64(3), UInt64(31)) == UInt64(31)          # an old name: the new value (htable_put's `return value`, pl-table.c:415)
    @test LK.lookupHTable(ht, UInt64(3)) == UInt64(31)
    @test (@atomic ht.size) == 1
    @test LK.addHTable(ht, UInt64(3), UInt64(99)) == UInt64(31)             # add keeps the existing association
    @test LK.lookupHTable(ht, UInt64(3)) == UInt64(31)
    @test LK.addHTable(ht, UInt64(4), UInt64(40)) == UInt64(40)
    @test (@atomic ht.size) == 2
    @test LK.deleteHTable(ht, UInt64(3)) == UInt64(31)                      # the deleted value
    @test LK.lookupHTable(ht, UInt64(3)) == LK.NULL_VALUE
    @test LK.deleteHTable(ht, UInt64(3)) == LK.NULL_VALUE                   # nothing left to delete
    @test LK.deleteHTable(ht, UInt64(77)) == LK.NULL_VALUE                  # a name never there
    @test (@atomic ht.size) == 1
    @test LK.addHTable(ht, UInt64(3), UInt64(32)) == UInt64(32)             # a tombstoned name takes a value again
    @test (@atomic ht.size) == 2
    @test LK.sizeofTable(LK.newHTable(16)) == 32 + 48 + 16 * 16             # struct table, kvs (40 before 11.1.0), symbols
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
    @test (@atomic (@atomic ht2.kvs).accesses) == 1
    LK.freeTableEnum(e)
    @test (@atomic (@atomic ht2.kvs).accesses) == 0
    LK.freeTableEnum(nothing)                        # a NULL enumerator is ignored
    a1 = LK.htable_alloc_kvs(4)                      # forgetting a map unlinks the map after it
    b1 = LK.htable_alloc_kvs(4)
    @atomic a1.next = b1
    @atomic b1.prev = a1
    LK.htable_free_kvs(a1)
    @test (@atomic b1.prev) === nothing
    @test LK.htable_cas_name(b1, 0, UInt64(0), UInt64(7)) &&
        LK.htable_name(b1, 0) == UInt64(7)
    @test !LK.htable_cas_name(b1, 0, UInt64(0), UInt64(8)) &&
        LK.htable_name(b1, 0) == UInt64(7)
    c1 = LK.htable_alloc_kvs(4)
    @test !LK.htable_cas_new_kvs(a1, c1) && (@atomic a1.next) === b1                       # a map that has a next one keeps it
    @test LK.htable_cas_new_kvs(c1, a1) && (@atomic c1.next) === a1                        # one that has none takes the new one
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
    @test (@atomic ht.kvs).len == 4                            # four entries fit in four buckets
    old = @atomic ht.kvs
    LK.updateHTable(ht, UInt64(5), UInt64(50))       # reprobes 10 + (4 >> 2) = 11 times, then resizes: size 4 >= 4 >> 1: 4 << 2
    @test (@atomic ht.kvs).len == 16
    @test (@atomic (@atomic ht.kvs).prev) === old                        # the predecessor stays (htable_maybe_free_kvs keeps ht->kvs->prev)
    @test (@atomic ht.size) == 5
    for k in UInt64(1):UInt64(5)
        @test LK.lookupHTable(ht, k) == k * 10
    end
    @test LK.htable_value(old, 1) == LK.HTABLE_SENTINEL     # key 1 (bucket 1) moved: its old entry is dead (<K,SENTINEL>)
    @test _ht_entries(ht) == [(k, k * 10) for k in UInt64(1):UInt64(5)]
    @test LK.lookupHTable(ht, UInt64(6)) == LK.NULL_VALUE
    @test LK.htable_get(ht, old, UInt64(1)) == UInt64(10)     # asked of the OLD map: its dead entry sends the lookup to the next map
    e = LK.newTableEnum(ht)                                    # an enumerator holds the map it was made on (weakly consistent)
    LK.updateHTable(ht, UInt64(6), UInt64(60))
    @test (@atomic ht.kvs).len == 16 && e.kvs === (@atomic ht.kvs)
    LK.freeTableEnum(e)
    ht4 = LK.newHTable(4)
    for k in UInt64(1):UInt64(4)
        LK.updateHTable(ht4, k, k * 10)
    end
    e4 = LK.newTableEnum(ht4)                                  # made on the 4-bucket map, then the table resizes under it
    LK.updateHTable(ht4, UInt64(5), UInt64(50))
    @test e4.kvs.len == 4 && (@atomic ht4.kvs).len == 16
    got = Tuple{UInt64, UInt64}[]
    while true
        found, n, v = LK.advanceTableEnum(e4)
        found || break
        push!(got, (n, v))
    end
    @test sort(got) == [(k, k * 10) for k in UInt64(1):UInt64(4)]   # old-map bucket order is 4,1,2,3; its dead entries are read through the new map
    LK.freeTableEnum(e4)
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
    @test (@atomic cp.size) == 2
    @test LK.lookupHTable(ht, UInt64(1)) == UInt64(6)                              # the source is as it was
    LK.PL_clear_hash_table(ht)
    @test sort(freed) == [(UInt64(1), UInt64(6)), (UInt64(3), UInt64(8))]          # the live entries, once each
    @test (@atomic ht.size) == 0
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

"A `free_symbol` hook that holds its own vector, as the hooks of the queue and the mutex table do."
struct _HtFreed
    freed::Vector{Tuple{UInt64, UInt64}}
end
(h::_HtFreed)(n::UInt64, v::UInt64) = (push!(h.freed, (n, v)); nothing)

@testset "pl-table.c: several tasks use one table (S13PIN6)" begin
    # The table's own promise (the header comment of pl-table.c): no entry is lost, none has the value of another, through every resize from 4 buckets on.
    # Every row holds on one Julia thread too, where the tasks run one after the other; the races need more than one.
    ntask, nkey = 8, 2000
    val(k) = k * 3 + 1
    ht = LK.newHTable(4)
    gate = Base.Event()
    adders = [
        Threads.@spawn begin
            wait(gate)
            count(1:nkey) do i
                k = UInt64((i - 1) * ntask + t)
                LK.addHTable(ht, k, val(k)) != val(k)
            end
        end for t in 1:ntask
    ]
    readers = [
        Threads.@spawn begin
            wait(gate)
            count(UInt64(1):UInt64(ntask * nkey)) do k      # absent, or its own value
                v = LK.lookupHTable(ht, k)
                v != LK.NULL_VALUE && v != val(k)
            end
        end for _ in 1:2
    ]
    walker = Threads.@spawn begin
        wait(gate)
        sum(1:5) do _
            count(((n, v),) -> v != val(n), _ht_entries(ht))
        end
    end
    notify(gate)
    @test fetch.(adders) == zeros(Int, ntask)
    @test fetch.(readers) == [0, 0]
    @test fetch(walker) == 0
    keys = UInt64(1):UInt64(ntask * nkey)
    @test (@atomic ht.size) == ntask * nkey
    @test count(k -> LK.lookupHTable(ht, k) != val(k), keys) == 0
    @test sort(_ht_entries(ht)) == [(k, val(k)) for k in keys]

    # one key, several tasks: one value wins and every task is told that value; it counts once
    ht2 = LK.newHTable(4)
    told = fetch.([
        Threads.@spawn([
            LK.addHTable(ht2, UInt64(k), UInt64(1000 * t + k)) for k in 1:500
        ]) for t in 1:ntask
    ])
    @test all(==(told[1]), told)
    @test [LK.lookupHTable(ht2, UInt64(k)) for k in 1:500] == told[1]
    @test (@atomic ht2.size) == 500

    # half of the tasks delete their keys while the others add new ones
    del = [
        Threads.@spawn(
            count(1:nkey) do i
                k = UInt64((i - 1) * ntask + t)
                LK.deleteHTable(ht, k) != val(k)
            end
        ) for t in 1:4
    ]
    add = [
        Threads.@spawn(
            count(1:nkey) do i
                k = UInt64((ntask + i) * ntask * nkey + t)
                LK.addHTable(ht, k, val(k)) != val(k)
            end
        ) for t in 1:4
    ]
    @test fetch.(del) == zeros(Int, 4) && fetch.(add) == zeros(Int, 4)
    @test (@atomic ht.size) == ntask * nkey
    left = [k for k in keys if (k - 1) % ntask >= 4]
    new = [UInt64((ntask + i) * ntask * nkey + t) for i in 1:nkey for t in 1:4]
    @test sort(_ht_entries(ht)) == [(k, val(k)) for k in vcat(left, new)]
end

@testset "Table: a deepcopy shares no map and no hook state (S13PIN6)" begin
    freed = Tuple{UInt64, UInt64}[]
    ht = LK.newHTable(4, nothing, _HtFreed(freed))
    for k in UInt64(1):UInt64(5)                    # one resize: a map with a predecessor
        LK.updateHTable(ht, k, k * 10)
    end
    cp, cpfreed = deepcopy((ht, freed))
    km, cm = (@atomic ht.kvs), (@atomic cp.kvs)
    @test cm !== km && cm.entries !== km.entries && cm.len == km.len
    kp, cprev = (@atomic km.prev), (@atomic cm.prev)
    @test cprev !== nothing && cprev !== kp && (@atomic cprev.next) === cm
    @test _ht_entries(cp) == _ht_entries(ht) && (@atomic cp.size) == 5
    LK.updateHTable(cp, UInt64(1), UInt64(11))
    LK.deleteHTable(cp, UInt64(2))
    @test LK.lookupHTable(ht, UInt64(1)) == 10 && LK.lookupHTable(ht, UInt64(2)) == 20
    @test (@atomic ht.size) == 5 && (@atomic cp.size) == 4
    LK.clearHTable(cp)                              # the copy's hook has the copy's vector
    @test cpfreed ==
        [(UInt64(k), UInt64(v)) for (k, v) in ((1, 11), (3, 30), (4, 40), (5, 50))]
    @test isempty(freed) && (@atomic ht.size) == 5
    # an entry whose value is there and whose name is not (what a copy reads when the name is added between its two reads): it is empty in the copy
    a = LK.htable_alloc_kvs(4)
    @test LK.htable_cas_value(a, 1, LK.NULL_VALUE, UInt64(7))
    @test LK.htable_value(deepcopy(a), 1) == LK.NULL_VALUE
end
