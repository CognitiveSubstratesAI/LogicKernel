# ORIGINAL: LK-ONLY — the registration order of the message_queue, thread and zipper blob types (MUTEX4): `setupProlog` calls `initMessageQueues` right after `initMutexRef` and `initZip!` between `initTries!` and `initUndo!`, as upstream's do_init_atoms (pl-atom.c:2070 -> initPrologThreads -> initMutexes, initMessageQueues; pl-thread.c:1050-1058, :5543-5548) and pl-setup.c:146-152 (initDBRef, initTries, initZip, initUndo, initWrap; pl-zip.c:1480) do at the pin 18168e62. A non-text type gets `--nontext_rank` (pl-atom.c:586-623), so the C ranks are mutex -1, message_queue -2, thread -3, record -4, clause -5, trie -6, zipper -7, undo -8, closure -9, and the stream type (initIO, pl-file.c:547) below them. Expected values are hand-written from the pin and from swipl 10.1.20, which answered the sort order of live blobs (query: `current_output(S), clause(main,_,C), recorda(k,v,R), mutex_create(M), message_queue_create(Q), thread_create(true,Th,[]), thread_join(Th,_), zip_open(F,write,Z,[])` with library(zip), `trie_new(Tr)`, then `msort([S,C,R,M,Q,Th,Z,Tr],L)` and `blob/2` on each: [stream,zipper,trie,clause,record,thread,message_queue,mutex]); the undo and closure types cannot be made from Prolog without more than this step touches, so their places (-8, -9) are the pin's C order only. allow-new-artifact: MUTEX4, the test of the message_queue, thread and zipper registration order

using Test, LogicKernel
const LK = LogicKernel

# test/core_lang/test_mutex4.jl — what MUTEX4 checks on the code (pin 18168e62):
#   * the order of the non-text blob types of a database made by `setupProlog` (UNBOOTED): mutex, message_queue, thread (pl-thread.c:1050-1058,
#     :5543-5548), record, clause (pl-dbref.c:306-307), trie (pl-trie.c:5226), zipper (pl-zip.c:1480), undo, closure: each later type one rank lower,
#     and the order of the `next` chain (`atoms.types`);
#   * what each registration records: the name atoms (`ATOM_message_queue`, `ATOM_thread` built-in; `zipper` made by `PL_new_atom`, no ATOM_zipper
#     in src/ATOMS), the flags of the type values, the symbol of the atom `zipper`, the booted database the same;
#   * what the registration leaves as it was: a second `initMessageQueues`, `initZip!` or `initPrologThreads!` leaves the table alone; a queue blob made
#     afterwards finds its type registered (no new entry in `atoms.types`);
#   * the order a program sees (swipl 10.1.20): stream < zipper < trie < clause < record < thread < message_queue < mutex, and a live queue and a live
#     mutex compare in that order.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).

# TERM TYPES PER CHUNK: ALL — src/pl-setup.jl, src/pl-thread.jl, src/pl-zip.jl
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
function _anon_mutex(ld)
    v = LK.PL_new_term_ref(ld)
    LK.mutex_create1(ld, v) || error("mutex_create/1 failed")
    m = LK.get_mutex(ld, v, false)
    m === nothing && error("get_mutex")
    LK.put_mutex(ld, m)                                 # get_mutex claims the mutex (10.1.21)
    return m
end

# an anonymous message queue (message_queue_create/1 on a variable, as pl_message_queue_create1_va does, under L_THREAD)
function _anon_queue(gd, ld)
    v = LK.PL_new_term_ref(ld)
    LK.PL_LOCK(gd, LK.L_THREAD)
    q = LK.unlocked_message_queue_create(ld, v, 0)
    LK.PL_UNLOCK(gd, LK.L_THREAD)
    q === nothing && error("message_queue_create/1 failed")
    return q
end

_reg(atoms, type) = LK._blob_registration(atoms, type)
_index(atoms, type)::Int = something(findfirst(r -> r.type === type, atoms.types), 0)

# the nine non-text types the C registers at start-up, in the C's order (pl-atom.c:2070, pl-setup.c:146-152)
const _TYPES = (
    LK.mutex_blob, LK.message_queue_blob, LK.thread_blob, LK.record_blob, LK.clause_blob,
    LK.trie_blob, LK.zipper_blob, LK.undo_blob, LK.closure_blob
)
const _NAMES = [
    "mutex",
    "message_queue",
    "thread",
    "record",
    "clause",
    "trie",
    "zipper",
    "undo",
    "closure"
]

