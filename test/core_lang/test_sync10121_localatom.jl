# ORIGINAL: the unit test of the thread-local atoms of swipl-devel V10.1.21 (pl-atom.c "Thread-local blobs", pl-atom.h, pl-incl.h). The expected
# values are read from the C of 10.1.21: the swipl on PATH is 10.1.20, which has no local atoms.
# test/core_lang/test_sync10121_localatom.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the atom table and the engine's local data, on every term type: src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LAT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_la_refuse(ld, w) = false
const _LA_BLOB = LK.PL_blob_t(LK.PL_BLOB_NOCOPY | LK.PL_BLOB_LOCAL, "la_blob")
const _LA_OWNED = LK.PL_blob_t(
    LK.PL_BLOB_NOCOPY | LK.PL_BLOB_LOCAL | LK.PL_BLOB_OWNED, "la_owned"
)
const _LA_KEEP = LK.PL_blob_t(
    LK.PL_BLOB_NOCOPY | LK.PL_BLOB_LOCAL, "la_keep",
    _la_refuse, nothing, nothing, nothing, nothing, nothing
)
_la_bytes(s::String) = Vector{UInt8}(codeunits(s))
_la_rec(ld, w) = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))
_la_ref(ld, w) = @atomic _la_rec(ld, w).references
_la_count(ld, w) = Int(LK.ATOM_REF_COUNT(_la_ref(ld, w)))
_la_local(ld, w) = LK.ATOM_IS_LOCAL(_la_ref(ld, w))
_la_chunk(ld, w) = LK.localChunk(ld.atoms, LK.indexAtom(w) >> 6)
_la_bit(w) = UInt64(1) << (LK.indexAtom(w) & 63)
_la_new(ld, s, type=_LA_BLOB) =
    LK.newLocalBlob(ld.atoms, _la_bytes(s), length(s), type, nothing, ld)
_la_text(ld, s) = LK.lookupLocalAtom(ld.atoms, _la_bytes(s), length(s), ld)
_la_stats(ld) = @atomic ld.atoms.statistics_atoms
_la_unique(ld) = @atomic ld.atoms.local_unique
function _la_engine()
    gd = LK.PL_global_data{_LAT}()
    ld = LK.PL_local_data{_LAT}(gd)
    ld.atoms.local_hole_scan = 1 << 40                          # chunks are new ones, no holes of the boot's atoms (la27 has those)
    return gd, ld
end
"Give one reference back and forget the word the engine noted (`LD->atoms.unregistering`), which the sweep marks."
function _la_drop(ld, w)
    LK.PL_unregister_atom(ld.atoms, w, ld)
    @atomic ld.atoms_unregistering = UInt64(0)
    return nothing
end

@testset "la01: the six state bits" begin
    @test LK.ATOM_LOCAL_REFERENCE == 0x08000000
    @test LK.ATOM_DISOWNED_REFERENCE == 0x04000000
    @test LK.ATOM_STATE_MASK == 0xfc000000
    @test LK.ATOM_REF_COUNT_MASK == 0x03ffffff
    @test LK.PL_BLOB_LOCAL == 0x100 && LK.PL_BLOB_OWNED == 0x200
end

@testset "la02: a new local blob, its chunk and its counts" begin
    _, ld = _la_engine()
    LK.PL_register_blob_type(ld.atoms, _LA_BLOB)
    n = _la_stats(ld)
    w, new = LK.lookupBlob(ld.atoms, _la_bytes("a"), 1, _LA_BLOB, nothing, ld)
    @test new && _la_local(ld, w) && _la_count(ld, w) == 1
    @test _la_stats(ld) == n && _la_unique(ld) == 0             # not counted, not in the table
    @test (@atomic ld.atoms.highest) % 64 == 0                  # the next aligned chunk
    @test LK.localAtomOwner(ld.atoms, w) === ld.atoms_local
    @test _la_chunk(ld, w).used == _la_bit(w)
    @test ld.atoms_local.live == 1 && ld.atoms_local.created == 1
    @test ld.atoms_local.threshold == 1024
    @test _la_count(ld, _la_new(ld, "b")) == 0
    w3, _ = LK.lookupBlob(ld.atoms, _la_bytes("a"), 1, _LA_BLOB)     # no engine: an ordinary atom
    @test !_la_local(ld, w3) && _la_stats(ld) == n + 1
