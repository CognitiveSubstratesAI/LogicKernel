# ORIGINAL: the thread test of the trie children lock (IDG2) — pl-trie.c `lock_children`, `unlock_children` (pl-trie.c:697-714 at swipl-devel 18168e629eab, the `#ifdef O_PLMT`
# branch) and their three callers `compact_children` (:931), `delete_child` (:953), `insert_child` (:1563); no twin among the swipl-devel tests.
# test/core_lang/test_idg2.jl — the write lock of the children of a trie node.
#   * The C: `lock_children(trie, n)` locks only a TRIE_CONCURRENT trie (:699): `h = (uintptr_t)n * 0x9e3779b97f4a7c15ULL`, the mutex `GD->tries.stripes[h >> 56]`
#     (:700-704, the stripes `lock_set` of the IDG sets uses too); it returns NULL for any other trie (:707). `unlock_children(m)` unlocks `if ( m )` (:712-714).
#     `compact_children`, `delete_child` and `insert_child` hold the lock from their first line to their last, on every path (:934/:944, :954/:978, :1564/:1568/:1580);
#     `insert_child` with a lock held first looks the key up again, "inserted concurrently" (:1566).
#   * The Julia (IDG2): `lock_children(ld, tr, nid)` (src/pl-trie.jl) takes `gd.tries_stripes.locks[...]` for `objectid(tr.nodes[nid])`, the three callers release in `finally`.
#   * Rows that need no second thread of the process (the main task holds the stripe of a node, a spawned task calls the function and must NOT finish within 0.3 s):
#     a correct build never fails them, a build that drops the lock call of a caller finishes within the window (a kill that is certain unless the task is starved for 0.3 s:
#     "likely"). The identity and release rows are DETERMINISTIC. The race rows (Threads.nthreads() > 1; skipped with `@info` + `@test_skip` else) are LIKELY only.
#   * The expected values are hand-written from the C: the index formula (:700-704), 256 stripes (:703), the counts K, N*K, N*K/2.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the tries are built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_i2_key(k::Integer)::UInt64 = LK.consInt(Int64(k))                   # an integer: an atom key takes a reference on its atom

"A database, its local data and a TRIE_CONCURRENT trie (`trie_new/1` sets the flag, pl-trie.c:2496): `(gd, ld, tr)`."
function _i2_world()
    gd = LK.PL_global_data{_T2}()
    ld = LK.PL_local_data{_T2}(gd)
    tr = LK.trie_create(_T2)
    tr.flags |= LK.TRIE_CONCURRENT
    return gd, ld, tr
end

"The 1-based index of the stripe of node `nid` (pl-trie.c:700-704: `h = (uintptr_t)n * 0x9e3779b97f4a7c15ULL; stripes[h >> (64-8)]`)."
_i2_stripe(tr, nid::Int) =
    Int(((objectid(tr.nodes[nid]) % UInt64) * 0x9e3779b97f4a7c15) >> 56) + 1

"The ids of the live children of node `nid`, in order."
function _i2_kids(tr, nid::Int)::Vector{Int}
    out = Int[]
    it = LK.init_child_iter(nid)
    while true
        c, _ = LK.next_child!(tr, it)
        c == 0 && return out
        push!(out, c)
    end
end

"Run `f()` in a task while the main task holds `m`; (what `f` answered, whether the task was still unfinished after 0.3 s, what `during()` answered while it was held)."
function _i2_hold(f, m, during=() -> nothing)
    lock(m)
    local t, blocked, seen
    try
        started = Threads.Atomic{Int}(0)
        t = Threads.@spawn begin
            started[] = 1
            f()
        end
        @test timedwait(() -> started[] == 1, 30.0; pollint=0.005) === :ok
        blocked = timedwait(() -> istaskdone(t), 0.3; pollint=0.005) === :timed_out
        seen = during()
    finally
        unlock(m)
    end
    @test timedwait(() -> istaskdone(t), 30.0; pollint=0.005) === :ok
    return (istaskdone(t) ? fetch(t) : nothing), blocked, seen
end

