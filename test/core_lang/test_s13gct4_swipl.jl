# ORIGINAL: LK-ONLY — the wait for a clause index another thread fills (S13GCT4: pl-index.c `wait_for_index`, `completed_index`,
# `fill_clause_index`), the atomic writes of `code_size`, `shared` and the predicate flags (pl-inline.h `ATOMIC_ADD`, `ATOMIC_OR`,
# `ATOMIC_AND`) and the one wrapped supervisor per closure (pl-vmi.c `S_WRAP`), swipl-devel 18168e629eab. No swipl-devel test counterpart: no
# Prolog goal reads an index's `incomplete`, so the expected values are hand-written from the C.
# allow-new-artifact: S13GCT5, the test of the S13GCT4 commits, asked for by the step's brief
# test/core_lang/test_s13gct4_swipl.jl
#   * Every wait is bounded (`timedwait`) and ends in a failed test.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only, S13GCT5); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-index.jl, src/pl-supervisor.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S4 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _S4_PROGRAM = raw"""
s4e(1).
s4e(2).
s4w(1).
s4wrap(ok) :- wrap_predicate(s4w(_), n1, W, W).
"""

function _s4_load()
    f = joinpath(realpath(mktempdir()), "s13gct4.pl")
    write(f, _S4_PROGRAM)
    gd = LK.PL_global_data{_S4}()
    ld = LK.PL_local_data{_S4}(gd)
    ld.GD = gd
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("the consult failed")
    return gd, ld
end

_s4_def(gd, name::Symbol) =
    LK.isCurrentProcedure(sym_key(lk_sym(_S4, name)), 1, LK.MODULE_user(gd)).definition

_s4_done(t::Task, secs) = timedwait(() -> istaskdone(t), secs) === :ok

# a realised, incomplete index on argument 1 with one bucket pair and the given chains
function _s4_index(entries)
    args = ntuple(i -> LK.iarg_t(i == 1 ? 1 : 0), LK.MAX_MULTI_INDEX)
    return LK.ClauseIndex{_S4}(
        UInt32(2), UInt32(0), UInt32(0), UInt32(0), UInt32(0), false, true, false, false,
        false, args, LK._TOP_POSITION, 0.0f0, LK.gen_t(0), LK.GOOD_NEVER, entries
    )
end

@testset "a waiter wakes when the index completes" begin
    gd, _ = _s4_load()
    clist = _s4_def(gd, :s4e).impl_clauses
    ci = _s4_index(LK.ClauseBucket{_S4}[])
    waiter = Threads.@spawn LK.wait_for_index!(gd, ci, clist, nothing)
    @test !_s4_done(waiter, 0.2)
    LK.completed_index!(gd, ci)
    @test _s4_done(waiter, 30)
    @test !ci.incomplete && !ci.invalid
    # a complete index is not waited for
    @test _s4_done(Threads.@spawn(LK.wait_for_index!(gd, ci, clist, nothing)), 30)
end

@testset "an error while filling releases the waiters and gives the index up" begin
    gd, _ = _s4_load()
    def = _s4_def(gd, :s4e)
    clist = def.impl_clauses
    ctx = LK.index_context{_S4}(
        LK.gen_t(0), def, nothing, 0, LK._TOP_POSITION, false, LK.gen_t(0), nothing,
        gd.clause_index
    )
    ci = _s4_index(LK.ClauseBucket{_S4}[])          # no chain: adding the first clause throws
    LK.insertIndex!(def, clist, ci)
    @test any(x -> x === ci, clist.clause_indexes)
    waiter = Threads.@spawn LK.wait_for_index!(gd, ci, clist, nothing)
    @test !_s4_done(waiter, 0.2)
    LK.start_index_fill!(def)
    @test_throws BoundsError LK._fill_or_retire!(gd, ci, clist, ctx)
    @test (@atomic def.filling) == 0                # and those of waitIndexFills
    @test _s4_done(waiter, 30)
    @test ci.invalid && !ci.incomplete
    cip = clist.clause_indexes
    @test cip === nothing || !any(x -> x === ci, cip)
end

function _s4_count!(m, def, bit, n)
    lost = 0
    for _ in 1:n
        LK.ATOMIC_ADD(m, Val(:code_size), 1)
        LK.ATOMIC_ADD(def, Val(:shared), 1)
        LK.set(def, bit)
        (def.flags & bit) == 0 && (lost += 1)
        LK.clear(def, bit)
        (def.flags & bit) != 0 && (lost += 1)
    end
    LK.set(def, bit)
    return lost
end

@testset "two tasks count on code_size, shared and the flags" begin
    gd, _ = _s4_load()
    m = LK.MODULE_user(gd)
    def = _s4_def(gd, :s4e)
    n = 100_000
    size0, shared0 = m.code_size, def.shared
    flags0 = def.flags & ~(LK.SPY_ME | LK.P_DIRTYREG)
    t1 = Threads.@spawn _s4_count!(m, def, LK.SPY_ME, n)
    t2 = Threads.@spawn _s4_count!(m, def, LK.P_DIRTYREG, n)
    @test fetch(t1) == 0
    @test fetch(t2) == 0
    @test m.code_size == size0 + 2n
    @test def.shared == shared0 + 2n
    @test def.flags == flags0 | LK.SPY_ME | LK.P_DIRTYREG
    LK.ATOMIC_SUB(m, Val(:code_size), 2n)
    LK.ATOMIC_SUB(def, Val(:shared), 2n)
    LK.clear(def, LK.SPY_ME | LK.P_DIRTYREG)
    @test (m.code_size, def.shared, def.flags) == (size0, shared0, flags0)
end

@testset "one closure gets one wrapped supervisor" begin
    gd, ld = _s4_load()
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_S4, LK.fresh_var_keys!(1)), LK.PutVarMap())
    wrap = LK.isCurrentProcedure(sym_key(lk_sym(_S4, :s4wrap)), 1, LK.MODULE_user(gd))
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, wrap, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    @test rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
    def = _s4_def(gd, :s4w)
    # the closure's number is in the copy it holds (`c.def.impl_foreign_function`), not in the wrapped predicate
    ci = findlast(x -> x !== nothing && x.predicate === def, gd.closure_refs)
    c = gd.closure_refs[ci::Int]::LK.closure{_S4}
    @test c.supervisor[1] == LK.S_VIRGIN                # not called yet
    first_codes = LK._create_wrapped_supervisor!(gd, c)
    @test first_codes[1] != LK.S_VIRGIN
    first_crefs = c.supervisor_crefs
    @test LK._create_wrapped_supervisor!(gd, c) === first_codes
    @test c.supervisor === first_codes
    @test c.supervisor_crefs === first_crefs
end
