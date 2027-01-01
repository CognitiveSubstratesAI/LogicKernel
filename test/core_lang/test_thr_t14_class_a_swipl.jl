# ORIGINAL: LK-ONLY — the per-thread definitions of THR-T14 (pl-thread.c new_ldef_vector/registerLocalDefinition/unregisterLocalDefinition/free_ldef_vector/destroyLocalDefinitions/localiseDefinition/cleanupLocalDefinitions, pl-wam.c localDefinition/destroyLocalDefinition/getLocalProcDefinition/getProcDefinitionForThread, pl-proc.c '$local_definitions'/2). The shape of the answers of '$local_definitions'/2 comes from swipl 10.1.20 (pin build, `swipl -q -g t -t halt`): a thread_local predicate p/1 with two clauses in the main thread, one in the thread w1, none in w2 (it called nothing), none in w3 (it called p(_), which failed: an instance without clauses), three in w4, answered `[main-2,w1-1,w4-3]` (ThreadId-ClauseCount, thread ids by number, an instance without clauses is left out); a dynamic predicate q/1 that is not thread-local made the call fail; after retractall(p(_)) in the main thread the answer was `[w1-1,w4-3]`, after the four threads were joined `[]`; with an unbound head the call fails. Hand-written (swipl cannot answer): the structure of the vector and the chain (kernel-internal), the cleanup at thread end seen through the kernel's records, the numbers of thread ids (the test derives them from the thread table). The predicate is made thread-local by `setThreadLocalDefinition!` (since THR-T15 it makes the vector itself; the helper swaps in a fresh one or drops it). Nothing prints in a thread.
# allow-new-artifact: THR-T14, the test of the per-thread definitions
using Test, LogicKernel
const LK = LogicKernel

# test/core_lang/test_thr_t14_class_a_swipl.jl — what THR-T14 checks on the code (pin 18168e62):
#   * `new_ldef_vector` (blocks 0..2 made, the others made when a thread of that range localises), the registration of `$local_definitions/2`;
#   * `getLocalProcDefinition`/`localDefinition`/`localiseDefinition`: the instance of a thread, its flags, its place in the vector and the chain;
#     the guard of a predicate without the flag (the guard on the vector is gone: upstream tests the flag); `getProcDefinedDefinition` routes a thread-local predicate;
#   * two threads: each its own instance, its own clauses; `getProcDefinitionForThread`;
#   * `$local_definitions/2`; the cleanup of a thread that ends (`cleanupLocalDefinitions` from `freePrologThread!`); `destroyLocalDefinitions`.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-wam.jl, src/pl-proc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "file_deadline.jl"))
lk_file_deadline(@__FILE__)          # a row that waits for another thread ends the file when run by itself
include(joinpath(@__DIR__, "rules_common.jl"))

# a booted database with t14_wait :- thread_get_message(t14_go), its engine attached to the calling task as the main thread, with an open foreign frame
function _gd_ld()
    db = _RDB()
    gd, ld = db.gd, db.ld
    _radd!(db, _rs("t14_wait"), _rf("thread_get_message", _rs("t14_go")))
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    return db, gd, ld
end
_ref_var(ld)::Int = LK.PL_new_term_ref(ld)
_vv() = LK.mk_var(_R, LK.fresh_var_keys!(1))

const _CTX = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
_put!(ld, dst::Int, x::Int) = LK.PL_put_term(ld, dst, x)
_put!(ld, dst::Int, x::_R) = LK.putSlotValue!(ld, dst + 1, x)
_ans(ld, t::Int) = lk_answer(ld, t)

function _call(ld, f, args...)
    n = length(args)
    t0 = LK.PL_new_term_refs(ld, n)
    for (i, a) in enumerate(args)
        _put!(ld, t0 + i - 1, a)
    end
    rc = f(ld, t0, n, _CTX)
    @assert rc == LK.FTRUE || rc == LK.FFALSE
    return rc == LK.FTRUE, t0
end

const _CREATE3 = LK.pl_thread_create3_va
const _SEND2 = LK.pl_thread_send_message2_va
const _LDEFS = LK.pl_local_definitions2_va

function _ended(info)::Bool
    ok = timedwait(() -> istaskdone(info.task::Task), 120.0) === :ok
    if ok && istaskfailed(info.task::Task)
        # T14DIAG: the exception a failed thread task ended with (CI: `_ended` sees a failed task, the cause is not in the log)
        println(
            "T14DIAG _ended: tid=",
            info.pl_tid,
            " failed with ",
            sprint(showerror, (info.task::Task).result)
        )
    end
    return ok && !istaskfailed(info.task::Task)
