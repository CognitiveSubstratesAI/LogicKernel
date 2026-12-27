# ORIGINAL: S13DEFLD - the engine passed down the destroy paths of a definition (pl-proc.c unallocDefinition, destroyDefinition,
# unallocProcedure; pl-modul.c freeLingeringDefinitions; pl-wrap.c unregisterWrappedSupervisor, pl-atom.c unregister_atom's
# `LD->atoms.unregistering`), and `L_SRCFILE` where pl-srcfile.c takes it (:330-334, :776-787; :383-394 comes with
# destroySourceFile), on every term type. Not visible from Prolog: the expected values are read from the C.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the engine passed down the destroy paths: src/pl-proc.jl, src/pl-modul.jl, src/pl-wrap.jl, src/pl-atom.jl, src/pl-srcfile.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _DLT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_dls(x) = lk_sym(_DLT, Symbol(x))

function _dl_new()
    gd = LK.setupProlog(_DLT)
    ld = LK.PL_local_data{_DLT}(gd)
    ld.GD = gd
    return gd, ld
end

_dl_refs(gd, w) =
    LK.ATOM_REF_COUNT(@atomic LK.fetchAtomArray(gd.atoms, LK.indexAtom(w)).references)

"A new procedure `name/1` of `user` whose definition has one listener, the only holder of its name atom: `(proc, word)`."
function _dl_listened(gd, name::String)
    proc = LK.lookupProcedure(_dls(name), 1, LK.MODULE_user(gd))
    def = proc.definition
    cbname = _dls(name * "_listener")
    w = LK._registered_atom_word!(gd.atoms, gd.atom_symbols, cbname)
    D = LK.definition{_DLT}
    cb = LK.event_callback{_DLT, D}(cbname, 1, nothing, 0, nothing, 0, UInt32(0))
    def.events = LK.event_list{_DLT, D}([cb])
    @test _dl_refs(gd, w) == 1
    return proc, w
end

# Run `destroy(gd, proc, ld)`: the listener's atom goes back, and in `ld` (`LD->atoms.unregistering`).
function _dl_case(destroy, name::String; cleaning::Bool=false)
    gd, ld = _dl_new()
    proc, w = _dl_listened(gd, name)
    cleaning && (gd.halt_cleaning = LK.CLN_DATA)
    @atomic ld.atoms_unregistering = 0
    destroy(gd, proc, ld)
    @test proc.definition.events === nothing
    @test _dl_refs(gd, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
    return nothing
end

@testset "the destroy paths of a definition give the atoms back in the engine passed" begin
    _dl_case((gd, p, ld) -> LK.unallocDefinition!(gd, p.definition, ld), "dl_unalloc")
    _dl_case("dl_delayed") do gd, p, ld
        LK.destroyDefinition!(gd, p.definition, ld)         # P_ERASED: left to clause GC
        @test p.definition.events !== nothing
        LK.delayedDestroyDefinition!(gd, p.definition, ld)
    end
    _dl_case("dl_cleanup") do gd, p, ld
        LK.destroyDefinition!(gd, p.definition, ld)
        LK.cleanupProcedures!(gd, ld)
    end
    _dl_case((gd, p, ld) -> LK.unallocProcedure!(gd, p, ld), "dl_proc"; cleaning=true)
    _dl_case(
        (gd, p, ld) -> LK.unallocProcedureSymbol(gd, (UInt64(0), 1), p, ld), "dl_symbol";
        cleaning=true
    )
    _dl_case("dl_linger") do gd, p, ld
        cell = LK.list_cell{LK.Definition{_DLT}}(p.definition, nothing)
        LK.freeLingeringDefinitions(gd, cell, ld)
    end
end

@testset "without an engine the atom goes back and no engine is told" begin
    gd, ld = _dl_new()
    proc, w = _dl_listened(gd, "dl_noengine")
    @atomic ld.atoms_unregistering = 0
    LK.unallocDefinition!(gd, proc.definition)
    @test _dl_refs(gd, w) == 0
    @test (@atomic ld.atoms_unregistering) == 0
end

const _DL_PL = """
dl_wp.
dl_wrap(ok) :- wrap_predicate(dl_wp, dl_wname, _, true).
dl_system(ok) :- '\$set_source_files'(system).
"""

"Whether the row `name/1` of `gd` has a first solution."
function _dl_row(
    gd::LK.PL_global_data{T}, ld::LK.PL_local_data{T}, name::String
)::Bool where {T}
    proc = LK.isCurrentProcedure(sym_key(lk_sym(T, Symbol(name))), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return false
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

function _dl_loaded()
    f = tempname() * ".pl"
    write(f, _DL_PL)
    gd = LK.PL_global_data{_DLT}()
    ld = LK.PL_local_data{_DLT}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    rm(f)
    @test st === :ok
    return gd, ld
end

@testset "destroying a wrapped predicate gives its closure atom back in the engine passed" begin
    gd, ld = _dl_loaded()
    @test _dl_row(gd, ld, "dl_wrap")
    def = LK.isCurrentProcedure(sym_key(_dls("dl_wp")), 0, LK.MODULE_user(gd)).definition
    i = LK.skipWrapperPrefix(gd, def.codes)
    @test LK.isCallWrapper(def.codes[i])
    aref = def.codes[i + 2]                                 # the closure atom, held by the supervisor only (arity 0: no functor of it, pl-funct.c:174)
    @test _dl_refs(gd, aref) == 1
    @atomic ld.atoms_unregistering = 0
    LK.destroyDefinition!(gd, def, ld)
    @test def.codes === def.code_data.virgin
    @test _dl_refs(gd, aref) == 0
    @test (@atomic ld.atoms_unregistering) == aref
end

_dl_srclock(gd) = gd.mutexes[LK.L_SRCFILE + 1]

@testset "lookupSourceFile and '\$set_source_files'/1 run under L_SRCFILE; releaseSourceFile takes none" begin
    gd, ld = _dl_loaded()
    gd.thread_enabled = true
    cm = _dl_srclock(gd)
    n = cm.count
    sf = LK.lookupSourceFile(gd, _dls("/dl/one.pl"), true)
    @test sf !== nothing
    @test cm.count == n + 1 && cm.lock_count == 0 && (@atomic cm.owner) === nothing
    @test LK.lookupSourceFile(gd, _dls("/dl/none.pl"), false) === nothing
    @test cm.count == n + 2 && cm.lock_count == 0
    @test LK.releaseSourceFile(sf)
    @test cm.count == n + 2
    @test _dl_row(gd, ld, "dl_system")
    @test cm.count == n + 3 && cm.lock_count == 0 && (@atomic cm.owner) === nothing
    @test sf.system && sf.from_state
end
