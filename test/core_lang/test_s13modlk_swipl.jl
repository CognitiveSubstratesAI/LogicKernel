# ORIGINAL: LK-ONLY — the locks of a module (S13MODLK): `LOCKMODULE`, `L_OP`, `L_MODULE` and the lock of the export table, with the types
# `key_order` and `name_table` of src/pl-incl.jl (pl-modul.c, pl-op.c, pl-srcfile.c, pl-proc.c; swipl-devel 18168e629eab).
# allow-new-artifact: S13MODLK, the test of the locks its three commits added
# test/core_lang/test_s13modlk_swipl.jl
#   * Oracle (ml rows): the goals `rN(R)` of `_ML_PROGRAM`; the answers in `_ML_ROWS` are those of the pin's swipl (10.1.20, three runs of
#     r1-r4, all the same).
#   * A WRITER WAITS: this task holds the lock, a second task runs the operation. A `counting_mutex` counts the collision, so the wait is
#     seen; what the operation would change is read while the lock is held and again when the operation ended.
#   * A READER DOES NOT: this task holds all four locks while a second task reads.
#   * `key_order` alone: growth, `filter!`, `empty!`, an enumeration with additions in it, a copy.
#   * Every wait is bounded (`timedwait`). The expected values outside the ml rows are derived from the C.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only, S13MODLK); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-incl.jl, src/pl-modul.jl, src/pl-op.jl, src/pl-proc.jl, src/pl-srcfile.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _ML = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _ML_KEY = Tuple{UInt64, Int}

const _ML_PROGRAM = raw"""
:- dynamic en_1/1.
en_1(1).
:- dynamic ml_src:en_2/1.
ml_src:en_2(1).
name_(P, I, N) :- atomic_list_concat([P, I], '_', N).
join(Id) :- thread_join(Id, S), ( S == true -> true ; throw(S) ).
threads(N, G) :- findall(Id, ( between(1, N, T), thread_create(call(G, T), Id, []) ), Ids), forall(member(Id, Ids), join(Id)).
% four threads export predicates of their own from one module: no export is lost, none is there twice
exp(M, T) :- name_(x, T, P), forall(between(1, 100, I), ( name_(P, I, N), M:export(M:N/1) )).
r1(C-D) :- threads(4, exp(modlk1)), module_property(modlk1, exports(L)), length(L, C), sort(L, L1), length(L1, D).
% four threads define operators of their own in one module
ops(M, T) :- name_(o, T, P), forall(between(1, 100, I), ( name_(P, I, N), op(200, xfx, M:N) )).
r2(C) :- threads(4, ops(modlk2)), findall(N, ( current_op(200, xfx, modlk2:N), sub_atom(N, 0, _, _, o_) ), L), sort(L, L1), length(L1, C).
% the exports are read while another thread adds to them
look(0) :- !.
look(K) :- module_property(modlk3, exports(L)), length(L, C), sort(L, L1), length(L1, C), K1 is K-1, look(K1).
r3(ok) :- modlk3:export(modlk3:first/1), thread_create(exp(modlk3, 1), Id, []), look(50), join(Id).
% a stream names a module
r4(ok) :- current_output(S), '$current_source_module'(O), '$set_source_module'(S), '$current_source_module'(N), '$set_source_module'(O), N == S.

c1 :- r1(R), R == 400-400.
c2 :- r2(R), R == 400.
c3 :- r3(R), R == ok.
c4 :- r4(R), R == ok.
% a module is declared again from another file: the error leaves no lock behind, so the third call goes through
decl(F, Redefine) :- '$declare_module'(modlk4, user, user, F, 1, Redefine).
r5(E-L) :- '$current_source_module'(O), decl('/modlk_a.pl', false), modlk4:export(modlk4:p/1), catch(decl('/modlk_b.pl', false), error(E, _), true),
    decl('/modlk_b.pl', true), '$set_source_module'(O), module_property(modlk4, exports(L)).
c5 :- r5(R), R == permission_error(redefine, module, modlk4)-[].
"""

const _ML_ROWS = [
    ("c1", "400-400"), ("c2", "400"), ("c3", "ok"), ("c4", "ok"),
    ("c5", "permission_error(redefine, module, modlk4)-[]")
]

function _ml_load()
    f = joinpath(realpath(mktempdir()), "s13modlk.pl")
    write(f, _ML_PROGRAM)
    gd = LK.PL_global_data{_ML}()
    ld = LK.PL_local_data{_ML}(gd)
    ld.GD = gd
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("the consult failed")
    gd.thread_enabled = true                            # `PL_LOCK` takes the L_* mutexes
    return gd, ld