end
_opts(xs::_R...) = _rlist(xs...)

# T14DIAG (wip/thr-t18e): why does a thread of these rows end early in the CI shard (alone it never does)? Prints the state of a record that is
# already gone (thread_data cleared or its task done), with the exception the task ended with; nothing is printed while the thread waits.
function _diag(label::String, info)
    t = info.task
    gone = info.thread_data === nothing || (t isa Task && istaskdone(t))
    gone || return nothing
    println(
        "T14DIAG ", label, ": tid=", info.pl_tid, " status=", info.status,
        " thread_data=", info.thread_data === nothing ? "nothing" : "set",
        " task_done=", t isa Task ? istaskdone(t) : "n/a",
        " task_failed=", t isa Task ? istaskfailed(t) : "n/a",
        " result=", t isa Task && istaskdone(t) ? sprint(show, t.result) : "-",
        " nthreads=", Threads.nthreads()
    )
    return nothing
end

# the id `alloc_thread` hands out next: the slot freed last, else the next one never used
_next_tid(gd)::Int =
    isempty(gd.thread.free) ? gd.thread.highest_allocated + 1 : last(gd.thread.free)
function _spawn(gd, ld, alias::String)
    tid = _next_tid(gd)
    ok, _ = _call(
        ld, _CREATE3, _rs("t14_wait"), _ref_var(ld), _opts(_rf("alias", _rs(alias)))
    )
    @assert ok
    # a thread localises nothing before it runs: until `initialise_thread` sets `magic`, `acquire_ldata` answers NULL for it
    info = gd.thread.infos[tid]
    started() = (t=info.thread_data; t === nothing || (@atomic t.magic) == LK.LD_MAGIC)
    @assert timedwait(started, 120.0; pollint=0.01) === :ok
    return info
end
function _release(ld, alias::String)
    ok, _ = _call(ld, _SEND2, _rs(alias), _rs("t14_go"))
    return ok
end

"A dynamic, thread-local predicate `name/1` (the flags and the vector by `setThreadLocalDefinition!`), a fresh vector when `vec`, none otherwise."
function _tl_pred(db, ld, name::String; vec::Bool=true)
    pr = _rproc(db, _rf(name, _rg(1)))
    @assert LK.setThreadLocalDefinition!(ld, pr.definition, true)
    pr.definition.local_ = vec ? LK.new_ldef_vector(_R) : nothing   # the switch made a vector already; `vec=false` drops it (a hand-built state)
    return pr
end
"A fact `name(n)` added to the list of the definition `inst` (an instance or the predicate's own)."
function _add_to!(db, pr, inst, name::String, n::Int)
    cl = LK.compileClause(db.gd, db.ld, _rf(name, _rg(n)), nothing, pr, db.user)
    LK.assertDefinition!(db.gd, inst, cl, LK.CL_END)
    return cl
end
_ncl(inst)::Int = Int(inst.impl_clauses.number_of_clauses)
# `'$local_definitions'(Head, L)`: the answer list, or nothing when the call fails
function _ldefs(ld, head::_R)
    ok, t0 = _call(ld, _LDEFS, head, _vv())
    return ok ? _ans(ld, t0 + 1) : nothing
end
_pairs(xs::Tuple{String, Int}...) = _rlist((_rf("-", _rs(a), _rg(n)) for (a, n) in xs)...)
_slot(v, tid::Int) = (
    b=LK.MSB(tid);
    blk=@atomic v.blocks[b + 1].v;
    blk === nothing ? nothing : blk[tid - (1 << b) + 1]
)

@testset "THR-T14 r01: new_ldef_vector (pl-thread.c:8021) and the registration of `\$local_definitions`/2 (pl-proc.c:4426)" begin
    v = LK.new_ldef_vector(_R)
    @test LK.MAX_BLOCKS == 20 && length(v.blocks) == 20
    for b in 0:2
        blk = @atomic v.blocks[b + 1].v
        @test blk !== nothing && length(blk) == 1 << b && all(isnothing, blk)
    end
    @test all(b -> (@atomic b.v) === nothing, v.blocks[4:end])
    w = LK.new_ldef_vector(_R)
    @test w !== v && (@atomic w.blocks[1].v) !== (@atomic v.blocks[1].v)
    @test LK.P_LOCALISED != LK.P_THREAD_LOCAL && (LK.P_LOCALISED & LK.P_THREAD_LOCAL) == 0
    es = [
        e for e in LK.PL_predicates_from_proc if e.predicate_name == "\$local_definitions"
    ]
    @test length(es) == 1 && es[1].arity == 2 &&
        es[1].function_ === LK.pl_local_definitions2_va
    @test (es[1].flags & LK.PL_FA_TRANSPARENT) != 0 && (es[1].flags & LK.PL_FA_VARARGS) != 0