end

@testset "la03: a local text atom is unique; another engine's lookup promotes it" begin
    gd, ld = _la_engine()
    ld2 = LK.PL_local_data{_LAT}(gd)
    n = _la_stats(ld)
    w = _la_text(ld, "la03 text")
    @test _la_local(ld, w) && _la_unique(ld) == 1 && _la_stats(ld) == n
    @test _la_text(ld, "la03 text") == w                        # the owner's reference does not promote
    @test _la_local(ld, w) && _la_count(ld, w) == 2
    @test LK.lookupAtom(ld.atoms, _la_bytes("la03 text"), 9, ld2) == w
    @test !_la_local(ld, w) && _la_count(ld, w) == 3
    @test _la_unique(ld) == 0 && _la_stats(ld) == n + 1
end

@testset "la04: references that promote and references that do not" begin
    _, ld = _la_engine()
    a = _la_new(ld, "a")
    LK.registerAtomLocally(ld.atoms, a)
    @test _la_local(ld, a) && _la_count(ld, a) == 1
    u = @atomic ld.atoms.unregistered
    _la_drop(ld, a)
    @test _la_count(ld, a) == 0 && (@atomic ld.atoms.unregistered) == u     # local atoms are not counted
    LK.register_atom(ld.atoms, _la_rec(ld, a), true, ld)
    @test !_la_local(ld, a) && _la_count(ld, a) == 1 && ld.atoms_local.live == 0
    b = _la_new(ld, "b")
    @test LK.registerAtomIfLive(ld.atoms, b, ld) && !_la_local(ld, b) &&
        _la_count(ld, b) == 1
    c = _la_new(ld, "c")
    @atomic _la_rec(ld, c).references = LK.ATOM_PRE_DESTROY_REFERENCE
    @test !LK.registerAtomIfLive(ld.atoms, c, ld)
    @atomic _la_rec(ld, c).references = LK.ATOM_RESERVED_REFERENCE
end

@testset "la05: promotion of an owned blob adds the object's reference, unless it is disowned" begin
    _, ld = _la_engine()
    a, b, c = _la_new(ld, "a", _LA_OWNED), _la_new(ld, "b", _LA_OWNED), _la_new(ld, "c")
    @test LK.promoteLocalAtom(ld.atoms, _la_rec(ld, a), ld) && _la_count(ld, a) == 1
    LK.disownBlob(ld.atoms, b, ld)
    @test _la_local(ld, b)
    @test LK.promoteLocalAtom(ld.atoms, _la_rec(ld, b), ld) && _la_count(ld, b) == 0
    @test _la_ref(ld, b) & LK.ATOM_DISOWNED_REFERENCE == 0
    @test !LK.promoteLocalAtom(ld.atoms, _la_rec(ld, a), ld)    # it is no longer local
    LK.disownBlob(ld.atoms, a, ld)                              # the object's reference is dropped
    @test _la_count(ld, a) == 0
    @atomic ld.atoms.gc_active = true
    LK.promoteAtomIfLocal(ld.atoms, c, ld)                      # marked: the collector may have passed it by
    @test !_la_local(ld, c) && LK.ATOM_IS_MARKED(_la_ref(ld, c))
    @atomic ld.atoms.gc_active = false
end

@testset "la05b: a promotion that loses the race counts nothing (swipl-devel 491c26769)" begin
    _, ld = _la_engine()
    LK.PL_register_blob_type(ld.atoms, _LA_BLOB)
    reg = LK._blob_registration(ld.atoms, _LA_BLOB)
    a = _la_new(ld, "abc")
    rec = _la_rec(ld, a)
    counts() = ((@atomic reg.live), (@atomic reg.space), _la_stats(ld), ld.atoms_local.live)
    n = counts()
    stale = _la_ref(ld, a) + UInt32(1)
    @test !LK.promote_local_atom(ld.atoms, rec, stale, _LA_BLOB, ld)
    @test _la_local(ld, a) && counts() == n
    @test LK.promote_local_atom(ld.atoms, rec, _la_ref(ld, a), _LA_BLOB, ld)
    @test !_la_local(ld, a) && counts() == (n[1] + 1, n[2] + 3, n[3] + 1, n[4] - 1)
end

