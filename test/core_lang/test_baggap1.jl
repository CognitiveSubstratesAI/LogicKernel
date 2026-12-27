# ORIGINAL: BAGGAP1 — white-box test of pl-bag.c `init_mem_pool`, `alloc_mem_pool`, `clear_mem_pool`, `alloc_record`, `markAtomsAnswers`, `markAtomsFindall` (src/pl-bag.jl) and pl-bisim.c `pool_alloc`, `pool_create`, `free_graph`, `free_automaton` (src/pl-bisim.jl). They are static functions of the C files (or, `markAtomsFindall`, called only by the atom GC), so swipl cannot be asked: every expected value is the arithmetic of the C text at the pin 18168e62 (pl-bag.c:75-124, :396-413; pl-bisim.c:693-716, :724-729, :1008-1010; tmp_nalloc at pl-alloc.c:1320 with MMAP_STACK).
# test/core_lang/test_baggap1.jl — on every term type:
#   * a new pool: one chunk (its own `first`, 256 words = 2048 bytes), `chunk_count` 1, nothing used; a block is `used` bytes in, `used` grows by the size rounded up to a word
#     (the fit test uses the UNROUNDED size, so the last block of a chunk may fill it exactly); a block that does not fit makes a chunk of `tmp_nalloc(4000*2^chunk_count + 24)`
#     bytes less the 24-byte header (8000, 16000, 32000 bytes; 65496 from the fifth chunk on, where the page rounding applies), or one that holds the block when it is larger;
#     `clear_mem_pool` drops every chunk but the first and starts it again; `init_mem_pool` makes a used pool new; `alloc_record(pool, n)` is `alloc_mem_pool(pool, n)`;
#   * `markAtomsFindall` marks the atoms of every answer of every bag of the thread (the innermost, the ones below it, the suspended ones);
#     with no bag, or bags without answers, it does nothing;
#   * `pool_alloc` only counts while the pool has no block and hands out 0-based offsets, each a multiple of 8, once it has; `pool_create` allocates the counted bytes and
#     starts from 0, so the counting and the handing-out pass see the same layout; `free_graph` empties every array of the graph the pools and `uses`/`leafp` held and
#     nothing else (the node vector is the caller's); `free_automaton` empties the state array.
# NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _BG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_bg_ld(::Type{T}) where {T} = LK.PL_local_data{T}(LK.PL_global_data{T}())

"A new, initialised pool."
function _bg_pool()
    mp = LK.mem_pool()
    LK.init_mem_pool(mp)

    return mp
end

"The word of a new atom named `name` and an answer record (`R_NOLOCK`) of it."
function _bg_atom_rec(ld::LK.PL_local_data{T}, name::String) where {T}
    a = LK.PL_new_atom(ld, Vector{UInt8}(codeunits(name)))
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, a)
    w = LK._atom_word!(ld, a)
    @test LK.indexAtom(w) >= ld.atoms.builtin                       # a built-in is never marked
    return w, LK.compileTermToHeap(ld, t, LK.R_NOLOCK)
end

"Whether the atom GC has marked the atom of the word `w`."
_bg_marked(ld, w) =
    LK.ATOM_IS_MARKED(@atomic LK.fetchAtomArray(ld.atoms, LK.indexAtom(w)).references)

"A record of the term type `T` with no code (the bags of the pool cases)."
_bg_rec(::Type{T}) where {T} = LK.record{T}(0, 0, LK.R_NOLOCK, UInt8[], T[])

"A bag of `n` answers."
function _bg_bag(::Type{T}, n::Int; suspended::Bool=false) where {T}
    return LK.findall_bag{T}(
        LK.FINDALL_MAGIC, suspended, 0, n, 0, [_bg_rec(T) for _ in 1:n]
    )
end

"The page-rounded usable size `tmp_nalloc(req)` gives above the threshold, from the C formula."
_bg_big(req::Int) = cld(req + 16, Int(Sys.PAGESIZE)) * Int(Sys.PAGESIZE) - 16