end

@testset "THR-T14 r02: the instance of the calling thread (getLocalProcDefinition, localDefinition, localiseDefinition)" begin
    db, gd, ld = _gd_ld()
    pr = _tl_pred(db, ld, "t14a")
    def = pr.definition
    me = ld.thread_info.pl_tid
    @test (def.flags & LK.P_THREAD_LOCAL) != 0 && (def.flags & LK.P_DYNAMIC) != 0 &&
        (def.flags & LK.P_LOCALISED) == 0
    @test LK.getProcDefinitionForThread(def, me) === nothing &&
        ld.thread_local_definitions === nothing
    def.last_modified = LK.gen_t(7)
    inst = LK.getLocalProcDefinition(gd, ld, def)
    @test inst !== def && inst isa LK.Definition{_R}
    @test inst.last_modified == 7                                           # *local = *def
    @test (inst.flags & LK.P_LOCALISED) != 0 && (inst.flags & LK.P_THREAD_LOCAL) == 0 &&
        (inst.flags & LK.P_DYNAMIC) != 0
    @test (inst.flags & LK.P_DIRTYREG) == 0
    @test _ncl(inst) == 0 && inst.impl_clauses.first_clause === nothing &&
        inst.impl_clauses !== def.impl_clauses
    @test inst.arity == def.arity && inst.functor_name == def.functor_name &&
        inst.module_ === def.module_
    @test LK.getLocalProcDefinition(gd, ld, def) === inst                   # the second call: the same object
    @test LK.getProcDefinitionForThread(def, me) === inst
    @test _slot(def.local_, me) === inst                                    # block MSB(tid), element tid - bs + 1
    @test ld.thread_local_definitions !== nothing &&
        ld.thread_local_definitions.definition === def &&
        ld.thread_local_definitions.next === nothing
    @test LK.getProcDefinedDefinition(gd, ld, def) === inst                 # the routing of a thread-local predicate
    @test LK.getProcDefinedDefinition(gd, ld, inst) === inst                # an instance is a plain definition
    # a second predicate: its own instance, registered before the first one in the chain
    pr2 = _tl_pred(db, ld, "t14b")
    inst2 = LK.getLocalProcDefinition(gd, ld, pr2.definition)
    @test inst2 !== inst && inst2 !== pr2.definition
    @test ld.thread_local_definitions.definition === pr2.definition &&
        ld.thread_local_definitions.next.definition === def
end

@testset "THR-T14 r03: the guards of getLocalProcDefinition" begin
    db, gd, ld = _gd_ld()
    # since THR-T15 the test is `P_THREAD_LOCAL` alone (pl-wam.h getProcDefinition): `setThreadLocalDefinition!` makes the vector with the flag, so a
    # thread-local predicate always has one; a predicate that is thread-local only by its flag has none and is not asked
    pr = _tl_pred(db, ld, "t14c"; vec=false)
    @test pr.definition.local_ === nothing && (pr.definition.flags & LK.P_THREAD_LOCAL) != 0
    @test LK.getProcDefinitionForThread(pr.definition, ld.thread_info.pl_tid) === nothing
    @test ld.thread_local_definitions === nothing
    pm = _tl_pred(db, ld, "t14c2")                          # the switch makes the vector
    @test pm.definition.local_ !== nothing && (pm.definition.flags & LK.P_THREAD_LOCAL) != 0
    @test LK.getLocalProcDefinition(gd, ld, pm.definition) !== pm.definition
    # a vector, but not thread-local: its own definition
    pd = _rproc(db, _rf("t14d", _rg(1)))
    @test LK.setDynamicDefinition!(pd.definition, true)
    pd.definition.local_ = LK.new_ldef_vector(_R)
    @test (pd.definition.flags & LK.P_THREAD_LOCAL) == 0
    @test LK.getLocalProcDefinition(gd, ld, pd.definition) === pd.definition
    # the chain holds only the predicate whose instance was made above (pm: a cell per localised predicate, none for the flag-only `pr`
    # that was never asked, none for the non-thread-local `pd`)
    @test ld.thread_local_definitions !== nothing &&
        ld.thread_local_definitions.definition === pm.definition &&
        ld.thread_local_definitions.next === nothing
