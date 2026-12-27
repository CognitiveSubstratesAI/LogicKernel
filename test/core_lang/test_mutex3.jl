# ORIGINAL: LK-ONLY — the registration position of the mutex blob type (MUTEX3): `setupProlog` calls `initMutexRef` right after `do_init_atoms!` and before `initDBRef!`, as upstream's do_init_atoms (pl-atom.c:2070) runs initPrologThreads -> initMutexes -> initMutexRef (pl-thread.c:1050, pl-mutex.c:749) before pl-setup.c:146's initDBRef. Expected values are hand-written from the pin 18168e62 (PL_register_blob_type, pl-atom.c:586-623: a non-text type gets `--nontext_rank`) and from swipl 10.1.20: `compare/3` on live blobs answered stream < clause < record < mutex (query: `current_output(S), clause(main,_,C), recorda(k,v,R), mutex_create(M)`, then `compare(O, X, Y)` for the six pairs: every answer `<` in the order S, C, R, M; `blob/2` and `msort/2` on [M,R,C,S] answered [stream,clause,record,mutex]). allow-new-artifact: MUTEX3, the test of the mutex blob type's registration order

using Test, LogicKernel
const LK = LogicKernel

# test/core_lang/test_mutex3.jl — what MUTEX3 checks on the code (pin 18168e62):
#   * the order of the non-text blob types of a database made by `setupProlog` (UNBOOTED: the boot made no mutex yet): mutex first, then
#     record, clause (pl-setup.c:146 initDBRef), trie (:149), undo (:151), closure (:152): each later type one rank lower;
#   * the same order in the booted database (`PL_global_data{T}()` copies the booted template) and the stream type of the first stream
#     (pl-file.c:547, initIO, later than all of them) below the clause type;
#   * what the registration leaves as it was: the name atom, one record of the type, `initMutexes`' second call of `initMutexRef`
#     (pl-mutex.c:749) a no-op, the ranks of `text` (1) and `reserved_symbol` (0, which gives `nontext_rank` back, pl-ressymbol.c:97-99);
#   * an anonymous mutex (mutex_create/1): a blob of type `mutex` whose rank is the type's, written `<mutex>(0x<hex>)`.
# MUTEX4 moved the ranks in the chain of this file: message_queue and thread are registered right after mutex (pl-thread.c:5543-5548) and the zipper
# between trie and undo (pl-zip.c:1480); the rows below read the chain as the C gives it (mutex -1, message_queue -2, thread -3, record -4, ...);
# test_mutex4.jl pins the whole order and what swipl 10.1.20 sorts.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).

# TERM TYPES PER CHUNK: ALL — src/pl-setup.jl, src/pl-mutex.jl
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

# an anonymous mutex (mutex_create/1 on a variable): its record
function _anon(ld)
    v = LK.PL_new_term_ref(ld)
    LK.mutex_create1(ld, v) || error("mutex_create/1 failed")
    m = LK.get_mutex(ld, v, false)
    m === nothing && error("get_mutex")
    LK.put_mutex(ld, m)                                 # get_mutex claims the mutex (10.1.21)
    return m
end

_reg(atoms, type) = LK._blob_registration(atoms, type)
_index(atoms, type)::Int = something(findfirst(r -> r.type === type, atoms.types), 0)

@testset "MUTEX3 r01: setupProlog registers mutex FIRST of the non-text types, then record, clause, trie, undo, closure (pl-atom.c:2070, pl-setup.c:146-152)" begin
    gd = LK.setupProlog(_R)                      # unbooted: no mutex, clause or record reference exists
    atoms = gd.atoms
    mreg = _reg(atoms, LK.mutex_blob)
    rreg = _reg(atoms, LK.record_blob)
    creg = _reg(atoms, LK.clause_blob)
    treg = _reg(atoms, LK.trie_blob)
    ureg = _reg(atoms, LK.undo_blob)
    wreg = _reg(atoms, LK.closure_blob)
    @test mreg !== nothing && rreg !== nothing && creg !== nothing && treg !== nothing &&
        ureg !== nothing && wreg !== nothing
    # the first non-text type takes `--nontext_rank` from 0 (pl-atom.c:615): -1; reserved_symbol put the counter back (pl-ressymbol.c:99)
    @test mreg.rank == -1
    # each later type one rank lower: record, clause, trie, undo, closure (the order of pl-setup.c:146-152)
    @test rreg.rank == mreg.rank - 3 && creg.rank == rreg.rank - 1 &&
        treg.rank == creg.rank - 1 &&
        ureg.rank == treg.rank - 2 && wreg.rank == ureg.rank - 1       # message_queue and thread between mutex and record; the zipper between trie and undo
    @test atoms.nontext_rank <= wreg.rank        # the counter is at or below the closure type's (initLocale! registers the locale type after it)
    # the standard order of blobs (the lower rank sorts first): stream < clause < record < mutex
    @test creg.rank < rreg.rank < mreg.rank
    # the chain `next` of the types (upstream appends at the tail): mutex before record before clause
    @test 0 < _index(atoms, LK.mutex_blob) < _index(atoms, LK.record_blob) <
        _index(atoms, LK.clause_blob)