end

"A database without a program, its L_* mutexes in use."
function _ml_db()
    gd = LK.PL_global_data{_ML}()
    gd.thread_enabled = true
    return gd
end

_ml_sym(name) = lk_sym(_ML, Symbol(name))
_ml_key(name, arity) = (LK.sym_key(_ml_sym(name)), arity)

function _ml_holds(gd, ld, name)
    proc = LK.isCurrentProcedure(LK.sym_key(_ml_sym(name)), 0, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc,
        LK.PL_new_term_ref(ld)
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

"""
Hold a counted mutex `cm` with `take()`, run `f()` on another task until it collides with it, read `state()`, `release()`. Answers
(whether it collided, `state()` while the mutex was held, whether `f()` ended, `state()` then).
"""
function _ml_collide(f, cm, take, release, state; bound=60.0)
    local task, seen, held
    n = cm.collisions
    take()
    try
        task = Threads.@spawn f()
        seen = timedwait(() -> cm.collisions > n, bound; pollint=0.01) === :ok
        held = state()
    finally
        release()
    end
    done = timedwait(() -> istaskdone(task), bound; pollint=0.01) === :ok
    done && fetch(task)                                 # an exception of `f()` is an error here
    return seen, held, done, state()
end
_ml_module(f, m, state) =
    _ml_collide(f, m.mutex, () -> LK.LOCKMODULE(m), () -> LK.UNLOCKMODULE(m), state)
_ml_global(f, gd, id, state) = _ml_collide(
    f, gd.mutexes[id + 1], () -> LK.PL_LOCK(gd, id), () -> LK.PL_UNLOCK(gd, id), state
)

"""
Hold the lock of the export table of `m` while `f()` runs on another task. Answers (whether `f()` ended or changed `state()` in the
second it was given, whether it ended after the release).
"""
function _ml_table(f, m, state)
    local task, early
    before = state()
    lock(m.public_.lock)
    try
        started = Threads.Event()
        task = Threads.@spawn (notify(started); f())
        wait(started)
        early =
            timedwait(() -> istaskdone(task) || state() !== before, 1.0; pollint=0.01) ===
            :ok
    finally
        unlock(m.public_.lock)
    end
    done = timedwait(() -> istaskdone(task), 60.0; pollint=0.01) === :ok
    done && fetch(task)
    return early, done
end

_ml_reload(m) = LK.m_reload{_ML}(m, Dict{_ML_KEY, LK.Procedure{_ML}}(), _ML_KEY[])

# ── the mutex of a module ───────────────────────────────────────────────────────────────────────

@testset "s13modlk importDefinitionModule waits for the mutex of the module (pl-proc.c:351)" begin
    gd, ld = _ml_load()
    m = LK.lookupModule(gd, _ml_sym("ml1"))
    def = LK.isCurrentProcedure(_ml_key("en_1", 1)..., LK.MODULE_user(gd)).definition
    look() = LK.isCurrentProcedure(_ml_key("en_1", 1)..., m)
    seen, held, done, after = _ml_module(
        () -> LK.importDefinitionModule(gd, ld, m, def, 0), m, look
    )
    @test seen && held === nothing
    @test done && after !== nothing && after.definition === def
    @test m.mutex.lock_count == 0
end

@testset "s13modlk autoImport waits for the mutex of the module (pl-proc.c:2903)" begin
    gd, ld = _ml_load()
    m = LK.lookupModule(gd, _ml_sym("ml1"))
    def = LK.isCurrentProcedure(_ml_key("en_1", 1)..., LK.MODULE_user(gd)).definition
    proc = LK.lookupProcedure(_ml_sym("en_1"), 1, m)
    own = proc.definition
    seen, held, done, after = _ml_module(
        () -> LK.autoImport(gd, _ml_sym("en_1"), 1, m), m, () -> proc.definition
    )
    @test seen && held === own && own !== def
    @test done && after === def
    @test m.mutex.lock_count == 0
end

@testset "s13modlk import_ waits for the mutex of the destination (pl-modul.c:1703)" begin
    gd, ld = _ml_load()
    m = LK.MODULE_user(gd)                              # no frame runs: the context module is `user`
    def = LK.isCurrentProcedure(
        _ml_key("en_2", 1)..., LK.lookupModule(gd, _ml_sym("ml_src"))
    ).definition
    own = LK.lookupProcedure(_ml_sym("en_2"), 1, m)     # there and not defined: `import_` links it
    odef = own.definition
    pred = LK.PL_new_term_ref(ld)
    LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits("ml_src:en_2/1")), pred) ||
        error("read failed")
    seen, held, done, after = _ml_module(
        () -> LK.import_(gd, ld, pred, 0), m, () -> own.definition
    )
    @test seen && held === odef && odef !== def
    @test done && after === def
    @test ((@atomic own.flags) & LK.PROC_IMPORTED) != 0
    @test m.mutex.lock_count == 0
