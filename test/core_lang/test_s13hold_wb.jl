# ORIGINAL: LK-ONLY - who holds a clause (S13HOLD, S13HOLD2): `clause.references` and the holds on it (pl-proc.c acquire_clause, release_clause,
# newClauseRef, freeClauseRef, lingerClauseRef, gcClauseRefs, assertDefinition_, localClauseGC; pl-event.c delayEvent, sendDelayedEvents;
# pl-transaction.c; pl-wam.c destroyLocalDefinition; swipl-devel af9e2e7e).
# allow-new-artifact: S13HOLD2, the test of the clause reference count, asked for by the step's brief
#   * h01: swipl 11.1.0's own answers. `statistics(erased_clauses, N)` counts the erased clauses something still holds, so a program can
#     see a hold that is given back too often or too late. Checked live where the build of the sync target is installed.
#   * The other rows are white box: no Prolog goal reads the count, the lingering list or the walk of a thread. What a clause refers to is read
#     off `procedure.references` of the predicate its body calls.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL - src/pl-proc.jl, src/pl-transaction.jl, src/pl-event.jl, src/pl-wam.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _HO = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _HO_PROGRAM = raw"""
:- dynamic hp/1, hq/1, hm/1, hc/1, hd/1, ht/1, hi/1, hj/1.
:- thread_local hl/1.
hb.
hc(1) :- hb.
hc(2).
hc(3) :- hb.
hd(1).
hw(1).
hw2.
h_gc(N) :- assertz(hm(1)), retractall(hm(_)), assertz(hq(1)), garbage_collect_clauses, statistics(erased_clauses, N).
h_run(G, D) :-
    retractall(hp(_)), h_gc(N0),
    assertz(hp(1)), assertz(hp(2)), clause(hp(1), true, R),
    ( catch(call(G, R), _, true) -> true ; true ),
    retractall(hp(_)), h_gc(N1), D is N1-N0.