@testset "la06: shareLocalBlob, newSharedBlob, discardBlob" begin
    _, ld = _la_engine()
    data = _la_bytes("obj")
    a = LK.newLocalBlob(ld.atoms, data, 3, _LA_BLOB, nothing, ld)
    @test !LK.shareLocalBlob(ld.atoms, a, _LA_BLOB, _la_bytes("obj"), ld)   # another object
    @test !LK.shareLocalBlob(ld.atoms, a, _LA_KEEP, data, ld) && _la_local(ld, a)
    @test LK.shareLocalBlob(ld.atoms, a, _LA_BLOB, data, ld) && !_la_local(ld, a)
    @test LK.shareLocalBlob(ld.atoms, a, _LA_BLOB, data, ld)
    s = LK.newSharedBlob(ld.atoms, data, 3, _LA_BLOB, nothing, ld)
    @test !_la_local(ld, s) && _la_count(ld, s) == 1
    LK.discardBlob(ld.atoms, s)
    @test _la_rec(ld, s).length == 0 && isempty(_la_rec(ld, s).name)
end

@testset "la07: the sweep keeps what a stack or a reference holds" begin
    _, ld = _la_engine()
    dead, kept, held = _la_new(ld, "dead"), _la_new(ld, "kept"), _la_new(ld, "held")
    ld.gstack[LK.allocGlobalCells!(ld, 1)] = kept
    LK.registerAtomLocally(ld.atoms, held)
    c = _la_chunk(ld, dead)
    @test LK.collectLocalAtoms(ld) == 1
    @test _la_ref(ld, dead) == LK.ATOM_RESERVED_REFERENCE       # the slot stays with the chunk
    @test c.used == _la_bit(kept) | _la_bit(held) && c.marked == 0
    @test _la_local(ld, kept) && _la_local(ld, held)
    al = ld.atoms_local
    @test (al.live, al.created, al.collected, al.sweeps) == (2, 0, 1, 1)
    @test _la_new(ld, "again") == dead                          # the first free slot is used again
end

@testset "la08: a release hook that refuses promotes the atom" begin
    _, ld = _la_engine()
    a = _la_new(ld, "a", _LA_KEEP)
    @test LK.collectLocalAtoms(ld) == 0
    @test !_la_local(ld, a) && LK.ATOM_IS_VALID(_la_ref(ld, a))
end

@testset "la09: a unique local atom is unlinked under L_REHASH_ATOMS, or left for the next sweep" begin
    _, ld = _la_engine()
    w = _la_text(ld, "la09 text")
    _la_drop(ld, w)
    LK.countingMutexLock(ld.atoms.rehash_lock)
    @test LK.collectLocalAtoms(ld) == 0 && _la_local(ld, w)     # the lock is busy
    LK.countingMutexUnlock(ld.atoms.rehash_lock)
    @test LK.collectLocalAtoms(ld) == 1 && _la_unique(ld) == 0
    @test !LK.ATOM_IS_VALID(_la_ref(ld, w))
    _, new = LK.lookupBlob(ld.atoms, _la_bytes("la09 text"), 9, LK.text_atom, nothing, ld)
    @test new
end

@testset "la10: the collector leaves local atoms alone" begin
    gd, ld = _la_engine()
    a = _la_new(ld, "a")
    LK.markAtom(ld.atoms, a)
    @test !LK.ATOM_IS_MARKED(_la_ref(ld, a))
    LK.collectAtoms(ld.atoms, LK.atom[], nothing, nothing)
    @test _la_local(ld, a) && LK.ATOM_IS_VALID(_la_ref(ld, a))
end

@testset "la11: the end of an engine" begin
    gd, ld = _la_engine()
    dead, held = _la_new(ld, "dead"), _la_new(ld, "held")
    LK.registerAtomLocally(ld.atoms, held)
    c, chunk = _la_chunk(ld, held), LK.indexAtom(held) >> 6
    LK.releaseLocalAtoms(ld)
    @test _la_ref(ld, dead) == LK.ATOM_RESERVED_REFERENCE
    @test !_la_local(ld, held) && _la_count(ld, held) == 1
    @test (@atomic c.owner) === nothing && c.used == 0
    @test c.avail & _la_bit(held) == 0 && c.avail & _la_bit(dead) != 0
    @test ld.atoms.local_pool == [chunk] && isempty(ld.atoms_local.chunks)
    ld2 = LK.PL_local_data{_LAT}(gd)
    @test LK.indexAtom(_la_new(ld2, "next")) >> 6 == chunk      # the pool comes first
    @test isempty(ld.atoms.local_pool)
