# ORIGINAL: LK-ONLY — the blob callbacks of the user mutexes of MUTEX1 (pl-mutex.c: write_mutexref, release_mutexref, save_mutexref, load_mutexref, initMutexRef, mutex_blob) and the `PL_blob_t` hook slots they fill (src/SWI-Prolog.jl), called by writeAtom (src/pl-write.jl). Expected values are hand-written from pl-mutex.c at the pin 18168e62 (the C line of each is named in its testset); the text of a written mutex was compared by hand with swipl 10.1.20 (`mutex_create(M), with_output_to(string(S), write(M))` answers "<mutex>(0x<lower-case hex>)"; `write(a=M)` answers "a=<mutex>(0x...)": no token break, `Sfprintf` writes raw). allow-new-artifact: MUTEX1, the test of the mutex blob's callbacks

using Test, LogicKernel
const LK = LogicKernel

# test/core_lang/test_mutex1.jl — what MUTEX1 checks on the code (pin 18168e62):
#   * `PL_blob_t`: the four hook slots, the 2-argument constructor leaves them empty, `mutex_blob`'s slots (pl-mutex.c:121-131);
#   * `write_mutexref` (pl-mutex.c:60-67) and writeAtom's call of a `write` hook (pl-write.c:1305-1308), the default branch for a type without one;
#   * `release_mutexref` (pl-mutex.c:70-101): the table entry, the owner's warning line and unlock, a mutex of another thread, the record;
#   * `save_mutexref` (pl-mutex.c:104-110): the warning text and false; `load_mutexref` (pl-mutex.c:113-118): the atom `<saved-mutex-ref>`;
#   * `initMutexRef` (pl-mutex.c:134-138), called by `initMutexes` (pl-mutex.c:746-750): the registration of the type, named `mutex`.
# The atom GC calls `release_mutexref` (test_s13b1a_wb.jl); there is no qlf writer or reader (the callers of `save` and
# `load`): the testsets call the hooks directly, as those callers would.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).

# TERM TYPES PER CHUNK: ALL — src/pl-mutex.jl, src/pl-write.jl, src/SWI-Prolog.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

# a booted database, its engine attached to the calling task as the main thread, with an open foreign frame
function _gd_ld()
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end
_ref_var(ld)::Int = LK.PL_new_term_ref(ld)

# an anonymous mutex (mutex_create/1 on a variable): its record
function _anon(ld)
    v = _ref_var(ld)
    LK.mutex_create1(ld, v) || error("mutex_create/1 failed")
    m = LK.get_mutex(ld, v, false)
    m === nothing && error("get_mutex")
    LK.put_mutex(ld, m)                                 # get_mutex claims the mutex (10.1.21)
    return m
end

# an anonymous mutex whose number is 10 or more (its text has a hexadecimal letter or differs from the decimal one)
function _anon_hex(ld)
    m = _anon(ld)
    while m.serial < 10
        m = _anon(ld)
    end
    return m
end

_memstream() = (
    bufp=Ref{Union{Nothing, Vector{UInt8}}}(nothing);
    sizep=Ref(0);
    (LK.Sopenmem(bufp, sizep, "w"), bufp, sizep)
)
_memtext(bufp, sizep)::String = sizep[] == 0 ? "" : String(bufp[][1:sizep[]])

# the text PL_write_term writes for `t`
function _wr(gd, ld, t::_R, flags::Int=0)::String
    fid = LK.PL_open_foreign_frame(ld)
    r = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, r + 1, t)
    s, bufp, sizep = _memstream()
    ok = LK.PL_write_term(gd, ld, s, r, 1200, flags)
    LK.Sclose(s)
    LK.PL_close_foreign_frame(ld, fid)
    @assert ok
    return _memtext(bufp, sizep)
end

# what the hook writes for the mutex `m`, called directly
function _hook(ld, m)
    s, bufp, sizep = _memstream()
    rc = LK.write_mutexref(ld, s, LK.blob_handle(m.id), 0)
    LK.Sclose(s)
    return rc, _memtext(bufp, sizep)
end