end

@testset "THR-T14 r04: two threads, each its own instance and clauses (pl-wam.c:1706, 1719)" begin
    db, gd, ld = _gd_ld()
    pr = _tl_pred(db, ld, "t14e")
    def = pr.definition
    i1 = _spawn(gd, ld, "t14w1")
    i2 = _spawn(gd, ld, "t14w2")
    t1, t2 = LK._thread_ld(ld, i1), LK._thread_ld(ld, i2)
    @test t1 !== nothing && t2 !== nothing && i1.pl_tid != i2.pl_tid &&
        i1.pl_tid != ld.thread_info.pl_tid
    @test LK.getProcDefinitionForThread(def, i1.pl_tid) === nothing &&
        LK.getProcDefinitionForThread(def, i2.pl_tid) === nothing
    d0 = LK.getLocalProcDefinition(gd, ld, def)
    d1 = LK.getLocalProcDefinition(gd, t1, def)
    d2 = LK.getLocalProcDefinition(gd, t2, def)
    _diag("r04 w1", i1)
    _diag("r04 w2", i2)
    @test d0 !== d1 && d1 !== d2 && d0 !== d2 && all(d -> d !== def, (d0, d1, d2))
    @test LK.getLocalProcDefinition(gd, t1, def) === d1 &&
        LK.getLocalProcDefinition(gd, t2, def) === d2
    @test LK.getProcDefinitionForThread(def, i1.pl_tid) === d1 &&
        LK.getProcDefinitionForThread(def, i2.pl_tid) === d2
    @test LK.getProcDefinitionForThread(def, ld.thread_info.pl_tid) === d0
    @test _slot(def.local_, i1.pl_tid) === d1 && _slot(def.local_, i2.pl_tid) === d2
    @test t1.thread_local_definitions.definition === def &&
        t2.thread_local_definitions.definition === def
    @test t1.thread_local_definitions !== t2.thread_local_definitions
    # a clause added to the instance of one thread is not seen by the others, nor by the predicate's own list
    _add_to!(db, pr, d1, "t14e", 11)
    _add_to!(db, pr, d1, "t14e", 12)
    _add_to!(db, pr, d2, "t14e", 21)
    @test _ncl(d0) == 0 && _ncl(d1) == 2 && _ncl(d2) == 1 && _ncl(def) == 0
    @test d1.impl_clauses.first_clause !== d2.impl_clauses.first_clause &&
        d0.impl_clauses.first_clause === nothing
    @test _release(ld, "t14w1") && _release(ld, "t14w2") && _ended(i1) && _ended(i2)
end