end

@testset "la12: when a sweep is wanted; the trylock" begin
    _, ld = _la_engine()
    _la_new(ld, "a")
    @test !LK.localSweepWanted(ld)
    ld.atoms_local.units_due = true
    @test LK.localSweepWanted(ld)
    LK.considerLocalSweep(ld)
    @test ld.atoms_local.sweeps == 1 && !ld.atoms_local.units_due
    _la_new(ld, "b")
    LK.idleLocalSweep(ld)
    @test ld.atoms_local.sweeps == 2
    LK.idleLocalSweep(ld)                                       # nothing created since
    @test ld.atoms_local.sweeps == 2
    cm = LK.counting_mutex("la12")
    @test LK.countingMutexTryLock(cm) && !LK.countingMutexTryLock(cm)
    LK.countingMutexUnlock(cm)
    @test LK.undo_blob.flags == LK.PL_BLOB_NOCOPY | LK.PL_BLOB_LOCAL
end

# ---- the rest of pl-atom.c and the callers of the local atoms (S13SYNCG) ----

"`scanLiveBlobs` of the text `s`."
_la_live(gd, ld, type, addr, by, s) =
    LK.scanLiveBlobs(gd, ld, type, addr, by, _la_bytes(s), length(s))
_la_ctx() = LK.foreign_context{_LAT}(LK.FRG_FIRST_CALL, UInt(0), nothing)
_la_write7(ld, s, a, flags) = LK.Sfputs("<la_num>(0x7)", s) >= 0
const _LA_NUM = LK.PL_blob_t(
    LK.PL_BLOB_UNIQUE | LK.PL_BLOB_LOCAL, "la_num",
    nothing, nothing, _la_write7, nothing, nothing, nothing
)
const _LA_MUTE = LK.PL_blob_t(LK.PL_BLOB_UNIQUE | LK.PL_BLOB_LOCAL, "la_mute")

@testset "la13: a local blob of another thread is found by its address only" begin
    gd, ld = _la_engine()
    ld2 = LK.PL_local_data{_LAT}(gd)
    obj = zeros(UInt8, 8)
    w, _ = LK.lookupBlob(ld.atoms, obj, 8, LK.local_unique_test_blob, nothing, ld)
    text = "<local_unique_test>(0x" * string(w; base=16) * ")"
    @test _la_live(gd, ld, "local_unique_test", UInt64(0), false, text) == (w, false)  # our own: the array scan
    @test _la_local(ld, w) && _la_count(ld, w) == 2
    @test isempty(LK.localBlobsByAddress(ld, w))                # the owner's are found by the scan
    @test _la_live(gd, ld2, "local_unique_test", UInt64(0), false, text) ==
        (UInt64(0), false)
    @test _la_local(ld, w)
    @test _la_live(gd, ld2, "", w, true, "<other>") == (UInt64(0), false)      # promoted, and the reference given back
    @test !_la_local(ld, w) && _la_count(ld, w) == 2
    @test _la_live(gd, ld2, "", w, true, text) == (w, false)
    @test _la_count(ld, w) == 3
end

@testset "la14: the number of an object stands for its address" begin
    gd, ld = _la_engine()
    ld2 = LK.PL_local_data{_LAT}(gd)
    seven = Vector{UInt8}(reinterpret(UInt8, [UInt64(7)]))
    w, _ = LK.lookupBlob(ld.atoms, copy(seven), 8, _LA_NUM, nothing, ld)
    m, _ = LK.lookupBlob(ld.atoms, copy(seven), 8, _LA_MUTE, nothing, ld)
    @test _la_live(gd, ld2, "", UInt64(7), true, "<la_num>(0x7)") == (w, false)
    @test !_la_local(ld, w) && _la_local(ld, m)                 # a type without a writer is no candidate
    @test isempty(LK.localBlobsByAddress(ld2, UInt64(8)))
    @test length.(LK._address_payloads(UInt64(7))) == [8, 16, 16]
end