_msgs(ld) = [(sev, LK.sym_text(t)) for (sev, t) in ld.messages]
_intable(ts, m)::Bool = LK.lookupHTable(ts.mutex_table, LK.sym_key(m.id)) != LK.NULL_VALUE
_hex(n::Int) = "0x" * string(n; base=16)

@testset "MUTEX1 r01: PL_blob_t has six hook slots, in the C order; the 2-argument constructor leaves them empty; mutex_blob's slots (pl-mutex.c:121-131)" begin
    @test fieldcount(LK.PL_blob_t) == 8
    @test fieldnames(LK.PL_blob_t) ==
        (:flags, :name, :release, :compare, :write, :acquire, :save, :load)
    t = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "mutex1_probe")
    @test t.flags == LK.PL_BLOB_UNIQUE && t.name == "mutex1_probe"
    @test t.release === nothing && t.write === nothing && t.save === nothing &&
        t.load === nothing && t.compare === nothing && t.acquire === nothing
    # the C initialiser: PL_BLOB_UNIQUE only (not text, not no-copy), name "mutex", release/write/save/load set, compare/acquire/write_ex NULL
    b = LK.mutex_blob
    @test b.flags == LK.PL_BLOB_UNIQUE
    @test b.name == "mutex"
    @test b.release === LK.release_mutexref
    @test b.write === LK.write_mutexref
    @test b.save === LK.save_mutexref
    @test b.load === LK.load_mutexref
    @test b.compare === nothing && b.acquire === nothing
    # the other twelve types of the kernel have no hook but those the kernel gave them: the text type has none
    @test LK.text_atom.release === nothing && LK.text_atom.write === nothing
end

@testset "MUTEX1 r02: the type is registered by the database's construction (initMutexes calls initMutexRef, pl-mutex.c:749), named `mutex`, once (pl-mutex.c:134-138)" begin
    gd, ld = _gd_ld()
    atoms = gd.atoms
    reg = LK._blob_registration(atoms, LK.mutex_blob)
    @test reg !== nothing                                          # registered before any mutex exists
    @test reg.type === LK.mutex_blob
    @test reg.atom_name == LK.builtin_atom("mutex")                # mutex_blob.atom_name = ATOM_mutex
    name = LK.atomValue(atoms, reg.atom_name)
    @test String(name.name[1:(name.length)]) == "mutex"
    @test reg.rank < 0                                             # a non-text blob type
    @test count(r -> r.type === LK.mutex_blob, atoms.types) == 1
    # registering again leaves the table as it was and finds the same record
    n = length(atoms.types)
    @test LK.initMutexRef(atoms) === nothing
    @test length(atoms.types) == n && LK._blob_registration(atoms, LK.mutex_blob) === reg
    # an anonymous mutex is a blob of that type
    m = _anon(ld)
    @test LK.is_blob(m.id)
    @test LK.atomValue(atoms, LK.blob_handle(m.id)).type === LK.mutex_blob
    @test length(atoms.types) == n
end

@testset "MUTEX1 r03: write_mutexref writes `<mutex>(0x<hex>)`, raw, and returns true (pl-mutex.c:60-67; swipl 10.1.20 writes <mutex>(0x...))" begin
    gd, ld = _gd_ld()
    ms = [_anon(ld) for _ in 1:16]
    @test [m.serial for m in ms] == collect(ms[1].serial:(ms[1].serial + 15))
    seen = Set{Int}()
    for m in ms
        rc, txt = _hook(ld, m)
        @test rc === true
        @test txt == "<mutex>(" * _hex(m.serial) * ")"
        @test occursin(r"^<mutex>\(0x[0-9a-f]+\)$", txt)           # swipl's shape: lower-case hexadecimal after 0x
        push!(seen, m.serial)
    end
    # the hexadecimal digits: serial 10 is 0xa, 15 is 0xf, 16 is 0x10 (a decimal or upper-case writer differs)
    byserial = Dict(m.serial => _hook(ld, m)[2] for m in ms)
    for (n, want) in ((10, "0xa"), (15, "0xf"), (16, "0x10"), (1, "0x1"))
        n in seen && @test byserial[n] == "<mutex>(" * want * ")"
    end
    @test 10 in seen && 16 in seen
    # two different mutexes write differently
    @test _hook(ld, ms[1])[2] != _hook(ld, ms[2])[2]
    # the text comes from the blob's payload, not from the record: the record's slot emptied, the text stays
    m = ms[3]
    before = _hook(ld, m)[2]
    @test LK.release_mutexref(ld, LK.blob_handle(m.id))
    @test _hook(ld, m)[2] == before
