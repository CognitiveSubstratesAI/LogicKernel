# ORIGINAL: INDEXGAP2 white-box rows — the pl-index.c functions INDEXGAP1 wrote in src/pl-index.jl (`freeClauseListRef!`,
# `vfree_clause_list_ref`, `lingerClauseListRef`, `unallocClauseIndexTableEntries!`, `unallocClauseIndexTable!`, `unalloc_index_array`,
# `unalloc_ci`, `deleteIndexes!(::Nothing, ..)`, `deleteIndexesDefinition!`, `checkClauseIndexSizes`, `checkClauseIndexes`, and
# `sizeofClauseIndexes` for the arrays without a live index). All are static or debug-only in upstream: swipl cannot be asked for them, so
# the expected values are HAND-WRITTEN from pl-index.c at the pin 18168e629eab (the `# C:` comments name the lines of that file).
# `listIndexGenerations` and the live part of `sizeofClauseIndexes` call functions that are NOT on this base (`keyName`, `generationName`,
# `sizeofClauseIndex`): their rows are in test/core_lang/test_index_gap1_deps.jl, which FAILS LOUDLY until those land (nothing is skipped).
# The indexes are built by hand (a `ClauseIndex` with `realize_clause_index!`, cells linked into its buckets) over the clauses of a dynamic
# predicate `ig/1`, so each row's state is exactly what its comment says.
# # UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# test/core_lang/test_index_gap1.jl — on the reference term type:
#   * freeClauseListRef!/vfree_clause_list_ref: sub-indexes and `args` of a list cell dropped, clause chain kept; the functor-key assertion;
#   * lingerClauseListRef without a database, unalloc_index_array: nothing changes (the rows pin that);
#   * unallocClauseIndexTableEntries!/unallocClauseIndexTable!/unalloc_ci: list cells released first, then the buckets dropped; a plain or an
#     unrealised index; deleteIndexes!(nothing, ..) and deleteIndexesDefinition! (dead slots skipped, array dropped);
#   * checkClauseIndexSizes (message text, dead slot skipped) and checkClauseIndexes (consistent plain/list indexes pass, every counter's
#     damage asserts, dead/incomplete/unrealised indexes are skipped); sizeofClauseIndexes of arrays with dead slots only.
# Mutation-tested by tools/mutants/INDEXGAP1.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

include(joinpath(@__DIR__, "index_gap1_common.jl"))

@testset "the fixtures are what the rows below assume (non-vacuity)" begin
    db, def, cs = _ig_db()
    @test length(cs) == 3 && cs[1] !== cs[2]
    pl = _ig_plain(cs)
    @test length(_ig_cells(pl)) == 3 && pl.size == 3 && length(pl.entries) == 2
    li = _ig_listidx(cs)
    @test length(_ig_cells(li)) == 2 && li.size == 2
    @test _ig_cells(li)[1].clauses.number_of_clauses == 2 &&
        _ig_cells(li)[1].clauses.erased_clauses == 0
    @test LK.isFunctor(_IG_FUNCTOR_KEY) && !LK.isFunctor(_IG_K[1])
end

# C: pl-index.c:910-928 freeClauseListRef — `deleteIndexes(NULL, cl, true)` (:913) drops the sub-indexes, `lingerClauseRef` is each clause
# reference's own (the chain is kept here: the garbage collector reclaims it), `cl->args` is freed when set (:921-925) after
# `assert(isFunctor(cref->d.key))` (:923).
@testset "freeClauseListRef!: sub-indexes and meta information dropped, the clause chain kept" begin
    db, def, cs = _ig_db()
    cell = _ig_list_cell(_IG_FUNCTOR_KEY, cs[1:2])
    cl = cell.clauses
    @atomic cl.args = [LK.arg_info()]
    cl.clause_indexes = Union{Nothing, LK.ClauseIndex{_R}}[_ig_new(false)]
    @test cl.clause_indexes !== nothing && cl.args !== nothing         # non-vacuity: both are there before
    @test LK.freeClauseListRef!(cell) === nothing
    @test cl.clause_indexes === nothing                                # :913
    @test cl.args === nothing                                          # :921-925
    @test cell.clauses === cl && cl.first_clause !== nothing &&
        cl.first_clause.clause === cs[1]
    @test cl.first_clause.next.clause === cs[2] && cl.number_of_clauses == 2
