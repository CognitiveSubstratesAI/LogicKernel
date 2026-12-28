# ORIGINAL: rows for the shared tables (`:- table p/1 as shared`) of pl-tabling.c at 18168e629eab: `get_answer_table` (:3084-3225) with
# `claim_answer_table`, `complete_answer_clause` (:12287) and `tbl_complete_answer_clause` (:12522).
#   * Oracle: each row `rN(R)` of `_SH_PROGRAM` has its answer in `_SH_ROWS`, printed by the pin's swipl (10.1.20, two identical runs); the kernel
#     proves `rN(R), R == Answer`, and so does a live swipl when it is on PATH.
#   * No oracle: st03 and st04 read the kernel's tables and its mutex; the expected values are from the C text.
#   * st05: goals whose answer depends on what ran before, each in a fresh kernel (swipl, two runs: true); st06 reads the kernel's IDG nodes; st07, st08 call the shared arms
#     of `destroy_answer_trie`, `with_new_idg` and `idg_destroy` directly.
#   * UNVERIFIED (nothing was compiled or run when these rows were written): every kernel answer; the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the rows go through the FLI, no term is read back
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SH = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SH_PROGRAM = raw"""
:- dynamic n/2.
n(sp, 0). n(sq, 0). n(sw, 0). n(sk, 0).
bump(P) :- retract(n(P,N)), N1 is N+1, assertz(n(P,N1)).
abc(a). abc(b). abc(c).
e(1,2). e(2,3). e(3,1).
s(G, L) :- findall(G, G, L0), msort(L0, L).

:- table sp/1 as shared.
sp(X) :- bump(sp), abc(X).
:- table sq/1 as shared.
sq(X) :- bump(sq), abc(X).
:- table path/2 as shared.
path(X,Y) :- e(X,Y).
path(X,Y) :- path(X,Z), e(Z,Y).
:- table one/1 as shared.
one(f(X)) :- X = 1.
:- table none/1 as shared.
none(_) :- fail.
:- table sw/1 as shared.
sw(X) :- bump(sw), abc(X).
:- table si/1 as (shared,incremental).
si(X) :- abc(X).
:- dynamic([sd/1], [incremental(true)]).
sd(1). sd(2).
:- table sk/1 as (shared,incremental).
sk(X) :- bump(sk), sd(X).

% the second and third call answer from the complete table: one evaluation
r0([L1,N1,L2,L3,N2]) :- s(sp(_),L1), n(sp,N1), s(sp(_),L2), s(sp(_),L3), n(sp,N2).
% bound calls: a table per variant, one of them empty
r1([L1,L2,L3,L4,N]) :- s(sq(b),L1), s(sq(b),L2), s(sq(z),L3), s(sq(z),L4), n(sq,N).
% a recursive table
r2([L1,L2]) :- s(path(1,_),L1), s(path(1,_),L2).
% a compound argument: not a flat lookup (complete_answer_clause_term)
r3([L1,L2,L3,L4]) :- s(one(f(_)),L1), s(one(f(_)),L2), s(one(f(1)),L3), s(one(f(1)),L4).
% a table without answers
r4([L1,L2]) :- s(none(_),L1), s(none(_),L2).
% a table another thread completed is read here
r5([S,L1,L2]) :-
    message_queue_create(Q),
    thread_create((s(path(2,_),L), thread_send_message(Q,L)), Id, []),
    thread_join(Id, S), thread_get_message(Q, L1), message_queue_destroy(Q),
    s(path(2,_), L2).
% two threads call one variant: it is evaluated once
r6([S,L,N]) :-
    thread_create(s(sw(_),_), Id, []), s(sw(_), L), thread_join(Id, S), n(sw, N).
% a shared incremental table over a dynamic predicate: the third call evaluates it again
r7([L1,N1,L2,N2,L3,N3]) :-
    s(sk(_),L1), n(sk,N1), s(sk(_),L2), n(sk,N2), assertz(sd(3)), s(sk(_),L3), n(sk,N3).
% abolished and evaluated again
r8([L1,L2]) :- s(si(_),L1), abolish_all_tables, s(si(_),L2).

f0 :- s(sp(_), _), abolish_all_tables.
f1 :- s(si(_), _).
% the nodes are in the registry of the shared tables, not in the thread's
f2 :-
    s(sk(_), _), '$idg_thread_summary'(shared, 2, 1),
    thread_self(M), '$idg_thread_summary'(M, 0, _).
% the counters of `$tbl_incomplete/3` are those of the thread it names
:- table w/1.
w(X) :- w(X).
w(1) :- thread_get_message(go).
poll(Id, N, T, S) :-
    '$tbl_incomplete'(Id, T0, S0),
    (   T0 > 0 -> T = T0, S = S0
    ;   N > 0, sleep(0.05), N1 is N-1, poll(Id, N1, T, S) ).
f3 :-
    thread_create(w(_), Id, []), poll(Id, 200, 1, 1), '$tbl_incomplete'(main, 0, 0),
    thread_send_message(Id, go), thread_join(Id).
"""