@testset "la15: the test predicates" begin
    gd, ld = _la_engine()
    ctx = _la_ctx()
    t = LK.PL_new_term_refs(ld, 2)
    @test LK.pl_local_test_blob1_va(ld, t, 1, ctx) == LK.FTRUE
    @test LK.pl_local_atom1_va(ld, t, 1, ctx) == LK.FTRUE
    @test LK.pl_local_atom1_va(ld, t + 1, 1, ctx) == LK.FFALSE  # a variable
    LK.PL_put_atom(ld, t, LK.mk_sym(_LAT, :la15_global))
    @test LK.pl_local_atom1_va(ld, t, 1, ctx) == LK.FFALSE
    LK.PL_put_integer(ld, t, 100)
    @test LK.pl_local_unique_test_blob2_va(ld, t, 2, ctx) == LK.FTRUE
    @test LK.pl_local_atom1_va(ld, t + 1, 1, ctx) == LK.FTRUE
    for (key, v) in (
        (:live, ld.atoms_local.live), (:collected, 0), (:sweeps, 0), (:chunks, 1),
        (:units, ld.atoms_local.units), (:pool, 0),
        (:highest, Int(@atomic ld.atoms.highest))
    )
        t = LK.PL_new_term_refs(ld, 2)
        LK.PL_put_atom(ld, t, LK.mk_sym(_LAT, key))
        LK.PL_put_integer(ld, t + 1, v)
        @test LK.pl_local_atoms2_va(ld, t, 2, ctx) == LK.FTRUE
    end
    @test ld.atoms_local.live == 2
    # 11.1.0 (pl-atom.c countLocalSlots): the slots of the chunks, the chunks without local atoms and their slots
    chunk = LK.localChunk(ld.atoms, only(ld.atoms_local.chunks))
    slots, used = count_ones(chunk.avail), chunk.used
    for (u, want) in ((used, (slots, 0, 0)), (UInt64(0), (slots, 1, slots)))
        chunk.used = u
        for (key, v) in zip((:slots, :empty, :empty_slots), want)
            t = LK.PL_new_term_refs(ld, 2)
            LK.PL_put_atom(ld, t, LK.mk_sym(_LAT, key))
            LK.PL_put_integer(ld, t + 1, v)
            @test LK.pl_local_atoms2_va(ld, t, 2, ctx) == LK.FTRUE
        end
    end
    chunk.used = used
    t = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, t, LK.mk_sym(_LAT, :la15_nokey))
    @test LK.pl_local_atoms2_va(ld, t, 2, ctx) == LK.FFALSE && ld.exception_term != 0
end

# SYNC 11.0.4: 208da714f: the handler runs there as usual (before: a collection waited)
@testset "la16: SIG_ATOM_GC in a critical region: the local sweep runs, a collection too" begin
    _, ld = _la_engine()
    _la_new(ld, "a")
    ld.atoms_local.units_due = true
    ld.critical = 1
    LK.raiseSignal(ld, LK.SIG_ATOM_GC)
    @test LK.handleSignals(ld) == 1
    @test ld.atoms_local.sweeps == 1 && LK.pendingSignal(ld, LK.SIG_ATOM_GC) == 0
    LK.raiseSignal(ld, LK.SIG_ATOM_GC)
    ld.atoms.margin = 1
    @atomic ld.atoms.unregistered = ld.atoms.non_garbage + 1_000_000
    ld.atoms_local.units_due = true
    @test LK.AGC_wanted(ld.atoms)
    @test LK.handleSignals(ld) == 1
    @test !LK.AGC_wanted(ld.atoms) && LK.pendingSignal(ld, LK.SIG_ATOM_GC) == 0
end

@testset "la17: PL_TRYLOCK" begin
    gd, _ = _la_engine()
    gd.thread_enabled = false
    @test LK.PL_TRYLOCK(gd, LK.L_RECORD) && !LK.holdsLock(gd, LK.L_RECORD)
    gd.thread_enabled = true
    @test LK.PL_TRYLOCK(gd, LK.L_RECORD) && LK.holdsLock(gd, LK.L_RECORD)
    @test !LK.PL_TRYLOCK(gd, LK.L_RECORD)
    LK.PL_UNLOCK(gd, LK.L_RECORD)
end

