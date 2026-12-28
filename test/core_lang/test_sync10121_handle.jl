# ORIGINAL: the unit test of the thread handles of swipl-devel V10.1.21 (pl-thread.c current_thread_handle, create_thread_handle, release_thread_handle,
# end_inherit). The expected values are read from the C of 10.1.21: the swipl on PATH is 10.1.20.
# test/core_lang/test_sync10121_handle.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the handle's atom and its references, on every term type: src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _HA = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _ha_new()
    gd = LK.PL_global_data{_HA}()
    ld = LK.PL_local_data{_HA}(gd)
    ld.GD = gd
    return gd, ld
end
_ha_count(gd, w) =
    Int(LK.ATOM_REF_COUNT(@atomic LK.fetchAtomArray(gd.atoms, LK.indexAtom(w)).references))

@testset "ha01: each caller of create_thread_handle gets a registration" begin
    gd, ld = _ha_new()
    info = LK.alloc_thread(gd)
    h = LK.create_thread_handle(gd, info)
    w = info.symbol
    @test h.info === info && _ha_count(gd, w) == 1
    @test LK.create_thread_handle(gd, info) === h && _ha_count(gd, w) == 2
    @test LK.symbol_thread_handle(gd, w) === h
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_thread_id(ld, t, info) && _ha_count(gd, w) == 2
end

@testset "ha02: a detached thread holds a registration of its symbol" begin
    gd, ld = _ha_new()
    info = LK.alloc_thread(gd)
    info.detached = true
    LK.create_thread_handle(gd, info)
    @test _ha_count(gd, info.symbol) == 2
end

@testset "ha03: a freed thread gets no handle" begin
    gd, ld = _ha_new()
    info = LK.alloc_thread(gd)
    status = info.status
    info.status = LK.PL_THREAD_UNUSED
    @test LK.create_thread_handle(gd, info) === nothing && info.symbol == 0
    info.status = status
end

@testset "ha04: a re-created handle is freed at once when an older one is queued" begin
    gd, ld = _ha_new()
    info = LK.alloc_thread(gd)
    old = LK.create_thread_handle(gd, info)
    info.symbol = UInt64(0)                                  # as release_thread_handle(old) left it
    info.discarded = old
    h = LK.create_thread_handle(gd, info)
    @test h !== old && h.info === info
    @test LK.release_thread_handle(gd, h.symbol)
    @test info.symbol == 0 && info.discarded === old
    @test h.info === nothing && gd.thread.gced_threads === nothing
end

const _HA_PL = """
ha_ended(Id) :- repeat, thread_property(Id, status(S)), S \\== running, !.
ha(R) :-
    thread_create(true, Id), ha_ended(Id),
    catch(thread_create(true, _, [inherit_from(Id)]), error(E, _), true),
    ( E == existence_error(thread, Id) -> R = yes ; R = no ),
    thread_join(Id, _).
"""

@testset "ha05: inherit_from a thread that ended" begin
    gd, ld = _ha_new()
    f = joinpath(realpath(mktempdir()), "ha.pl")
    write(f, _HA_PL)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    t = LK.mk_expr(_HA, _HA[lk_sym(_HA, :ha), lk_var(_HA, UInt64(1))])
    goal = LK.mk_expr(_HA, _HA[lk_sym(_HA, Symbol(":")), lk_sym(_HA, :user), t])
    @test [LK.sym_text(LK.child(LK.child(a, 3), 2)) for a in LK.query_answers(ld, goal)] ==
        ["yes"]
end