# the names of the registered types of `atoms` that swipl can show, by ascending rank (the standard order of blobs)
function _sorted_names(atoms, names)
    regs = sort([r for r in atoms.types if r.type.name in names]; by=r -> r.rank)
    return [r.type.name for r in regs]
end

@testset "MUTEX4 r01: setupProlog registers mutex, message_queue, thread, record, clause, trie, zipper, undo, closure at ranks -1..-9 (pl-thread.c:5543-5548, pl-setup.c:146-152)" begin
    gd = LK.setupProlog(_R)                      # unbooted: no stream, mutex, queue or clause exists
    atoms = gd.atoms
    regs = [_reg(atoms, t) for t in _TYPES]
    @test all(r -> r !== nothing, regs)
    @test [r.type.name for r in regs] == _NAMES
    # the first non-text type takes `--nontext_rank` from 0: -1 (reserved_symbol put the counter back, pl-ressymbol.c:99); each later one lower
    @test [r.rank for r in regs] == collect(-1:-1:-9)
    # the chain `next` of the types (upstream appends at the tail): the same order
    idx = [_index(atoms, t) for t in _TYPES]
    @test all(>(0), idx) && issorted(idx; lt=(<)) && allunique(idx)
    # initPrologThreads is the first call of do_init_atoms (pl-atom.c:3360): text comes after thread, record after reserved_symbol
    @test _index(atoms, LK.thread_blob) <
        _index(atoms, LK.text_atom) <
        _index(atoms, LK.reserved_symbol) <
        _index(atoms, LK.record_blob)
    @test atoms.nontext_rank <= -9               # the counter is at or below the closure type's (the locale and stream types come later)
    # the text types keep their own counter: text 1, reserved_symbol 0
    @test _reg(atoms, LK.text_atom).rank == 1
    @test _reg(atoms, LK.reserved_symbol).rank == 0
end

@testset "MUTEX4 r02: what each registration records: name atoms, flags, padding, the symbol of the atom `zipper` (pl-thread.c:5543-5548, pl-zip.c:545-555, :1480)" begin
    gd = LK.setupProlog(_R)
    atoms = gd.atoms
    mq = _reg(atoms, LK.message_queue_blob)
    th = _reg(atoms, LK.thread_blob)
    zp = _reg(atoms, LK.zipper_blob)
    @test mq.atom_name == LK.builtin_atom("message_queue")       # message_queue_blob.atom_name = ATOM_message_queue
    @test th.atom_name == LK.builtin_atom("thread")              # thread_blob.atom_name = ATOM_thread
    @test mq.padding == 0 && th.padding == 0 && zp.padding == 0  # a non-text type has no padding
    @test LK.message_queue_blob.flags == LK.PL_BLOB_UNIQUE &&
        LK.thread_blob.flags == LK.PL_BLOB_UNIQUE   # pl-thread.c:5529-5539, :1651-1661
    @test LK.zipper_blob.flags == LK.PL_BLOB_NOCOPY              # pl-zip.c:547
    @test LK.message_queue_blob.name == "message_queue" &&
        LK.thread_blob.name == "thread" && LK.zipper_blob.name == "zipper"
    # the zipper type's name atom: no ATOM_zipper in src/ATOMS, so PL_new_atom made it (a text atom after the built-ins)
    @test LK.indexAtom(zp.atom_name) > 1066
    # `lookupBlob` stores a text atom's bytes plus its padding (one NUL, `reg.padding`): the text is the first `length` bytes
    zav = LK.atomValue(atoms, zp.atom_name)
    @test String(zav.name[1:zav.length]) == "zipper" && zav.length == 6
    @test LK.lookupAtom(atoms, Vector{UInt8}(codeunits("zipper"))) == zp.atom_name   # the one atom of that text
    sym = LK.atomSymbol(gd.atom_symbols, LK.indexAtom(zp.atom_name))
    @test sym !== nothing && LK.sym_key(sym) == LK.sym_key(LK.mk_sym(_R, :zipper))
    # one entry per type
    @test count(r -> r.type === LK.message_queue_blob, atoms.types) == 1
    @test count(r -> r.type === LK.thread_blob, atoms.types) == 1
    @test count(r -> r.type === LK.zipper_blob, atoms.types) == 1