@testset "IDG2 lock_children: the stripe of the node, from the 256 locks of the database (pl-trie.c:697-710)" begin
    gd, ld, tr = _i2_world()
    locks = gd.tries_stripes.locks
    @test length(locks) == 256 && !any(islocked, locks)
    ids = Int[LK.insert_child(tr, 1, _i2_key(k), ld) for k in 1:48]   # 48 nodes: the index follows the address hash, not a constant
    @test all(!=(0), ids) && !any(islocked, locks)                    # insert_child released its stripe each time
    seen = Set{Int}()
    for nid in ids
        m = LK.lock_children(ld, tr, nid)
        @test m === locks[_i2_stripe(tr, nid)]                        # :700-704
        @test islocked(m) && count(islocked, locks) == 1              # one stripe, held
        @test LK.unlock_children(m) === nothing                       # :712-714
        @test !islocked(m)
        push!(seen, _i2_stripe(tr, nid))
    end
    @test length(seen) > 1                                            # the nodes did not all hash to one stripe
    # a trie that is not TRIE_CONCURRENT takes no lock (:699, :707 `return NULL`)
    plain = LK.trie_create(_T2)
    pid = LK.insert_child(plain, 1, _i2_key(1), ld)
    @test pid != 0 && !(plain.flags & LK.TRIE_CONCURRENT != 0)
    @test LK.lock_children(ld, plain, pid) === nothing && !any(islocked, locks)
    # a database-less call takes none either (DIVERGES: upstream reads the global)
    @test LK.lock_children(nothing, tr, ids[1]) === nothing && !any(islocked, locks)
    @test LK.unlock_children(nothing) === nothing                     # :712 `if ( m )`
    # a second database has its own locks
    gd2 = LK.PL_global_data{_T2}()
    ld2 = LK.PL_local_data{_T2}(gd2)
    m2 = LK.lock_children(ld2, tr, ids[1])
    @test m2 === gd2.tries_stripes.locks[_i2_stripe(tr, ids[1])] && !any(islocked, locks) &&
        islocked(m2)
    LK.unlock_children(m2)
    # the stripes are the ones of the IDG sets: a held stripe of a node is the stripe `lock_set` would pick for the same address
    @test LK.TRIE_STRIPES == 256
end

@testset "IDG2: insert_child, delete_child, compact_children release the stripe on every path (pl-trie.c:944, :978, :1568, :1580)" begin
    gd, ld, tr = _i2_world()
    locks = gd.tries_stripes.locks
    # insert_child: a new key (:1575-1580), an existing key "inserted concurrently" (:1566-1569 returns the old child), the ids of two parents
    p = LK.insert_child(tr, 1, _i2_key(1), ld)
    @test !any(islocked, locks)
    nodes_before = length(tr.nodes)
    c1 = LK.insert_child(tr, p, _i2_key(10), ld)
    @test c1 != 0 && !any(islocked, locks)
    @test LK.insert_child(tr, p, _i2_key(10), ld) == c1               # :1566: the existing child, no second node
    @test length(tr.nodes) == nodes_before + 1 && !any(islocked, locks)
    c2 = LK.insert_child(tr, p, _i2_key(11), ld)
    c3 = LK.insert_child(tr, p, _i2_key(12), ld)
    c4 = LK.insert_child(tr, p, _i2_key(13), ld)
    @test _i2_kids(tr, p) == [c1, c2, c3, c4] && !any(islocked, locks)
    # delete_child: a member without compact, a non-member (child of another parent), a member with compact (dead*2 > count)
    @test !LK.delete_child(tr, p, c1, false, ld) && !any(islocked, locks)
    @test !LK.delete_child(tr, p, p, false, ld) && !any(islocked, locks) # `p` is no child of itself: nothing is altered, still released
    @test _i2_kids(tr, p) == [c2, c3, c4]
    @test !LK.delete_child(tr, p, c2, true, ld) && !any(islocked, locks)    # dead 2 of 4: 2*2 > 4 is false, no compact
    @test !LK.delete_child(tr, p, c3, true, ld) && !any(islocked, locks)    # dead 3 of 4: compact, one live child left
    @test _i2_kids(tr, p) == [c4]
    @test LK.delete_child(tr, p, c4, true, ld) && !any(islocked, locks)     # empty: true
    @test tr.nodes[p].children == 0
    # compact_children: single child / none (:936 nothing to do), a block below the threshold, a block above it
    @test LK.compact_children(tr, p, ld) === nothing && !any(islocked, locks)
    q = LK.insert_child(tr, 1, _i2_key(2), ld)
    kids = [LK.insert_child(tr, q, _i2_key(k), ld) for k in 20:27]
    LK.delete_child(tr, q, kids[1], false, ld)                        # dead 1 of 8: below the threshold
    before = tr.nodes[q].children
    @test LK.compact_children(tr, q, ld) === nothing && tr.nodes[q].children == before &&
        !any(islocked, locks)
    for i in 2:5
        LK.delete_child(tr, q, kids[i], false, ld)                    # dead 5 of 8: 5*2 > 8
    end
    @test LK.compact_children(tr, q, ld) === nothing && !any(islocked, locks)
    @test tr.nodes[q].children != before && _i2_kids(tr, q) == kids[6:8]    # compacted: the three live children, in order
    # an error inside the held region: the stripe is released on the way out (delete_child's block branch reads the key of an id that is no node)
    r = LK.insert_child(tr, 1, _i2_key(3), ld)
    for k in 30:32
        LK.insert_child(tr, r, _i2_key(k), ld)
    end
    @test_throws Exception LK.delete_child(tr, r, 10^7, true, ld)
    @test !any(islocked, locks)
    # and in compact_children (a children word that names a block that does not exist)
    saved = tr.nodes[r].children
    tr.nodes[r].children = LK.block_code(10^7)
    try
        @test_throws Exception LK.compact_children(tr, r, ld)
        @test !any(islocked, locks)
    finally
        tr.nodes[r].children = saved
    end
    @test length(_i2_kids(tr, r)) == 3
    # a full pool: the second child needs a block, insert_child answers 0 and releases the stripe (pl-trie.c:1575-1580)
    pool = LK.new_alloc_pool("table_space", 1_000_000)
    ptr = LK.trie_create(ld, _T2, pool)
    ptr.flags |= LK.TRIE_CONCURRENT
    a = LK.insert_child(ptr, 1, _i2_key(1), ld)
    @test a != 0 && !any(islocked, locks)
    pool.limit = pool.size + LK.SIZEOF_TRIE_NODE                      # the node fits, the block of 2 does not
    @test LK.insert_child(ptr, 1, _i2_key(2), ld) == 0
    @test !any(islocked, locks)
    # the pruning functions call delete_child and compact_children with the database
    s = LK.insert_child(tr, 1, _i2_key(4), ld)
    t = LK.insert_child(tr, s, _i2_key(5), ld)
    LK.prune_node(gd, tr, t, ld)
    @test !any(islocked, locks)
    @test LK.get_child(tr, 1, _i2_key(4)) == 0                        # the chain is pruned up to the root's child
    gd3, ld3, tr3 = _i2_world()
    for k in 1:3
        LK.insert_child(tr3, 1, _i2_key(k), ld3)
    end
    LK.prune_trie(gd3, tr3, 1, nothing, ld3)
    @test !any(islocked, gd3.tries_stripes.locks) && tr3.nodes[1].children == 0