end

@testset "s13modlk fixExportModule waits for the mutex of the module" begin
    gd = _ml_db()
    m = LK.lookupModule(gd, _ml_sym("ml1"))
    proc = LK.lookupProcedure(_ml_sym("p"), 1, m)
    old = proc.definition
    new = LK.lookupProcedure(_ml_sym("p"), 1, LK.MODULE_user(gd)).definition
    seen, held, done, after = _ml_module(
        () -> LK.fixExportModule(gd, m, old, new), m, () -> proc.definition
    )
    @test seen && held === old
    @test done && after === new && new.shared == 2
end

@testset "s13modlk fix_module waits for the mutex of the module (pl-srcfile.c:1445)" begin
    gd = _ml_db()
    m = LK.lookupModule(gd, _ml_sym("ml1"))
    for i in 1:3
        LK.exportProcedure(m, LK.lookupProcedure(_ml_sym("p$i"), i, m))
    end
    r = _ml_reload(m)
    r.public_[_ml_key("p2", 2)] = LK.lookupProcedure(_ml_sym("p2"), 2, m)
    seen, held, done, after = _ml_module(
        () -> LK.fix_module(m, r), m, () -> collect(m.public_order)
    )
    @test seen && held == [_ml_key("p1", 1), _ml_key("p2", 2), _ml_key("p3", 3)]
    @test done && after == [_ml_key("p2", 2)]
    @test collect(keys(m.public_)) == after
    @test m.mutex.lock_count == 0
end

# ── L_OP ────────────────────────────────────────────────────────────────────────────────────────

@testset "s13modlk defOperator! waits for L_OP (pl-op.c:162)" begin
    gd, ld = _ml_load()
    m = LK.lookupModule(gd, _ml_sym("ml1"))
    s = _ml_sym("ml_op")
    look() = LK.currentOperator(gd, m, s, LK.OP_INFIX)
    seen, held, done, after = _ml_global(
        () -> LK.defOperator!(gd, ld, m, s, LK.OP_XFX, Int16(200), true), gd, LK.L_OP, look
    )
    @test seen && held[1] === false
    @test done && after === (true, LK.OP_XFX, Int16(200))
    @test gd.mutexes[LK.L_OP + 1].lock_count == 0
end

# ── L_MODULE ────────────────────────────────────────────────────────────────────────────────────

@testset "s13modlk lookupModule takes L_MODULE to create a module, not to find one (pl-modul.c:136)" begin
    gd = _ml_db()
    name = _ml_sym("ml_new")
    seen, held, done, after = _ml_global(
        () -> LK.lookupModule(gd, name), gd, LK.L_MODULE,
        () -> LK.isCurrentModule(gd.modules, name)
    )
    @test seen && held === nothing
    @test done && after !== nothing && lk_eq(after.atom, name)
    @test LK.lookupModule(gd, name) === after
    @test gd.mutexes[LK.L_MODULE + 1].lock_count == 0
end

@testset "s13modlk declareModule waits for L_MODULE and clears the exports (pl-modul.c:1295)" begin
    gd, ld = _ml_load()
    m = LK.lookupModule(gd, _ml_sym("ml1"))
    LK.exportProcedure(m, LK.lookupProcedure(_ml_sym("p"), 1, m))
    sf = LK.lookupSourceFile(gd, _ml_sym("/ml1.pl"), true)
    source = ld.modules_source
    seen, held, done, after = _ml_global(
        () -> LK.declareModule(gd, ld, m.atom, nothing, nothing, sf, 7, true),
        gd, LK.L_MODULE,
        () -> (m.file, m.line_no, length(m.public_), length(m.public_order))
    )
    ld.modules_source = source
    @test seen && held[1] == 0 && held[3:4] == (1, 1)
    @test done && after == (sf.index, 7, 0, 0)
    # `abolishProcedure!` took L_PREDICATE under L_MODULE, and gave it back
    @test all(gd.mutexes[i + 1].lock_count == 0 for i in (LK.L_MODULE, LK.L_PREDICATE))