end

@testset "MUTEX4 r03: a second registration, initPrologThreads! and a queue made later leave the table as it was (pl-thread.c:1006, :1058)" begin
    gd = LK.setupProlog(_R)
    atoms = gd.atoms
    n = length(atoms.types)
    hi = @atomic atoms.highest
    regs = [_reg(atoms, t) for t in _TYPES]
    @test LK.initMessageQueues(atoms) === nothing
    @test LK.initZip!(atoms) === nothing
    @test length(atoms.types) == n && (@atomic atoms.highest) == hi
    @test all(i -> _reg(atoms, _TYPES[i]) === regs[i], eachindex(_TYPES))
    LK.initPrologThreads!(gd)                    # makes thread 1; its initMessageQueues finds both types registered
    @test length(atoms.types) == n && (@atomic atoms.highest) == hi
    @test [r.rank for r in regs] == collect(-1:-1:-9)
end

@testset "MUTEX4 r04: the booted database has the same chain; the stream type of the first stream ranks below all of them; the order a program sees (pl-file.c:547; swipl 10.1.20)" begin
    gd = LK.PL_global_data{_R}()
    atoms = gd.atoms
    regs = [_reg(atoms, t) for t in _TYPES]
    @test all(r -> r !== nothing, regs)
    @test [r.rank for r in regs] == collect(-1:-1:-9)
    # the stream type is registered at the first stream, after all of them
    LK.lookupBlob(
        atoms, UInt8[1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], 16, LK.stream_blob,
        LK.PL_local_data{_R}(gd)      # `acquire_stream_ref` reads the streams (`data`)
    )
    sreg = _reg(atoms, LK.stream_blob)
    @test sreg.rank < regs[end].rank
    # swipl 10.1.20: msort/2 of a stream, a zipper, a trie, a clause, a record, a thread, a queue and a mutex, then blob/2 of each, answered
    # [stream, zipper, trie, clause, record, thread, message_queue, mutex]
    @test _sorted_names(
        atoms,
        [
            "stream",
            "zipper",
            "trie",
            "clause",
            "record",
            "thread",
            "message_queue",
            "mutex"
        ]
    ) ==
        [
        "stream", "zipper", "trie", "clause", "record", "thread", "message_queue", "mutex"
    ]
end

@testset "MUTEX4 r05: a live queue and a live mutex: the queue blob has the type's rank -2 and sorts before the mutex, after a record (pl-thread.c:5543-5548; swipl 10.1.20 `<`)" begin
    gd, ld = _gd_ld()
    atoms = gd.atoms
    n = length(atoms.types)
    q = _anon_queue(gd, ld)
    m = _anon_mutex(ld)
    @test length(atoms.types) == n               # both types were registered before the first queue or mutex
    @test LK.is_blob(q.id) && LK.blob_type(q.id) === :message_queue
    @test LK.is_blob(m.id) && LK.blob_type(m.id) === :mutex
    qreg = _reg(atoms, LK.message_queue_blob)
    @test LK.blob_rank(q.id) == qreg.rank == -2
    @test LK.blob_rank(m.id) == -1
    @test LK.atomValue(atoms, LK.blob_handle(q.id)).type === LK.message_queue_blob
    # the standard order: queue < mutex (swipl: compare(O, Q, M) is `<`), and above the record and clause types
    _cmpb(a, b) = LK.compareAtomsBlob(
        LK.blob_rank(a),
        UInt64(LK.blob_handle(a)),
        LK.blob_rank(b),
        UInt64(LK.blob_handle(b))
    )
    @test _cmpb(q.id, m.id) < 0 && _cmpb(m.id, q.id) > 0
    @test qreg.rank > _reg(atoms, LK.record_blob).rank
    @test qreg.rank > _reg(atoms, LK.clause_blob).rank
    # a second queue: the same type, the same rank
    q2 = _anon_queue(gd, ld)
    @test LK.blob_type(q2.id) === :message_queue &&
        LK.blob_rank(q2.id) == LK.blob_rank(q.id)
    @test length(atoms.types) == n
end