@testset "la18: the symbol of a private answer trie" begin
    gd, ld = _la_engine()
    ld2 = LK.PL_local_data{_LAT}(gd)
    ld.tabling.node_pool = LK.new_alloc_pool("la18", 1_000_000)
    mk() = (t=LK.trie_create(ld, _LAT, ld.tabling.node_pool); t.flags |= LK.TRIE_LOCAL; t)
    t = mk()
    s = LK.trie_symbol(gd, t, ld)
    @test _la_local(ld, s) && _la_count(ld, s) == 0 && LK.trie_symbol(gd, t, ld) == s
    @test LK.trie_of_word(gd, s) === t
    @test LK.release_trie_ref(gd, s, ld)                        # the table owns the trie: the symbol is forgotten
    @test t.symbol == 0 && t.magic == LK.TRIE_MAGIC
    s = LK.trie_symbol(gd, t, ld)
    @test LK.trie_symbol(gd, t, ld2) == s && !_la_local(ld, s)
    @test _la_count(ld, s) == 1                                 # the reference of the trie
    LK.release_trie_value(gd, t, ld)
    @test _la_count(ld, s) == 0 && t.magic == LK.TRIE_MAGIC &&
        t.flags & LK.TRIE_ORPHANED != 0
    @test LK.release_trie_ref(gd, s, ld)                        # the symbol owns it now
    @test t.magic != LK.TRIE_MAGIC && t.symbol == LK.ATOM_nil
    d = LK.trie_symbol(gd, t, ld)
    @test LK.trie_of_word(gd, d) === nothing && t.symbol == LK.ATOM_nil
    t = mk()
    LK.release_trie_value(gd, t, ld)                            # no symbol: destroyed at once
    @test t.magic != LK.TRIE_MAGIC && t.symbol == LK.ATOM_nil
    t = mk()
    s = LK.trie_symbol(gd, t, ld2)                              # made by another thread: shared from the start
    @test !_la_local(ld, s) && _la_count(ld, s) == 1 && LK.trie_symbol(gd, t, ld) == s
end

@testset "la19: data other threads read promotes, data of the thread does not" begin
    _, ld = _la_engine()
    w = _la_new(ld, "key")
    LK.mark_new_key(ld.atoms, w)
    @test !_la_local(ld, w)
    w = _la_new(ld, "gvar")
    LK.new_gvar!(ld, w, w)
    @test _la_local(ld, w) && _la_count(ld, w) == 1
    w = _la_new(ld, "msg")
    t = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_atom(ld, t, LK._fli_blob_symbol!(ld, w))
    LK.PL_put_nil(ld, t + 1)
    LK.PL_cons_list(ld, t + 2, t, t + 1)
    @test LK.term_to_fastheap_ex(ld, t + 2, true) !== nothing
    @test _la_local(ld, w) && _la_count(ld, w) == 1
    LK.create_thread_message(ld, t + 2)
    @test !_la_local(ld, w)
end

@testset "la20: textToLocalAtom, lookupLocalUCSAtom" begin
    _, ld = _la_engine()
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_integer(ld, t, 987654321)
    w = LK.textToLocalAtom(ld, LK.PL_get_text(ld, t, LK.CVT_INTEGER))
    @test _la_local(ld, w) && _la_text(ld, "987654321") == w
    w = LK.lookupLocalUCSAtom(ld.atoms, UInt32[0x4e00], 1, ld)
    @test _la_local(ld, w)
    @test LK.lookupUCSAtom(ld.atoms, UInt32[0x4e00], 1) == w && !_la_local(ld, w)
end

@testset "la21: the sweep does not close a stream" begin
    _, ld = _la_engine()
    s = LK.Sopenmem(ld, Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0), "w")
    n = LK.getStreamContext(ld, s)
    w, _ = LK.lookupBlob(
        ld.atoms, LK._stream_ref_bytes(LK.stream_ref(0, n)), 16, LK.stream_blob, ld, ld
    )
    @test _la_local(ld, w)
    LK.setPrologFlagMask!(ld, LK.PLFLAG_AGC_CLOSE_STREAMS)
    s.references[] = 2
    @test !LK.would_gc_close(ld, n) && !LK.would_gc_close(ld, 0)
    s.references[] = 1
    @test LK.would_gc_close(ld, n)
    _la_drop(ld, w)
    LK.collectLocalAtoms(ld)
    @test s.magic == LK.SIO_MAGIC && s.references[] == 1
    @test !_la_local(ld, w) && LK.ATOM_IS_VALID(_la_ref(ld, w)) # left to the atom collector
