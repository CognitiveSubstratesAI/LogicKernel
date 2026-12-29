# ORIGINAL: LK-ONLY — the free list of local data and the "in use" scans of the lock-free access block of THR-A17 (pl-thread.c at swipl-devel 18168e62). The members of the access block, the free list and the thread table are not read by any Prolog goal, and swipl cannot be asked what its `ld_free_list` holds, so every expected value is hand-written from the C code (each testset names its functions and lines).
# allow-new-artifact: THR-A17, the test of free_local_data, clean_ld_free_list, maybe_free_local_data, pl_kvs_in_use, pl_atom_table_in_use, pl_atom_bucket_in_use, pl_atom_buckets_in_use, predicates_in_use and pl_functor_table_in_use (pl-thread.c)
# test/core_lang/test_thr_a17_swipl.jl — what THR-A17 added, checked on the code (pin 18168e62):
#   * the five `access_*` members of `PL_thread_info` and `thread_state.ld_free_list`;
#   * `free_local_data`, `clean_ld_free_list!` (pl-thread.c:682-696), `maybe_free_local_data!` (698-715);
#   * `pl_kvs_in_use` (8448), `pl_atom_table_in_use` (8468), `pl_atom_bucket_in_use` (8486), `pl_atom_buckets_in_use` (8504),
#     `predicates_in_use` (8542), `pl_functor_table_in_use` (8586).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-incl.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a database with an engine whose `GD` is set (as test/core_lang/test_thr_a15_swipl.jl)
function _gd_ld()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    return gd, ld
end

_sym(name::Symbol) = LK.mk_sym(_P, name)

# a map of a hash table that is not any thread's
_kvs() = LK.htable_alloc_kvs(0)

# a thread's engine, with its `GD` set (a caller of `pl_functor_table_in_use`)
function _engine_of(gd, info)
    tld = info.thread_data
    tld.GD = gd
    return tld
end

# the length of the free list, and its entries
_fl(gd) = gd.thread.ld_free_list

@testset "THR-A17 r01: the access block and the free list start empty (pl-thread.h:105-154)" begin
    gd, ld = _gd_ld()
    @test isempty(_fl(gd))
    main = gd.thread.infos[1]
    i2 = LK.alloc_thread(gd)
    for info in (main, i2)
        @test info.access_kvs === nothing && (@atomic info.access_predicate) === nothing
        @test (@atomic info.access_atom_table) == UInt64(0) &&
            (@atomic info.access_atom_bucket) == UInt64(0)
        @test info.access_functor_table == UInt64(0)
    end
    # the members are set in place, a record at a time
    kvs = _kvs()
    i2.access_kvs = kvs
    @atomic i2.access_atom_table = UInt64(5)
    @atomic i2.access_atom_bucket = UInt64(6)
    i2.access_functor_table = UInt64(7)
    @test i2.access_kvs === kvs && (@atomic i2.access_atom_table) == UInt64(5)
    @test (@atomic i2.access_atom_bucket) == UInt64(6) &&
        i2.access_functor_table == UInt64(7)
    @test main.access_kvs === nothing && (@atomic main.access_atom_table) == UInt64(0)
    # `_access_word` is the identity of an object: the same object, the same word; two objects, two words
    t1 = @atomic gd.atoms.table
    @test LK._access_word(t1) == LK._access_word(t1) && LK._access_word(t1) != UInt64(0)
    t2 = LK.atom_table(0)
    @test LK._access_word(t1) != LK._access_word(t2)
end