end

@testset "freeClauseListRef!: `args` of a cell whose key is no functor trips the assertion (:923); without `args` any key goes" begin
    db, def, cs = _ig_db()
    bad = _ig_list_cell(_IG_K[1], cs[1:2])                             # a tagged-integer key
    @atomic bad.clauses.args = [LK.arg_info()]
    @test_throws AssertionError LK.freeClauseListRef!(bad)
    ok = _ig_list_cell(_IG_K[1], cs[1:2])
    ok.clauses.clause_indexes = Union{Nothing, LK.ClauseIndex{_R}}[_ig_new(false)]
    @test LK.freeClauseListRef!(ok) === nothing                        # `if ( cl->args )` is false: no assertion
    @test ok.clauses.clause_indexes === nothing &&
        (@atomic :acquire ok.clauses.args) === nothing
end

# C: pl-index.c:930-934 vfree_clause_list_ref — the `linger_always` callback: `freeClauseListRef(cref)`.
@testset "vfree_clause_list_ref does freeClauseListRef!'s work" begin
    db, def, cs = _ig_db()
    cell = _ig_list_cell(_IG_FUNCTOR_KEY, cs[1:2])
    @atomic cell.clauses.args = [LK.arg_info()]
    cell.clauses.clause_indexes = Union{Nothing, LK.ClauseIndex{_R}}[_ig_new(false)]
    @test LK.vfree_clause_list_ref(cell) === nothing
    @test cell.clauses.clause_indexes === nothing &&
        (@atomic :acquire cell.clauses.args) === nothing
    @test cell.clauses.first_clause.clause === cs[1]
end

# C: pl-index.c:936-940 lingerClauseListRef — `linger_always(&def->lingering, vfree_clause_list_ref, cref)`. Without a database
# (`gd` is nothing) nothing lingers and nothing is freed now: a cell an enumeration stands on stays whole (tools/mutants/STRUCTD.py has the rows).
@testset "lingerClauseListRef frees nothing: the cell stays whole for whoever stands on it" begin
    db, def, cs = _ig_db()
    cell = _ig_list_cell(_IG_FUNCTOR_KEY, cs[1:2])
    @atomic cell.clauses.args = [LK.arg_info()]
    cell.clauses.clause_indexes = Union{Nothing, LK.ClauseIndex{_R}}[_ig_new(false)]
    @test LK.lingerClauseListRef(nothing, def, cell) === nothing
    @test cell.clauses.clause_indexes !== nothing &&
        (@atomic :acquire cell.clauses.args) !== nothing
    @test cell.clauses.first_clause.clause === cs[1] &&
        cell.clauses.first_clause.next.clause === cs[2]
end

# C: pl-index.c:942-961 unallocClauseIndexTableEntries — for every bucket's chain: `freeClauseListRef(cr)` when `ci->is_list`, else
# `lingerClauseRef(cr)` (:952-955); the bucket array is freed last (:960).
@testset "unallocClauseIndexTableEntries!: a list index releases every list cell, then drops the buckets" begin
    db, def, cs = _ig_db()
    ci = _ig_listidx(cs)
    _ig_decorate!(ci)
    cells = _ig_cells(ci)
    @test length(cells) == 2 && all(
        c ->
            c.clauses.clause_indexes !== nothing &&
            (@atomic :acquire c.clauses.args) !== nothing, cells
    )
    # the keys are tagged integers, not functors: `args` would trip the assertion, so give the cells functor keys first
    for c in cells
        c.key = _IG_FUNCTOR_KEY
    end
    @test LK.unallocClauseIndexTableEntries!(ci) === nothing
    @test ci.entries === nothing                                       # :960
    @test all(
        c ->
            c.clauses.clause_indexes === nothing &&
            (@atomic :acquire c.clauses.args) === nothing, cells
    )    # :953
    @test all(c -> c.clauses.first_clause !== nothing, cells)          # the clauses' chain is the garbage collector's
