# ORIGINAL: S13B1D — the atom collector (`pl_garbage_collect_atoms`, src/pl-fli.jl) asks the `release` of the atom's own type, on every term
# type (`invalidateAtom`, pl-atom.c:1231-1243 at the pin 18168e629eab):
#   * the slot of any type is called, a host's too, once, with the word of the atom, and its answer decides;
#   * a type without the slot asks the hook, a type with it does not; a blob whose data `PL_free_blob` released is not asked again;
#   * every blob type whose PL_blob_t has a release in swipl-devel src/ and packages/ (at af9e2e7e) has its release here, except `pce`
#     (packages/xpce, not in this tree) and `js` (the wasm build only).
# Not visible from Prolog: the expected values are read from pl-atom.c.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the atom collector asks the release of the type: src/pl-fli.jl, src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _B1DT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _B1D_CALLS = Vector{UInt64}()                 # the words the hook below was called with
const _B1D_ANSWER = Ref(true)
function _b1d_release(ld, aref::UInt64)::Bool
    push!(_B1D_CALLS, aref)
    return _B1D_ANSWER[]
end
const _B1D_HOST = LK.PL_blob_t(
    LK.PL_BLOB_UNIQUE, "s13b1d_host", _b1d_release, nothing, nothing, nothing, nothing,
    nothing
)
const _B1D_NOCOPY = LK.PL_blob_t(
    LK.PL_BLOB_NOCOPY, "s13b1d_nocopy", _b1d_release, nothing, nothing, nothing, nothing,
    nothing
)
const _B1D_PLAIN = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "s13b1d_plain")

_b1d_refuse(::UInt64)::Cint = Cint(0)

function _b1d_new(answer::Bool=true)
    gd = LK.PL_global_data{_B1DT}()
    ld = LK.PL_local_data{_B1DT}(gd)
    ld.GD = gd
    empty!(_B1D_CALLS)
    _B1D_ANSWER[] = answer
    return gd, ld
end

_b1d_rec(ld, w) = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))

"Whether the atom of the word `w` is still a valid one of the type `type`."
function _b1d_alive(ld, w::UInt64, type)::Bool
    a = _b1d_rec(ld, w)
    return LK.ATOM_IS_VALID(@atomic a.references) && a.type === type
end

"The word of a new blob of the type `type` that nothing holds."
function _b1d_blob(ld, type)::UInt64
    w = LK.blob_handle(LK.PL_new_blob(ld, UInt8[7, 8, 9], 3, type))
    LK.PL_unregister_atom(ld.atoms, w, ld)
    @atomic ld.atoms_unregistering = 0
    @test LK.ATOM_REF_COUNT(@atomic _b1d_rec(ld, w).references) == 0
    return w
end

"One collection, which ran."
function _b1d_collect!(gd, ld)
    n = gd.atoms.gc
    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    @test gd.atoms.gc == n + 1
    return nothing
end

@testset "the release of a host's type is called once, with the atom's word" begin
    gd, ld = _b1d_new()
    w = _b1d_blob(ld, _B1D_HOST)
    held = LK.blob_handle(LK.PL_new_blob(ld, UInt8[1], 1, _B1D_HOST))   # its reference stays
    _b1d_collect!(gd, ld)
    @test _B1D_CALLS == [w]
    @test !_b1d_alive(ld, w, _B1D_HOST) && _b1d_alive(ld, held, _B1D_HOST)
    _b1d_collect!(gd, ld)
    @test _B1D_CALLS == [w]
end

@testset "a release that answers false keeps the atom, and is asked again" begin
    gd, ld = _b1d_new(false)
    w = _b1d_blob(ld, _B1D_HOST)
    _b1d_collect!(gd, ld)
    @test _B1D_CALLS == [w] && _b1d_alive(ld, w, _B1D_HOST)
    @test _b1d_rec(ld, w).name[1:3] == UInt8[7, 8, 9]
    @test LK.ATOM_REF_COUNT(@atomic _b1d_rec(ld, w).references) == 0
    _B1D_ANSWER[] = true
    _b1d_collect!(gd, ld)
    @test _B1D_CALLS == [w, w] && !_b1d_alive(ld, w, _B1D_HOST)
end

@testset "a blob whose data was released goes without a second release" begin
    gd, ld = _b1d_new()
    w = _b1d_blob(ld, _B1D_NOCOPY)
    @test LK.PL_free_blob(ld, w)
    @test _B1D_CALLS == [w] && _b1d_alive(ld, w, _B1D_NOCOPY)
    _b1d_collect!(gd, ld)
    @test _B1D_CALLS == [w] && !_b1d_alive(ld, w, _B1D_NOCOPY)
end

@testset "the hook is asked for a type without a release only" begin
    gd, ld = _b1d_new()
    gd.atoms.gc_hook = @cfunction(_b1d_refuse, Cint, (UInt64,))
    plain = _b1d_blob(ld, _B1D_PLAIN)
    host = _b1d_blob(ld, _B1D_HOST)
    _b1d_collect!(gd, ld)
    @test _b1d_alive(ld, plain, _B1D_PLAIN)                         # the hook says no
    @test !_b1d_alive(ld, host, _B1D_HOST) && _B1D_CALLS == [host]
    gd.atoms.gc_hook = C_NULL
    _b1d_collect!(gd, ld)
    @test !_b1d_alive(ld, plain, _B1D_PLAIN)
end

