# ORIGINAL: S13GCLIFT3 — the atom collector and the engines the host made with `PL_local_data{T}(gd)` (`gd.thread.host_engines`,
# `markAtomsHostEngines`, `_host_engines_share_bucket`; src/pl-global.jl, src/pl-thread.jl, src/pl-atom.jl), on every term type:
#   * an atom only a second such engine holds survives, at rest and with a query open in another task; it goes once nothing holds it;
#   * the list keeps no engine alive, a dead entry leaves it, and a copy of the database starts with an empty one;
#   * while two of them run with one thread record, the sweep frees no slot; the next collection frees them.
# Upstream has one local data per thread, so swipl has no such case: the expected values are our own.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the atom collector over the host's engines: src/pl-global.jl, src/pl-thread.jl, src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _G3T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _G3_PROGRAM = raw"""
hold(A) :- atom_concat(s13gclift3_only_, run, A).
"""

function _g3_new()
    gd = LK.PL_global_data{_G3T}()
    ld = LK.PL_local_data{_G3T}(gd)
    ld.GD = gd
    return gd, ld
end

function _g3_second(gd)
    e = LK.PL_local_data{_G3T}(gd)
    e.GD = gd
    return e
end

"Look another atom up, so that the engine is not left unregistering the one under test."
function _g3_last!(ld)
    LK._atom_word!(ld, lk_sym(_G3T, :s13gclift3_last))
    return nothing
end

"The word of a new atom named `name` that has no reference."
function _g3_atom(ld, name::String)::UInt64
    w = LK._atom_word!(ld, lk_sym(_G3T, Symbol(name)))
    _g3_last!(ld)
    return w
end

_g3_rec(ld, w) = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))

function _g3_alive(ld, w::UInt64, name::String)::Bool
    a = _g3_rec(ld, w)
    LK.ATOM_IS_VALID(@atomic a.references) || return false
    return String(a.name[1:(a.length)]) == name             # without the padding of lookupBlob
end

"Put `w` on the global stack of `e`; the cell."
function _g3_hold!(e, w::UInt64)
    p = LK.allocGlobalCells!(e, 1)
    e.gstack[p] = w
    return p
end

function _g3_collect!(gd, ld)
    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    @test !(@atomic gd.atoms.gc_active) && !ld.atoms_gc_active
    return nothing
end

"Load the program with `ld`."
function _g3_load!(gd, ld)
    f = joinpath(mktempdir(), "s13gclift3.pl")
    write(f, _G3_PROGRAM)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    return nothing
end

"Open `hold/1` in the engine `e` and take its solution; the query stays open."
function _g3_open(gd, e)
    proc = LK.isCurrentProcedure(
        LK.sym_key(LK.mk_sym(_G3T, :hold)), 1, LK.MODULE_user(gd)
    )
    proc === nothing && error("no predicate hold/1")
    fid = LK.PL_open_foreign_frame(e)
    h = LK.PL_new_term_ref(e)
    qid = LK.PL_open_query(
        gd, e, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, h
    )
    rc = LK.PL_next_solution(gd, e, qid)
    @test rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
    _g3_last!(e)
    return fid, qid
end

function _g3_close(e, (fid, qid))
    LK.PL_close_query(e, qid)
    LK.PL_discard_foreign_frame(e, fid)
    return nothing
end

@testset "an atom only a second engine holds survives, the engine at rest" begin
    gd, ld = _g3_new()
    second = _g3_second(gd)
    name = "s13gclift3_only_rest"
    w = _g3_atom(second, name)
    p = _g3_hold!(second, w)
    nobody = _g3_atom(ld, "s13gclift3_nobody")
    _g3_collect!(gd, ld)
    @test _g3_alive(ld, w, name)
    @test !_g3_alive(ld, nobody, "s13gclift3_nobody")
    second.gstack[p] = LK.word(0)
    _g3_collect!(gd, ld)
    @test !_g3_alive(ld, w, name)
end

@testset "an atom only a second engine holds survives, its query open in another task" begin
    gd, ld = _g3_new()
    _g3_load!(gd, ld)
    second = _g3_second(gd)
    name = "s13gclift3_only_run"
    ready = Channel{Nothing}(1)
    go = Channel{Nothing}(1)
    t = Threads.@spawn begin
        q = _g3_open(gd, second)
        put!(ready, nothing)
        take!(go)
        _g3_close(second, q)
    end
    bind(ready, t)                                          # a task that fails does not leave `take!` waiting
    try
        take!(ready)
        w = _g3_atom(ld, name)                              # the word of the atom the engine holds; not a reference
        nobody = _g3_atom(ld, "s13gclift3_nobody")
        @test second.query != 0
        _g3_collect!(gd, ld)
        @test _g3_alive(ld, w, name)
        @test !_g3_alive(ld, nobody, "s13gclift3_nobody")
    finally
        put!(go, nothing)
        wait(t)
    end
    @test second.query == 0
end

@noinline function _g3_drop_engine!(gd)
    e = LK._bare_local_data(gd)                             # no streams: the database does not keep it
    e.GD = gd
    LK._note_host_engine!(gd, e)
    return nothing
end

@testset "the list keeps no engine alive and a dead entry leaves it" begin
    gd, ld = _g3_new()
    _g3_drop_engine!(gd)
    @test length(gd.thread.host_engines) == 2
    GC.gc()
    engines = LK._host_engines(gd)
    @test length(engines) == 1 && engines[1] === ld
    @test length(gd.thread.host_engines) == 1
    # entering an engine drops the dead entries too
    _g3_drop_engine!(gd)
    GC.gc()
    second = _g3_second(gd)
    @test length(gd.thread.host_engines) == 2
    @test LK._host_engines(gd)[2] === second
end

@testset "a copy of the database starts with no host engine" begin
    gd, ld = _g3_new()
    LK.drop_boot_std_streams!(gd, ld)                       # a database with a live stream is not copied
    copy_gd = LK.copy_global_data(gd)
    @test isempty(copy_gd.thread.host_engines)
    @test LK._host_engines(gd) == [ld]
end

@testset "two engines running with one record: no slot is freed, the next collection frees them" begin
    gd, ld = _g3_new()
    _g3_load!(gd, ld)
    a = _g3_second(gd)
    b = _g3_second(gd)
    @test !LK._host_engines_share_bucket(gd)
    qa = _g3_open(gd, a)
    @test !LK._host_engines_share_bucket(gd)                # one runs
    qb = _g3_open(gd, b)
    @test LK._host_engines_share_bucket(gd)
    w = _g3_atom(ld, "s13gclift3_kept_slot")
    rec = _g3_rec(ld, w)
    _g3_collect!(gd, ld)
    @test !LK.ATOM_IS_VALID(@atomic rec.references)         # invalidated
    @test any(x -> x === rec, gd.atoms.invalid_atoms)       # and not destroyed
    _g3_close(b, qb)
    _g3_close(a, qa)
    @test !LK._host_engines_share_bucket(gd)
    _g3_collect!(gd, ld)
    @test !any(x -> x === rec, gd.atoms.invalid_atoms)
end