end

@testset "unallocClauseIndexTableEntries!: a plain index has no list cells to release; only the buckets go" begin
    db, def, cs = _ig_db()
    ci = _ig_plain(cs)
    cells = _ig_cells(ci)
    @test length(cells) == 3
    @test LK.unallocClauseIndexTableEntries!(ci) === nothing
    @test ci.entries === nothing
    @test all(c -> c.clause !== nothing, cells)                        # :955 `lingerClauseRef`: the reference is left to the collector
    @test cs[1].predicate === def                                      # the clause itself is untouched
end

# C: pl-index.c:963-970 unallocClauseIndexTable — `if (ci->entries)` the entries are released and `statistics.indexes.destroyed` counted
# (when the caller hands the database); the `freeHeap(ci)` is the collector's.
@testset "unallocClauseIndexTable!: releases a realised index, an unrealised one is left as it is" begin
    db, def, cs = _ig_db()
    ci = _ig_listidx(cs)
    for c in _ig_cells(ci)
        c.key = _IG_FUNCTOR_KEY
    end
    _ig_decorate!(ci)
    cells = _ig_cells(ci)
    @test LK.unallocClauseIndexTable!(ci) === nothing
    @test ci.entries === nothing
    @test all(c -> c.clauses.clause_indexes === nothing, cells)
    un = _ig_new(false; realise=false)                                 # a hash index not realised: `entries` is NULL
    @test un.entries === nothing
    @test LK.unallocClauseIndexTable!(un) === nothing
    @test un.entries === nothing && un.buckets == 2 && un.size == 0    # nothing else touched
end

# C: pl-index.c:967 `ATOMIC_INC(&GD->statistics.indexes.destroyed)`, once for each realised table: the index's own and, through
# freeClauseListRef (:913), those of the lists in it; :2169 a replaced index lingers and is counted when it is freed
@testset "indexes_destroyed counts an index and the indexes of the lists in it" begin
    db, def, cs = _ig_db()
    gd = db.gd
    destroyed() = @atomic gd.statistics_indexes_destroyed
    ci = _ig_listidx(cs)
    for c in _ig_cells(ci)
        c.clauses.clause_indexes = Union{Nothing, LK.ClauseIndex{_R}}[
            _ig_new(false), nothing, _ig_new(false; realise=false)
        ]
    end
    @atomic def.lingering = nothing
    n0 = destroyed()
    LK.linger_always!(gd, def, LK.LINGER_UNALLOC_CI, ci)
    @test destroyed() == n0 && def.lingering.object === ci              # a list index is held until it is freed
    LK.free_lingering!(def, LK.GEN_MAX, gd, db.ld)
    @test destroyed() == n0 + 3 && def.lingering === nothing           # its own, one in each of the two lists
    @test ci.entries === nothing
    cell = _ig_list_cell(_IG_FUNCTOR_KEY, cs[1:2])
    cell.clauses.clause_indexes = Union{Nothing, LK.ClauseIndex{_R}}[_ig_new(false)]
    LK.linger_always!(gd, def, LK.LINGER_VFREE_CLAUSE_LIST_REF, cell)
    @test def.lingering.object === cell
    LK.free_lingering!(def, LK.GEN_MAX, gd, db.ld)
    @test destroyed() == n0 + 4 && cell.clauses.clause_indexes === nothing
    LK.linger_always!(gd, def, LK.LINGER_UNALLOC_CI, _ig_plain(cs))    # a hash index of the predicate: its number of tables
    @test def.lingering.object === UInt(1)
    LK.free_lingering!(def, LK.GEN_MAX, gd, db.ld)
    @test destroyed() == n0 + 5
    li = _ig_listidx(cs)
    @test LK.unallocClauseIndexTable!(li, gd) === nothing              # released at once
    @test destroyed() == n0 + 6
    un = _ig_new(false; realise=false)
    @test LK.unallocClauseIndexTable!(un, gd) === nothing
    @test destroyed() == n0 + 6                                        # `if ( ci->entries )`