end

@testset "MUTEX1 r04: writeAtom calls the type's write hook: raw text, the stream's error decides; a type without a hook is written by writeBlob (pl-write.c:1304-1311)" begin
    gd, ld = _gd_ld()
    m = _anon(ld)
    want = "<mutex>(" * _hex(m.serial) * ")"
    # through the term writer: write, writeq and inside a compound
    @test _wr(gd, ld, m.id) == want
    @test _wr(gd, ld, m.id, LK.PL_WRT_QUOTED) == want
    @test _wr(gd, ld, _rf("f", m.id)) == "f(" * want * ")"
    # raw: no token break between the symbol-char operator and the `<` (swipl: a=<mutex>(0x...))
    @test _wr(gd, ld, _rf("=", _rs("a"), m.id)) == "a=" * want
    @test _wr(gd, ld, _rf("-", _rs("a"), m.id)) == "a-" * want
    # the hook's text is the mutex's number, not the atom's word
    @test want != "<mutex>(0x" * string(LK.blob_handle(m.id); base=16) * ")"
    # the same text through writeAtomToStream
    s, bufp, sizep = _memstream()
    @test LK.writeAtomToStream(gd, ld, s, m.id)
    LK.Sclose(s)
    @test _memtext(bufp, sizep) == want
    # a stream in error: the hook returns true, `!Sferror(out)` makes writeAtom answer 0 (the && of pl-write.c:1307)
    s, bufp, sizep = _memstream()
    options = LK.write_options(gd, ld, s)
    @test LK.writeAtom(m.id, options) == 1
    s.flags |= LK.SIO_FERR
    @test LK.Sferror(s) != 0
    @test LK.writeAtom(m.id, options) == 0
    LK.Sclose(s)
    # a blob type with no `write` hook is written by writeBlob: its data in hexadecimal (hand-written from pl-write.c:1092-1115;
    # no Prolog program makes such a type)
    probe = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "mutex1_probe")
    payload = UInt8[1, 2, 3]
    w, _ = LK.lookupBlob(gd.atoms, payload, length(payload), probe)
    bt = LK._blob_term!(gd.atoms, gd.atom_symbols, _R, w)
    @test _wr(gd, ld, bt) == "<#010203>"
    @test _wr(gd, ld, _rf("f", bt)) == "f(<#010203>)"
    @test _wr(gd, ld, _rf("=", _rs("a"), bt)) == "a=<#010203>"        # raw too
    # any type's hook is called: with the engine, the stream, the atom and the write's flags
    seen = Tuple{Bool, UInt64, Int}[]
    function other_write(l, out, aref, flags)
        push!(seen, (l === ld, aref, flags & LK.PL_WRT_QUOTED))
        LK.Sfputs("<other>", out)
        return true
    end
    other = LK.PL_blob_t(
        LK.PL_BLOB_UNIQUE, "mutex1_other", nothing, nothing, other_write, nothing, nothing,
        nothing
    )
    w2, _ = LK.lookupBlob(gd.atoms, payload, length(payload), other)
    bt2 = LK._blob_term!(gd.atoms, gd.atom_symbols, _R, w2)
    @test _wr(gd, ld, bt2) == "<other>"
    @test _wr(gd, ld, bt2, LK.PL_WRT_QUOTED) == "<other>"
    @test seen == [(true, w2, 0), (true, w2, LK.PL_WRT_QUOTED)]
end