# (row, swipl's answer)
const _SH_ROWS = [
    ("r0", "[[sp(a),sp(b),sp(c)],1,[sp(a),sp(b),sp(c)],[sp(a),sp(b),sp(c)],1]"),
    ("r1", "[[sq(b)],[sq(b)],[],[],2]"),
    ("r2", "[[path(1,1),path(1,2),path(1,3)],[path(1,1),path(1,2),path(1,3)]]"),
    ("r3", "[[one(f(1))],[one(f(1))],[one(f(1))],[one(f(1))]]"),
    ("r4", "[[],[]]"),
    ("r5", "[true,[path(2,1),path(2,2),path(2,3)],[path(2,1),path(2,2),path(2,3)]]"),
    ("r6", "[true,[sw(a),sw(b),sw(c)],1]"),
    ("r7", "[[sk(1),sk(2)],1,[sk(1),sk(2)],1,[sk(1),sk(2),sk(3)],2]"),
    ("r8", "[[si(a),si(b),si(c)],[si(a),si(b),si(c)]]")
]

"The program with a clause `cN :- rN(R), R == Answer` per row, in a fresh directory; the file."
function _sh_file()::String
    f = joinpath(realpath(mktempdir()), "shared.pl")
    write(
        f,
        _SH_PROGRAM * join(["c$(r[2:end]) :- $r(R), R == $a.\n" for (r, a) in _SH_ROWS])
    )

    return f
end

function _sh_load()
    gd = LK.PL_global_data{_SH}()
    ld = LK.PL_local_data{_SH}(gd)
    st, _ = LK.load_file!(gd, ld, _sh_file())
    @test st === :ok

    return gd, ld
end

"`name`/0 called once: \"true\", \"false\" or \"exception\"; a refusal by name is the `NotPortedError`."
function _sh_ask(gd, ld, name::String)::Union{String, LK.NotPortedError}
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_SH, Symbol(name))), 0, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc,
        LK.PL_new_term_ref(ld)                      # not read: no argument
    )
    rc = try
        LK.PL_next_solution(gd, ld, qid)
    catch e
        e isa LK.NotPortedError || rethrow()
        return e                                    # the caller drops this kernel: the query stays open
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)

    return if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        "true"
    elseif rc == LK.PL_S_EXCEPTION
        "exception"
    else
        "false"
    end
end

"`_sh_ask` on a task of its own, \"timeout\" after 60 s: a thread that is not woken must not stop the file."
function _sh_ask_deadline(gd, ld, name::String)::Union{String, LK.NotPortedError}
    t = Threads.@spawn _sh_ask(gd, ld, name)
    timedwait(() -> istaskdone(t), 60.0) === :ok || return "timeout"

    return fetch(t)
end

"The answer tables of the shared variant table."
function _sh_tables(gd)
    vt = gd.tries[gd.tabling_variant_table]
    return [LK.value_trie(gd, n.value) for n in vt.nodes if n.value != 0]
end

"Whether `f()`, run on another task while this one holds the shared-table mutex, waits for it; it must end after the release."
function _sh_waits(gd, f)::Bool
    lock(gd.tabling_cvar)
    t = try
        t1 = Threads.@spawn f()
        timedwait(() -> istaskdone(t1), 0.5)
        waits = !istaskdone(t1)
        (t1, waits)
    finally
        unlock(gd.tabling_cvar)
    end
    wait(t[1])

    return t[2]
end

@testset "st01: swipl answers the rows as pinned (live)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "SHTAB DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the kernel is compared with the pinned answers)."
        # without swipl the pins are all there is: one for each row predicate of the program, in its order
        @test first.(_SH_ROWS) ==
            [m[1] for m in eachmatch(r"^(r\d+)\("m, _SH_PROGRAM)]
    else
        for (r, _) in _SH_ROWS
            g = "consult('$(_sh_file())'),(c$(r[2:end])->write(yes);write(no)),halt"
            cmd = `$swipl -q -f none -F none -g $g`
            @test (r, read(pipeline(cmd; stdin=devnull, stderr=devnull), String)) ==
                (r, "yes")
        end
    end
end

@testset "st02: the kernel answers the rows as swipl" begin
    gd, ld = _sh_load()
    for (r, _) in _SH_ROWS
        @test (r, _sh_ask_deadline(gd, ld, "c$(r[2:end])")) == (r, "true")
    end
end