end

@testset "MUTEX3 r02: the registration of the mutex type, its name atom, text and reserved_symbol unmoved (pl-mutex.c:134-138, pl-atom.c:2087, pl-ressymbol.c:95-99)" begin
    gd = LK.setupProlog(_R)
    atoms = gd.atoms
    reg = _reg(atoms, LK.mutex_blob)
    @test reg.type === LK.mutex_blob
    @test reg.atom_name == LK.builtin_atom("mutex")              # mutex_blob.atom_name = ATOM_mutex
    @test reg.padding == 0                                       # a non-text type has no padding (set for text types only)
    @test count(r -> r.type === LK.mutex_blob, atoms.types) == 1  # initMutexes' call (pl-mutex.c:749) found it registered
    n = length(atoms.types)
    @test LK.initMutexRef(atoms) === nothing
    @test length(atoms.types) == n && _reg(atoms, LK.mutex_blob) === reg
    # the text types keep their own counter and ranks: text 1, reserved_symbol 0 (sorts between the other blobs and the text)
    @test _reg(atoms, LK.text_atom).rank == 1
    @test _reg(atoms, LK.reserved_symbol).rank == 0
    # a second `initPrologThreads!` is a no-op (threads_ready, pl-thread.c:1006): the table is not touched
    LK.initPrologThreads!(gd)
    @test length(atoms.types) == n
end

@testset "MUTEX3 r03: the booted database has the same order; the stream type of the first stream ranks below clause (pl-file.c:547)" begin
    gd = LK.PL_global_data{_R}()
    atoms = gd.atoms
    mreg = _reg(atoms, LK.mutex_blob)
    rreg = _reg(atoms, LK.record_blob)
    creg = _reg(atoms, LK.clause_blob)
    @test mreg !== nothing && rreg !== nothing && creg !== nothing
    @test mreg.rank == -1 && rreg.rank == mreg.rank - 3 && creg.rank == rreg.rank - 1
    # the stream type is registered at the first stream, after all of them: swipl 10.1.20 answered stream < clause < record < mutex
    LK.lookupBlob(
        atoms, UInt8[1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], 16, LK.stream_blob,
        LK.PL_local_data{_R}(gd)      # `acquire_stream_ref` reads the streams (`data`)
    )
    sreg = _reg(atoms, LK.stream_blob)
    @test sreg.rank < creg.rank < rreg.rank < mreg.rank
end

@testset "MUTEX3 r04: an anonymous mutex is a blob of type `mutex` of the type's rank, written <mutex>(0x...) (pl-mutex.c:60-67, :134-138)" begin
    gd, ld = _gd_ld()
    m = _anon(ld)
    @test LK.is_blob(m.id)
    @test LK.blob_type(m.id) === :mutex
    reg = _reg(gd.atoms, LK.mutex_blob)
    @test LK.blob_rank(m.id) == reg.rank == -1                  # the first non-text type: the highest rank of them
    @test LK.atomValue(gd.atoms, LK.blob_handle(m.id)).type === LK.mutex_blob
    @test LK.blob_rank(m.id) > _reg(gd.atoms, LK.record_blob).rank
    @test LK.blob_rank(m.id) > _reg(gd.atoms, LK.clause_blob).rank
    # its text: swipl 10.1.20 `mutex_create(M), with_output_to(string(S), write(M))` answers <mutex>(0x<lower-case hex>)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    @test LK.write_mutexref(ld, s, LK.blob_handle(m.id), 0) === true
    LK.Sclose(s)
    txt = sizep[] == 0 ? "" : String(bufp[][1:sizep[]])
    @test occursin(r"^<mutex>\(0x[0-9a-f]+\)$", txt)
    # a second mutex is the same type, the same rank
    m2 = _anon(ld)
    @test LK.blob_type(m2.id) === :mutex && LK.blob_rank(m2.id) == LK.blob_rank(m.id)
end
