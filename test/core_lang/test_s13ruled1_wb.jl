# ORIGINAL: LK-ONLY — rows for named divergences (`# DIVERGES:`) of the core that had no test (S13RULED1), swipl-devel af9e2e7e. No
# swipl-devel test counterpart: a row pins what the kernel does where it differs, so the expected values are written by hand; each row names
# the C place and the Julia place.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-proc.jl, src/pl-rec.jl, src/pl-trie.jl, src/pl-wrap.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "held_lock.jl"))
const _R1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _r1_new()
    gd = LK.PL_global_data{_R1}()
    return gd, LK.PL_local_data{_R1}(gd)
end

# `g_import`, `g_retract`, `g_wrap`, `g_unwrap` and `g_unwrapped` (in this order) are true in swipl 11.1.0 (af9e2e7e). `g_erase` is the kernel's own, by hand: the listener runs between the look
# at the reference and the lock, as another thread may.
const _R1_PROGRAM = raw"""
:- dynamic r1_p/1, r1_seen/1.
g_import :-
    forall(member(M, [r1_a, r1_b, r1_c]), add_import_module(r1_m, M, end)),
    catch(delete_import_module(r1_m, user), _, true),
    findall(X, ( import_module(r1_m, X), ( X == r1_a -> delete_import_module(r1_m, r1_a) ; true ) ), L),
    L == [r1_a, r1_c].
g_retract :-
    forall(member(X, [1, 2, 3]), assertz(r1_p(X))),
    findall(X, ( retract(r1_p(X)), ( X == 1 -> once(retract(r1_p(2))) ; true ) ), L),
    L == [1, 2, 3].
r1_hook(_) :- r1_seen(_), !.
r1_hook(Ref) :- assertz(r1_seen(first)), ( erase(Ref) -> assertz(r1_seen(inner)) ; true ).
g_erase :-
    recordz(r1_key, v, Ref),
    prolog_listen(erase, r1_hook),
    ( erase(Ref) -> R = yes ; R = no ),
    prolog_unlisten(erase, r1_hook),
    findall(X, r1_seen(X), L), L == [first, inner],
    R == no, \+ recorded(r1_key, v).
% a flag made between two answers is met when its bucket is still ahead: r1_fc may be in L0 or not, as in swipl
g_flags :-
    flag(r1_fb, _, 1), flag(r1_fa, _, 1),
    findall(K, ( current_flag(K), ( K == r1_fb -> flag(r1_fc, _, 1) ; true ) ), L0),
    findall(K, ( member(K, L0), atom(K), sub_atom(K, 0, _, _, r1_f) ), L),
    msort(L, S), ( S == [r1_fa, r1_fb] -> true ; S == [r1_fa, r1_fb, r1_fc] ),
    findall(K, ( current_flag(K), atom(K), sub_atom(K, 0, _, _, r1_f) ), L1), msort(L1, [r1_fa, r1_fb, r1_fc]).
r1_w(1).
g_wrap :- wrap_predicate(r1_w(_), r1_name, W, W), r1_w(X), X == 1.
g_unwrap :- unwrap_predicate(r1_w/1, r1_name).
g_unwrapped :- r1_w(X), X == 1, \+ unwrap_predicate(r1_w/1, r1_name).
"""

function _r1_load()
    gd, ld = _r1_new()
    f = joinpath(mktempdir(), "s13ruled1.pl")
    write(f, _R1_PROGRAM)
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("the consult failed")
    return gd, ld
end

_r1_proc(gd, name::Symbol, arity::Int) =
    LK.isCurrentProcedure(LK.sym_key(lk_sym(_R1, name)), arity, LK.MODULE_user(gd))

"Whether the goal `name` of the program is true (false also for an exception)."
function _r1_true(gd, ld, name::Symbol)::Bool
    proc = _r1_proc(gd, name, 0)
    proc === nothing && error("no predicate $name")
    fid = LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_ref(ld)
    rc = LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    LK.PL_discard_foreign_frame(ld, fid)
    return rc
end

"The definitions of `m` that its procedures have, each once: what `m.definitions` counts."
function _r1_definitions(m)::Int
    defs = Set{UInt64}()
    for (_, proc) in m.procedures
        def = proc.definition
        def.module_ == m.index && push!(defs, objectid(def))
    end
    return length(defs)
end

# pl-proc.c:872-880 `lookupProcedure`, :1040-1056 `unallocProcedure`; src/pl-proc.jl `_lookup_procedure_add!`
@testset "a procedure two threads made at once is counted once (pl-proc.c lookupProcedure)" begin
    gd, _ = _r1_new()
    m = LK.lookupModule(gd, lk_sym(_R1, :s13r1_race))
    name = lk_sym(_R1, :r)
    first_ = LK.lookupProcedure(name, 2, m)
    LK.lookupProcedure(lk_sym(_R1, :other), 0, m)
    preds = @atomic m.code_gc.statistics_predicates
    @test _r1_definitions(m) == 2
    @test (@atomic m.definitions) == 2

    # the second thread's part from the add on: it found no `r/2`, and the table has one now
    lost = LK.Procedure{_R1}(LK.newDefinition(name, 2, m, true), LK.PROC_PINNED, UInt32(0))
    @test (@atomic m.definitions) == 3
    @test LK._lookup_procedure_add!(m, LK.sym_key(name), 2, lost) === first_
    @test lost !== first_ && lost.definition !== first_.definition
    @test _r1_definitions(m) == 2
    @test (@atomic m.definitions) == _r1_definitions(m)
    @test (@atomic m.code_gc.statistics_predicates) == preds

    # a procedure that is added stays counted
    new = LK.Procedure{_R1}(
        LK.newDefinition(lk_sym(_R1, :r), 3, m, true), LK.PROC_PINNED, UInt32(0)
    )
    @test LK._lookup_procedure_add!(m, LK.sym_key(name), 3, new) === new
    @test (@atomic m.definitions) == _r1_definitions(m) == 3
    @test (@atomic m.code_gc.statistics_predicates) == preds + 1