h_once(R) :- transaction(erase(R)).
h_twice(R) :- transaction((erase(R), erase(R))).
h_three(R) :- transaction((erase(R), erase(R), erase(R))).
h_snap1(R) :- snapshot(erase(R)).
h_snap2(R) :- snapshot((erase(R), erase(R))).
h_two(R) :- transaction((transaction(erase(R)), transaction(erase(R)))).
h_inner(_) :- transaction((assertz(hp(3), R), transaction((erase(R), erase(R))))).
h_innerd(_) :- transaction((assertz(hp(3), R), transaction(erase(R)), transaction(assertz(hp(4))))).
h_fail(R) :- transaction((erase(R), assertz(hp(5)), fail)).
h_raise(R) :- transaction((erase(R), assertz(hp(5)), throw(x))).
h_assert(_) :- transaction((assertz(hp(6)), assertz(hp(7)))).
h_own(_) :- transaction((assertz(hp(8), R), erase(R))).
h_abol(_) :- transaction(retractall(hp(_))).
h_redo(R) :- transaction((hp(X), erase(R), X == 2)).
h_veto(R) :- prolog_listen(hp/1, h_no, [name(hv)]), catch(assertz(hp(9)), _, true), prolog_unlisten(hp/1, h_no), erase(R).
h_no(assertz, _) :- throw(no).
h_no(_, _).
:- dynamic(he/1), dynamic(hf/1).
h_ehf :- hf(_).
h_edup :- findall(X, he(X), [_, _|_]).
h_enew :- he(X), X >= 2.
h_eadd :- assertz(he(1)).
h_eret :- retract(he(_)).
h_eall :- retractall(he(_)).
h_etr :- transaction((assertz(he(2)), assertz(he(3)))).
h_clause :- clause(h_al(_), true).
h_efail :- transaction((assertz(he(7)), assertz(he(8)), fail)).
h_efin :- transaction((assertz(hf(1)), transaction((assertz(he(7)), assertz(he(8)), fail)))).
h_listen :- prolog_listen(he/1, h_tr).
h_tr(_, _) :- transaction(true).
h_undo :- ( undo(assertz(he(6))), fail ; hw2 ).
h_enest :- transaction((assertz(hf(1)), transaction(assertz(he(4))))).
h_tl(_) :- thread_create((assertz(hl(1)), assertz(hl(2)), retract(hl(1))), T), thread_join(T).
h_wrap(_) :- '$wrap_predicate'(hw(_), hh, _, W, (true, W)), hw(1).
h_rewrap(_) :- '$wrap_predicate'(hw(_), hh, _, W, (hw2, W)), hw(1).
h_unwrap(_) :- unwrap_predicate(hw/1, hh), hw(1).
h_local :- assertz((hl(1) :- hb)), assertz((hl(2) :- hb)).
h_add :- assertz((ht(1) :- hb)).
h_copy :- copy_predicate_clauses(hc/1, hd/1).
h_ix :- forall(between(1, 30, I), ( assertz((hi(I) :- hb)), assertz((hj(f(I)) :- hb)) )).
hi_7 :- hi(7).
hi_8 :- hi(8).
hj_7 :- hj(f(7)).
hj_8 :- hj(f(8)).
h_step(G, D) :- h_gc(N0), ( catch(call(G), _, true) -> true ; true ), h_gc(N1), D is N1-N0.
d_fill :- h_ix.
d_hash :- hi(7), retract((hi(7) :- hb)).
d_list :- hj(f(7)), retract((hj(f(7)) :- hb)).
d_two :- retract((hj(f(8)) :- hb)).
d_grow :- forall(between(31, 200, I), assertz((hj(f(I)) :- hb))).
d_one :- hj(f(9)), retract((hj(f(9)) :- hb)).
d_all :- retractall(hj(_)).
d_next :- assertz(hj(1)), retract(hj(1)).
d_again :- d_fill, d_list.
d_abol :- abolish(hj/1).
d_last :- garbage_collect_clauses.
d_tl :- thread_create(( forall(between(1, 30, I), assertz((hl(f(I)) :- hb))), hl(f(7)), retract((hl(f(7)) :- hb)) ), T), thread_join(T).
"""

# swipl 11.1.0 (af9e2e7e): the erased clauses a call of the row leaves held, in this order in one process
const _HO_ROWS = [
    :h_once => 0, :h_twice => 1, :h_three => 1, :h_snap1 => 0, :h_snap2 => 1, :h_two => 0,
    :h_inner => 1, :h_innerd => 0, :h_fail => 0, :h_raise => 0, :h_assert => 0,
    :h_own => 0, :h_abol => 0, :h_redo => 1, :h_veto => 0, :h_tl => 0, :h_wrap => 0,
    :h_rewrap => 1, :h_unwrap => 1
]

# The same for goals that index inside a list, run one after the other on one database with `h_step`. Up to 11.1.0 clause GC did not clean an index inside
# a list, whose references held the erased clause until the index went. Upstream cbac036f6 (S13UPFIX2: retract and clause GC update the indexes of the
# clause lists of a list index) ends that: swipl 11.1.3 answers 0 for every row, and so do we.
const _HO_DEEP = [
    :d_fill => 0, :d_hash => 0, :d_list => 0, :d_two => 0, :d_grow => 0, :d_one => 0,
    :d_all => 0, :d_next => 0, :d_again => 0, :d_abol => 0, :d_last => 0,
    :d_again => 0, :d_all => 0, :d_next => 0, :d_tl => 0, :d_last => 0
]

# swipl 11.1.0 (af9e2e7e), for the live run below with that binary
const _HO_DEEP_1110 = [
    :d_fill => 0, :d_hash => 0, :d_list => 1, :d_two => 1, :d_grow => 0, :d_one => -1,
    :d_all => 197, :d_next => -198, :d_again => 1, :d_abol => -1, :d_last => 0,
    :d_again => 1, :d_all => 29, :d_next => -30, :d_tl => 0, :d_last => 0
]

"A database with the program loaded."
function _ho_env()
    f = joinpath(realpath(mktempdir()), "s13hold.pl")
    write(f, _HO_PROGRAM)
    gd = LK.PL_global_data{_HO}()
    ld = LK.PL_local_data{_HO}(gd)
    ld.GD = gd
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("the consult failed")
    gd.clauses_cgc_space_factor = 0                          # considerClauseGC: arm 1 off
    ld.clauses_cgc_inferences = typemax(Int)                 # arm 2 not entered
    _ho_collect!(gd, ld)                                     # what the load erased
    return gd, ld
end

"Clause GC at a new generation."
function _ho_collect!(gd, ld)
    @atomic gd._generation += 1
    LK.pl_garbage_collect_clauses!(gd, ld) || error("clause GC failed")
    return nothing
end

_ho_proc(gd, name::Symbol, arity::Int) =
    LK.isCurrentProcedure(sym_key(lk_sym(_HO, name)), arity, LK.MODULE_user(gd))
_ho_def(gd, name::Symbol, arity::Int=1) = _ho_proc(gd, name, arity).definition

# swipl 11.1.0's `vm_list(hc/1)`: a last call is `l_nolco i_lcall(hb/0) i_depart(hb/0)`, so a clause `H :- hb` refers to hb/0 twice (for_atoms_in_codes).
"The clauses that hold hb/0: two references each."
function _ho_refs(gd)
    n = Int(@atomic _ho_proc(gd, :hb, 0).references)
    iseven(n) || error("hb/0 has $n references, two a clause")
    return n ÷ 2
end
_ho_goal(args...) = LK.mk_expr(
    _HO, _HO[lk_sym(_HO, :(:)), lk_sym(_HO, :user), args...]
)

"Run the goal `name` of the program once."
_ho_run(ld, name::Symbol) =
    length(LK.query_answers(ld, _ho_goal(lk_sym(_HO, name)); limit=1)) == 1

"`D` of `h_run(name, D)`, or of `h_step(name, D)`."
function _ho_left(ld, name::Symbol, runner::Symbol=:h_run)
    t = LK.mk_expr(_HO, _HO[lk_sym(_HO, runner), lk_sym(_HO, name), lk_var(_HO, UInt64(1))])
    a = only(LK.query_answers(ld, _ho_goal(t); limit=1))
    return lk_value(LK.child(LK.child(a, 3), 3))
end

"The clauses `def` lists, erased ones included."
function _ho_clauses(def)
    out = LK.Clause{_HO}[]
    c = def.impl_clauses.first_clause
    while c !== nothing
        push!(out, c.clause)
        c = c.next
    end
    return out
end

_ho_lingers(refs, cl) = any(r -> r.clause === cl, refs)
_ho_count(cl) = Int(cl.references)
_ho_erase!(gd, ld, cl) = LK.retract_clause!(gd, ld, cl, LK.gen_t(0))

@testset "h01 the erased clauses that stay held, as swipl 11.1.0" begin
    _, ld = _ho_env()
    for (name, left) in _HO_ROWS
        @testset "$name" begin
            @test _ho_left(ld, name) == left
        end
    end
end

@testset "h13 the erased clauses an index inside a list holds, as swipl 11.1.0" begin
    _, ld = _ho_env()
    for (name, left) in _HO_DEEP
        @testset "$name" begin
            @test _ho_left(ld, name, :h_step) == left
        end
    end
end

if get(ENV, "LOGICKERNEL_NO_SWIPL", "") != "1" && Sys.which("swipl") !== nothing
    @testset "h01, h13 live: swipl answers the same" begin
        f = joinpath(realpath(mktempdir()), "s13hold_live.pl")
        names = join((String(first(r)) for r in _HO_ROWS), ",")
        deep = join((String(first(r)) for r in _HO_DEEP), ",")
        goal =
            "current_prolog_flag(version,V),writeln(V)," *
            "h_gc(_),h_gc(_),forall(member(X,[$names]),(h_run(X,D),writeln(X=D)))," *
            "forall(member(X,[$deep]),(h_step(X,D),writeln(X=D))),halt"
        write(f, _HO_PROGRAM)
        out = read(
            pipeline(
                `$(Sys.which("swipl")) -q -f none -F none -g $goal $f`; stdin=devnull
            ),
            String
        )
        lines = [filter(!isspace, l) for l in split(chomp(out), '\n')]      # a negative number is written `X= -1`
        held = parse(Int, lines[1]) >= 110103 ? _HO_DEEP : _HO_DEEP_1110
        @test lines[2:end] == ["$(first(r))=$(last(r))" for r in [_HO_ROWS; held]]
    end
end

@testset "h02 an asserted clause is held by its predicate alone (assertDefinition_)" begin
    gd, ld = _ho_env()
    @test all(cl -> _ho_count(cl) == 1, _ho_clauses(_ho_def(gd, :hc)))
    b0 = _ho_refs(gd)
    @test _ho_run(ld, :h_add)
    cl = only(_ho_clauses(_ho_def(gd, :ht)))
    @test _ho_count(cl) == 1 && _ho_refs(gd) == b0 + 1
end

@testset "h03 a clause unlinked under a walk lingers until the walk ends (lingerClauseRef, gcClauseRefs)" begin
    gd, ld = _ho_env()
    def = _ho_def(gd, :hc)
    c1, c2, c3 = _ho_clauses(def)
    b0, e0 = _ho_refs(gd), gd.clauses_erased
    LK.acquire_def(ld, def)
    @test (@atomic ld.thread_info.access_predicate) === def
    @test _ho_erase!(gd, ld, c1)
    @test gd.clauses_erased == e0 + 1
    _ho_collect!(gd, ld)
    @test _ho_clauses(def) == [c2, c3]                       # unlinked
    @test _ho_lingers(gd.clauses_lingering, c1) && _ho_count(c1) == 1
    @test _ho_refs(gd) == b0 && gd.clauses_erased == e0 + 1  # nothing given back
    LK.gcClauseRefs(gd, ld)
    @test _ho_lingers(gd.clauses_lingering, c1) && _ho_refs(gd) == b0
    LK.release_def(ld)
    @test (@atomic ld.thread_info.access_predicate) === nothing
    LK.gcClauseRefs(gd, ld)
    @test isempty(gd.clauses_lingering) && _ho_count(c1) == 0
    @test _ho_refs(gd) == b0 - 1 && gd.clauses_erased == e0
    # a walk of another predicate keeps nothing
    LK.acquire_def(ld, _ho_def(gd, :hd))
    @test _ho_erase!(gd, ld, c3)
    _ho_collect!(gd, ld)
    LK.release_def(ld)
    @test isempty(gd.clauses_lingering) && _ho_count(c3) == 0
    @test _ho_refs(gd) == b0 - 2 && gd.clauses_erased == e0
end

@testset "h04 a hold keeps an unlinked clause, and the last one frees it once (release_clause)" begin
    gd, ld = _ho_env()
    def = _ho_def(gd, :hc)
    c1 = first(_ho_clauses(def))
    b0, e0, s0 = _ho_refs(gd), gd.clauses_erased, gd.clauses_erased_size
    LK.acquire_clause(c1)
    @test _ho_count(c1) == 2
    @test _ho_erase!(gd, ld, c1)
    size = gd.clauses_erased_size - s0
    @test size > 0
    _ho_collect!(gd, ld)
    @test isempty(gd.clauses_lingering) && _ho_count(c1) == 1
    @test _ho_refs(gd) == b0 && gd.clauses_erased == e0 + 1 &&
        gd.clauses_erased_size == s0 + size
    LK.release_clause!(gd, c1, ld)
    @test _ho_count(c1) == 0 && _ho_refs(gd) == b0 - 1
    @test gd.clauses_erased == e0 && gd.clauses_erased_size == s0
end

@testset "h05 a delayed event holds its clause until it is sent (delayEvent, sendDelayedEvents)" begin
    gd, ld = _ho_env()
    c1, c2, _ = _ho_clauses(_ho_def(gd, :hc))
    @test LK.delayEvent(ld, LK.PLEV_ERASED_CLAUSE, c1) && _ho_count(c1) == 1     # nothing is delayed: no hold
    @test LK.delayEvents(ld)
    @test LK.delayEvent(ld, LK.PLEV_ERASED_CLAUSE, c1)
    @test LK.delayEvent(ld, LK.PLEV_NOBREAK, c2, 0)
    @test _ho_count(c1) == 2 && _ho_count(c2) == 2
    @test !LK.delayEvents(ld)                                # nested: the inner end sends nothing
    @test LK.sendDelayedEvents(gd, ld, true) == 0 && _ho_count(c1) == 2
    @test LK.sendDelayedEvents(gd, ld, true) == 2
    @test _ho_count(c1) == 1 && _ho_count(c2) == 1
end

@testset "h06 the changed-clauses table of a transaction (transaction_assert_clause, merge_clause_tables)" begin
    gd, ld = _ho_env()
    c1, c2, _ = _ho_clauses(_ho_def(gd, :hc))
    tr = ld.transaction
    @test LK.transaction_assert_clause(ld, c1, LK.CL_START)
    @test LK.transaction_assert_clause(ld, c1, LK.CL_END)
    @test _ho_count(c1) == 3
    @test tr.clauses[c1] == LK.GEN_ASSERTA                   # addHTablePW: the value that is there stays
    inner = tr.clauses
    outer = typeof(inner)(c2 => LK.GEN_ASSERTZ)
    LK.acquire_clause(c2)                                    # the hold of `outer`
    LK.merge_clause_tables(gd, ld, outer, inner)
    @test _ho_count(c1) == 4                                 # new in the outer table
    LK.merge_clause_tables(gd, ld, outer, typeof(inner)(c2 => LK.tr_gen_t(7)))
    @test _ho_count(c2) == 2 && outer[c2] == LK.tr_gen_t(7)              # already there: the value moves, no new hold
    LK.tr_destroy_clause_table(gd, ld, outer)
    @test _ho_count(c1) == 3 && _ho_count(c2) == 1
    tr.clauses = nothing
end

@testset "h07 the thread's own collector frees what it unlinks (localClauseGC)" begin
    gd, ld = _ho_env()
    b0 = _ho_refs(gd)
    @test _ho_run(ld, :h_local)
    def = LK.getProcDefinition(gd, ld, _ho_proc(gd, :hl, 1))
    c1, c2 = _ho_clauses(def)
    @test _ho_refs(gd) == b0 + 2 && _ho_count(c1) == 1
    e0 = gd.clauses_erased
    @test _ho_erase!(gd, ld, c1)
    LK.acquire_clause(c1)
    @atomic gd._generation += 1
    @test LK.localClauseGC(gd, ld) == 1
    @test _ho_clauses(def) == [c2]
    @test isempty(ld.clauses_local.lingering) && isempty(gd.clauses_lingering)
    @test _ho_count(c1) == 1 && _ho_refs(gd) == b0 + 2       # ours holds it
    LK.release_clause!(gd, c1, ld)
    @test _ho_refs(gd) == b0 + 1 && gd.clauses_erased == e0
end

@testset "h08 the end of a thread erases its clauses and gives them back (destroyLocalDefinition)" begin
    gd, ld = _ho_env()
    b0, e0, s0 = _ho_refs(gd), gd.clauses_erased, gd.clauses_erased_size
    @test _ho_run(ld, :h_local)
    c1, c2 = _ho_clauses(LK.getProcDefinition(gd, ld, _ho_proc(gd, :hl, 1)))
    LK.acquire_clause(c2)
    LK.destroyLocalDefinition(gd, _ho_def(gd, :hl), ld.thread_info.pl_tid, ld)
    # erased, and left to clause GC with the instance (destroyDefinition)
    @test (c1.flags & LK.CL_ERASED) != 0 && (c2.flags & LK.CL_ERASED) != 0
    @test _ho_count(c1) == 1 && _ho_count(c2) == 2
    @test _ho_refs(gd) == b0 + 2 && gd.clauses_erased == e0 + 2
    _ho_collect!(gd, ld)
    @test _ho_count(c1) == 0 && _ho_count(c2) == 1
    @test _ho_refs(gd) == b0 + 1 && gd.clauses_erased == e0 + 1
    LK.release_clause!(gd, c2, ld)
    @test _ho_refs(gd) == b0 && gd.clauses_erased == e0 && gd.clauses_erased_size == s0
end

@testset "h09 no walk is left open (acquire_def, release_def)" begin
    gd, ld = _ho_env()
    @test _ho_run(ld, :h_copy) && length(_ho_clauses(_ho_def(gd, :hd))) == 4
    @test (@atomic ld.thread_info.access_predicate) === nothing
    # the count of the visible clauses a supervisor is made from (pl-supervisor.c getClauses): its walk ends, as upstream's, any other too
    let def = _ho_def(gd, :hd), refs = LK.ClauseRef{_HO}[]
        LK.acquire_def(ld, def)
        me = LK.GLOBAL_LD()
        LK.TLD_set_LD(ld)
        n = try
            LK.getClauses(gd, def, refs, 2)
        finally
            LK.TLD_set_LD(me)
        end
        @test n == 4 && length(refs) == 2
        @test (@atomic ld.thread_info.access_predicate) === nothing
    end
    # a reload that inserts a clause before one it keeps, drops one and adds one (assertProcedureSource, delete_pending_clauses)
    f = joinpath(realpath(mktempdir()), "s13hold_reload.pl")
    write(f, "hr(1).\nhr(2).\nhr(3).\n")
    @test LK.load_file!(gd, ld, f)[1] === :ok
    write(f, "hr(0).\nhr(2).\n")
    @test LK.load_file!(gd, ld, f)[1] === :ok
    @test (@atomic ld.thread_info.access_predicate) === nothing
end

@testset "h10 the final cleanup frees what lingers, walked or not (gcClauseRefs at CLN_DATA)" begin
    gd, ld = _ho_env()
    def = _ho_def(gd, :hc)
    c1 = first(_ho_clauses(def))
    b0 = _ho_refs(gd)
    LK.acquire_def(ld, def)
    @test _ho_erase!(gd, ld, c1)
    _ho_collect!(gd, ld)
    @test _ho_lingers(gd.clauses_lingering, c1)
    gd.halt_cleaning = LK.CLN_DATA
    try
        LK.gcClauseRefs(gd, ld)
    finally
        gd.halt_cleaning = LK.CLN_NORMAL
        LK.release_def(ld)
    end
    @test isempty(gd.clauses_lingering) && _ho_count(c1) == 0 && _ho_refs(gd) == b0 - 1
end

# D-1707 item 1: the references of an index inside a list hold their clause, as upstream's; those of the predicate's own indexes are not counted, a
# declared divergence with rows of its own (IR1 to IR7: `_index_clause_ref`, src/pl-proc.jl; docs/divergence_audit.md). swipl 11.1.0 (af9e2e7e) shows the shapes: 30 clauses hi(I) and a call hi(7) make a hash on
# argument 1; 30 clauses hj(f(I)) and a call hj(f(7)) make a list index on argument 1 and in its list of f/1 a hash on position [1].

"The cells of the indexes of `clist` that point at `cl`: those of its own indexes, and those of the indexes inside the lists of a list index."
function _ho_cells(clist, cl)
    own = deep = 0
    cis = clist.clause_indexes
    cis === nothing && return (own, deep)
    for ci in cis
        (ci === nothing || ci.entries === nothing) && continue
        for b in ci.entries
            r = b.head
            while r !== nothing
                if ci.is_list
                    c = r.clauses.first_clause
                    while c !== nothing
                        own += c.clause === cl
                        c = c.next
                    end
                    deep += sum(_ho_cells(r.clauses, cl))
                else
                    own += r.clause === cl
                end
                r = r.next
            end
        end
    end
    return (own, deep)
end
_ho_is_list(def) = any(
    ci -> ci !== nothing && ci.is_list, something(def.impl_clauses.clause_indexes, [])
)

"The first list of a list index of `def` that has an index of its own, and that index."
function _ho_deep(def)
    for ci in def.impl_clauses.clause_indexes, b in ci.entries
        r = b.head
        while r !== nothing
            sub = r.clauses.clause_indexes
            sub === nothing || return r.clauses, only(filter(!isnothing, sub))
            r = r.next
        end
    end
    return error("no index inside a list")
end
"The bucket of `ci` whose first cell points at `cl`."
_ho_bucket(ci, cl) = first(
    b for b in ci.entries if b.head !== nothing && b.head.clause === cl
)

# (IR1, IR2, IR6, IR7)
@testset "h11 $name: a clause retired under an index is not freed early, not found as live" for name in
                                                                                                (
    :hi, :hj
)
    gd, ld = _ho_env()
    @test _ho_run(ld, :h_ix)
    def = _ho_def(gd, name)
    seven, eight = Symbol(name, "_7"), Symbol(name, "_8")
    @test _ho_run(ld, seven) && _ho_run(ld, eight)            # makes the index
    cls = _ho_clauses(def)
    c7, c8 = cls[7], cls[8]
    n7, n8 = _ho_cells(def.impl_clauses, c7), _ho_cells(def.impl_clauses, c8)
    # both sides non-empty: an index points at the clause that goes and at the one that stays
    @test _ho_is_list(def) == (name === :hj)
    @test n7 == n8 && n7[1] >= 1 && (n7[2] >= 1) == (name === :hj)
    @test _ho_count(c7) == 1 + n7[2] && _ho_count(c8) == 1 + n8[2]    # the clause list's reference, and those of the index inside the list
    b0, e0 = _ho_refs(gd), gd.clauses_erased

    # a walker of the generation in which the clause is alive
    dref = LK.pushPredicateAccessObj!(ld, gd, def)
    @test dref.predicate === def
    @test _ho_erase!(gd, ld, c7)
    @test !_ho_run(ld, seven) && _ho_run(ld, eight)
    _ho_collect!(gd, ld)
    @test _ho_cells(def.impl_clauses, c7) == n7 && _ho_cells(def.impl_clauses, c8) == n8
    @test any(c -> c === c7, _ho_clauses(def)) && _ho_count(c7) == 1 + n7[2]
    @test _ho_refs(gd) == b0 && gd.clauses_erased == e0 + 1   # nothing given back
    @test !_ho_run(ld, seven) && _ho_run(ld, eight)
    LK.popPredicateAccess!(ld, def)

    # no walker: the cells of the predicate's own indexes and of the index inside a list go with the clause list's reference, in one collection
    # (cbac036f6: retract updates the deep indexes and clause GC cleans them), so the clause is given back here
    _ho_collect!(gd, ld)
    @test _ho_cells(def.impl_clauses, c7) == (0, 0) && _ho_cells(def.impl_clauses, c8) == n8
    @test !any(c -> c === c7, _ho_clauses(def)) && any(c -> c === c8, _ho_clauses(def))
    @test _ho_count(c7) == 0 && _ho_count(c8) == 1 + n8[2]
    @test _ho_refs(gd) == b0 - 1 && gd.clauses_erased == e0
    @test !_ho_run(ld, seven) && _ho_run(ld, eight)

    # the index goes: what its cells hold goes with it; what went is not given back twice
    LK.deleteIndexes!(def, def.impl_clauses, false, gd)
    @test _ho_count(c7) == 0 && _ho_refs(gd) == b0 - 1
    @test _ho_erase!(gd, ld, c8)
    _ho_collect!(gd, ld)
    @test _ho_count(c7) == 0 && _ho_count(c8) == 0
    @test _ho_refs(gd) == b0 - 2 && gd.clauses_erased == e0
    @test all(c -> _ho_count(c) == 1, _ho_clauses(def)) && length(_ho_clauses(def)) == 28
end

@testset "h12 $name: an index that goes gives back what it holds, no more (IR3, IR4, IR5)" for name in
                                                                                               (
    :hi, :hj
)
    gd, ld = _ho_env()
    @test _ho_run(ld, :h_ix)
    def = _ho_def(gd, name)
    seven, eight = Symbol(name, "_7"), Symbol(name, "_8")
    @test _ho_run(ld, seven)
    cls = _ho_clauses(def)
    c7 = cls[7]
    b0, e0 = _ho_refs(gd), gd.clauses_erased
    @test length(cls) == 30 && _ho_cells(def.impl_clauses, c7)[1] >= 1
    if name === :hi                                           # deleteClauseBucket (no caller, as upstream)
        ci = first(
            ci for ci in def.impl_clauses.clause_indexes if
            ci !== nothing && ci.entries !== nothing
        )
        b = first(b for b in ci.entries if b.head !== nothing && b.head.clause === c7)
        @test LK.deleteClauseBucket!(b, c7, b.head.key, false) == 1
        @test _ho_cells(def.impl_clauses, c7) == (0, 0)
        @test _ho_count(c7) == 1 && _ho_refs(gd) == b0
    end
    deep = [_ho_cells(def.impl_clauses, c)[2] for c in cls]
    @test all(==(name === :hj), deep .>= 1)
    LK.deleteIndexes!(def, def.impl_clauses, true, gd, ld)    # at once: the references wait for the walkers
    @test _ho_cells(def.impl_clauses, c7) == (0, 0)
    @test _ho_count.(cls) == 1 .+ deep && length(gd.clauses_lingering) == sum(deep)
    LK.gcClauseRefs(gd, ld)
    @test all(c -> _ho_count(c) == 1, cls) && _ho_refs(gd) == b0
    @test _ho_run(ld, seven) && _ho_run(ld, eight)            # makes the index again
    @test _ho_erase!(gd, ld, c7)
    _ho_collect!(gd, ld)
    # cbac036f6: clause GC cleans the index inside a list too, so no cell holds the clause and it is given back
    @test _ho_cells(def.impl_clauses, c7) == (0, 0) && _ho_count(c7) == 0
    @test _ho_refs(gd) == b0 - 1 && gd.clauses_erased == e0
    @test !_ho_run(ld, seven) && _ho_run(ld, eight)
end

# No goal reaches these: they take cells out by hand, and deleteClauseBucket has no caller, as upstream.
@testset "h14 a cell taken out of an index inside a list gives its clause back" begin
    gd, ld = _ho_env()
    @test _ho_run(ld, :h_ix) && _ho_run(ld, :hj_7)
    def = _ho_def(gd, :hj)
    cls = _ho_clauses(def)
    c7, c8, c9 = cls[7], cls[8], cls[9]
    clist, ci = _ho_deep(def)
    @test LK._is_deep_index(ci) && !ci.is_list
    @test !any(LK._is_deep_index, filter(!isnothing, def.impl_clauses.clause_indexes))
    @test _ho_count(c7) == 2 && _ho_count(c8) == 2 && _ho_count(c9) == 2

    b = _ho_bucket(ci, c7)                                    # deleteClauseBucket (IR5)
    @test LK.deleteClauseBucket!(b, c7, b.head.key, false, gd, ld, true) == 1
    @test _ho_lingers(gd.clauses_lingering, c7) && _ho_count(c7) == 2
    LK.gcClauseRefs(gd, ld)
    @test _ho_count(c7) == 1 && _ho_count(c8) == 2

    b = _ho_bucket(ci, c8)                                    # gcClauseBucket (IR7), through cleanClauseIndexes
    @test _ho_erase!(gd, ld, c8)
    @atomic gd._generation += 1
    b.dirty = ci.dirty = 0x00000001
    ddi = LK.ddi_new(def)
    LK.ddi_reset!(ddi)
    LK.cleanClauseIndexes!(gd, def, clist, ddi, LK.global_generation(gd), nothing, ld)
    @test _ho_lingers(gd.clauses_lingering, c8) && ci.dirty == 0
    LK.gcClauseRefs(gd, ld)
    @test _ho_count(c8) == 1 && _ho_count(c9) == 2

    # gcClauseList (IR6): a list whose cells hold their clauses
    lst = LK.newClauseListRef(_HO, UInt64(0))
    LK.addToClauseList!(gd, lst, c8, UInt64(0), LK.CL_END, true)
    LK.addToClauseList!(gd, lst, c9, UInt64(0), LK.CL_END, true)
    @test _ho_count(c8) == 2 && _ho_count(c9) == 3
    lst.clauses.erased_clauses = 1
    LK.gcClauseList!(lst.clauses, ddi, LK.global_generation(gd), nothing, gd, ld, true)
    @test lst.clauses.first_clause.clause === c9 && _ho_lingers(gd.clauses_lingering, c8)
    LK.freeClauseListRef!(lst, gd, ld, true)                  # IR3
    LK.gcClauseRefs(gd, ld)
    @test _ho_count(c8) == 1 && _ho_count(c9) == 2
end

# The list an index inside it is filled from may be one of a replaced index: its cells do not hold their clauses.
@testset "h15 a released clause does not go into an index inside a list" begin
    gd, ld = _ho_env()
    @test _ho_run(ld, :h_ix) && _ho_run(ld, :hj_7)
    def = _ho_def(gd, :hj)
    cls = _ho_clauses(def)
    c7, c8 = cls[7], cls[8]
    _, ci = _ho_deep(def)
    size = ci.size
    ef = LK.erased_fill(false, false, UInt32(0))
    n = c7.references
    c7.references = 0                                         # as `release_clause!` leaves it
    LK.fill_erased_clause!(gd, ci, c7, true, ef)
    @test _ho_count(c7) == 0 && ef.kept == 0 && ci.size == size
    c7.references = n
    LK.fill_erased_clause!(gd, ci, c8, true, ef)              # a held one goes in, with one more hold
    @test _ho_count(c8) == 3 && ef.kept == 1 && ci.size == size + 1
end

"A Julia listener that raises a Julia error while `on[]`."
_ho_listener(gd, ld, on::Base.RefValue{Bool}, a, b)::Bool =
    on[] ? error("s13hold5 listener") : true

# No swipl row: the C has no exit of this kind (S13HOLD5).
@testset "h16 a Julia error of a listener gives the holds back" begin
    gd, ld = _ho_env()
    def = _ho_def(gd, :he)
    on = Ref(false)
    @test LK.register_event_function(
        gd, ld, LK.event_location{_HO}(-1, def), nothing, false, _ho_listener, on, 2,
        UInt32(0)
    )
    accesses() = Int(@atomic ld.predicate_references.top)
    n0 = accesses()
    @test _ho_run(ld, :h_eadd) && _ho_count(only(_ho_clauses(def))) == 1    # the listener is quiet
    on[] = true
    @test_throws ErrorException _ho_run(ld, :h_eadd)                        # assertDefinition_
    @test all(cl -> _ho_count(cl) == 1, _ho_clauses(def))
    @test !_ho_run(ld, :h_edup)                             # the refused clause is retracted, as after a Prolog error
    for goal in (:h_eret, :h_eall)
        @test_throws ErrorException _ho_run(ld, goal)
        @test accesses() == n0
        @test all(cl -> _ho_count(cl) == 1, _ho_clauses(def))
    end
    # transaction/1, alone and inside another one: rolled back, and nothing runs inside it afterwards
    hf = _ho_def(gd, :hf)
    for goal in (:h_etr, :h_enest)
        @test_throws ErrorException _ho_run(ld, goal)
        tr = ld.transaction
        @test tr.generation == 0 && tr.stack === nothing && tr.clauses === nothing
        @test tr.gen_base == LK.GEN_INFINITE && tr.flags == 0
        @test all(cl -> _ho_count(cl) == 1, [_ho_clauses(def); _ho_clauses(hf)])
    end
    @test !_ho_run(ld, :h_ehf) && !_ho_run(ld, :h_enew)                     # no clause of them is left visible
    # a goal of undo/1 (run_undo_hooks, at the call of hw2/0: the jump to the other branch runs none, pl-vmi.c shallow_backtrack): undo/1 is not
    # refused afterwards
    @test_throws ErrorException _ho_run(ld, :h_undo)
    @test ld.undo_running == 0 && !LK.UNDO_SCHEDULED(ld)
    on[] = false
    n = length(_ho_clauses(def))
    @test _ho_run(ld, :h_undo) && length(_ho_clauses(def)) == n + 1
    @test _ho_run(ld, :h_eret) && accesses() == n0                          # the engine goes on
end

_ho_listener(gd, ld, on::Base.RefValue{Bool}, a)::Bool = _ho_listener(gd, ld, on, a, a)

# No swipl row: the C has no exit of this kind (S13HOLD7).
@testset "h17 a Julia error of a listener ends the walk it leaves" begin
    gd, ld = _ho_env()
    walked() = @atomic ld.thread_info.access_predicate
    @test _ho_run(ld, :h_copy)
    hd = _ho_def(gd, :hd)
    n = length(_ho_clauses(hd))
    @test LK.register_event_function(
        gd, ld, LK.event_location{_HO}(-1, hd), nothing, false, _ho_listener, Ref(true),
        2, UInt32(0)
    )
    @test_throws ErrorException _ho_run(ld, :h_copy)        # copy_predicate_clauses/2
    @test walked() === nothing
    @test count(cl -> cl.flags & LK.CL_ERASED == 0, _ho_clauses(hd)) == n
    # the clauses of '$tabled'/2 a reload drops (untable_from_clause)
    f = joinpath(realpath(mktempdir()), "s13hold_tabled.pl")
    write(f, ":- table h_tab/1.\nh_tab(1).\n")
    @test LK.load_file!(gd, ld, f)[1] === :ok
    tabled = _ho_def(gd, Symbol("\$tabled"), 2)
    on = Ref(false)
    @test LK.register_event_function(
        gd, ld, LK.event_location{_HO}(LK.PLEV_UNTABLE, nothing), nothing, false,
        _ho_listener, on, 1, UInt32(0)
    )
    on[] = true
    @test_throws ErrorException LK.untable_definition_clauses(gd, ld, tabled)
    @test walked() === nothing
end

# No swipl row: the C has no exit of this kind (S13HOLD7).
@testset "h18 a Julia error inside the autoloader gives back what clause/2 and autoLoader hold" begin
    gd, ld = _ho_env()
    on = Ref(true)
    @test LK.register_event_function(
        gd, ld, LK.event_location{_HO}(-1, _ho_def(gd, :he)), nothing, false, _ho_listener,
        on, 2, UInt32(0)
    )
    dir = realpath(mktempdir())
    write(
        joinpath(dir, "s13hold_al.pl"),
        ":- module(s13hold_al, [h_al/1]).\n:- assertz(user:he(9)).\nh_al(1).\n"
    )
    f = joinpath(dir, "s13hold_user.pl")
    write(f, ":- autoload('s13hold_al.pl', [h_al/1]).\n")
    @test LK.load_file!(gd, ld, f)[1] === :ok
    proc = _ho_proc(gd, :h_al, 1)
    @test proc.definition.flags & LK.P_AUTOLOAD != 0
    n = Int(@atomic proc.references)
    inputs = length(ld.input_context_stack)
    @test_throws ErrorException _ho_run(ld, :h_clause)
    @test Int(@atomic proc.references) == n
    @test isempty(ld.autoload_nesting) && length(ld.input_context_stack) == inputs
end

"A Julia listener that raises a Julia error at its `left[]`-th call."
function _ho_listener(gd, ld, left::Base.RefValue{Int}, a, b)::Bool
    left[] -= 1
    return left[] == 0 ? error("s13hold7 listener") : true
end

# No swipl row: the C has no exit of this kind (S13HOLD7).
@testset "h19 a Julia error during a roll back (own: $own)" for own in (false, true)
    gd, ld = _ho_env()
    def, hf = _ho_def(gd, :he), _ho_def(gd, :hf)
    own && @test _ho_run(ld, :h_listen)                     # the first listener: it runs a transaction
    left = Ref(0)
    @test LK.register_event_function(
        gd, ld, LK.event_location{_HO}(-1, def), nothing, true, _ho_listener, left, 2,
        UInt32(0)
    )
    for goal in (:h_efail, :h_efin), at in (3, 4)           # calls 1 and 2 are the asserts', 3 and 4 the roll back's
        left[] = at
        @test_throws ErrorException _ho_run(ld, goal)
        @test left[] == 0
        tr = ld.transaction
        @test tr.generation == 0 && tr.stack === nothing && tr.clauses === nothing
        @test tr.gen_base == LK.GEN_INFINITE && tr.flags == 0
        @test all(cl -> _ho_count(cl) == 1, [_ho_clauses(def); _ho_clauses(hf)])
        @test all(cl -> cl.flags & LK.CL_ERASED != 0, [_ho_clauses(def); _ho_clauses(hf)])
        left[] = 0
        @test !_ho_run(ld, :h_enew) && !_ho_run(ld, :h_ehf)
    end
end