end

@testset "IDG2: a held stripe blocks the writers of its node's children (pl-trie.c:934, :954, :1564 lock_children)" begin
    gd, ld, tr = _i2_world()
    locks = gd.tries_stripes.locks
    # parents under the root; two of different stripes
    pids = [LK.insert_child(tr, 1, _i2_key(k), ld) for k in 1:64]
    p = pids[1]
    q = first(filter(x -> _i2_stripe(tr, x) != _i2_stripe(tr, p), pids))
    @test _i2_stripe(tr, q) != _i2_stripe(tr, p)
    m = locks[_i2_stripe(tr, p)]

    # insert_child waits for the stripe and has not written while it waits
    r, blocked, during = _i2_hold(
        () -> LK.insert_child(tr, p, _i2_key(100), ld), m, () -> tr.nodes[p].children
    )
    @test blocked                                                     # the call cannot finish while the stripe is held
    @test during == 0                                                 # and has not written
    @test r != 0 && LK.get_child(tr, p, _i2_key(100)) == r

    # delete_child waits; the entry is still there while it waits
    c2 = LK.insert_child(tr, p, _i2_key(101), ld)
    @test c2 != 0
    victim = r
    r, blocked, during = _i2_hold(
        () -> LK.delete_child(tr, p, victim, false, ld), m, () -> length(_i2_kids(tr, p))
    )
    @test blocked
    @test during == 2
    @test r == false && _i2_kids(tr, p) == [c2]

    # compact_children waits; the children word is the old one while it waits
    for k in 102:105
        LK.insert_child(tr, p, _i2_key(k), ld)
    end
    for c in _i2_kids(tr, p)[1:4]
        LK.delete_child(tr, p, c, false, ld)                          # dead 4 of 5: compaction is due
    end
    word_before = tr.nodes[p].children
    r, blocked, during = _i2_hold(
        () -> LK.compact_children(tr, p, ld), m, () -> tr.nodes[p].children
    )
    @test blocked
    @test during == word_before
    @test tr.nodes[p].children != word_before && length(_i2_kids(tr, p)) == 1

    # prune_node and prune_trie delete through delete_child WITH the database, so they wait for the stripe of the parent too
    s = LK.insert_child(tr, 1, _i2_key(400), ld)
    t = LK.insert_child(tr, s, _i2_key(401), ld)
    r, blocked, during = _i2_hold(
        () -> LK.prune_node(gd, tr, t, ld),
        locks[_i2_stripe(tr, s)],
        () -> LK.get_child(tr, s, _i2_key(401))
    )
    @test blocked
    @test during == t                                                 # the child is still there while it waits
    @test LK.get_child(tr, 1, _i2_key(400)) == 0                      # pruned after the release
    gd4, ld4, tr4 = _i2_world()
    for k in 1:3
        LK.insert_child(tr4, 1, _i2_key(k), ld4)
    end
    word4 = tr4.nodes[1].children
    r, blocked, during = _i2_hold(
        () -> LK.prune_trie(gd4, tr4, 1, nothing, ld4),
        gd4.tries_stripes.locks[_i2_stripe(tr4, 1)], () -> tr4.nodes[1].children
    )
    @test blocked
    @test during == word4
    @test tr4.nodes[1].children == 0 && !any(islocked, gd4.tries_stripes.locks)

    # `ld` nothing, or a trie that is not TRIE_CONCURRENT: no stripe is taken, so a held stripe does not stop the call
    r, blocked, _ = _i2_hold(() -> LK.insert_child(tr, p, _i2_key(200), nothing), m)
    @test !blocked && r != 0
    plain = LK.trie_create(_T2)
    pp = LK.insert_child(plain, 1, _i2_key(1), ld)
    mp = locks[_i2_stripe(plain, pp)]
    r, blocked, _ = _i2_hold(() -> LK.insert_child(plain, pp, _i2_key(1), ld), mp)
    @test !blocked && r != 0

    # a node of ANOTHER stripe is not stopped by the held one
    r, blocked, _ = _i2_hold(() -> LK.insert_child(tr, q, _i2_key(300), ld), m)
    @test !blocked && r != 0
    @test !any(islocked, locks)