end

@testset "s13modlk delAllModulesSourceFile__unlocked waits for L_MODULE (pl-srcfile.c:523)" begin
    gd = _ml_db()
    m = LK.lookupModule(gd, _ml_sym("ml1"))
    LK.exportProcedure(m, LK.lookupProcedure(_ml_sym("p"), 1, m))
    sf = LK.lookupSourceFile(gd, _ml_sym("/ml1.pl"), true)
    m.file = sf.index
    LK.addModuleSourceFile(sf, m)
    seen, held, done, after = _ml_global(
        () -> LK.delAllModulesSourceFile__unlocked(gd, sf), gd, LK.L_MODULE,
        () -> (m.file, length(m.public_), length(m.public_order))
    )
    @test seen && held == (sf.index, 1, 1)
    @test done && after == (0, 0, 0)
end

@testset "s13modlk fixExport waits for L_MODULE" begin
    gd = _ml_db()
    m = LK.lookupModule(gd, _ml_sym("ml1"))
    proc = LK.lookupProcedure(_ml_sym("p"), 1, m)
    old = proc.definition
    new = LK.lookupProcedure(_ml_sym("p"), 1, LK.MODULE_user(gd)).definition
    seen, held, done, after = _ml_global(
        () -> LK.fixExport(gd, old, new), gd, LK.L_MODULE, () -> proc.definition
    )
    @test seen && held === old
    @test done && after === new
end

# ── the lock of the export table ────────────────────────────────────────────────────────────────

@testset "s13modlk exportProcedure: the entry and its place in the order are one step" begin
    gd = _ml_db()
    m = LK.lookupModule(gd, _ml_sym("ml1"))
    proc = LK.lookupProcedure(_ml_sym("p"), 1, m)
    early, done = _ml_table(
        () -> LK.exportProcedure(m, proc), m, () -> length(m.public_order)
    )
    @test !early && done
    @test collect(m.public_order) == [_ml_key("p", 1)] && LK.isPublicModule(m, proc)
    LK.exportProcedure(m, proc)                         # again: it keeps its place
    @test length(m.public_order) == 1 && length(m.public_) == 1
end

@testset "s13modlk fix_module holds the lock of the export table while it filters" begin
    gd = _ml_db()
    m = LK.lookupModule(gd, _ml_sym("ml1"))
    proc = LK.lookupProcedure(_ml_sym("p"), 1, m)
    LK.exportProcedure(m, proc)
    r = _ml_reload(m)
    r.public_[_ml_key("p", 1)] = proc                   # nothing to delete: only the order is written
    early, done = _ml_table(
        () -> LK.fix_module(m, r), m, () -> (@atomic m.public_order.log)
    )
    @test !early && done
    @test collect(m.public_order) == [_ml_key("p", 1)]
end

@testset "s13modlk tasks that export from one module lose none" begin
    gd = _ml_db()
    m = LK.lookupModule(gd, _ml_sym("ml1"))
    procs = [LK.lookupProcedure(_ml_sym("p$i"), 1, m) for i in 1:400]
    tasks = [
        Threads.@spawn(foreach(p -> LK.exportProcedure(m, p), procs[k:4:end])) for k in 1:4
    ]
    foreach(fetch, tasks)
    names = collect(m.public_order)
    @test length(names) == 400 && length(m.public_) == 400
    @test Set(names) == Set(keys(m.public_))
end

# ── a read takes none of them ───────────────────────────────────────────────────────────────────

@testset "s13modlk a read takes none of the four locks" begin
    gd, ld = _ml_load()
    m = LK.lookupModule(gd, _ml_sym("ml1"))
    proc = LK.lookupProcedure(_ml_sym("p"), 1, m)
    LK.exportProcedure(m, proc)
    s = _ml_sym("ml_op")
    LK.defOperator!(gd, ld, m, s, LK.OP_XFX, Int16(200), true)
    look() = (
        LK.isCurrentProcedure(_ml_key("p", 1)..., m), LK.isPublicModule(m, proc),
        collect(m.public_order), LK.currentOperator(gd, m, s, LK.OP_INFIX),
        LK.lookupModule(gd, m.atom),
        LK.unify_export_list(ld, LK.PL_new_term_ref(ld), m)
    )
    want = look()                                       # compiled before the wait
    @test want == (
        proc, true, [_ml_key("p", 1)], (true, LK.OP_XFX, Int16(200)), m, true
    )
    LK.PL_LOCK(gd, LK.L_MODULE)
    LK.PL_LOCK(gd, LK.L_OP)
    LK.LOCKMODULE(m)
    lock(m.public_.lock)
    try
        task = Threads.@spawn look()
        @test timedwait(() -> istaskdone(task), 30.0; pollint=0.01) === :ok
        @test istaskdone(task) && fetch(task) == want
    finally
        unlock(m.public_.lock)
        LK.UNLOCKMODULE(m)
        LK.PL_UNLOCK(gd, LK.L_OP)
        LK.PL_UNLOCK(gd, LK.L_MODULE)
    end
