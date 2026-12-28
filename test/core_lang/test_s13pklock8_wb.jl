# ORIGINAL: LK-ONLY — what a thread that looks on may see while another changes a shared structure (S13PKLOCK8: pl-index.c, pl-proc.c,
# pl-wam.c), swipl-devel af9e2e7e. No swipl-devel test counterpart: one thread cannot watch the order of two writes of another,
# so each row ends the writer between them (by an error) and looks at what is there. The values are hand-written from the C lines named.
# allow-new-artifact: S13PKLOCK8, the white-box rows asked for by the step's brief
# test/core_lang/test_s13pklock8_wb.jl
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-index.jl, src/pl-proc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))
include(joinpath(@__DIR__, "index_gap1_common.jl"))

# C: pl-index.c:2079-2080 deleteIndexesDefinition: `clist->clause_indexes = NULL`, then the loop that releases each index. The list index
# here cannot be released (a cell with argument information whose key is no functor: the assert of freeClauseListRef, pl-index.c:1210).
@testset "destroyDefinition!: the predicate has lost its indexes before the first one is released" begin
    db, def, cs = _ig_db()
    li = _ig_listidx(cs)
    for c in _ig_cells(li)
        @atomic c.clauses.args = [LK.arg_info()]
    end
    _ig_install!(def, li)
    @test def.impl_clauses.clause_indexes !== nothing
    @test !LK.isFunctor(_ig_cells(li)[1].key)
    @test_throws AssertionError LK.destroyDefinition!(db.gd, def, db.ld)
    @test li.entries !== nothing                        # the release did not end
    @test def.impl_clauses.clause_indexes === nothing
end

# C: pl-proc.c:3381-3383 considerClauseGC: no collection is asked for while the count of clauses in dirty predicates is (size_t)-1.
@testset "considerClauseGC!: a count of -1 dirty clauses asks for no collection" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    gd.clauses_cgc_space_factor = 0                     # the second test only
    ld.clauses_cgc_inferences = 0
    ld.clauses_erased_skipped = 10^12
    ld.statistics.inferences = 1000
    gd.clauses_dirty = -1
    @test !LK.considerClauseGC!(gd, ld)
    @test ld.clauses_cgc_inferences == 1500             # it was past the mark
    ld.statistics.inferences = 2000
    gd.clauses_dirty = 0
    @test LK.considerClauseGC!(gd, ld)
end

# Mutexes that are not L_* ones are given back when an error ends their region. The C cannot raise there.
@testset "the mutex of the thread handles and that of the queue table are free after an error" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    gd.thread_enabled = true
    LK.TLD_set_LD(ld)
    ts = gd.thread
    info = LK.alloc_thread(gd)
    symbol = info.symbol
    info.symbol = typemax(UInt64)                       # no such atom
    @test_throws Exception LK.create_thread_handle_(gd, info, false)
    @test !islocked(ts.handle_mutex)
    engine = info.is_engine
    info.is_engine = true
    prop = LK.PL_new_term_ref(ld)
    @test_throws Exception LK.thread_thread_property(ld, info, prop)
    @test !islocked(ts.handle_mutex)
    info.is_engine = engine
    info.symbol = symbol

    ctx = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, _rs("p8_q"))
    @test LK.pl_message_queue_create1_va(ld, t, 1, ctx) == LK.FTRUE     # makes the table
    LK.addHTable(ts.queue_table, LK.sym_key(_rs("p8_gone")), UInt64(10^6))   # a name for a queue that has no record
    @test_throws BoundsError LK.markAtomsMessageQueues(gd, Returns(nothing))
    @test !islocked(ts.queueTable_mutex)
end

# C: pl-index.c:1005 reads the key of a bucket through a `volatile` pointer: another thread may reset it to 0 between two reads.
@testset "the key of a bucket is read by one atomic load" begin
    @test Base.isfieldatomic(LK.ClauseBucket{_R}, :key)
end