@testset "THR-A17 r02: free_local_data and clean_ld_free_list! (pl-thread.c:666-696)" begin
    gd, ld = _gd_ld()
    @test LK.free_local_data(LK.PL_local_data{_P}(gd)) === nothing
    i2 = LK.alloc_thread(gd)
    i3 = LK.alloc_thread(gd)
    live2, live3 = i2.thread_data, i3.thread_data
    gone1 = LK.PL_local_data{_P}(gd)                     # owned by no record
    gone2 = LK.PL_local_data{_P}(gd)
    gone3 = LK.PL_local_data{_P}(gd)
    # an empty list stays empty
    @test LK.clean_ld_free_list!(gd) === nothing
    @test isempty(_fl(gd))
    # entries still owned are kept, in order; the others are removed (also two in a row, and the last)
    append!(_fl(gd), Any[gone1, live2, gone2, gone3, live3, gone1])
    @test LK.clean_ld_free_list!(gd) === nothing
    @test length(_fl(gd)) == 2
    @test _fl(gd)[1] === live2 && _fl(gd)[2] === live3
    # an entry whose record is freed since is removed by the next walk
    LK.free_thread_info(gd, i2)
    LK.clean_ld_free_list!(gd)
    @test length(_fl(gd)) == 1 && _fl(gd)[1] === live3
    # nothing owned: the list is emptied
    LK.free_thread_info(gd, i3)
    LK.clean_ld_free_list!(gd)
    @test isempty(_fl(gd))
end

@testset "THR-A17 r03: maybe_free_local_data! (pl-thread.c:698-715)" begin
    gd, ld = _gd_ld()
    lt = gd.mutexes[LK.L_THREAD + 1]
    i2 = LK.alloc_thread(gd)
    i3 = LK.alloc_thread(gd)
    live2, live3 = i2.thread_data, i3.thread_data
    # local data no thread accesses is freed at once: it does not go on the list, L_THREAD is not taken
    free1 = LK.PL_local_data{_P}(gd)
    n0 = lt.count
    @test LK.maybe_free_local_data!(gd, free1) === nothing
    @test isempty(_fl(gd)) && lt.count == n0
    # local data still in use goes on the list, under L_THREAD, which is released
    @test LK.maybe_free_local_data!(gd, live2) === nothing
    @test length(_fl(gd)) == 1 && _fl(gd)[1] === live2
    @test lt.count == n0 + 1 && lk_lock_free(gd, LK.L_THREAD)
    # the newest goes first
    LK.maybe_free_local_data!(gd, live3)
    @test length(_fl(gd)) == 2 && _fl(gd)[1] === live3 && _fl(gd)[2] === live2
    @test lt.count == n0 + 2 && lk_lock_free(gd, LK.L_THREAD)
    # putting data on the list first cleans it: the entry whose record is gone is dropped
    LK.free_thread_info(gd, i2)
    i4 = LK.alloc_thread(gd)
    live4 = i4.thread_data
    LK.maybe_free_local_data!(gd, live4)
    @test length(_fl(gd)) == 2
    @test _fl(gd)[1] === live4 && _fl(gd)[2] === live3
    @test !any(x -> x === live2, _fl(gd))
    # the main thread owns no local data: the caller's data is not owned either
    @test LK.maybe_free_local_data!(gd, ld) === nothing
    @test length(_fl(gd)) == 2
end

@testset "THR-A17 r04: pl_kvs_in_use (pl-thread.c:8448)" begin
    gd, ld = _gd_ld()
    kvs = _kvs()
    other = _kvs()
    @test !LK.pl_kvs_in_use(gd, kvs)
    i2 = LK.alloc_thread(gd)
    i3 = LK.alloc_thread(gd)
    i3.access_kvs = kvs
    @test LK.pl_kvs_in_use(gd, kvs)
    @test !LK.pl_kvs_in_use(gd, other)
    i2.access_kvs = other
    @test LK.pl_kvs_in_use(gd, other) && LK.pl_kvs_in_use(gd, kvs)
    # the main thread's record is scanned (thread 1), and the highest thread's too
    gd.thread.infos[1].access_kvs = _kvs()
    mk = gd.thread.infos[1].access_kvs
    @test LK.pl_kvs_in_use(gd, mk)
    # a freed record is passed over
    LK.free_thread_info(gd, i3)
    @test !LK.pl_kvs_in_use(gd, kvs)
    @test LK.pl_kvs_in_use(gd, other)
