# ORIGINAL: S13TAB4 — white-box rows for tables that several threads or two databases meet: the falsecount of an IDG node
# (pl-tabling.c:9076, :9086, :9185 at the pin 18168e629eab: ATOMIC_INC, ATOMIC_DEC), a copy of a database that holds tables with IDG
# nodes (no upstream function: src/gd_template.jl), the debug prints of an engine that is not thread 1 (pl-tabling.c:2497, :2524) and
# the registration of a trie by `idg_new` (pl-tabling.c:7960-7995). A program cannot see any of them, so the expected values are read
# from the C text.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the IDG nodes, the tries and the debug prints: src/pl-tabling.jl, src/pl-idgset.jl, src/pl-incl.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T4 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _T4N = LK.idg_node{_T4}

"A database and `n` engines on it."
function _t4_world(n::Int=1)
    gd = LK.PL_global_data{_T4}()
    lds = [LK.PL_local_data{_T4}(gd) for _ in 1:n]
    foreach(ld -> ld.GD = gd, lds)
    return gd, lds
end

"A fresh complete answer trie with its IDG node (`idg_new`, the node attached as `idg_init_variant` does)."
function _t4_node(ld; flags::UInt32=UInt32(0))
    tr = LK.trie_create(_T4)
    tr.registry = LK._query_gd(ld).tries                 # as get_answer_table does for an answer table
    tr.flags |= LK.TRIE_COMPLETE | flags
    n = LK.idg_new(ld, tr)::_T4N
    tr.IDG = n
    return tr, n
end

@testset "S13TAB4: threads that raise and lower the falsecount of one node lose no step (pl-tabling.c idg_changed_loop)" begin
    @test Base.isfieldatomic(_T4N, :falsecount)
    ntask, nstep = 4, 5_000
    gd, lds = _t4_world(ntask)
    _, p = _t4_node(lds[1])
    children = [_t4_node(lds[1])[2] for _ in 1:ntask]
    for c in children
        @test LK.idg_add_child(lds[1], p, c, 0, 0)
    end
    # every task changes its own child; `p` is the one parent of all. With one Julia thread the tasks run in turn: the count is the same
    function walk(flags)
        tasks = map(1:ntask) do i
            Threads.@spawn for _ in 1:nstep
                LK.idg_propagate_change(lds[i], children[i], flags)
            end
        end
        return foreach(fetch, tasks)
    end
    walk(LK.IDG_CHANGED_NODE)
    @test (@atomic p.falsecount) == ntask * nstep
    @test p.stats_invalidated == 1                       # one step only saw the count become 1
    walk(0)
    @test (@atomic p.falsecount) == 0
end

@testset "S13TAB4: `idg_new` registers a trie without making its symbol (pl-tabling.c idg_new)" begin
    gd, (ld,) = _t4_world()
    before = length(gd.tries)
    tr, n = _t4_node(ld)
    @test tr.symbol == 0 && tr.serial == before + 1 == length(gd.tries)
    @test n.atrie == tr.serial && gd.tries[n.atrie] === tr
    k = tr.serial
    n2 = LK.idg_new(ld, tr)::_T4N                        # registered already: the number stays
    @test n2.atrie == k == tr.serial && length(gd.tries) == before + 1
end

"The live entries of an edge set, in enumeration order."
function _t4_live(set)::Vector{_T4N}
    out = _T4N[]
    e = LK.idg_set_enum_init(set)
    while (p = LK.idg_set_next(e)) !== nothing
        push!(out, p)
    end
    return out
end

# Twelve parents: the block has 16 places, more than IDG_SET_LINEAR_MAX, so its index is used. The entries of the copy are other nodes.
@testset "S13TAB4: a copy of a database that holds tables with IDG nodes has a graph of its own" begin
    gd, (ld,) = _t4_world()
    dt, d = _t4_node(ld)
    dt.worklist = LK.WL_DYNAMIC
    pairs = [_t4_node(ld) for _ in 1:12]
    for (_, p) in pairs
        @test LK.idg_add_child(ld, p, d, 0, 0)
    end
    @test LK.idg_set_delete(ld, d.affected, pairs[3][2], nothing, nothing)              # a dead entry
    @test LK.idg_set_delete(ld, pairs[3][2].dependent, d, nothing, nothing)
    @test d.affected.block.index_bits != 0
    LK.acquire_trie(dt)
    @test LK.idg_changed(ld, dt, LK.IDG_CHANGED_NODE)

    LK.drop_boot_std_streams!(gd, ld)                    # a database with a live stream is not copied
    gd2 = LK.copy_global_data(gd)
    ld2 = LK.PL_local_data{_T4}(gd2)
    ld2.GD = gd2
    dt2 = gd2.tries[dt.serial]
    d2 = dt2.IDG::_T4N
    @test dt2 !== dt && d2 !== d && dt2.registry === gd2.tries && d2.atrie == dt.serial
    @test (@atomic dt2.references) == (@atomic dt.references) == 1
    @test (@atomic d2.falsecount) == 1 && d2.stats_invalidated == 1

    ps2 = [gd2.tries[tr.serial].IDG::_T4N for (tr, _) in pairs]
    keep = [1, 2, 4:12...]
    @test [(@atomic p.falsecount) for p in ps2] == [i == 3 ? 0 : 1 for i in 1:12]
    @test _t4_live(d2.affected) == ps2[keep]
    for i in keep
        @test LK.idg_set_contains(d2.affected, ps2[i])   # by the index
        @test !LK.idg_set_contains(d2.affected, pairs[i][2])
        @test LK.idg_set_contains(ps2[i].dependent, d2)
    end
    @test !LK.idg_set_contains(d2.affected, ps2[3])
    @test LK.idg_set_add(ld2, d2.affected, ps2[5], nothing, nothing) == 0               # there already
    @test LK.idg_set_add(ld2, d2.affected, ps2[3], nothing, nothing) == 1               # the dead entry is used again
    @test d2.affected.block.count == 12 && d2.affected.block.dead == 0
    @test LK.idg_set_delete(ld2, d2.affected, ps2[7], nothing, nothing)

    # a change in the copy leaves the source as it was
    LK.idg_propagate_change(ld2, d2, LK.IDG_CHANGED_NODE)
    @test (@atomic ps2[1].falsecount) == 2 && (@atomic pairs[1][2].falsecount) == 1
    @test _t4_live(d.affected) == [pairs[i][2] for i in keep]
    @test LK.idg_set_contains(d.affected, pairs[7][2])
end

@testset "S13TAB4: two threads that ask for the tabling properties of one predicate get the same (pl-tabling.c get_predicate_table_props)" begin
    gd, _ = _t4_world()
    def = LK.lookupProcedure(lk_sym(_T4, :s13tab4_p), 1, LK.MODULE_user(gd)).definition
    @test def.tabling === nothing
    was = gd.thread_enabled
    gd.thread_enabled = true
    first = LK.table_props()
    LK.PL_LOCK(gd, LK.L_PREDICATE)
    t = try
        t = @async LK.get_predicate_table_props!(gd, def)
        for _ in 1:10
            yield()
        end
        @test !istaskdone(t)                             # it saw no properties and waits to store its own
        def.tabling = first                              # the thread that came first
        t
    finally
        LK.PL_UNLOCK(gd, LK.L_PREDICATE)
    end
    @test fetch(t) === first && def.tabling === first
    gd.thread_enabled = was
    @test LK.get_predicate_table_props!(gd, def) === first
end