end

# C: pl-index.c:2122-2126 unalloc_index_array (`freeHeap(p, 0)`, the `linger_always` callback of setIndexes): the array is the collector's
# here (declared equivalent): the row pins that the array and its indexes are not touched.
@testset "unalloc_index_array touches nothing" begin
    db, def, cs = _ig_db()
    ci = _ig_plain(cs)
    arr = Union{Nothing, LK.ClauseIndex{_R}}[ci, nothing]
    @test LK.unalloc_index_array(arr) === nothing
    @test length(arr) == 2 && arr[1] === ci && arr[2] === nothing
    @test ci.entries !== nothing && length(_ig_cells(ci)) == 3
end

# C: pl-index.c:2140-2147 unalloc_ci — the `linger_always` callback of replaceIndex: `unallocClauseIndexTable(p)` (after a debug message).
@testset "unalloc_ci releases the index it is handed" begin
    db, def, cs = _ig_db()
    ci = _ig_listidx(cs)
    for c in _ig_cells(ci)
        c.key = _IG_FUNCTOR_KEY
    end
    _ig_decorate!(ci)
    cells = _ig_cells(ci)
    @test LK.unalloc_ci(ci) === nothing
    @test ci.entries === nothing
    @test all(
        c ->
            c.clauses.clause_indexes === nothing &&
            (@atomic :acquire c.clauses.args) === nothing, cells
    )
    pl = _ig_plain(cs)
    @test LK.unalloc_ci(pl) === nothing && pl.entries === nothing
end

# C: pl-index.c:1727-1766 deleteIndexes(def, clist, isnew), called with def == NULL by freeClauseListRef (:913): `isnew` is true there,
# and the whole array goes (`clist->clause_indexes = NULL`). A NULL `def` with `isnew` false asserts here.
@testset "deleteIndexes!(nothing, cl, true) drops the index array of a list" begin
    db, def, cs = _ig_db()
    cl = LK.ClauseList{_R}()
    cl.clause_indexes = Union{Nothing, LK.ClauseIndex{_R}}[_ig_new(false), nothing]
    @test LK.deleteIndexes!(nothing, cl, true) === nothing
    @test cl.clause_indexes === nothing
    @test LK.deleteIndexes!(nothing, cl, true) === nothing             # no array: nothing to do
    @test cl.clause_indexes === nothing
    cl.clause_indexes = Union{Nothing, LK.ClauseIndex{_R}}[_ig_new(false)]
    @test_throws AssertionError LK.deleteIndexes!(nothing, cl, false)
    @test cl.clause_indexes !== nothing                                # the refused call changed nothing
end

# C: pl-index.c:1768-1795 deleteIndexesDefinition — `clause_indexes = NULL`, then every index that is not DEAD is released (`ISDEADCI` slots
# `continue`, :1786); the array is freed. (The `assert(GD->halt.cleaning != CLN_NORMAL || ...)` at :1773 is debug only and not written.)
@testset "deleteIndexesDefinition!: the array is dropped, every live index released, a dead slot skipped" begin
    db, def, cs = _ig_db()
    li = _ig_listidx(cs)
    for c in _ig_cells(li)
        c.key = _IG_FUNCTOR_KEY
    end
    _ig_decorate!(li)
    pl = _ig_plain(cs)
    cells = _ig_cells(li)
    _ig_install!(def, li, nothing, pl)
    @test def.impl_clauses.clause_indexes !== nothing &&
        length(def.impl_clauses.clause_indexes) == 3
    @test LK.deleteIndexesDefinition!(def) === nothing
    @test def.impl_clauses.clause_indexes === nothing                  # :1779
    @test li.entries === nothing && pl.entries === nothing             # :1788 unallocClauseIndexTable of both
    @test all(c -> c.clauses.clause_indexes === nothing, cells)        # the list cells of the list index released too
    @test LK.deleteIndexesDefinition!(def) === nothing                 # a definition without an array: `if ((cip0=...))` is false
    @test def.impl_clauses.clause_indexes === nothing
