# ORIGINAL: LK-ONLY — the thread record fields, the page rounding, the thread table scans, the predicate-reference vector and the message-queue blob hooks of THR-A15. Expected values are written by hand from swipl-devel 18168e62's pl-thread.c (each testset names its functions), with this answer taken from swipl 10.1.20 where it can be queried: `message_queue_create(Q), format('~w', [Q])` prints `<message_queue>(0x...)` (the address is a C pointer, so the number after `0x` is hand-written: the queue's number in this port). The thread table, the record fields, the queue table and the sizes are members no Prolog goal reads, so those rows are hand-written.
# allow-new-artifact: THR-A15, the test of ThError, round_pages, ldata_in_use, forThreadLocalDataUnsuspended, the predicate references, sizeof_message_queue and the message-queue blob hooks (pl-thread.c)
# test/core_lang/test_thr_a15_swipl.jl — what THR-A15 added, checked on the code (pin 18168e62):
#   * the members of `PL_thread_info` the 12-argument constructor fills (`in_exit_hooks`, `joined_by_creator`, `joining_by`, `symbol`, `statistics`, `task`);
#   * `ThError`, `round_pages` (pl-thread.c:488-499, `ROUND` of pl-incl.h), `ldata_in_use`, `forThreadLocalDataUnsuspended`;
#   * `init_predicate_references!`, `free_predicate_references!`, `def_ref`;
#   * `sizeof_message_queue` (pl-thread.c:5221-5234) with `_record_size`;
#   * `write_message_queue_ref` (5475-5483), `release_message_queue_ref!` (5491-5510), `save_message_queue` (5513-5519), `load_message_queue` (5522-5528).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-incl.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a database with an engine whose `GD` is set (as test/core_lang/test_thr_t4_class_a_swipl.jl)
function _gd_ld()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    return gd, ld
end

_sym(name::Symbol) = LK.mk_sym(_P, name)
_key(name::Symbol) = LK.sym_key(_sym(name))
_ref_var(ld)::Int = LK.PL_new_term_ref(ld)

# a record with the code bytes `n` and one indirect value per element of `vals`
function _rec(n::Int, vals::Vector{Symbol})
    return LK.record{_P}(1, 0, UInt32(0), fill(0x07, n), _P[_sym(v) for v in vals])
end

# a callback of `forThreadLocalDataUnsuspended`: it collects the local data it is called for
function _collect!(tld, ctx::Vector{Any})::Nothing
    push!(ctx, tld)
    return nothing
end

# the text a stream made by `Sopen_string(buf, n, "w")` holds: the bytes written so far
_written(s::LK.IOSTREAM, buf::Vector{UInt8}) = String(buf[1:(s.bufp - 1)])

@testset "THR-A15 r01: the members of a thread record (pl-thread.h:105-154, pl-thread.c:1693-1730)" begin
    gd, ld = _gd_ld()
    main = gd.thread.infos[1]
    i2 = LK.alloc_thread(gd)
    i3 = LK.alloc_thread(gd)
    for info in (main, i2, i3)
        @test !info.in_exit_hooks && !info.joined_by_creator
        @test info.joining_by == 0 && (info.symbol == UInt64(0)) == (info !== main)
        @test info.statistics isa LK.PL_thread_final_statistics
        @test info.statistics.cputime == 0.0 && info.statistics.inferences == UInt64(0)
        @test info.task === nothing
    end
    @test main.statistics !== i2.statistics && i2.statistics !== i3.statistics
    # the members are set in place
    i2.in_exit_hooks = true
    i2.joined_by_creator = true
    i2.joining_by = 3
    i2.symbol = UInt64(77)
    i2.statistics.cputime = 1.5
    i2.statistics.inferences = UInt64(9)
    @test i2.in_exit_hooks && i2.joined_by_creator && i2.joining_by == 3
    @test i2.symbol == UInt64(77) && i2.statistics.cputime == 1.5
    @test i2.statistics.inferences == UInt64(9)
    @test !i3.in_exit_hooks && i3.joining_by == 0 && i3.statistics.cputime == 0.0
    i2.task = Task(() -> nothing)
    @test i2.task isa Task && i3.task === nothing
end