@testset "pl-bag.c init_mem_pool: one chunk, the pool's own, empty" begin
    mp = LK.mem_pool()
    LK.init_mem_pool(mp)
    @test mp.chunks === mp.first
    @test mp.chunk_count == 1
    @test mp.first.size == 2048 == LK.FIRST_CHUNK_SIZE
    @test mp.first.used == 0
    @test length(mp.first.data) == 2048
    @test mp.first.prev === nothing

    # init_mem_pool on a used pool makes it new again (the chunks are forgotten, not freed)
    LK.alloc_mem_pool(mp, 100)
    LK.alloc_mem_pool(mp, 3000)
    LK.alloc_mem_pool(mp, 3000)
    @test mp.chunk_count > 1
    LK.init_mem_pool(mp)
    @test mp.chunks === mp.first
    @test mp.chunk_count == 1
    @test mp.first.used == 0
    @test mp.first.size == 2048
end

@testset "pl-bag.c alloc_mem_pool: blocks in the first chunk" begin
    mp = _bg_pool()
    p = LK.alloc_mem_pool(mp, 10)
    @test p isa LK.mem_ptr
    @test p.chunk === mp.first && p.offset == 0
    @test mp.first.used == 16                           # ROUNDUP(10, 8)
    p = LK.alloc_mem_pool(mp, 8)
    @test p.chunk === mp.first && p.offset == 16
    @test mp.first.used == 24
    p = LK.alloc_mem_pool(mp, 0)                        # a block of no bytes: where the next one starts
    @test p.chunk === mp.first && p.offset == 24
    @test mp.first.used == 24
    p = LK.alloc_mem_pool(mp, 1)
    @test p.offset == 24
    @test mp.first.used == 32
    # blocks do not overlap: bytes written through one are not seen through the other
    a = LK.alloc_mem_pool(mp, 8)
    b = LK.alloc_mem_pool(mp, 8)
    @test b.offset - a.offset == 8
    a.chunk.data[a.offset + 1] = 0x11
    b.chunk.data[b.offset + 1] = 0x22
    @test a.chunk.data[a.offset + 1] == 0x11
    @test mp.chunk_count == 1
end

@testset "pl-bag.c alloc_mem_pool: the fit test uses the unrounded size" begin
    mp = _bg_pool()
    p = LK.alloc_mem_pool(mp, 2040)                     # 2040 bytes used
    @test p.offset == 0 && mp.first.used == 2040
    q = LK.alloc_mem_pool(mp, 8)                        # 2040 + 8 == 2048: it fits, the chunk is full
    @test q.chunk === mp.first && q.offset == 2040
    @test mp.first.used == 2048
    @test mp.chunk_count == 1
    r = LK.alloc_mem_pool(mp, 0)                        # 2048 + 0 <= 2048: still the first chunk
    @test r.chunk === mp.first && r.offset == 2048

    mp = _bg_pool()
    LK.alloc_mem_pool(mp, 2040)
    s = LK.alloc_mem_pool(mp, 9)                        # 2040 + 9 > 2048: a new chunk
    @test s.chunk !== mp.first && s.offset == 0
    @test mp.chunk_count == 2
    @test mp.chunks === s.chunk && mp.chunks.prev === mp.first
    @test mp.first.used == 2040                         # the first chunk is left as it was
    @test mp.chunks.used == 16                          # ROUNDUP(9, 8)
end

@testset "pl-bag.c alloc_mem_pool: the chunks double" begin
    mp = _bg_pool()
    LK.alloc_mem_pool(mp, 2048)                         # fills the first chunk
    c2 = LK.alloc_mem_pool(mp, 1).chunk                 # 4000*2^1 + 24 = 8024 < the mmap threshold less the header: as asked
    @test mp.chunk_count == 2
    @test c2.size == 8000 && length(c2.data) == 8000
    @test c2.used == 8 && c2.prev === mp.first
    q = LK.alloc_mem_pool(mp, 16)                       # 8 + 16 <= 8000: fits in the newest chunk, after the first block
    @test q.chunk === c2 && q.offset == 8 && c2.used == 24
    @test mp.chunk_count == 2 && mp.first.used == 2048

    c3 = LK.alloc_mem_pool(mp, 8000).chunk              # 24 + 8000 > 8000: a new chunk, 4000*2^2 + 24 = 16024
    @test c3 !== c2 && mp.chunk_count == 3
    @test c3.size == 16000 && length(c3.data) == 16000
    @test c3.used == 8000 && c3.prev === c2

    c4 = LK.alloc_mem_pool(mp, 16000).chunk             # 4000*2^3 + 24 = 32024 < 32752: as asked
    @test mp.chunk_count == 4
    @test c4.size == 32000 && length(c4.data) == 32000
    @test c4.prev === c3

    c5 = LK.alloc_mem_pool(mp, 32000).chunk             # 4000*2^4 + 24 = 64024: over the threshold, page-rounded
    @test mp.chunk_count == 5
    @test c5.size == _bg_big(64024) - 24 && length(c5.data) == c5.size
    @test Sys.PAGESIZE != 4096 || c5.size == 65496
    @test c5.prev === c4
    @test mp.chunks === c5
