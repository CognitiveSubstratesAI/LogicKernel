# ORIGINAL: a white-box test of LB15's pl-alloc.c `alloc_lazy_zeroed`, `free_lazy_zeroed` and pl-atom.c `idleLocalSweep` (src/pl-alloc.jl)
# test/core_lang/test_lb15_alloc.jl — expected values are hand-written from swipl-devel af9e2e7e src/pl-alloc.c:1549-1584 and src/pl-atom.c:2542:
#   * alloc_lazy_zeroed(size): the result is `size` bytes, ALL ZERO (the mapped arm gets anonymous zero pages from `mmap`, the malloc arm
#     calls `memset(mem, 0, size)`); the arm is picked by `size >= MMAP_THRESHOLD` with MMAP_THRESHOLD 32768 (pl-alloc.c:1292), so the sizes below
#     straddle it: 32767, 32768, 32769. Two calls return two blocks that do not share memory.
#   * free_lazy_zeroed(mem, size): upstream hands the block back; DIVERGES (src/pl-alloc.jl): the block is emptied, so its length is 0.
#   * idleLocalSweep(): `if ( LD && LD->atoms.local.created && !LD->atoms.local.sweeping ) collectLocalAtoms();`. The kernel keeps no local atoms,
#     so `created` is always 0 and the call is a no-op: it returns nothing and leaves the local data as it was. thread_idle/2 calls it after
#     the short trim and after the long one (pl-alloc.c:1917, :1923); the rows below run both and see the goal run once.
#   swipl cannot answer for a C allocator from Prolog, so the rows are LK-only; thread_idle/2's own answers are compared with swipl in test_q10_swipl.jl.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — idleLocalSweep takes the local data, thread_idle/2 rides the term layer through the query
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_lbs(x) = lk_sym(_LB, Symbol(x))

@testset "alloc_lazy_zeroed: size bytes, all zero, on both sides of MMAP_THRESHOLD (32768)" begin
    for size in (0, 1, 7, 4096, 32767, 32768, 32769, 1 << 20)
        m = LK.alloc_lazy_zeroed(size)
        @test m isa Vector{UInt8}
        @test length(m) == size
        @test all(iszero, m)
        if size > 0
            @test any(!iszero, m) === false                 # the same, read the other way: a block of one nonzero byte fails here
        end
    end
end

@testset "alloc_lazy_zeroed: two blocks are two buffers, a dirty block does not leak into the next" begin
    a = LK.alloc_lazy_zeroed(32768)
    fill!(a, 0xff)                                          # the caller uses it
    b = LK.alloc_lazy_zeroed(32768)
    @test b !== a
    @test all(iszero, b)                                    # a fresh block is zero whatever the last one held
    b[1] = 0x01
    @test a[1] == 0xff                                      # writing one does not touch the other
    @test count(==(0xff), a) == 32768
    @test count(!iszero, b) == 1
end

@testset "free_lazy_zeroed: gives the block back (DIVERGES: emptied), and only that block" begin
    a = LK.alloc_lazy_zeroed(32768)
    b = LK.alloc_lazy_zeroed(100)
    b[100] = 0x07
    @test LK.free_lazy_zeroed(a, 32768) === nothing
    @test isempty(a)
    @test_throws BoundsError a[1]                           # a later use is an error, not a stale read
    @test length(b) == 100                                  # the other block is not touched
    @test b[100] == 0x07
    c = LK.alloc_lazy_zeroed(32768)                         # and the size can be asked for again
    @test length(c) == 32768
    @test all(iszero, c)
    @test LK.free_lazy_zeroed(LK.alloc_lazy_zeroed(0), 0) === nothing   # size 0: nothing to free, still fine
end

@testset "idleLocalSweep: a no-op without local atoms" begin
    gd = LK.PL_global_data{_LB}()
    ld = LK.PL_local_data{_LB}(gd)
    before = (ld.lTop, ld.lMax, ld.local_spare)
    @test LK.idleLocalSweep(ld) === nothing
    @test (ld.lTop, ld.lMax, ld.local_spare) == before      # nothing of the engine moved
    @test LK.idleLocalSweep(ld) === nothing                 # and again: no state to be swept
    ld2 = LK.PL_local_data{_LB}(gd)
    @test LK.idleLocalSweep(ld2) === nothing                # a second engine
end

"The program: one `t_<name>/1` per row."
function _lb_file()::String
    text = """
    t_short(X) :- thread_idle(X = 1, short).
    t_long(X) :- thread_idle(X = 2, long).
    t_other(X) :- thread_idle(X = 3, neither).
    t_fail(_) :- thread_idle(fail, short).
    """
    f = joinpath(mktempdir(), "lb15_rows.pl")
    write(f, text)
    return f
end

"Call `name/1` once in `user` with a fresh variable; return `(status, the binding's text)`."
function _lb_call(gd, ld, name::String)
    proc = LK.isCurrentProcedure(sym_key(_lbs(name)), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return (:undefined, nothing)
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_LB, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    n = nothing
    if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        n = LK.PL_get_integer(ld, a)                     # the term `a` is slot `a + 1` (valTermRef)
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    st = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        :succeeded
    elseif rc == LK.PL_S_EXCEPTION
        :exception
    else
        :failed
    end
    return (st, n)
end

@testset "thread_idle/2 runs its goal once after the idle sweep, short and long" begin
    gd = LK.PL_global_data{_LB}()
    ld = LK.PL_local_data{_LB}(gd)
    st, _ = LK.load_file!(gd, ld, _lb_file())
    @test st === :ok
    @test _lb_call(gd, ld, "t_short") == (:succeeded, 1)    # short: trimStacks(true); idleLocalSweep(); then the goal binds X = 1
    @test _lb_call(gd, ld, "t_long") == (:succeeded, 2)     # long: the trim; idleLocalSweep(); then X = 2
    @test _lb_call(gd, ld, "t_other") == (:succeeded, 3)    # neither atom: no housekeeping, the goal still runs
    @test _lb_call(gd, ld, "t_fail") == (:failed, nothing)  # the goal's failure is the call's
end