@testset "st03: the tables are in the shared variant table; complete_answer_clause hands out a compiled table nobody owns (pl-tabling.c:12287-12319)" begin
    gd, ld = _sh_load()
    @test ld.tabling.variant_table == 0
    @test _sh_ask(gd, ld, "c0") == "true"
    @test gd.tabling_variant_table != 0
    @test ld.tabling.variant_table == 0             # no private variant table was made, by the lookup of S_TABLED neither
    tables = _sh_tables(gd)
    @test length(tables) == 1
    a = tables[1]
    @test (a.flags & LK.TRIE_ISSHARED) != 0 && (a.flags & LK.TRIE_COMPLETE) != 0
    @test a.tid == 0                                # drop_trie: completion released the table
    @test a.alloc_pool === @atomic :acquire gd.tabling_node_pool

    clref = a.clause
    @test clref != 0                                # compiled by the second call (claim_answer_table)
    @test LK.complete_answer_clause(ld, a) == clref
    a.tid = LK.PL_thread_self(ld) + 1               # owned: start_tabling/3 must wait
    @test LK.complete_answer_clause(ld, a) == 0
    a.tid = 0
    a.clause = LK.word(0)                           # not compiled: start_tabling/3 compiles, under the lock
    @test LK.complete_answer_clause(ld, a) == 0
    @test a.clause == 0
    a.clause = clref
end

@testset "st04: the shared variant table is read under the shared-table mutex, a private one is not" begin
    gd, ld = _sh_load()
    @test _sh_ask(gd, ld, "c0") == "true"
    a = _sh_tables(gd)[1]
    vt = gd.tries[gd.tabling_variant_table]
    pt = LK.variant_table(ld, false)
    t = LK.PL_new_term_ref(ld)
    @test _sh_waits(gd, () -> LK.variant_node_value(gd, vt, a.variant))
    @test !_sh_waits(gd, () -> LK.variant_node_value(gd, pt, 1))
    @test _sh_waits(gd, () -> LK.unify_trie_term(ld, vt, a.variant, t))
end

@testset "st05: goals of a fresh kernel: abolish, a shared incremental table, its nodes in the shared registry (swipl: true)" begin
    for g in ("f0", "f1", "f2", "f3")
        gd, ld = _sh_load()
        @test (g, _sh_ask_deadline(gd, ld, g)) == (g, "true")
        @test !islocked(gd.tabling_cvar.lock)       # every path released the mutex
    end
end

# No oracle: the kernel's own records; the expected values are from the C text (idg_new :7838, reset_answer_table :2659-2662).
@testset "st06: the IDG node of a shared table: the database's registry and pool, kept by abolish_table" begin
    gd, ld = _sh_load()
    @test _sh_ask_deadline(gd, ld, "f1") == "true"
    a = _sh_tables(gd)[1]
    n = a.IDG
    @test n !== nothing
    @test n.registry === gd.tabling_idg_registry
    @test LK.idg_registry_get(gd.tabling_idg_registry, n.registry_index) === n
    @test LK.idg_pool(ld, n) === @atomic :acquire gd.tabling_node_pool
    @test LK.idg_pool(ld, n) !== ld.tabling.node_pool
    @atomic n.falsecount = 2
    n.answer_count = 3
    LK.abolish_table(ld, a)
    @test a.IDG === n                               # idg_reset: the node stays on the trie
    @test (@atomic n.falsecount) == 0 && n.answer_count == 0
    @test (a.flags & LK.TRIE_COMPLETE) == 0
    @test a.tid == 0                                # abolish_shared_table takes the table and drops it
    @test !islocked(gd.tabling_cvar.lock)
end

# No oracle: the kernel's own records; the expected values are from the C text (destroy_answer_trie :4472-4492; with_new_idg is
# the kernel's mutex form of the compare-and-swap of idg_init_variant).
@testset "st07: destroy_answer_trie resets a shared table and keeps it; its IDG node is made under the shared-table mutex, once" begin
    gd, ld = _sh_load()
    @test _sh_ask_deadline(gd, ld, "f1") == "true"
    a = _sh_tables(gd)[1]
    n = a.IDG
    @test LK.with_new_idg(_ -> false, ld, a)        # it has a node: `make` is not run
    @test a.IDG === n
    @test _sh_waits(gd, () -> LK.with_new_idg(_ -> true, ld, a))
    @test LK.destroy_answer_trie(ld, a)
    @test any(x -> x === a, _sh_tables(gd))         # still in the shared variant table
    @test (a.flags & LK.TRIE_COMPLETE) == 0
    @test a.tid == 0
    @test !islocked(gd.tabling_cvar.lock)
end

# No oracle: the kernel's own records; the expected values are from the C text (idg_destroy).
@testset "st08: idg_destroy takes the node of a shared table out of the database's registry" begin
    gd, ld = _sh_load()
    @test _sh_ask_deadline(gd, ld, "f1") == "true"
    a = _sh_tables(gd)[1]
    n = a.IDG
    i = n.registry_index
    @test LK.idg_registry_get(gd.tabling_idg_registry, i) === n
    a.IDG = nothing
    LK.idg_destroy(ld, n)
    @test LK.idg_registry_get(gd.tabling_idg_registry, i) !== n
    @test !islocked(gd.tabling_cvar.lock)
end