end

@testset "pl-bag.c alloc_mem_pool: a block larger than the next chunk gets a chunk of its own size" begin
    mp = _bg_pool()
    p = LK.alloc_mem_pool(mp, 100000)                   # 4000*2 + 24 = 8024 would not hold it
    @test mp.chunk_count == 2                           # the count is raised all the same
    @test p.chunk === mp.chunks && p.offset == 0
    @test p.chunk.size == _bg_big(100000 + 24) - 24
    @test Sys.PAGESIZE != 4096 || p.chunk.size == 102360
    @test length(p.chunk.data) == p.chunk.size
    @test p.chunk.used == 100000                        # ROUNDUP(100000, 8)
    @test mp.first.used == 0 && p.chunk.prev === mp.first

    # a block that is exactly the usable size of the standard chunk still takes the standard chunk
    mp = _bg_pool()
    p = LK.alloc_mem_pool(mp, 8000)
    @test p.chunk.size == 8000 && p.chunk.used == 8000 && mp.chunk_count == 2
    # one byte more does not: the chunk is `tmp_nalloc(8001 + 24)` bytes, 8025 (below the threshold: as asked)
    mp = _bg_pool()
    p = LK.alloc_mem_pool(mp, 8001)
    @test p.chunk.size == 8001 && length(p.chunk.data) == 8001
    @test p.chunk.used == 8008                          # ROUNDUP(8001, 8)
    # the request below the mmap threshold less the header is taken as asked, the ones above it are page-rounded with the header counted
    mp = _bg_pool()
    p = LK.alloc_mem_pool(mp, 32700)                    # 32700 + 24 = 32724 < 32752
    @test p.chunk.size == 32700
    mp = _bg_pool()
    p = LK.alloc_mem_pool(mp, 32740)                    # 32764: over the threshold less the header, under the threshold
    @test p.chunk.size == _bg_big(32764) - 24
    @test Sys.PAGESIZE != 4096 || p.chunk.size == 36824
    mp = _bg_pool()
    p = LK.alloc_mem_pool(mp, 40928)                    # 40952: the header carries it over a page boundary
    @test p.chunk.size == _bg_big(40952) - 24
    @test Sys.PAGESIZE != 4096 || p.chunk.size == 45016
    # a block over the first chunk but within the next one
    mp = _bg_pool()
    p = LK.alloc_mem_pool(mp, 3000)
    @test p.chunk.size == 8000 && p.chunk.used == 3000
end

@testset "pl-bag.c clear_mem_pool: every chunk but the first goes, the first starts again" begin
    mp = _bg_pool()
    LK.alloc_mem_pool(mp, 100)
    c2 = LK.alloc_mem_pool(mp, 3000).chunk
    c3 = LK.alloc_mem_pool(mp, 8000).chunk
    @test mp.chunk_count == 3 && mp.chunks === c3
    @test mp.first.used == 104

    LK.clear_mem_pool(mp)
    @test mp.chunks === mp.first
    @test mp.chunk_count == 1
    @test mp.first.used == 0
    @test mp.first.size == 2048
    @test length(mp.first.data) == 2048                 # the first chunk is part of the pool: kept
    @test isempty(c2.data) && isempty(c3.data)          # tmp_free(c)

    p = LK.alloc_mem_pool(mp, 5)                        # it is a new pool again
    @test p.chunk === mp.first && p.offset == 0
    @test mp.first.used == 8

    # clearing a pool that has only its first chunk empties that chunk and nothing more
    LK.clear_mem_pool(mp)
    @test mp.chunks === mp.first && mp.chunk_count == 1 && mp.first.used == 0
    # the growth starts again from the second chunk's size
    LK.alloc_mem_pool(mp, 2048)
    d = LK.alloc_mem_pool(mp, 1).chunk
    @test d.size == 8000 && mp.chunk_count == 2
    LK.clear_mem_pool(mp)
    @test mp.chunk_count == 1
