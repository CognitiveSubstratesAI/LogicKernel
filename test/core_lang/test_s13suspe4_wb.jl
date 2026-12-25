# ORIGINAL: white-box rows for the faults S13SUSPE4 found by reading the engine sources against the C.
# test/core_lang/test_s13suspe4_wb.jl
#   * UNVERIFIED on the kernel: written without a Julia run, the gate decides;
#   * white-box because swipl shows none of these counts from Prolog.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SU4 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_su4_sym(s::String) = lk_sym(_SU4, Symbol(s))

# the count of references of the atom `a`
function _su4_refs(ld, a)::Int
    rec = LK.fetchAtomArray(ld.atoms, LK.indexAtom(LK._atom_word!(ld, a)))
    return Int(LK.ATOM_REF_COUNT(@atomic rec.references))
end

@testset "a finished thread's this_thread_exit listeners give their atoms back (pl-setup.c freePrologLocalData)" begin
    gd = LK.PL_global_data{_SU4}()
    ld = LK.PL_local_data{_SU4}(gd)
    other = LK.PL_local_data{_SU4}(gd)
    arg = _su4_sym("s13suspe4_exit_argument")
    before = _su4_refs(ld, arg)
    t = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, t, arg)
    fd = LK.lookupFunctorDef(
        ld.functors, LK._atom_word!(ld, _su4_sym("s13suspe4_goal")), 1
    )
    @test LK.PL_cons_functor(ld, t + 1, fd, t)
    loc = LK.event_location{_SU4}(LK.PLEV_THIS_THREAD_EXIT, nothing)
    @test LK.add_event_hook(
        gd, ld, LK.get_event_list!(gd, other, loc), nothing, false, t + 1, 0
    )
    @test LK.event_list_at(gd, ld, loc) === nothing             # the other thread's list, not this one's
    @test _su4_refs(ld, arg) == before + 1                      # the closure's record holds it
    LK.freePrologLocalData!(other)
    @test LK.event_list_at(gd, other, loc) === nothing
    @test _su4_refs(ld, arg) == before
end

_su4_listener(args...)::Bool = true

@testset "the function table of the event hooks is read and written under L_EVHOOK [$(nameof(_SU4))]" begin
    gd = LK.PL_global_data{_SU4}()
    ld = LK.PL_local_data{_SU4}(gd)
    gd.thread_enabled = true                                    # PL_LOCK takes a mutex only then
    loc = LK.event_location{_SU4}(LK.PLEV_THIS_THREAD_EXIT, nothing)
    LK.get_event_list!(gd, ld, loc)                             # made now: registering does not lock for the list
    # another task must wait while this one holds the lock
    LK.PL_LOCK(gd, LK.L_EVHOOK)
    reg = @async LK.register_event_function(
        gd, ld, loc, nothing, false, _su4_listener, nothing, 0, UInt32(0)
    )
    yield()
    @test !istaskdone(reg)                                      # the writer waits
    @test isempty(gd.event_hook.functions)
    LK.PL_UNLOCK(gd, LK.L_EVHOOK)
    @test fetch(reg)
    @test length(gd.event_hook.functions) == 1
    LK.PL_LOCK(gd, LK.L_EVHOOK)
    read_one = @async LK._event_function(gd, 1)
    yield()
    @test !istaskdone(read_one)                                 # the reader waits
    LK.PL_UNLOCK(gd, LK.L_EVHOOK)
    @test fetch(read_one).fn === _su4_listener
end
