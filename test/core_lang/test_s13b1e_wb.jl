# ORIGINAL: S13B1E — the references and the release of the socket blob (packages/clib/socket.c:127-142, nonblockio.c :533 nbio_set_symbol,
# :612 freeSocket, :623 closeSocket, :1072 and :1085 the two streams, :1598-1656 their closes, at 1bf95202fc6b), on every term type.
# Not visible from Prolog in one run: the expected values are read from the C.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — references and release of the socket blob: src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _B1ET = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _b1e_new()
    gd = LK.PL_global_data{_B1ET}()
    ld = LK.PL_local_data{_B1ET}(gd)
    ld.GD = gd
    return gd, ld
end

_b1e_rec(ld, w) = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))

_b1e_refs(ld, w) = LK.ATOM_REF_COUNT(@atomic _b1e_rec(ld, w).references)

"Whether the atom of the word `w` is still a valid socket blob."
function _b1e_alive(ld, w::UInt64)::Bool
    a = _b1e_rec(ld, w)
    return LK.ATOM_IS_VALID(@atomic a.references) && a.type === LK.socket_blob
end

"A new socket and its blob, held by a term reference on a frame of its own while `f(socket)` runs."
function _b1e_socket(f, ld)
    s = LK.nbio_socket(ld, LK.AF_INET, LK.SOCK_STREAM, Cint(0))
    @test s !== nothing
    fid = LK.PL_open_foreign_frame(ld)
    @test LK.tcp_unify_socket(ld, LK.PL_new_term_ref(ld), s)
    f(s)
    LK.PL_discard_foreign_frame(ld, fid)
    @atomic ld.atoms_unregistering = 0
    return s
end

_b1e_collect!(gd, ld) = @test LK.pl_garbage_collect_atoms(gd, ld) === true

_b1e_known(s) = get(LK.NBIO_SOCKETS, s.id, nothing) === s

@testset "a socket nothing holds is closed and freed by the atom collector" begin
    gd, ld = _b1e_new()
    s = _b1e_socket(ld) do s
        @test s.symbol != 0 && _b1e_refs(ld, s.symbol) == 0
        _b1e_collect!(gd, ld)
        @test _b1e_alive(ld, s.symbol) && LK.is_nbio_socket(s)      # the term holds it
    end
    w = s.symbol
    _b1e_collect!(gd, ld)
    @test !_b1e_alive(ld, w)
    @test !LK.is_nbio_socket(s) && !_b1e_known(s)
end

@testset "each stream holds the socket's blob until it is closed" begin
    gd, ld = _b1e_new()
    s = _b1e_socket(ld) do s
        input = LK.Snew(
            LK.tcp_readFunctions{_B1ET}(ld, s), LK.SIO_INPUT | LK.SIO_FBUF,
            LK.Sfilterfunctions
        )
        output = LK.Snew(
            LK.tcp_writeFunctions{_B1ET}(ld, s), LK.SIO_OUTPUT | LK.SIO_FBUF,
            LK.Sfilterfunctions
        )
        LK.nbio_setopt_stream(s, input, true)
        @test _b1e_refs(ld, s.symbol) == 1
        LK.nbio_setopt_stream(s, output, false)
        @test _b1e_refs(ld, s.symbol) == 2
    end
    w = s.symbol
    _b1e_collect!(gd, ld)
    @test _b1e_alive(ld, w) && LK.is_nbio_socket(s)
    @test LK.nbio_close_input(s) == 0
    @test _b1e_refs(ld, w) == 1 && LK.is_nbio_socket(s)
    @test LK.nbio_close_output(s) == 0
    @test _b1e_refs(ld, w) == 0
    @test !LK.is_nbio_socket(s) && _b1e_known(s)    # closed; the blob has it, so it is not freed yet
    _b1e_collect!(gd, ld)
    @test !_b1e_alive(ld, w) && !_b1e_known(s)
end

@testset "a closed socket without a blob is freed, an open one only forgets its blob" begin
    _, ld = _b1e_new()
    s = LK.nbio_socket(ld, LK.AF_INET, LK.SOCK_STREAM, Cint(0))
    @test _b1e_known(s)
    @test LK.closeSocket(s) == 0
    @test !_b1e_known(s)
    t = _b1e_socket(_ -> nothing, ld)
    LK.freeSocket(t)
    @test t.symbol == 0 && _b1e_known(t) && LK.is_nbio_socket(t)
    @test LK.closeSocket(t) == 0
    @test !_b1e_known(t)
end