end

# C: pl-index.c:2257-2279 checkClauseIndexSizes — every live index with `ci->size != nindexable` prints
# "%s has inconsistent clause index->size" (`predicateName(def)`) and makes the result false; a dead slot is skipped (:2268).
@testset "checkClauseIndexSizes: true when every live index has the size, else the message per index" begin
    db, def, cs = _ig_db()
    ld = db.ld
    @test LK.checkClauseIndexSizes(ld, def, 3) === true                # no index array at all: rc stays true (:2262)
    pl = _ig_plain(cs)
    _ig_install!(def, pl)
    n0 = length(ld.messages)
    @test LK.checkClauseIndexSizes(ld, def, 3) === true                # size 3 == 3
    @test length(ld.messages) == n0                                    # nothing written
    @test LK.checkClauseIndexSizes(ld, def, 2) === false               # size 3 != 2
    @test _ig_texts(ld, n0) == ["ig/1 has inconsistent clause index->size"]
    @test ld.messages[end][1] === :error
    # two live indexes and a dead slot between them: one message per wrong live index, the dead slot is skipped
    li = _ig_listidx(cs)                                               # size 2
    _ig_install!(def, pl, nothing, li)
    n1 = length(ld.messages)
    @test LK.checkClauseIndexSizes(ld, def, 3) === false               # `li` is wrong
    @test _ig_texts(ld, n1) == ["ig/1 has inconsistent clause index->size"]
    n2 = length(ld.messages)
    @test LK.checkClauseIndexSizes(ld, def, 7) === false               # both are wrong
    @test _ig_texts(ld, n2) == fill("ig/1 has inconsistent clause index->size", 2)
    n3 = length(ld.messages)
    @test LK.checkClauseIndexSizes(ld, def, 2) === false               # `pl` is wrong now
    @test length(_ig_texts(ld, n3)) == 1
end

# C: pl-index.c:2281-2349 checkClauseIndexes — for each complete live index: `ci_size` counts the cells with a non-zero key (:2306), a
# dirty bucket is one with an erased clause (a plain cell) or an erased clause in a list (:2310-2327); asserts `erased == cl->erased_clauses`
# (:2320), `count == cl->number_of_clauses` (:2321), `cb->dirty == dirty` (:2335), `ci->dirty == ci_dirty` (:2341), `ci->size == ci_size` (:2342).
# Dead (:2299) and incomplete (:2301) indexes are skipped. DIVERGES: an unrealised index (`entries === nothing`) is skipped too.
@testset "checkClauseIndexes: consistent indexes pass (plain and list, with and without an erased clause)" begin
    db, def, cs = _ig_db()
    ld = db.ld
    @test LK.checkClauseIndexes(ld, def) === nothing                   # no array
    pl = _ig_plain(cs)
    li = _ig_listidx(cs)
    _ig_install!(def, pl, nothing, li)
    @test LK.checkClauseIndexes(ld, def) === nothing
    # c2 erased: in the plain index its bucket (1) is dirty, one dirty bucket; in the list index the list of key 7 counts 1 erased, 1 live
    db2, def2, cs2 = _ig_db()
    _ig_erase!(cs2[2])
    pl2 = _ig_plain(cs2)
    pl2.entries[1].dirty = 1
    pl2.dirty = 1
    li2 = _ig_listidx(cs2)
    li2.entries[1].dirty = 1
    li2.dirty = 1
    @test _ig_cells(li2)[1].clauses.erased_clauses == 1 &&
        _ig_cells(li2)[1].clauses.number_of_clauses == 1
    _ig_install!(def2, pl2, li2)
    @test LK.checkClauseIndexes(db2.ld, def2) === nothing
end