@testset "THR-T14 r05: `\$local_definitions`/2 (swipl 10.1.20: [main-2,w1-1,w4-3]; a call on a dynamic predicate fails)" begin
    db, gd, ld = _gd_ld()
    pr = _tl_pred(db, ld, "t14f")
    def = pr.definition
    head = _rf("t14f", _vv())
    @test _ldefs(ld, head) isa _R && lk_eq(_ldefs(ld, head), _rnil())              # no instance yet: []
    d0 = LK.getLocalProcDefinition(gd, ld, def)
    @test lk_eq(_ldefs(ld, head), _rnil())                                          # an instance without clauses is left out
    i1 = _spawn(gd, ld, "t14w1")
    i2 = _spawn(gd, ld, "t14w2")
    i3 = _spawn(gd, ld, "t14w3")
    i4 = _spawn(gd, ld, "t14w4")
    d1 = LK.getLocalProcDefinition(gd, LK._thread_ld(ld, i1), def)
    LK.getLocalProcDefinition(gd, LK._thread_ld(ld, i3), def)                      # w3 called p(_): an instance, no clauses
    d4 = LK.getLocalProcDefinition(gd, LK._thread_ld(ld, i4), def)
    _add_to!(db, pr, d0, "t14f", 1)
    _add_to!(db, pr, d0, "t14f", 2)
    _add_to!(db, pr, d1, "t14f", 3)
    for n in 4:6
        _add_to!(db, pr, d4, "t14f", n)
    end
    @test lk_eq(_ldefs(ld, head), _pairs(("main", 2), ("t14w1", 1), ("t14w4", 3)))
    @test lk_eq(
        _ldefs(ld, _rf(":", _rs("user"), head)),
        _pairs(("main", 2), ("t14w1", 1), ("t14w4", 3))
    )
    # a dynamic predicate that is not thread-local, an undefined one, an unbound head: the call fails
    pd = _rproc(db, _rf("t14g", _rg(1)))
    @test LK.setDynamicDefinition!(pd.definition, true)
    @test _ldefs(ld, _rf("t14g", _vv())) === nothing
    @test _ldefs(ld, _rf("t14_nosuch", _vv())) === nothing
    @test _ldefs(ld, _vv()) === nothing
    # a thread-local predicate without a vector: []
    _tl_pred(db, ld, "t14h"; vec=false)
    @test lk_eq(_ldefs(ld, _rf("t14h", _vv())), _rnil())
    # swipl's script emptied the main thread's instance (`retractall(p(_))`: `[w1-1,w4-3]`) BEFORE the joins, and answered `[]` after them;
    # the main thread's two clauses are what the rows above left, so the kernel does the same step first (`destroyLocalDefinition`,
    # the instance's clauses gone, as the retract leaves an instance without clauses, which `$local_definitions/2` omits)
    LK.destroyLocalDefinition(gd, def, ld.thread_info.pl_tid)
    @test lk_eq(_ldefs(ld, head), _pairs(("t14w1", 1), ("t14w4", 3)))
    for a in ("t14w1", "t14w2", "t14w3", "t14w4")
        @test _release(ld, a)
    end
    @test all(_ended, (i1, i2, i3, i4))
    # the threads are joined: nothing is left (swipl: `[]`)
    @test lk_eq(_ldefs(ld, head), _rnil())
end

@testset "THR-T14 r06: cleanup when a thread ends (cleanupLocalDefinitions from freePrologThread!, pl-thread.c:8131)" begin
    db, gd, ld = _gd_ld()
    pr = _tl_pred(db, ld, "t14i")
    pr2 = _tl_pred(db, ld, "t14j")
    def, def2 = pr.definition, pr2.definition
    aliases = ["t14x$i" for i in 1:7]
    infos = [_spawn(gd, ld, a) for a in aliases]
    for (k, i) in enumerate(infos)
        _diag("r06 w$k", i)
    end
    tlds = [LK._thread_ld(ld, i) for i in infos]
    tids = [i.pl_tid for i in infos]
    @test all(!isnothing, tlds) && allunique(tids)
    # a block of a range no thread has used is made when the first thread of it localises
    @test (@atomic def.local_.blocks[LK.MSB(maximum(tids)) + 1].v) === nothing ||
        LK.MSB(maximum(tids)) <= 2
    insts = [LK.getLocalProcDefinition(gd, t, def) for t in tlds]
    insts2 = [LK.getLocalProcDefinition(gd, t, def2) for t in tlds]
    @test (@atomic def.local_.blocks[LK.MSB(maximum(tids)) + 1].v) !== nothing
    @test allunique(vcat(insts, insts2)) && all(i -> (i.flags & LK.P_LOCALISED) != 0, insts)
    for (k, tid) in enumerate(tids)
        @test _slot(def.local_, tid) === insts[k] &&
            LK.getProcDefinitionForThread(def2, tid) === insts2[k]
        @test tlds[k].thread_local_definitions.definition === def2 &&
            tlds[k].thread_local_definitions.next.definition === def
    end
    _add_to!(db, pr, insts[1], "t14i", 1)
    @test _ncl(insts[1]) == 1
    # thread 1 ends: its instances are gone, the others stay
    @test _release(ld, aliases[1]) && _ended(infos[1])
    @test tlds[1].thread_local_definitions === nothing
    @test LK.getProcDefinitionForThread(def, tids[1]) === nothing &&
        LK.getProcDefinitionForThread(def2, tids[1]) === nothing
    # destroyLocalDefinition erased its clause; clause GC finishes the instance (destroyDefinition, delayedDestroyDefinition)
    @test _ncl(insts[1]) == 0 && (insts[1].flags & LK.P_ERASED) != 0
    @test insts[1].impl_clauses.first_clause !== nothing &&
        haskey(gd.procedures_dirty, insts[1])
    LK.pl_garbage_collect_clauses!(gd, ld)
    @test insts[1].impl_clauses.first_clause === nothing &&
        !haskey(gd.procedures_dirty, insts[1])
    for k in 2:7
        @test LK.getProcDefinitionForThread(def, tids[k]) === insts[k] &&
            tlds[k].thread_local_definitions !== nothing
    end
    for k in 2:7
        @test _release(ld, aliases[k]) && _ended(infos[k])
        @test tlds[k].thread_local_definitions === nothing
        @test LK.getProcDefinitionForThread(def, tids[k]) === nothing &&
            LK.getProcDefinitionForThread(def2, tids[k]) === nothing
    end
    # a thread that localised nothing: an empty chain, nothing to destroy
    i = _spawn(gd, ld, "t14y")
    t = LK._thread_ld(ld, i)
    @test t.thread_local_definitions === nothing
    @test _release(ld, "t14y") && _ended(i) && t.thread_local_definitions === nothing