@testset "MUTEX1 r05: release_mutexref on an unowned mutex: the table entry goes, the record is freed, the system lock is marked destroyed, true (pl-mutex.c:70-101)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    m = _anon(ld)
    aref = LK.blob_handle(m.id)
    @test _intable(ts, m) && ts.mutex_refs[m.serial] === m && m.initialized && !m.destroyed
    n0 = length(_msgs(ld))
    @test LK.release_mutexref(ld, aref) === true
    @test !_intable(ts, m)                                         # deleteHTableWP(GD->thread.mutexTable, m->id)
    @test ts.mutex_refs[m.serial] === nothing                      # unalloc_mutex(m)
    @test !m.initialized                                           # pthread_mutex_destroy
    @test length(_msgs(ld)) == n0                                  # not owned: no WARNING
    # a second release of the same atom finds the slot emptied: true, nothing else
    @test LK.release_mutexref(ld, aref) === true
    @test length(_msgs(ld)) == n0
    # another mutex is untouched by the release of the first
    m2 = _anon(ld)
    @test LK.release_mutexref(ld, LK.blob_handle(m.id)) === true
    @test _intable(ts, m2) && ts.mutex_refs[m2.serial] === m2 && m2.initialized
end

@testset "MUTEX1 r06: release_mutexref of a destroyed mutex skips the table delete (`if ( !m->destroyed )`, pl-mutex.c:78-83)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    m = _anon(ld)
    m.destroyed = true
    @test _intable(ts, m)                                          # the entry a destroyed mutex would no longer have: put there by the test
    @test LK.release_mutexref(ld, LK.blob_handle(m.id)) === true
    @test _intable(ts, m)                                          # NOT deleted
    @test ts.mutex_refs[m.serial] === nothing                      # the record is still freed
    @test !m.initialized
    # mutex_destroy/1 of an unowned anonymous mutex: destroyed, out of the table; the record stays until the release (destroy_mutex: anonymous)
    m3 = _anon(ld)
    v = _ref_var(ld)
    LK.putSlotValue!(ld, v + 1, m3.id)
    @test LK.mutex_destroy(ld, v)
    @test m3.destroyed && !_intable(ts, m3) && !m3.initialized
    @test ts.mutex_refs[m3.serial] === m3
    @test LK.release_mutexref(ld, LK.blob_handle(m3.id)) === true
    @test ts.mutex_refs[m3.serial] === nothing
end

@testset "MUTEX1 r07: release_mutexref of a mutex the calling thread holds: the WARNING line, the system lock is released, the record freed (pl-mutex.c:84-93, 96-100)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    me = LK.PL_thread_self(ld)
    m = _anon_hex(ld)
    @test LK.PL_mutex_lock(ld, m) && m.owner == me && m.mutex.locked
    n0 = length(_msgs(ld))
    @test LK.release_mutexref(ld, LK.blob_handle(m.id)) === true
    msgs = _msgs(ld)
    @test length(msgs) == n0 + 1
    sev, txt = msgs[end]
    @test sev === :error
    @test txt ==
        "WARNING: <mutex>(" * _hex(m.serial) *
          ") garbage collected while owned by thread " * string(me) * "\n"
    @test !m.mutex.locked                                          # pthread_mutex_unlock
    @test !_intable(ts, m) && ts.mutex_refs[m.serial] === nothing && !m.initialized
end

@testset "MUTEX1 r08: release_mutexref of a mutex another thread holds: the WARNING line, true, the record and the lock stay (pl-mutex.c:84-93)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    me = LK.PL_thread_self(ld)
    m = _anon_hex(ld)
    m.destroyed = true                                             # keeps the table delete out of the way: the slot shows the record
    @test LK.sys_mutex_trylock(m.mutex)                            # held, by a thread the test names
    m.owner = me + 98
    m.count = 1
    n0 = length(_msgs(ld))
    @test LK.release_mutexref(ld, LK.blob_handle(m.id)) === true
    msgs = _msgs(ld)
    @test length(msgs) == n0 + 1
    @test msgs[end][1] === :error
    @test msgs[end][2] ==
        "WARNING: <mutex>(" * _hex(m.serial) *
          ") garbage collected while owned by thread " * string(me + 98) * "\n"
    @test m.mutex.locked                                           # NOT unlocked: not the owner
    @test ts.mutex_refs[m.serial] === m                            # not freed
    @test m.initialized                                            # not destroyed
    @test m.owner == me + 98
    # not destroyed: the table entry is deleted before the owner test, in the same call
    m2 = _anon(ld)
    @test LK.sys_mutex_trylock(m2.mutex)
    m2.owner = me + 98
    @test _intable(ts, m2)
    @test LK.release_mutexref(ld, LK.blob_handle(m2.id)) === true
    @test !_intable(ts, m2) && ts.mutex_refs[m2.serial] === m2 && m2.mutex.locked