@testset "THR-A15 r02: ThError and round_pages (pl-thread.c:488-499, pl-incl.h:621)" begin
    @test LK.ThError(2) == "No such file or directory"                 # ENOENT (Linux)
    @test LK.ThError(13) == "Permission denied"                        # EACCES
    @test LK.ThError(Int32(2)) == LK.ThError(2)
    psize = Int(ccall(:sysconf, Clong, (Cint,), Cint(30)))   # sysconf(_SC_PAGESIZE): Julia has no Sys.pagesize
    @test LK.round_pages(0) == 0
    @test LK.round_pages(1) == psize
    @test LK.round_pages(psize - 1) == psize
    @test LK.round_pages(psize) == psize
    @test LK.round_pages(psize + 1) == 2 * psize
    @test LK.round_pages(3 * psize) == 3 * psize
    @test LK.round_pages(3 * psize + 5) == 4 * psize
    @test LK.round_pages(0x00001000) == LK.round_pages(4096)           # an Unsigned
end

@testset "THR-A15 r03: ldata_in_use (pl-thread.c)" begin
    gd, ld = _gd_ld()
    @test !LK.ldata_in_use(gd, ld)                       # the main record owns no local data
    info = LK.alloc_thread(gd)
    tld = info.thread_data
    @test tld !== nothing
    @test LK.ldata_in_use(gd, tld)
    other = LK.PL_local_data{_P}(gd)                     # a local data no record owns
    @test !LK.ldata_in_use(gd, other)
    i3 = LK.alloc_thread(gd)
    @test LK.ldata_in_use(gd, i3.thread_data) && LK.ldata_in_use(gd, tld)
    LK.free_thread_info(gd, info)
    @test !LK.ldata_in_use(gd, tld)                      # the record gave its local data up
    @test LK.ldata_in_use(gd, i3.thread_data)
end

@testset "THR-A15 r04: forThreadLocalDataUnsuspended (pl-thread.c)" begin
    gd, ld = _gd_ld()
    main = gd.thread.infos[1]
    @test main.status == LK.PL_THREAD_RUNNING && LK.PL_thread_self(ld) == 1
    i2 = LK.alloc_thread(gd)
    i3 = LK.alloc_thread(gd)
    i4 = LK.alloc_thread(gd)
    @test i2.status == LK.PL_THREAD_RESERVED
    # only the main thread runs, and it is the caller's
    seen = Any[]
    @test LK.forThreadLocalDataUnsuspended(ld, _collect!, seen) === nothing
    @test isempty(seen)
    @atomic i2.thread_data.magic = LK.LD_MAGIC           # started: `initialise_thread`
    @atomic i3.thread_data.magic = LK.LD_MAGIC
    i2.status = LK.PL_THREAD_RUNNING                     # running: visited
    i3.in_exit_hooks = true                              # in its exit hooks: visited
    seen = Any[]
    LK.forThreadLocalDataUnsuspended(ld, _collect!, seen)
    @test length(seen) == 2
    @test seen[1] === i2.thread_data && seen[2] === i3.thread_data      # in id order
    @test !any(t -> t === ld || t === i4.thread_data, seen)             # not the caller, not RESERVED
    # a thread that is neither running nor in its exit hooks is passed over
    i2.status = LK.PL_THREAD_EXITED
    seen = Any[]
    LK.forThreadLocalDataUnsuspended(ld, _collect!, seen)
    @test length(seen) == 1 && seen[1] === i3.thread_data
    # the caller is thread 2: it is not visited, and no engine is entered in the main record
    i2.status = LK.PL_THREAD_RUNNING
    ld2 = i2.thread_data
    ld2.GD = gd
    seen = Any[]
    LK.forThreadLocalDataUnsuspended(ld2, _collect!, seen)
    @test length(seen) == 1 && seen[1] === i3.thread_data
    # a freed record is passed over
    i3.in_exit_hooks = false
    LK.free_thread_info(gd, i4)
    seen = Any[]
    LK.forThreadLocalDataUnsuspended(ld, _collect!, seen)
    @test length(seen) == 1 && seen[1] === i2.thread_data
end