end

@testset "THR-T14 r07: unregisterLocalDefinition and cleanupLocalDefinitions on a chain (pl-thread.c:8006, 8131)" begin
    db, gd, ld = _gd_ld()
    prs = [_tl_pred(db, ld, "t14k$i") for i in 1:3]
    insts = [LK.getLocalProcDefinition(gd, ld, p.definition) for p in prs]
    ch = ld.thread_local_definitions
    @test ch.definition === prs[3].definition && ch.next.definition === prs[2].definition &&
        ch.next.next.definition === prs[1].definition
    LK.unregisterLocalDefinition(prs[2].definition, ld)
    @test ch.definition === prs[3].definition && ch.next.definition === nothing &&
        ch.next.next.definition === prs[1].definition
    LK.unregisterLocalDefinition(prs[2].definition, ld)                              # twice: nothing left to clear
    LK.unregisterLocalDefinition(_rproc(db, _rf("t14_none", _rg(1))).definition, ld) # not in the chain: nothing happens
    @test ch.definition === prs[3].definition &&
        ch.next.next.definition === prs[1].definition
    for (k, inst) in enumerate(insts)
        _add_to!(db, prs[k], inst, "t14k$k", k)
    end
    LK.cleanupLocalDefinitions(gd, ld)
    @test ld.thread_local_definitions === nothing
    @test LK.getProcDefinitionForThread(prs[1].definition, ld.thread_info.pl_tid) ===
        nothing
    @test LK.getProcDefinitionForThread(prs[3].definition, ld.thread_info.pl_tid) ===
        nothing
    @test LK.getProcDefinitionForThread(prs[2].definition, ld.thread_info.pl_tid) ===
        insts[2]    # skipped: its cell was cleared
    @test _ncl(insts[1]) == 0 && _ncl(insts[3]) == 0 && _ncl(insts[2]) == 1
end