"Call `f` with a new term reference on a frame of its own: what it leaves on the stacks is dropped."
function _b1d_framed(f, ld)
    fid = LK.PL_open_foreign_frame(ld)
    r = f(LK.PL_new_term_ref(ld))
    LK.PL_discard_foreign_frame(ld, fid)
    @atomic ld.atoms_unregistering = 0
    return r
end

# clib time.c @ 1bf95202fc6b: allocEvent :305 registers, freeEvent :426 unregisters, release_alarm_symbol :240
@testset "an alarm holds its blob until it is removed, then the release empties its place" begin
    gd, ld = _b1d_new()
    s = gd.time_schedule
    ev = _b1d_framed(t -> LK.allocEvent(ld, t), ld)
    w = ev.symbol
    @test LK.ATOM_REF_COUNT(@atomic _b1d_rec(ld, w).references) == 1
    _b1d_collect!(gd, ld)
    @test _b1d_alive(ld, w, LK.alarm_blob) && s.events[ev.serial] === ev
    LK.freeEvent(ld, s, ev)
    LK.freeEvent(ld, s, ev)                                         # removed: the reference goes once
    @atomic ld.atoms_unregistering = 0
    @test LK.ATOM_REF_COUNT(@atomic _b1d_rec(ld, w).references) == 0
    @test s.events[ev.serial] === ev && ev.magic == LK.EV_MAGIC     # until the collector runs
    _b1d_collect!(gd, ld)
    @test !_b1d_alive(ld, w, LK.alarm_blob)
    @test s.events[ev.serial] === nothing && ev.magic == 0
end

# clib memfile.c @ 1bf95202fc6b: open_memory_file4 :703 registers, close_memfile :539 unregisters, release_memfile_symbol :125
@testset "a memory file nothing holds is destroyed; its open stream holds it" begin
    gd, ld = _b1d_new()
    mf = LK._new_clib_memfile()
    dropped = LK._new_clib_memfile()
    @test _b1d_framed(t -> LK.unify_memfile(ld, t, dropped), ld)
    s = _b1d_framed(ld) do t
        @test LK.unify_memfile(ld, t, mf)
        mode = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, mode, LK.mk_sym(_B1DT, :write))
        @test LK.open_memory_file4(ld, t, mode, LK.PL_new_term_ref(ld), 0)
        return mf.stream
    end
    w = mf.symbol
    @test s !== nothing && LK.ATOM_REF_COUNT(@atomic _b1d_rec(ld, w).references) == 1
    @test LK.ATOM_REF_COUNT(@atomic _b1d_rec(ld, dropped.symbol).references) == 0
    _b1d_collect!(gd, ld)
    @test !_b1d_alive(ld, dropped.symbol, LK.memfile_blob)
    @test dropped.magic == LK.MEMFILE_CMAGIC && gd.memory_files[1] === nothing
    @test _b1d_alive(ld, w, LK.memfile_blob) && mf.stream === s && gd.memory_files[2] === mf
    LK.Sclose(s)
    @atomic ld.atoms_unregistering = 0
    @test mf.stream === nothing &&
        LK.ATOM_REF_COUNT(@atomic _b1d_rec(ld, w).references) == 0
    @test mf.magic == LK.MEMFILE_MAGIC                              # until the collector runs
    _b1d_collect!(gd, ld)
    @test !_b1d_alive(ld, w, LK.memfile_blob)
    @test mf.magic == LK.MEMFILE_CMAGIC && gd.memory_files[2] === nothing
end

# clib memfile.c of 10.1.21 (packages-clib 5ff56f1): free_memory_file closes the stream before it forgets the symbol
@testset "freeing an open memory file gives back the reference of its stream" begin
    gd, ld = _b1d_new()
    mf = LK._new_clib_memfile()
    ctx = LK.foreign_context{_B1DT}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    s = _b1d_framed(ld) do t
        @test LK.unify_memfile(ld, t, mf)
        mode = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, mode, LK.mk_sym(_B1DT, :read))
        @test LK.open_memory_file4(ld, t, mode, LK.PL_new_term_ref(ld), 0)
        fd = mf.stream::LK.IOSTREAM
        @test fd.mutex !== nothing                                   # no SIO_NOMUTEX
        w = mf.symbol
        @test LK.ATOM_REF_COUNT(@atomic _b1d_rec(ld, w).references) == 1
        @test LK.pl_free_memory_file_1_va(ld, t, 1, ctx) == LK.FTRUE
        @atomic ld.atoms_unregistering = 0
        @test LK.ATOM_REF_COUNT(@atomic _b1d_rec(ld, w).references) == 0
        return fd
    end
    @test mf.symbol == 0 && mf.stream === nothing && s.magic == LK.SIO_CMAGIC
end

@testset "every kernel type has its release" begin
    for type in (
        LK.mutex_blob, LK.message_queue_blob, LK.locale_blob, LK.stream_blob,
        LK.undo_blob, LK.zipper_blob, LK.closure_blob, LK.record_blob,
        LK.clause_blob, LK.trie_blob, LK.thread_blob, LK.local_unique_test_blob,
        # packages/
        LK.archive_blob, LK.dbenv_blob, LK.db_blob, LK.memfile_blob, LK.socket_blob,
        LK.alarm_blob, LK.jref_blob, LK.pcre2_blob, LK.snap_blob, LK.turtle_blob,
        LK.crypto_hash_context_type, LK.crypto_curve_type, LK.certificate_type,
        LK.ssl_context_type, LK.PY_OBJECT, LK.tipc_blob, LK.emitter_blob
    )
        @test type.release !== nothing
    end
end