end

@testset "la22: a promotion by the owner lowers its live count" begin
    gd, ld = _la_engine()
    other = LK.PL_local_data{_LAT}(gd)
    live() = ld.atoms_local.live
    a, b, c, d, e = (_la_new(ld, x) for x in ("a", "b", "c", "d", "e"))
    @test live() == 5
    LK.mark_new_key(ld.atoms, a, ld)                            # the key of an answer trie
    @test !_la_local(ld, a) && live() == 4
    LK.register_clause_atom(b, gd, ld)                          # an atom of a clause
    @test !_la_local(ld, b) && _la_count(ld, b) == 1 && live() == 3
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, LK._fli_blob_symbol!(ld, c))
    LK.compileTermToHeap(ld, t, UInt32(0))                              # an atom of a record
    @test !_la_local(ld, c) && live() == 2
    LK.acquire_key(ld.atoms, d, ld)                             # the value of a trie node
    @test !_la_local(ld, d) && _la_count(ld, d) == 1 && live() == 1
    LK.mark_new_key(ld.atoms, e, other)                         # another thread: the count of the owner is not its to change
    @test !_la_local(ld, e) && live() == 1 && other.atoms_local.live == 0
end

# S13UPROWS12, for tests/GC/test_local_blobs.pl local_streams:no_local_close. In the C a call writes its frame's struct over the words an older
# call left (pl-gc.c markAtomsOnLocalStack scans them all); here a frame is a record, so the sweep clears those words before it marks.
@testset "la23: a word an older call left under a frame's header or above lTop keeps no local atom" begin
    _, ld = _la_engine()
    fr = LK.pushFrame!(ld, ld.lTop)
    base = ld.frames[fr].base
    ld.lTop = base + LK.SIZEOF_LOCALFRAME + 1                       # the frame and one argument
    sweeps = (
        ld -> LK.collectLocalAtoms(ld), ld -> LK.idleLocalSweep(ld),        # thread_idle/2, PL_set_engine
        ld -> (ld.atoms_local.units_due=true; LK.agc_handler(ld, 0, false)),  # the signal
        function (ld)                                                       # the signal inside sig_atomic/1
            ld.atoms_local.units_due = true
            LK.startCritical(ld)
            LK.raiseSignal(ld, LK.SIG_ATOM_GC)
            LK.handleSignals(ld)
            LK.endCritical(ld)
        end
    )
    for sweep in sweeps
        n = ld.atoms_local.sweeps
        a, b, c = _la_new(ld, "header"), _la_new(ld, "above"), _la_new(ld, "argument")
        ld.slots[base + 1] = a
        ld.slots[ld.lTop + 1] = b
        ld.slots[base + LK.SIZEOF_LOCALFRAME + 1] = c
        sweep(ld)
        @test ld.atoms_local.sweeps == n + 1
        @test !LK.ATOM_IS_VALID(_la_ref(ld, a))
        @test !LK.ATOM_IS_VALID(_la_ref(ld, b))
        @test _la_local(ld, c)                                      # the argument is in use
    end
end

# As la23 for the collection of all atoms that the signal's handler starts (pl-setup.c agc_handler), where the engine has no local atom.
@testset "la24: agc_handler collects an atom that only a word above lTop names" begin
    gd, ld = _la_engine()
    a = LK.newSharedBlob(ld.atoms, _la_bytes("la24"), 4, _LA_BLOB, nothing, ld)
    _la_drop(ld, a)
    ld.slots[ld.lTop + 1] = a
    @test ld.atoms_local.live == 0
    @test LK.ATOM_IS_VALID(_la_ref(ld, a))
    @test LK.agc_handler(ld, 0, true)
    @test !LK.ATOM_IS_VALID(_la_ref(ld, a))
end