end

# ── `key_order` and `empty!` of a `name_table` ──────────────────────────────────────────────────

@testset "s13modlk key_order keeps the order when it grows" begin
    o = LK.key_order{Int}()
    @test isempty(o) && length(o) == 0 && collect(o) == Int[]
    for n in 1:100                                      # 16, 32 and 64 are the full ones
        @test push!(o, 1000 - n) === o
        @test length(o) == n && !isempty(o)
        n in (15, 16, 17, 32, 33, 100) && @test collect(o) == [1000 - i for i in 1:n]
    end
    @test eltype(o) === Int && collect(o) isa Vector{Int}
end

@testset "s13modlk key_order: filter! and empty!" begin
    o = LK.key_order{Int}()
    foreach(i -> push!(o, i), 1:40)
    begun = iterate(o)                                  # an enumeration that began before
    @test filter!(iseven, o) === o
    @test collect(o) == collect(2:2:40)
    push!(o, 41)
    @test collect(o) == [collect(2:2:40); 41]
    @test empty!(o) === o
    @test isempty(o) && collect(o) == Int[]
    push!(o, 7)
    @test collect(o) == [7]
    rest = Int[]
    while begun !== nothing
        push!(rest, begun[1])
        begun = iterate(o, begun[2])
    end
    @test rest == collect(1:40)                         # it walked the keys as they were
end

@testset "s13modlk key_order is read while keys are added" begin
    o = LK.key_order{Int}()
    got = Int[]
    for i in 1:16
        push!(o, i)
    end
    for i in o                                          # the additions cross a growth and are not seen
        push!(got, i)
        push!(o, 100 + i)
    end
    @test got == collect(1:16) && length(o) == 32

    o = LK.key_order{Int}()
    stop = Threads.Atomic{Bool}(false)
    readers = [
        Threads.@spawn begin
            good = true
            while !stop[]
                good &= all(((i, x),) -> i == x, enumerate(o))
                yield()
            end
            good
        end for _ in 1:2
    ]
    for i in 1:20_000
        push!(o, i)
        i % 500 == 0 && yield()
    end
    stop[] = true
    @test all(fetch, readers)                           # each read is a beginning of the sequence
    @test collect(o) == collect(1:20_000)
end

@testset "s13modlk a copy of a key_order is its own" begin
    o = LK.key_order{Int}()
    foreach(i -> push!(o, i), 1:20)
    a, b = deepcopy((o, o))
    @test a === b && a !== o && collect(a) == collect(o)
    push!(a, 21)
    @test length(a) == 21 && length(o) == 20
end

@testset "s13modlk a name_table is emptied, and an enumeration that began goes on" begin
    t = LK.name_table{UInt64, Base.RefValue{Int}}()
    for i in 1:40
        t[UInt64(i)] = Ref(i)
    end
    got = Set{Int}()
    next = iterate(t)
    @test empty!(t) === t
    @test length(t) == 0 && get(t, UInt64(3), nothing) === nothing && iterate(t) === nothing
    while next !== nothing
        push!(got, next[1].second[])
        next = iterate(t, next[2])
    end
    @test got == Set(1:40)
    t[UInt64(3)] = Ref(33)
    @test length(t) == 1 && t[UInt64(3)][] == 33
end

# ── Prolog ──────────────────────────────────────────────────────────────────────────────────────

@testset "s13modlk Prolog threads export and define operators (swipl 10.1.20)" begin
    gd, ld = _ml_load()
    for (name, answer) in _ML_ROWS
        @testset "$name: $answer" begin
            @test _ml_holds(gd, ld, name)
        end
    end
    @test all(gd.mutexes[i + 1].lock_count == 0 for i in (LK.L_MODULE, LK.L_OP))
end