end

@testset "pl-bag.c alloc_record: the pool's allocator" begin
    mp = _bg_pool()
    a = LK.alloc_record(mp, 10)
    @test a isa LK.mem_ptr && a.chunk === mp.first && a.offset == 0
    b = LK.alloc_record(mp, 24)
    @test b.offset == 16
    @test mp.first.used == 40
    c = LK.alloc_record(mp, 5000)                       # a chunk of its own, as alloc_mem_pool's
    @test c.chunk === mp.chunks && c.chunk !== mp.first && mp.chunk_count == 2
    @test c.chunk.size == 8000
end

@testset "pl-bag.c markAtomsAnswers / markAtomsFindall: the walk of every bag and answer, every record marked" begin
    T = _BG
    ld = _bg_ld(T)

    # no bag: upstream's NULL ld->bags
    @test isempty(ld.bags)
    @test LK.markAtomsFindall(ld) === nothing

    # a bag without answers: nothing to mark
    push!(ld.bags, _bg_bag(T, 0))
    @test LK.markAtomsFindall(ld) === nothing

    # bags of answers: each is marked, whichever bag holds it (the bags from the outermost; `suspended` the numbers of the suspended ones)
    for (sizes, suspended) in (
        ([1], []), ([2, 0], []), ([0, 1], []), ([0, 3, 0], []), ([1], [1]), ([2, 1, 2], [2])
    )
        empty!(ld.bags)
        words = LK.word[]
        for (i, n) in enumerate(sizes)
            bag = _bg_bag(T, 0; suspended=i in suspended)
            for j in 1:n
                w, r = _bg_atom_rec(
                    ld, "baggap1_$(join(sizes, '_'))_$(length(suspended))_$(i)_$(j)"
                )
                push!(words, w)
                push!(bag.answers, r)
            end
            push!(ld.bags, bag)
        end
        LK.unmarkAtoms(ld.atoms)
        @test !any(w -> _bg_marked(ld, w), words)
        @test LK.markAtomsFindall(ld) === nothing
        @test all(w -> _bg_marked(ld, w), words) && length(words) == sum(sizes)
        @test [length(b.answers) for b in ld.bags] == sizes         # nothing was altered
    end

    # every bag empty, three deep
    empty!(ld.bags)
    for _ in 1:3
        push!(ld.bags, _bg_bag(T, 0))
    end
    @test LK.markAtomsFindall(ld) === nothing

    # the answer record itself; an atom no answer names stays unmarked
    w, r = _bg_atom_rec(ld, "baggap1_answer")
    other, _ = _bg_atom_rec(ld, "baggap1_other")
    LK.unmarkAtoms(ld.atoms)
    @test LK.markAtomsAnswers(ld, r) === nothing
    @test _bg_marked(ld, w) && !_bg_marked(ld, other)
end