# A database is a copy of the one the boot made in this process (`boot_global_data`): it holds what a started swipl holds, no chunk in the pool,
# no chunk of an engine, and no slot that is reserved for either of them.
@testset "la25: a new database has no chunk of the boot's engine" begin
    gd = LK.PL_global_data{_LAT}()
    atoms = LK.PL_local_data{_LAT}(gd).atoms
    @test isempty(atoms.local_pool)
    high = @atomic atoms.highest
    @test high > 1000                                   # the boot's atoms are there
    refs = [(@atomic LK.fetchAtomArray(atoms, i).references) for i in 1:(high - 1)]
    @test count(LK.ATOM_IS_VALID, refs) > 1000
    @test count(==(LK.ATOM_RESERVED_REFERENCE), refs) == 0
    blocks = [
        b for b in (
            (@atomic atoms.local_chunks.blocks[i]) for
            i in eachindex(atoms.local_chunks.blocks)
        ) if b !== nothing
    ]
    @test !isempty(blocks)                              # the boot did make chunks
    @test all(c -> (@atomic c.owner) === nothing && c.avail == 0, Iterators.flatten(blocks))
end

@testset "la27: slots of promoted atoms are shed, and a chunk is made of holes (swipl-devel d0b5bf606)" begin
    _, ld = _la_engine()
    al, atoms = ld.atoms_local, ld.atoms
    first_chunk = [_la_new(ld, "p") for _ in 1:64]
    chunk = LK.indexAtom(first_chunk[1]) >> 6
    c = LK.localChunk(atoms, chunk)
    @test al.chunks == [chunk] && c.used == c.avail == typemax(UInt64)
    foreach(w -> LK.promoteLocalAtom(atoms, _la_rec(ld, w), ld), first_chunk)
    @test al.promoted == 64 && al.live == 0
    w = _la_new(ld, "q")                                        # a new chunk is needed: the promoted slots go first
    @test al.promoted == 0 && !(chunk in al.chunks) && length(al.chunks) == 1
    @test c.used == c.avail == 0 && (@atomic c.owner) === nothing &&
        isempty(atoms.local_pool)
    # as the collector leaves the slots: 20 holes, enough for a chunk; 4 are too few
    free(n) = foreach(
        i ->
            (@atomic LK.fetchAtomArray(atoms, (chunk << 6) + i).references = UInt32(0)),
        0:(n - 1)
    )
    free(4)
    atoms.no_hole_before = chunk << 6
    atoms.local_hole_scan = chunk
    high = @atomic atoms.highest
    @test LK.holeLocalChunk(atoms) == 0 && atoms.local_hole_scan == high >> 6
    free(20)
    atoms.local_hole_scan = chunk
    @test LK.holeLocalChunk(atoms) == chunk && atoms.local_hole_scan == chunk + 1
    @test c.avail == (UInt64(1) << 20) - 1 && (@atomic atoms.highest) == high
    @test LK.holeLocalChunk(atoms) != chunk
end

# Upstream fills the database with the engine that boots it, so that engine's batch goes on. The set-up here makes engines of its own.
@testset "la27b: setupProlog leaves no slot reserved for an engine that is gone" begin
    atoms = LK.setupProlog(_LAT).atoms
    refs = [
        (@atomic LK.fetchAtomArray(atoms, i).references) for
        i in 1:((@atomic atoms.highest) - 1)
    ]
    @test count(LK.ATOM_IS_VALID, refs) > 1000
    @test count(==(LK.ATOM_RESERVED_REFERENCE), refs) == 0
end

@testset "la26: drop_boot_atom_pool! frees the slots of a pooled chunk" begin
    _, ld = _la_engine()
    dead, held = _la_new(ld, "dead"), _la_new(ld, "held")
    LK.registerAtomLocally(ld.atoms, held)
    c, chunk = _la_chunk(ld, held), LK.indexAtom(held) >> 6
    LK.releaseLocalAtoms(ld)                            # `held` is promoted, the other slots go to the pool
    ref(i) = @atomic LK.fetchAtomArray(ld.atoms, i).references
    slots = [i for i in (chunk << 6):((chunk << 6) + 63) if i != LK.indexAtom(held)]
    @test ld.atoms.local_pool == [chunk] &&
        all(i -> ref(i) == LK.ATOM_RESERVED_REFERENCE, slots)
    LK.drop_boot_atom_pool!(ld)
    @test isempty(ld.atoms.local_pool) && c.avail == 0
    @test all(i -> ref(i) == 0, slots)                  # free: a hole scan claims them
    @test ld.atoms.no_hole_before <= first(slots)
    @test LK.ATOM_IS_VALID(_la_ref(ld, held)) && _la_count(ld, held) == 1
end