# KNOWN DIFFERENCE (`Sfilter_close`, packages/clib/memfile.jl; memfile.c:531 `close_memfile`, :698-706 `open_memory_file4`): a
# stream `open_memory_file4` could not unify counted no reference on the memory file's blob, and its close gives none back.
@testset "KNOWN DIFFERENCE: a memory-file stream that was not unified gives no reference back" begin
    _, ld = _b1e_new()
    m = LK._new_clib_memfile()
    fid = LK.PL_open_foreign_frame(ld)
    handle = LK.PL_new_term_ref(ld)
    @test LK.unify_memfile(ld, handle, m)
    @atomic ld.atoms_unregistering = 0
    @test _b1e_refs(ld, m.symbol) == 0
    mode = LK.PL_new_term_ref(ld)
    stream = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, mode, LK.mk_sym(_B1ET, :read))
    LK.PL_put_atom(ld, stream, LK.mk_sym(_B1ET, :taken))            # no stream unifies with it
    @test !LK.open_memory_file4(ld, handle, mode, stream, 0)
    @test m.stream === nothing
    @test _b1e_refs(ld, m.symbol) == 0
    LK.PL_discard_foreign_frame(ld, fid)
end

# Atom releases and marks that take the engine: upstream's `PL_unregister_atom` notes the atom in its thread's
# `LD->atoms.unregistering` when the count reaches 0, `pushVolatileAtom` (pl-copyterm.c:1072) while a collection runs.

"A new atom (a plain blob) with the one reference of the caller."
function _b1e_atom(ld, byte::UInt8)::UInt64
    type = LK.PL_blob_t(UInt32(0), "s13b1e_plain")
    return LK.blob_handle(LK.PL_new_blob(ld, UInt8[byte], 1, type))
end

# pl-wrap.c unify_closure: `PL_unify_blob`, which ends in `PL_unregister_atom(a)`
@testset "unify_closure releases the closure's atom with the engine" begin
    gd, ld = _b1e_new()
    proc = LK.isCurrentProcedure(
        LK.sym_key(LK.mk_sym(_B1ET, :atom_length)), 2, LK.MODULE_system(gd)
    )
    def = proc.definition
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_variable(ld, t)
    @atomic ld.atoms_unregistering = 0
    @test LK.unify_closure(gd, ld, t, def, def.codes, LK.ClauseRef{_B1ET}[])
    w = LK.blob_handle(LK.PL_get_atom(ld, t))
    @test _b1e_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

# pl-wrap.c:190-200 unregisterWrappedSupervisor
@testset "a freed wrapper supervisor releases its two atoms with the engine" begin
    gd, ld = _b1e_new()
    proc = LK.isCurrentProcedure(
        LK.sym_key(LK.mk_sym(_B1ET, :atom_length)), 2, LK.MODULE_system(gd)
    )
    def = proc.definition
    aref = _b1e_atom(ld, 0x01)
    wname = _b1e_atom(ld, 0x02)
    codes = LK.code[LK.S_CALLWRAPPER, LK.code(1), LK.code(aref), LK.code(wname)]
    @atomic ld.atoms_unregistering = 0
    LK.freeSupervisor(gd, def, codes, false, ld)
    @test _b1e_refs(ld, aref) == 0 && _b1e_refs(ld, wname) == 0
    @test (@atomic ld.atoms_unregistering) == wname                 # the last one released
end

# pl-trie.c:273-291 trie_discard_clause: `PL_unregister_atom(dbref)`; a `dbref` without a clause (`fail`) is only released
@testset "trie_discard_clause releases the clause atom with the engine" begin
    gd, ld = _b1e_new()
    w = _b1e_atom(ld, 0x03)
    tr = LK.trie_create(_B1ET)
    tr.clause = w
    @atomic ld.atoms_unregistering = 0
    LK.trie_discard_clause(gd, tr, ld)
    @test tr.clause == 0
    @test _b1e_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

# pl-copyterm.c:1069-1074 put_fastheap (FH_ATOMS)
@testset "put_fastheap pushes its atoms while a collection runs" begin
    _, ld = _b1e_new()
    atoms = ld.atoms
    a = LK.mk_sym(_B1ET, :s13b1e_volatile)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, a)
    w = LK._atom_word!(ld, a)
    fht = LK.term_to_fastheap(ld, t)
    @test fht !== nothing
    t2 = LK.PL_new_term_ref(ld)
    @atomic ld.atoms_unregistering = 0
    @atomic atoms.gc_active = true
    @test LK.put_fastheap(ld, fht, t2)
    @test (@atomic ld.atoms_unregistering) == w
    @test LK.ATOM_IS_MARKED(@atomic _b1e_rec(ld, w).references)
    LK.unmarkAtoms(atoms)
    @atomic atoms.gc_active = false
end