@testset "THR-T14 r08: destroyLocalDefinitions empties the vector (pl-thread.c:8045)" begin
    db, gd, ld = _gd_ld()
    pr = _tl_pred(db, ld, "t14m")
    def = pr.definition
    me = ld.thread_info.pl_tid
    i1 = _spawn(gd, ld, "t14w1")
    t1 = LK._thread_ld(ld, i1)
    d0 = LK.getLocalProcDefinition(gd, ld, def)
    d1 = LK.getLocalProcDefinition(gd, t1, def)
    _add_to!(db, pr, d0, "t14m", 1)
    _add_to!(db, pr, d1, "t14m", 2)
    v = def.local_
    @test v !== nothing &&
        lk_eq(_ldefs(ld, _rf("t14m", _vv())), _pairs(("main", 1), ("t14w1", 1)))
    @test LK.destroyLocalDefinitions(gd, ld, def) === nothing
    @test def.local_ === nothing
    @test all(b -> (@atomic b.v) === nothing, v.blocks)                             # free_ldef_vector dropped every block
    @test LK.getProcDefinitionForThread(def, me) === nothing &&
        LK.getProcDefinitionForThread(def, i1.pl_tid) === nothing
    @test t1.thread_local_definitions.definition === nothing                        # unregistered in the chain of a thread that has local data
    # the record of thread 1 names its engine since a thread was made from it (`_set_main_engine!`; pl-thread.c
    # initPrologThreads: `info->thread_data = &PL_local_data`), so its cell is found too
    @test gd.thread.infos[1].thread_data === ld
    @test ld.thread_local_definitions.definition === nothing
    @test LK.cleanupLocalDefinitions(gd, ld) === nothing &&
        ld.thread_local_definitions === nothing   # the cleared cell is skipped
    @test _ncl(d0) == 0 && _ncl(d1) == 0                                          # destroyLocalDefinition erased the clauses of both
    # no vector left: the predicate is destroyed, and `getLocalProcDefinition` is not asked of it (upstream's test is the flag alone, pl-wam.h; the
    # thread-local flag stays, so the call would reach `localDefinition` with no vector, as a C dereference of NULL)
    @test lk_eq(_ldefs(ld, _rf("t14m", _vv())), _rnil())
    @test LK.destroyLocalDefinitions(gd, ld, def) === nothing && def.local_ === nothing  # a second call: nothing to do
    # the thread that held an instance ends: its chain holds a cleared cell and is dropped
    @test _release(ld, "t14w1") && _ended(i1) && t1.thread_local_definitions === nothing
    # a thread that has ended before the destroy: no chain to unregister from
    pr2 = _tl_pred(db, ld, "t14n")
    i2 = _spawn(gd, ld, "t14w2")
    t2 = LK._thread_ld(ld, i2)
    LK.getLocalProcDefinition(gd, t2, pr2.definition)
    tid2 = i2.pl_tid
    @test _release(ld, "t14w2") && _ended(i2)
    @test LK.getProcDefinitionForThread(pr2.definition, tid2) === nothing
    @test LK.destroyLocalDefinitions(gd, ld, pr2.definition) === nothing &&
        pr2.definition.local_ === nothing
end

# THR-T14FIX: the CI failure "supervisor_crefs: the running supervisor of $thread_init is not in its wrapper chain" (tid 3, test_thr_t14_class_a_swipl.jl r05) and the
# mutation baselines that died in r04: threads that first call a predicate each run `S_VIRGIN`; `setDefaultSupervisor` made the supervisor with no lock, so the later
# store replaced the code an earlier thread was already running, and that thread's `S_TRUSTME` looked its table up in `def.codes_crefs`. pl-supervisor.c:494-507 holds
# PL_LOCK(L_PREDICATE) for the body; these rows pin the lock (deterministically: the lock is held, a task is seen waiting on it) and the lookup that found nothing.
@testset "THR-T14FIX r07: setDefaultSupervisor holds L_PREDICATE (pl-supervisor.c:494-507)" begin
    db, gd, ld = _gd_ld()
    was = gd.thread_enabled
    gd.thread_enabled = true
    _radd!(db, _rf("t14s", _rg(1)))
    def = _rproc(db, _rf("t14s", _rg(1))).definition
    virgin = def.code_data.virgin
    @test def.codes === virgin
    lk = gd.mutexes[LK.L_PREDICATE + 1]
    LK.PL_LOCK(gd, LK.L_PREDICATE)
    c0 = lk.collisions
    t = Threads.@spawn LK.setDefaultSupervisor(gd, def)
    # the task waits for the lock (its collision is counted) and has installed nothing while the lock is held here
    @test timedwait(() -> lk.collisions > c0, 60.0) === :ok
    @test !istaskdone(t) && def.codes === virgin
    LK.PL_UNLOCK(gd, LK.L_PREDICATE)
    @test fetch(t) === true
    @test def.codes !== virgin && lk_lock_free(gd, LK.L_PREDICATE)
    # a second call from the thread that lost the race finds the same code and keeps it
    first = def.codes
    @test LK.setDefaultSupervisor(gd, def) && def.codes === first
    @test LK.supervisor_crefs(gd, def, first) === def.codes_crefs
    # a supervisor that is no longer `def.codes` lingers with its table: a thread that still runs it finds its clauses (S13PIN10)
    firstrefs = def.codes_crefs
    _radd!(db, _rf("t14s", _rg(2)))
    LK.freeCodesDefinition!(gd, def, true)
    @test LK.setDefaultSupervisor(gd, def) && def.codes !== first
    @test LK.supervisor_crefs(gd, def, first) === firstrefs !== def.codes_crefs
    # code that never was this predicate's supervisor has none
    err = try
        LK.supervisor_crefs(gd, def, copy(first))
        nothing
    catch e
        e
    end
    @test err isa ErrorException && occursin("is not in its wrapper chain", err.msg)
    gd.thread_enabled = was
end