@testset "pl-bisim.c pool_alloc / pool_create: count, allocate, hand out" begin
    p = LK.bs_pool()
    @test p.base === nothing && p.used == 0

    # the counting pass: nothing is handed out (NULL), the bytes are counted, each piece rounded up to 8
    @test LK.pool_alloc(p, 3, 8) === nothing
    @test p.used == 24
    @test LK.pool_alloc(p, 5, 4) === nothing            # 20 bytes -> 24
    @test p.used == 48
    @test LK.pool_alloc(p, 1, 1) === nothing            # 1 byte -> 8
    @test p.used == 56
    @test LK.pool_alloc(p, 0, 8) === nothing            # nothing: nothing counted
    @test p.used == 56
    @test LK.pool_alloc(p, 8, 1) === nothing            # 8 bytes: exactly 8
    @test p.used == 64
    @test LK.pool_alloc(p, 9, 1) === nothing            # 9 bytes -> 16
    @test p.used == 80

    # pool_create allocates what was counted and starts from 0
    @test LK.pool_create(p) === true
    @test p.base isa Vector{UInt8} && length(p.base) == 80
    @test p.used == 0

    # the handing-out pass, the same layout as the counting pass saw: the offsets are the running sums
    @test LK.pool_alloc(p, 3, 8) == 0
    @test p.used == 24
    @test LK.pool_alloc(p, 5, 4) == 24
    @test LK.pool_alloc(p, 1, 1) == 48
    @test LK.pool_alloc(p, 0, 8) == 56
    @test LK.pool_alloc(p, 8, 1) == 56
    @test LK.pool_alloc(p, 9, 1) == 64
    @test p.used == 80 == length(p.base)

    # the layout written once and run twice: the offsets of the second run are all multiples of 8
    q = LK.bs_pool()
    sizes = [(7, 4), (3, 8), (100, 2), (1, 8), (13, 1)]
    for (n, es) in sizes
        LK.pool_alloc(q, n, es)
    end
    total = q.used
    LK.pool_create(q)
    @test length(q.base) == total
    offs = [LK.pool_alloc(q, n, es) for (n, es) in sizes]
    @test all(o -> o isa Int && o % 8 == 0, offs)
    @test offs == [0, 32, 56, 256, 264]                 # 28 -> 32, 24, 200, 8, 13 -> 16
    @test q.used == total == 280
end

@testset "pl-bisim.c free_graph: the arrays of the graph go, the node vector and the counts stay" begin
    g = LK.bs_graph()
    nodes = [LK.bs_node(1, LK.word(0)), LK.bs_node(4, LK.word(0))]
    g.node = nodes
    g.nodes = 2
    g.edges = 3
    g.leaves = 1
    g.classes = 2
    g.arity = 2
    g.vars = 1
    g.reached = 5
    g.named = 6
    g.qhead = 1
    g.qtail = 2
    pooled = (
        :arg, :pred, :pred_pos, :pred_at, :class, :order, :at, :class_start, :class_len,
        :head,
        :next, :touch, :scratch, :grp, :grp_next, :marked, :pos_head, :pos_next, :queue,
        :child
    )
    for f in pooled
        setfield!(g, f, [1, 2, 3])
    end
    g.queued = [true, false]
    g.canon = [1, 2]
    g.vnum = [1, 2]
    g.lnum = [1, 2]
    g.uses = [1, 1]
    g.leafp = [7]
    for f in (pooled..., :queued, :canon, :vnum, :lnum, :uses, :leafp)
        @test !isempty(getfield(g, f))
    end

    @test LK.free_graph(g) === nothing

    for f in (pooled..., :queued, :canon, :vnum, :lnum, :uses, :leafp)
        @test isempty(getfield(g, f))                   # the field's own name is in the message when it fails
    end
    @test g.queued isa Vector{Bool} && g.arg isa Vector{Int}
    @test g.node === nodes && length(g.node) == 2       # the caller's
    @test (g.nodes, g.edges, g.leaves, g.classes, g.arity, g.vars) == (2, 3, 1, 2, 2, 1)
    @test (g.reached, g.named, g.qhead, g.qtail) == (5, 6, 1, 2)

    # a graph with nothing in it is freed without complaint, twice
    h = LK.bs_graph()
    @test LK.free_graph(h) === nothing
    @test LK.free_graph(h) === nothing
end

@testset "pl-bisim.c free_automaton: the state array goes" begin
    aut = LK.bs_automaton()
    aut.states = 3
    aut.state = [0, 1, -2]
    aut.sinks = 1
    aut.error = LK.AUT_NO_STATE
    aut.at = 2
    aut.arg = 1
    @test LK.free_automaton(aut) === nothing
    @test isempty(aut.state) && aut.state isa Vector{Int}
    @test (aut.states, aut.sinks, aut.error, aut.at, aut.arg) ==
        (3, 1, LK.AUT_NO_STATE, 2, 1)
    @test LK.free_automaton(aut) === nothing
end