@testset "THR-A15 r05: the predicate references and def_ref (pl-thread.c)" begin
    gd, ld = _gd_ld()
    pa = LK.lookupProcedure(_sym(:pa), 0, LK.MODULE_user(gd))
    pb = LK.lookupProcedure(_sym(:pb), 0, LK.MODULE_user(gd))
    @test isempty(ld.predicate_references)
    ra = LK.pushPredicateAccessObj!(ld, gd, pa.definition)
    rb = LK.pushPredicateAccessObj!(ld, gd, pb.definition)
    refs = ld.predicate_references
    @test length(refs) == 2
    @test LK.def_ref(refs, 1).predicate === pa.definition
    @test LK.def_ref(refs, 2).predicate === pb.definition
    @test LK.def_ref(refs, 1) == ra && LK.def_ref(refs, 2) == rb
    @test LK.def_ref(refs, 3).predicate === nothing     # not pushed: a cleared entry of a preallocated block
    @test_throws BoundsError LK.def_ref(refs, 8)        # the first block that is not made
    @test_throws BoundsError LK.def_ref(refs, 0)
    @test LK.init_predicate_references!(ld) === nothing
    @test isempty(ld.predicate_references)
    LK.pushPredicateAccessObj!(ld, gd, pa.definition)
    @test length(ld.predicate_references) == 1
    @test LK.free_predicate_references!(ld) === nothing
    @test isempty(ld.predicate_references)
    # copy_local_data makes the references of the new engine empty (pl-thread.c:2389)
    ldnew = LK._bare_local_data(gd)
    LK.pushPredicateAccessObj!(ldnew, gd, pa.definition)
    LK.copy_local_data!(ldnew, ld, LK.PL_thread_attr())
    @test isempty(ldnew.predicate_references) &&
        LK.def_ref(ldnew.predicate_references, 1).predicate === nothing
    # the blocks from 3 on are made as they are needed and all given back: `for(i=3; i<MAX_BLOCKS; i++)` (pl-thread.c:8622)
    for _ in 1:16
        LK.pushPredicateAccessObj!(ld, gd, pa.definition)
    end
    @test refs.blocks[4] !== nothing && refs.blocks[5] !== nothing      # entries 8 to 15, and 16
    @test LK.free_predicate_references!(ld) === nothing
    @test all(isnothing, refs.blocks[4:end])
    @test !any(isnothing, refs.blocks[1:3])                             # the preallocated ones stay
end

@testset "THR-A15 r06: _record_size and sizeof_message_queue (pl-thread.c:5221-5234)" begin
    gd, ld = _gd_ld()
    @test LK._record_size(_rec(0, Symbol[])) == 0
    @test LK._record_size(_rec(3, [:a, :b])) == 3 + 16                 # code bytes + 8 per value
    @test LK._record_size(_rec(5, Symbol[])) == 5
    @test LK._record_size(_rec(0, [:a])) == 8
    q = LK.unlocked_message_queue_create(ld, _ref_var(ld), 0)
    @test LK.sizeof_message_queue(q) == 0                              # no messages
    m1 = LK.thread_message{_P}(nothing, _rec(3, [:a, :b]), UInt64(0), UInt64(0), false)
    m2 = LK.thread_message{_P}(nothing, _rec(5, Symbol[]), UInt64(0), UInt64(0), false)
    q.head = m1
    q.tail = m1
    @test LK.sizeof_message_queue(q) == 32 + 19                        # sizeof(*msgp) + its record
    m1.next = m2
    q.tail = m2
    @test LK.sizeof_message_queue(q) == (32 + 19) + (32 + 5)           # == 88
    # a message whose record was freed counts the 32 bytes of its struct
    m2.message = nothing
    @test LK.sizeof_message_queue(q) == 32 + 19 + 32
    # the lock is free afterwards
    @test !islocked(q.gc_mutex)
end

@testset "THR-A15 r07: write_message_queue_ref (pl-thread.c:5475-5483)" begin
    gd, ld = _gd_ld()
    t1 = _ref_var(ld)
    q1 = LK.unlocked_message_queue_create(ld, t1, 0)
    a1 = LK.PL_get_atom(ld, t1)
    @test a1 !== nothing && LK._mqref_serial(gd, a1) == 1
    buf = zeros(UInt8, 64)
    s = LK.Sopen_string(buf, 64, "w")
    @test LK.write_message_queue_ref(ld, s, a1, 0)
    @test _written(s, buf) == "<message_queue>(0x1)"
    # the second queue is number 2; a number above 9 is written in hex
    t2 = _ref_var(ld)
    q2 = LK.unlocked_message_queue_create(ld, t2, 0)
    a2 = LK.PL_get_atom(ld, t2)
    buf = zeros(UInt8, 64)
    s = LK.Sopen_string(buf, 64, "w")
    @test LK.write_message_queue_ref(ld, s, a2, 0)
    @test _written(s, buf) == "<message_queue>(0x2)"
    for _ in 1:9
        LK.unlocked_message_queue_create(ld, _ref_var(ld), 0)
    end
    t11 = _ref_var(ld)
    LK.unlocked_message_queue_create(ld, t11, 0)
    a11 = LK.PL_get_atom(ld, t11)
    @test LK._mqref_serial(gd, a11) == 12
    buf = zeros(UInt8, 64)
    s = LK.Sopen_string(buf, 64, "w")
    @test LK.write_message_queue_ref(ld, s, a11, 0)
    @test _written(s, buf) == "<message_queue>(0xc)"
    # an atom that is no queue blob names no queue
    @test LK._mqref_serial(gd, _sym(:a)) == 0