@testset "checkClauseIndexes: each counter that disagrees with the buckets asserts" begin
    # a plain index: the bucket's dirty count, the index's dirty count, the index's size
    for (what, damage!) in (
        ("bucket dirty", ci -> (ci.entries[2].dirty = 1)),
        ("index dirty", ci -> (ci.dirty = 1)),
        ("index size too large", ci -> (ci.size += 1)),
        ("index size too small", ci -> (ci.size -= 1))
    )
        db, def, cs = _ig_db()
        ci = _ig_plain(cs)
        damage!(ci)
        _ig_install!(def, ci)
        @testset "plain: $what" begin
            @test_throws AssertionError LK.checkClauseIndexes(db.ld, def)
        end
    end
    # an erased clause the bucket does not know of: `dirty` is 1, `cb->dirty` is 0
    db, def, cs = _ig_db()
    ci = _ig_plain(cs)
    _ig_erase!(cs[1])
    _ig_install!(def, ci)
    @test_throws AssertionError LK.checkClauseIndexes(db.ld, def)
    # a list index: erased_clauses, number_of_clauses, a key-0 cell the size counts, the dirty counts
    for (what, damage!) in (
        ("erased_clauses", ci -> (_ig_cells(ci)[1].clauses.erased_clauses += 1)),
        ("number_of_clauses", ci -> (_ig_cells(ci)[1].clauses.number_of_clauses += 1)),
        ("key 0 cell is not counted in size", ci -> (_ig_cells(ci)[1].key = UInt64(0))),
        ("bucket dirty", ci -> (ci.entries[1].dirty = 1)),
        ("index dirty", ci -> (ci.dirty = 1)),
        ("index size", ci -> (ci.size += 1))
    )
        db, def, cs = _ig_db()
        ci = _ig_listidx(cs)
        damage!(ci)
        _ig_install!(def, ci)
        @testset "list: $what" begin
            @test_throws AssertionError LK.checkClauseIndexes(db.ld, def)
        end
    end
    # a list holding an erased clause nobody counted
    db, def, cs = _ig_db()
    ci = _ig_listidx(cs)
    _ig_erase!(cs[1])
    _ig_install!(def, ci)
    @test_throws AssertionError LK.checkClauseIndexes(db.ld, def)
end

@testset "checkClauseIndexes: a dead slot, an incomplete and an unrealised index are skipped even when inconsistent" begin
    db, def, cs = _ig_db()
    bad = _ig_plain(cs)
    bad.size += 5
    inc = _ig_plain(cs)
    inc.size += 5
    inc.incomplete = true                                              # building asynchronously: the statistics may be wrong
    unr = _ig_new(false; realise=false)
    unr.size = 9                                                       # no buckets to count: nothing to compare
    _ig_install!(def, nothing, inc, unr)
    @test LK.checkClauseIndexes(db.ld, def) === nothing
    _ig_install!(def, nothing, bad)                                    # the same damage in a complete index is found
    @test_throws AssertionError LK.checkClauseIndexes(db.ld, def)
end

# C: pl-index.c:3820-3842 sizeofClauseIndexes — `size += sizeof(*cip)` for the terminating NULL (:3830) when there is an array, then for each
# slot `sizeof(ci)` (:3835) and, unless dead (:3836), `sizeofClauseIndex(ci)`. On a 64-bit build a pointer is 8 bytes. The rows with a LIVE
# index need `sizeofClauseIndex` (not on this base): test/core_lang/test_index_gap1_deps.jl. Here: no array, an empty array, dead slots only.
@testset "sizeofClauseIndexes: no array 0, the terminating NULL 8, every dead slot 8 more" begin
    db, def, cs = _ig_db()
    @test def.impl_clauses.clause_indexes === nothing
    @test LK.sizeofClauseIndexes(def) == 0
    _ig_install!(def)
    @test def.impl_clauses.clause_indexes !== nothing &&
        isempty(def.impl_clauses.clause_indexes)
    @test LK.sizeofClauseIndexes(def) == 8
    _ig_install!(def, nothing)
    @test LK.sizeofClauseIndexes(def) == 16
    _ig_install!(def, nothing, nothing, nothing)
    @test LK.sizeofClauseIndexes(def) == 8 + 3 * 8
    @test LK.SIZEOF_CLAUSE_INDEX_POINTER == 8
end