end

@testset "THR-A17 r05: pl_atom_table_in_use and pl_atom_bucket_in_use (pl-thread.c:8468-8501)" begin
    gd, ld = _gd_ld()
    tbl = @atomic gd.atoms.table
    other = LK.atom_table(0)
    @test !LK.pl_atom_table_in_use(gd, tbl) && !LK.pl_atom_table_in_use(gd, other)
    i2 = LK.alloc_thread(gd)
    i3 = LK.alloc_thread(gd)
    @atomic i3.access_atom_table = LK._access_word(tbl)
    @test LK.pl_atom_table_in_use(gd, tbl)
    @test !LK.pl_atom_table_in_use(gd, other)
    @atomic i2.access_atom_table = LK._access_word(other)
    @test LK.pl_atom_table_in_use(gd, other) && LK.pl_atom_table_in_use(gd, tbl)
    @atomic gd.thread.infos[1].access_atom_table = LK._access_word(tbl)
    LK.free_thread_info(gd, i3)
    @test LK.pl_atom_table_in_use(gd, tbl)               # the main thread's record
    @atomic gd.thread.infos[1].access_atom_table = UInt64(0)
    @test !LK.pl_atom_table_in_use(gd, tbl)
    # buckets
    @test !LK.pl_atom_bucket_in_use(gd, UInt64(11))
    @atomic i2.access_atom_bucket = UInt64(11)
    @test LK.pl_atom_bucket_in_use(gd, UInt64(11))
    @test !LK.pl_atom_bucket_in_use(gd, UInt64(12))
    i4 = LK.alloc_thread(gd)
    @atomic i4.access_atom_bucket = UInt64(12)
    @test LK.pl_atom_bucket_in_use(gd, UInt64(12)) &&
        LK.pl_atom_bucket_in_use(gd, UInt64(11))
    LK.free_thread_info(gd, i4)
    @test !LK.pl_atom_bucket_in_use(gd, UInt64(12))
    @atomic gd.thread.infos[1].access_atom_bucket = UInt64(13)
    @test LK.pl_atom_bucket_in_use(gd, UInt64(13))       # thread 1 is scanned
end

@testset "THR-A17 r06: pl_atom_buckets_in_use (pl-thread.c:8504-8540)" begin
    gd, ld = _gd_ld()
    @test LK.pl_atom_buckets_in_use(gd) == UInt64[]
    infos = [LK.alloc_thread(gd) for _ in 1:4]
    # in thread order; a record without a bucket (0) adds none
    @atomic infos[1].access_atom_bucket = UInt64(30)            # thread 2
    @atomic infos[3].access_atom_bucket = UInt64(10)            # thread 4
    @test LK.pl_atom_buckets_in_use(gd) == UInt64[30, 10]
    @atomic gd.thread.infos[1].access_atom_bucket = UInt64(20)  # thread 1
    @test LK.pl_atom_buckets_in_use(gd) == UInt64[20, 30, 10]
    @atomic infos[4].access_atom_bucket = UInt64(40)            # thread 5
    @test LK.pl_atom_buckets_in_use(gd) == UInt64[20, 30, 10, 40]
    # a freed record adds none
    LK.free_thread_info(gd, infos[1])
    @test LK.pl_atom_buckets_in_use(gd) == UInt64[20, 10, 40]
    # many buckets (upstream grows its array from 32 entries): none is lost
    gd2, _ = _gd_ld()
    many = [LK.alloc_thread(gd2) for _ in 1:40]
    for (k, info) in enumerate(many)
        @atomic info.access_atom_bucket = UInt64(100 + k)
    end
    r = LK.pl_atom_buckets_in_use(gd2)
    @test length(r) == 40 && r[1] == UInt64(101) && r[40] == UInt64(140)
    @test r == UInt64.(101:140)