end

@testset "IDG2: concurrent insert_child / delete_child on one node keep every update (pl-trie.c:1563-1581 under lock_children :697-710)" begin
    if Threads.nthreads() == 1
        @info "IDG2 test_idg2.jl race rows skipped: Threads.nthreads() == 1, the tasks would not run in parallel"
        @test_skip false
    else
        gd, ld, tr = _i2_world()
        p = LK.insert_child(tr, 1, _i2_key(1), ld)
        ntask = max(4, Threads.nthreads())
        K = 64
        ready = Threads.Atomic{Int}(0)
        # a start barrier with a bounded spin: the tasks begin together, so their calls overlap
        function barrier()
            Threads.atomic_add!(ready, 1)
            spins = 0
            while ready[] < ntask && spins < 50_000_000
                spins += 1
            end
            return nothing
        end

        # row 1: every task inserts the SAME K keys under p; the lookup under the lock (:1566) makes each key one child
        res = fetch.(
            [
            Threads.@spawn begin
                barrier()
                [LK.insert_child(tr, p, _i2_key(k), ld) for k in 1:K]
            end for _ in 1:ntask
        ]
        )
        @test all(r -> r == res[1], res)                              # every task got the same id for every key
        @test all(!=(0), res[1]) && length(unique(res[1])) == K
        @test sort(_i2_kids(tr, p)) == sort(res[1])                   # exactly K children, no duplicate of a key
        @test !any(islocked, gd.tries_stripes.locks)

        # row 2: every task inserts K keys of its own under a second node
        p2 = LK.insert_child(tr, 1, _i2_key(2), ld)
        ready[] = 0
        mine = fetch.(
            [
            Threads.@spawn begin
                barrier()
                [LK.insert_child(tr, p2, _i2_key(1000 * i + k), ld) for k in 1:K]
            end for i in 1:ntask
        ]
        )
        allids = reduce(vcat, mine)
        @test all(!=(0), allids) && length(unique(allids)) == ntask * K
        @test sort(_i2_kids(tr, p2)) == sort(allids)                  # no lost insert

        # row 3: the same tasks delete the even-positioned children of their own slice
        ready[] = 0
        dels = fetch.(
            [
            Threads.@spawn begin
                barrier()
                c = 0
                for k in 2:2:K
                    LK.delete_child(tr, p2, mine[i][k], false, ld)
                    c += 1
                end
                c
            end for i in 1:ntask
        ]
        )
        @test dels == fill(K ÷ 2, ntask)
        odds = reduce(vcat, [mine[i][1:2:K] for i in 1:ntask])
        @test sort(_i2_kids(tr, p2)) == sort(odds)                    # the survivors are exactly the odd-positioned ones
        @test !any(islocked, gd.tries_stripes.locks)
    end
end