end

@testset "a list or a predicate that changes between two answers (swipl 11.1.0)" begin
    gd, ld = _r1_load()
    @test _r1_true(gd, ld, :g_import)               # goes on by position: r1_b is passed over
    @test _r1_true(gd, ld, :g_retract)              # a later answer comes also for a clause that is gone
end

# pl-rec.c:2859-2885 `erase/1`; src/pl-rec.jl `pl_erase1_va`
@testset "a record that went after erase/1 looked at its reference is not erased twice" begin
    gd, ld = _r1_load()
    @test _r1_true(gd, ld, :g_erase)
end

# pl-trie.c `free_trie_node`; src/pl-trie.jl `free_trie_node`
@testset "a node that was pruned stays a node until its id is given out again" begin
    gd, ld = _r1_new()
    tr = LK.trie_create(_R1)
    LK.trie_serial!(gd, tr)
    LK.set(tr, LK.TRIE_CONCURRENT)                  # as trie_new/1: every node is an individual one
    function insert(name)
        t = LK.PL_new_term_refs(ld, 2)
        LK.PL_put_atom(ld, t, lk_sym(_R1, name))
        LK.PL_put_integer(ld, t + 1, 7)
        rc, nid = LK.trie_lookup_abstract(ld, tr, 0, -(t + 1), true, nothing, nothing)
        @test rc == 1 && LK.set_trie_value(gd, ld, tr, nid, t + 1)
        return nid
    end
    insert(:r1_stays)
    nid = insert(:r1_goes)
    n = tr.nodes[nid]
    key = n.key
    @test key != 0 && tr.value_count == 2
    LK.trie_delete(gd, tr, nid, true, ld)
    @test tr.value_count == 1 && tr.free_ids == [nid]
    @test tr.nodes[nid] === n && n.key == key
    @test insert(:r1_new) == nid                    # the id is given out again, with a node of its own
    @test tr.nodes[nid] !== n && isempty(tr.free_ids)
end

# pl-flag.c `pl_current_flag`; src/pl-flag.jl `pl_current_flag`
@testset "current_flag/1 answers every flag once, also when one is made between two answers" begin
    gd, ld = _r1_load()
    @test _r1_true(gd, ld, :g_flags)
end

# pl-rec.c `ext_size`; src/pl-rec.jl `ext_size`
@testset "a size of an external record above typemax(Int) is refused" begin
    ext(bytes) = LK.ext_size(LK.ext_reader(bytes, 1, length(bytes) + 1))
    @test ext(UInt8[0x05]) == 5
    @test ext(UInt8[fill(0xff, 8); 0x7f]) == typemax(Int)
    @test ext(UInt8[0x81; fill(0x80, 8); 0x00]) == -1      # 2^63
    @test ext(UInt8[0x81]) == -1                           # does not end inside the record
end

# pl-proc.c:341-353 `allocProcedure`, `freeOrphanProcedure`; src/pl-proc.jl `destroyVolatileProcedure`, `freeOrphanProcedure`
@testset "a procedure that was collected or freed is not used again" begin
    gd, ld = _r1_new()
    ld.GD = gd
    @atomic gd.modules.gc_sync.gc_level = LK.GC_CODE_PROCEDURE
    LK.PL_open_foreign_frame(ld)
    user = LK.MODULE_user(gd)
    name = lk_sym(_R1, :r1_stub)
    stub() = LK.resolveVolatileProcedure(gd, ld, name, 0, user)
    seen = [stub()]
    for _ in 1:3                                    # the C gives one out again from the next collection on
        @atomic ld.volatile_procedure = nothing     # the hazard
        @test LK.collectVolatileProcedures(gd, ld) == 1
        p = stub()
        @test all(q -> q !== p, seen)
        push!(seen, p)
    end
    @test length(seen) == 4
    old = seen[1]
    @test (@atomic old.flags) & LK.PROC_DESTROY != 0 && old.definition.arity == 0

    p = LK.lookupProcedure(lk_sym(_R1, :r1_orphan), 1, user)
    @atomic p.flags |= LK.PROC_ORPHAN
    LK.acquireProcedureRef(p)
    LK.acquireProcedureRef(p)
    LK.releaseProcedureRef(p)
    @test (@atomic p.flags) & LK.PROC_FREED == 0    # a clause still has it
    LK.releaseProcedureRef(p)
    @test (@atomic p.flags) & LK.PROC_FREED != 0 && p.definition.arity == 1
end

# pl-proc.c `lingerDefinition`; src/pl-proc.jl `lingerDefinition`
@testset "a definition is put on its module's lingering list under L_MISC" begin
    gd, _ = _r1_new()
    m = LK.lookupModule(gd, lk_sym(_R1, :s13r1_linger))
    def = LK.lookupProcedure(lk_sym(_R1, :l), 1, m).definition
    LK.lookupProcedure(lk_sym(_R1, :stays), 1, m)
    size0 = m.code_size
    gd.thread_enabled = true                        # PL_LOCK takes a mutex only then
    waited, _ = while_held(
        () -> LK.lingerDefinition(gd, def), gd.mutexes[LK.L_MISC + 1].mutex
    )
    @test waited
    @test m.lingering.value === def && m.lingering.next === nothing
    @test m.code_size == size0 - LK.SIZEOF_DEFINITION && (@atomic m.definitions) == 1
end