end

@testset "THR-A17 r07: predicates_in_use (pl-thread.c:8542-8580)" begin
    gd, ld = _gd_ld()
    pa = LK.lookupProcedure(_sym(:pa), 0, LK.MODULE_user(gd)).definition
    pb = LK.lookupProcedure(_sym(:pb), 0, LK.MODULE_user(gd)).definition
    pc = LK.lookupProcedure(_sym(:pc), 0, LK.MODULE_user(gd)).definition
    r = LK.predicates_in_use(gd)
    @test r isa Vector && isempty(r)
    i2 = LK.alloc_thread(gd)
    i3 = LK.alloc_thread(gd)
    i4 = LK.alloc_thread(gd)
    @atomic i3.access_predicate = pb
    r = LK.predicates_in_use(gd)
    @test length(r) == 1 && r[1] === pb
    @atomic i2.access_predicate = pa
    @atomic gd.thread.infos[1].access_predicate = pc
    r = LK.predicates_in_use(gd)
    @test length(r) == 3                                 # thread order: 1, 2, 3
    @test r[1] === pc && r[2] === pa && r[3] === pb
    # the same predicate in two threads is listed twice (as the C array)
    @atomic i4.access_predicate = pa
    @test length(LK.predicates_in_use(gd)) == 4
    # a freed record adds none
    LK.free_thread_info(gd, i4)
    r = LK.predicates_in_use(gd)
    @test length(r) == 3 && r[3] === pb
    # while the data is being cleaned up the answer is NULL (`nothing`); at the other stages it is the array
    gd.halt_cleaning = LK.CLN_DATA
    @test LK.predicates_in_use(gd) === nothing
    gd.halt_cleaning = LK.CLN_IO
    @test length(LK.predicates_in_use(gd)) == 3
    gd.halt_cleaning = LK.CLN_ATEXIT
    @test length(LK.predicates_in_use(gd)) == 3
    gd.halt_cleaning = LK.CLN_NORMAL
    @test length(LK.predicates_in_use(gd)) == 3
end

@testset "THR-A17 r08: pl_functor_table_in_use (pl-thread.c:8586-8606)" begin
    gd, ld = _gd_ld()
    ft = gd.functors.table
    other = LK.functor_table(0, Union{Nothing, LK.functorDef}[])
    w = LK._access_word(ft)
    @test LK.PL_thread_self(ld) == 1
    @test !LK.pl_functor_table_in_use(ld, ft) && !LK.pl_functor_table_in_use(ld, other)
    i2 = LK.alloc_thread(gd)
    i3 = LK.alloc_thread(gd)
    i3.access_functor_table = w
    @test LK.pl_functor_table_in_use(ld, ft)
    @test !LK.pl_functor_table_in_use(ld, other)
    i2.access_functor_table = LK._access_word(other)
    @test LK.pl_functor_table_in_use(ld, other)
    # the caller's own record does not count: thread 1 reads the table, asking as thread 1
    i2.access_functor_table = UInt64(0)
    i3.access_functor_table = UInt64(0)
    gd.thread.infos[1].access_functor_table = w
    @test !LK.pl_functor_table_in_use(ld, ft)
    # asked by thread 3, thread 1's record counts and its own does not
    ld3 = _engine_of(gd, i3)
    @test LK.PL_thread_self(ld3) == 3
    @test LK.pl_functor_table_in_use(ld3, ft)
    gd.thread.infos[1].access_functor_table = UInt64(0)
    i3.access_functor_table = w
    @test !LK.pl_functor_table_in_use(ld3, ft)
    i2.access_functor_table = w
    @test LK.pl_functor_table_in_use(ld3, ft)
    # a freed record is passed over
    LK.free_thread_info(gd, i2)
    @test !LK.pl_functor_table_in_use(ld3, ft)
end