end

@testset "MUTEX1 r09: save_mutexref warns `Cannot save reference to <mutex>(0x..)` and answers false (pl-mutex.c:104-110, PL_warning)" begin
    gd, ld = _gd_ld()
    m = _anon_hex(ld)
    err = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, err)
    fd, _, _ = _memstream()
    gd.bootsession = true                                          # `warning` writes the line to user_error (no print_message in the boot session)
    rc = try
        LK.save_mutexref(ld, LK.blob_handle(m.id), fd)
    finally
        gd.bootsession = false
    end
    LK.Sflush(LK.Suser_error(ld))
    LK.Sclose(fd)
    @test rc === false
    @test String(take!(err)) ==
        "ERROR: Cannot save reference to <mutex>(" * _hex(m.serial) * ")\n"
end

@testset "MUTEX1 r10: load_mutexref answers the text atom `<saved-mutex-ref>` (pl-mutex.c:113-118, PL_new_atom)" begin
    gd, ld = _gd_ld()
    fd, _, _ = _memstream()
    w = LK.load_mutexref(ld, fd)
    LK.Sclose(fd)
    @test w isa UInt64
    @test w == LK.lookupAtom(gd.atoms, Vector{UInt8}(codeunits("<saved-mutex-ref>")))
    a = LK.atomValue(gd.atoms, w)
    @test a.type === LK.text_atom
    # `a.name` carries the text blob's padding NUL (`reg.padding`, pl-atom.c lookupBlob: memcpy, then memset(pad)); the text is `a.length` long
    @test a.length == 17 && String(a.name[1:a.length]) == "<saved-mutex-ref>"
    # the same atom each time, and not the atom of a neighbouring text
    fd, _, _ = _memstream()
    @test LK.load_mutexref(ld, fd) == w
    LK.Sclose(fd)
    @test w != LK.lookupAtom(gd.atoms, Vector{UInt8}(codeunits("<saved-mutex-ref")))
    @test w != LK.lookupAtom(gd.atoms, Vector{UInt8}(codeunits("<saved-mutex-ref>>")))
end

# KILL3 row for MUTEX1-init-call-dropped (`initMutexRef(gd.atoms)` -> `nothing` in `initMutexes`). `setupProlog` registers the type first (MUTEX3), so on a database
# built the usual way the call of `initMutexes` finds it registered and does nothing (r02 above reads that state). The call is upstream's: `initMutexes` makes the
# table AND calls `initMutexRef()` (pl-mutex.c:745-751), whatever happened before. The row takes the registration away, then calls `initMutexes` itself.
@testset "MUTEX1 r11: initMutexes registers the blob type itself, and makes a new table (pl-mutex.c:745-751)" begin
    gd, ld = _gd_ld()
    atoms = gd.atoms
    @test LK._blob_registration(atoms, LK.mutex_blob) !== nothing          # the usual state, as r02 reads it
    filter!(r -> r.type !== LK.mutex_blob, atoms.types)                     # the type is not registered in this table
    @test LK._blob_registration(atoms, LK.mutex_blob) === nothing
    old_table = gd.thread.mutex_table
    @test LK.initMutexes(gd) === nothing
    reg = LK._blob_registration(atoms, LK.mutex_blob)
    @test reg !== nothing                                                   # initMutexRef() ran
    @test reg.type === LK.mutex_blob
    @test reg.atom_name == LK.builtin_atom("mutex")
    @test reg.rank < 0
    @test count(r -> r.type === LK.mutex_blob, atoms.types) == 1
    @test gd.thread.mutex_table !== old_table                               # GD->thread.mutexTable = newHTableWP(16)
    @test gd.thread.mutex_table !== nothing
    # a second call finds the type registered and adds no record
    n = length(atoms.types)
    @test LK.initMutexes(gd) === nothing
    @test length(atoms.types) == n
    # an anonymous mutex made now is a blob of the registered type
    m = _anon(ld)
    @test LK.atomValue(atoms, LK.blob_handle(m.id)).type === LK.mutex_blob
end
