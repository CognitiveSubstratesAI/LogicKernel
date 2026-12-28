# ORIGINAL: LK-ONLY — the order of the core's locks and the locked lines of pl-index.c, pl-proc.c, pl-modul.c and pl-thread.c (S13PKLOCK4),
# swipl-devel af9e2e7e. No swipl-devel test counterpart: no Prolog goal shows which lock a thread holds, so the expected values are
# hand-written from the C.
# allow-new-artifact: S13PKLOCK4, the white-box rows asked for by the step's brief
# test/core_lang/test_s13pklock4_wb.jl
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-index.jl, src/pl-tabling.jl, src/pl-proc.jl, src/pl-zip.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "held_lock.jl"))
const _P4 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"The lock of the L_* mutex `id` of `gd`."
_p4_mutex(gd, id) = gd.mutexes[id + 1].mutex

@testset "the argument information of a clause list is made once" begin
    clist = LK.ClauseList{_P4}()
    @test (@atomic :acquire clist.args) === nothing
    args = LK.ensure_arg_info!(clist, 3)
    @test length(args) == 3
    @test !any(a -> a.assessed, args)
    @test (@atomic :acquire clist.args) === args
    @test LK.ensure_arg_info!(clist, 3) === args
    differ = 0
    for _ in 1:2_000                                # two threads that find none get one array (COMPARE_AND_SWAP_PTR)
        cl = LK.ClauseList{_P4}()
        t = Threads.@spawn LK.ensure_arg_info!(cl, 2)
        mine = LK.ensure_arg_info!(cl, 2)
        (fetch(t) === mine && cl.args === mine) || (differ += 1)
    end
    @test differ == 0
end

@testset "the flag shared_table_space does not wait for the shared-table mutex" begin
    gd = LK.PL_global_data{_P4}()
    ld = LK.PL_local_data{_P4}(gd)
    function set_space(n)
        key, value = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, key, lk_sym(_P4, :shared_table_space))
        LK.PL_put_int64_api(ld, value, n)
        return LK.set_prolog_flag(gd, ld, key, value, LK.FF_FORCE)
    end
    # set_prolog_flag/2 holds L_PLFLAG; whoever holds the mutex may run a hook that sets a flag
    @test while_held(() -> set_space(1_000_000), gd.tabling_cvar.lock) == (false, true)
    pool = @atomic :acquire gd.tabling_node_pool
    @test pool !== nothing && pool.limit == 1_000_000 && pool.lock !== nothing
    @test while_held(() -> set_space(2_000_000), gd.tabling_cvar.lock) == (false, true)
    @test (@atomic :acquire gd.tabling_node_pool) === pool && pool.limit == 2_000_000
    @test LK.shared_variant_table_create(gd, ld) !== nothing
    @test (@atomic :acquire gd.tabling_node_pool) === pool             # the table is made with the pool that is there
end

@testset "a generation is added to a dirty predicate under L_CGCGEN" begin
    gd = LK.PL_global_data{_P4}()
    gd.thread_enabled = true                        # PL_LOCK takes a mutex only then
    def = LK.lookupProcedure(lk_sym(_P4, :p4_dirty), 1, LK.MODULE_user(gd)).definition
    ddi = LK.ddi_new(def)
    waited, _ = while_held(
        () -> LK.ddi_add_access_gen!(gd, ddi, UInt64(7)), _p4_mutex(gd, LK.L_CGCGEN)
    )
    @test !waited                                   # no collector marks: the record is left alone
    @test ddi.count == 0
    LK.ddi_reset!(ddi)
    waited, _ = while_held(
        () -> LK.ddi_add_access_gen!(gd, ddi, UInt64(7)), _p4_mutex(gd, LK.L_CGCGEN)
    )
    @test waited
    @test LK.ddi_contains_gen(ddi, UInt64(7))
    # the entries: a thread that enters the predicate, and the walk of a thread's frames
    gd.procedures_dirty[def] = ddi
    waited, _ = while_held(
        () -> LK.cgcActivatePredicate!(gd, def, UInt64(9)), _p4_mutex(gd, LK.L_CGCGEN)
    )
    @test waited
    @test LK.ddi_contains_gen(ddi, UInt64(7)) && LK.ddi_contains_gen(ddi, UInt64(9))
    @test ddi.count == 2
end

@testset "a zipper another thread owns is waited for" begin
    gd = LK.PL_global_data{_P4}()
    ld = LK.PL_local_data{_P4}(gd)
    me = LK.PL_thread_self(ld)
    for take in (LK.zown, LK.zlock)
        z = LK.zipper()
        LK.sys_mutex_lock(z.lock)                   # as thread me + 1 does in zown()
        z.owner = me + 1
        t = Threads.@spawn take(ld, z)
        @test timedwait(() -> istaskdone(t), 0.5; pollint=0.01) === :timed_out
        @test z.owner == me + 1
        LK.zdisown(z, me + 1)                       # thread me + 1 gives it up
        @test timedwait(() -> istaskdone(t), 60.0; pollint=0.01) === :ok
        istaskdone(t) || continue                   # the lock was not given up: nothing below would return
        @test z.owner == me
        @test z.lock.locked
        take(ld, z)                                 # the owner does not wait for itself
        if take === LK.zlock
            @test z.lock_count == 2
            LK.zdisown(z, me)                       # locked: it stays with its owner
            @test z.owner == me && z.lock.locked
            @test LK.zunlock(ld, z)
            @test z.lock.locked
            @test LK.zunlock(ld, z)
        else
            @test_throws AssertionError LK.zdisown(z, me + 1)   # pl-zip.c:117: another thread does not give it up
            @test z.owner == me && z.lock.locked
            LK.zdisown(z, me)
        end
        @test z.owner == 0 && !z.lock.locked
    end
end
