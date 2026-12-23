# ORIGINAL: the gate of src/pl-termset.jl (pl-termset.c): a set of term references kept as an AA tree. No Prolog goal reaches it (pl-write.c includes the
# header and calls none of it at the pin), so it is tested on its own against a `Set`, and on the balance rules of an AA tree (Andersson 1993), which
# `skew` and `split` exist to keep. The set holds term references, not terms: the file is term-type independent.
using Test, LogicKernel
const LK = LogicKernel

_ts_level(n) = n === nothing ? 0 : n.level

"The keys of the tree below `n` in order, and whether every node keeps the AA rules."
function _ts_walk!(keys::Vector{LK.term_t}, n)::Bool
    n === nothing && return true
    ok = _ts_walk!(keys, n.left)
    push!(keys, n.key)
    ok &= _ts_walk!(keys, n.right)
    ok &= _ts_level(n.left) == n.level - 1                                  # a left child is one level down
    ok &= _ts_level(n.right) in (n.level, n.level - 1)                      # a right child may be horizontal
    ok &= n.right === nothing || _ts_level(n.right.right) < n.level         # but not twice in a row
    return ok
end

"Insert `ts` into a new set and compare every answer and the tree with a `Set`."
function _ts_against_set(ts::Vector{LK.term_t})
    s = LK.term_set()
    ref = Set{LK.term_t}()
    answers = Bool[]
    expected = Bool[]
    balanced = true
    for t in ts
        push!(expected, !(t in ref))
        push!(ref, t)
        push!(answers, LK.term_set_insert(s, t))
        keys = LK.term_t[]
        balanced &= _ts_walk!(keys, s.root)
        balanced &= keys == sort!(collect(ref))
    end
    return s, ref, answers == expected, balanced
end

_ts_chunks(c) = c === nothing ? Int[] : pushfirst!(_ts_chunks(c.next), c.used)

@testset "insert answers whether the reference is new, contains agrees with a Set" begin
    orders = (
        ascending=collect(LK.term_t, 1:600),
        descending=collect(LK.term_t, 600:-1:1),
        scattered=LK.term_t[(i * 7919) % 1009 for i in 1:700],
        duplicates=LK.term_t[(i * 31) % 17 for i in 1:200],
        same=fill(LK.term_t(5), 20)
    )
    for ts in orders
        s, ref, answers_ok, balanced = _ts_against_set(ts)
        @test answers_ok
        @test balanced
        @test all(
            t -> LK.term_set_contains(s, t) == (t in ref), LK.term_t(0):LK.term_t(1100)
        )
    end
end

@testset "an empty set, new_term_set and term_set_destroy" begin
    s = LK.term_set()
    @test !LK.term_set_contains(s, LK.term_t(1))
    @test LK.term_set_insert(s, LK.term_t(1))
    @test LK.term_set_destroy(s) === nothing
    @test s.root === nothing && s.chunks === nothing
    @test !LK.term_set_contains(s, LK.term_t(1))
    @test LK.term_set_insert(s, LK.term_t(1))                   # usable again
    @test LK.new_term_set(s) === nothing
    @test s.root === nothing && s.chunks === nothing
    @test !LK.term_set_contains(s, LK.term_t(1))
end

@testset "nodes come from chunks of 256, one per new reference" begin
    s = LK.term_set()
    foreach(t -> LK.term_set_insert(s, LK.term_t(t)), 1:256)
    @test _ts_chunks(s.chunks) == [256]
    foreach(t -> LK.term_set_insert(s, LK.term_t(t)), 1:256)    # duplicates take no node
    @test _ts_chunks(s.chunks) == [256]
    LK.term_set_insert(s, LK.term_t(257))
    @test _ts_chunks(s.chunks) == [1, 256]                      # the new chunk is first
    foreach(t -> LK.term_set_insert(s, LK.term_t(t)), 258:600)
    @test _ts_chunks(s.chunks) == [88, 256, 256]
end