end

@testset "THR-A15 r08: release_message_queue_ref! (pl-thread.c:5491-5510)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    t1 = _ref_var(ld)
    q1 = LK.unlocked_message_queue_create(ld, t1, 0)
    a1 = LK.PL_get_atom(ld, t1)
    t2 = _ref_var(ld)
    q2 = LK.unlocked_message_queue_create(ld, t2, 0)
    a2 = LK.PL_get_atom(ld, t2)
    @test q1.initialized && ts.queue_refs[1] === q1 && ts.queue_refs[2] === q2
    @test LK.lookupHTable(ts.queue_table, LK.sym_key(a1)) == 1
    # a live queue: destroyed, taken from the table, its slot cleared
    @test LK.release_message_queue_ref!(ld, a1)
    @test !q1.initialized
    @test ts.queue_refs[1] === nothing
    @test LK.lookupHTable(ts.queue_table, LK.sym_key(a1)) == 0
    @test LK.queue_of_blob(gd, a1) === nothing
    @test ts.queue_refs[2] === q2 && q2.initialized                    # the other one is untouched
    @test LK.lookupHTable(ts.queue_table, LK.sym_key(a2)) == 2
    # a second call finds no queue and changes nothing
    @test LK.release_message_queue_ref!(ld, a1)
    @test ts.queue_refs[2] === q2
    # a queue already marked destroyed stays in the table (`!q->destroyed` is false), its slot is cleared
    q2.destroyed = true
    @test LK.release_message_queue_ref!(ld, a2)
    @test !q2.initialized && ts.queue_refs[2] === nothing
    @test LK.lookupHTable(ts.queue_table, LK.sym_key(a2)) == 2
    # a named queue's atom is no blob: nothing happens
    tn = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, tn, _sym(:nm))
    qn = LK.unlocked_message_queue_create(ld, tn, 0)
    @test LK.release_message_queue_ref!(ld, _sym(:nm))
    @test qn.initialized && ts.queue_refs[3] === qn
    @test LK.lookupHTable(ts.queue_table, _key(:nm)) == 3
end

@testset "THR-A15 r09: save_message_queue and load_message_queue (pl-thread.c:5513-5528)" begin
    gd, ld = _gd_ld()
    for _ in 1:10
        LK.unlocked_message_queue_create(ld, _ref_var(ld), 0)
    end
    t1 = _ref_var(ld)                                    # the eleventh queue: 0xb, a hex digit
    LK.unlocked_message_queue_create(ld, t1, 0)
    a1 = LK.PL_get_atom(ld, t1)
    @test LK._mqref_serial(gd, a1) == 11
    # `report_error` off: the warning is silent, the answer is false, no exception
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_REPORT_ERROR)
    @test !LK.save_message_queue(ld, a1, nothing)
    @test LK.PL_exception(ld, 0) == 0
    # `report_error` on, in the boot session: the text goes to user_error
    err = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, err)
    LK.setPrologFlagMask!(ld, LK.PLFLAG_REPORT_ERROR)
    gd.bootsession = true
    @test !LK.save_message_queue(ld, a1, nothing)
    LK.Sflush(LK.Suser_error(ld))
    @test String(take!(err)) == "ERROR: Cannot save reference to <message_queue>(0xb)\n"
    @test LK.PL_exception(ld, 0) == 0
    gd.bootsession = false
    # the saved reference reads back as the atom `<saved-message-queue-ref>`
    a = LK.load_message_queue(ld, nothing)
    # pl-atom.c: the record's name carries the NUL padding of a text atom after its `length` bytes
    v = LK.atomValue(gd.atoms, a)
    @test v.length == 25 && String(v.name[1:(v.length)]) == "<saved-message-queue-ref>"
    @test a == LK.load_message_queue(ld, nothing)
    @test LK.atomValue(gd.atoms, a).type === LK.text_atom                # a text atom, no blob
end
