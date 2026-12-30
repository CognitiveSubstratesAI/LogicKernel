# ORIGINAL: LK-ONLY - who holds a functor, and with it its name (S13HOLD3): a definition does (pl-proc.c newDefinition, pinProcedure, pinProcedureRef,
# volatileProcedure, unallocDefinition; pl-funct.c permanentFunctor, acquireFunctor, releaseFunctor; swipl-devel af9e2e7e).
# allow-new-artifact: S13HOLD3, the test of the functor a definition holds, asked for by the step's brief
#   * f01: swipl 11.1.0's own answers: of 20 functors made with =../2, how many `current_functor/2` still gives after a program used each once
#     and `garbage_collect_atoms/0` ran. Checked live where the build of the sync target is installed.
#   * The other rows are white box: the reference word of a functor is read by no Prolog goal.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL - src/pl-proc.jl, src/pl-funct.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _HF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _HF_PROGRAM = raw"""
:- dynamic hf_keep/1.
hf_mk(P, I, T) :- atomic_list_concat([P, '_', I], N), T =.. [N, 1, 2, 3].
hf_each(P, G) :- forall(between(1, 20, I), ( hf_mk(P, I, T), call(G, T) )).
hf_gc :- hf_mk(zz, 0, _), garbage_collect_clauses, garbage_collect_atoms, garbage_collect_atoms.
hf_pre(P, N) :- atom(N), atom_concat(P, '_', Q), sub_atom(N, 0, _, _, Q).
hf_left(P, F, A) :-
    findall(x, ( current_functor(N, 3), hf_pre(P, N) ), L1), length(L1, F),
    findall(x, ( current_atom(N), hf_pre(P, N) ), L2), length(L2, A).
hf_run(P, G, F-A) :- hf_each(P, G), hf_gc, hf_left(P, F, A).
hf_nothing(_).
hf_abolish(T) :- assertz(T), functor(T, N, A), abolish(N/A).
hf_retract(T) :- assertz(T), retract(T).
hf_call(T) :- catch(call(T), _, true).
hf_current(T) :- ( current_predicate(_, T) -> true ; true ).
hf_current_pi(T) :- functor(T, N, A), ( current_predicate(N/A) -> true ; true ).
hf_body(T) :- assertz((hf_keep(1) :- T)).
hf_dynamic(T) :- functor(T, N, A), dynamic(N/A).
hf_property(T) :- ( predicate_property(T, dynamic) -> true ; true ).
hf_record(T) :- recordz(hf_k, T, R), erase(R).
hf_clause(T) :- ( catch(clause(T, _), _, fail) -> true ; true ).
hf_retractall(T) :- retractall(T).
hf_retract_none(T) :- ( retract(T) -> true ; true ).
hf_level(V) :- set_prolog_flag(gc_code, V).
hf_body_gone(T) :- assertz((hf_keep(1) :- T), R), erase(R).
"""

# swipl 11.1.0 (af9e2e7e): the flag gc_code, what the program does with each term, the functors left
const _HF_ROWS = [
    (:clause, :nothing, 0),
    (:clause, :assertz, 20),
    (:clause, :abolish, 20),
    (:clause, :retract, 20),
    (:clause, :call, 20),
    (:clause, :current, 0),
    (:clause, :current_pi, 20),
    (:clause, :body, 20),
    (:clause, :body_gone, 20),
    (:clause, :dynamic, 20),
    (:clause, :property, 0),
    (:clause, :record, 0),
    (:clause, :clause, 0),
    (:clause, :retractall, 20),
    (:clause, :retract_none, 0),
    (:procedure, :nothing, 0),
    (:procedure, :assertz, 20),
    (:procedure, :abolish, 0),
    (:procedure, :retract, 20),
    (:procedure, :call, 20),
    (:procedure, :current, 0),
    (:procedure, :current_pi, 20),
    (:procedure, :body, 20),
    (:procedure, :body_gone, 0),
    (:procedure, :dynamic, 20),
    (:procedure, :property, 0),
    (:procedure, :record, 0),
    (:procedure, :clause, 0),
    (:procedure, :retractall, 20),
    (:procedure, :retract_none, 0)
]
_hf_goal(what::Symbol) = what === :assertz ? "assertz" : string("hf_", what)

function _hf_env()
    f = joinpath(realpath(mktempdir()), "s13hold3.pl")
    write(f, _HF_PROGRAM)
    gd = LK.PL_global_data{_HF}()
    ld = LK.PL_local_data{_HF}(gd)
    ld.GD = gd
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("the consult failed")
    return gd, ld
end

_hf_sym(s) = lk_sym(_HF, Symbol(s))
_hf_query(ld, args...) = LK.query_answers(
    ld,
    LK.mk_expr(_HF, _HF[_hf_sym(:(:)), _hf_sym(:user), LK.mk_expr(_HF, _HF[args...])]);
    limit=1
)

"`(F, A)` of `hf_run(prefix, goal, F-A)`: the functors and the atoms left."
function _hf_left(ld, prefix::String, goal::String)
    v = lk_var(_HF, UInt64(1))
    a = only(_hf_query(ld, _hf_sym(:hf_run), _hf_sym(prefix), _hf_sym(goal), v))
    pair = LK.child(LK.child(a, 3), 4)
    return lk_value(LK.child(pair, 2)), lk_value(LK.child(pair, 3))
end

@testset "f01 the functors a program leaves, as swipl 11.1.0" begin
    gd, ld = _hf_env()
    for (level, what, functors) in _HF_ROWS
        @testset "$level $what" begin
            @test length(_hf_query(ld, _hf_sym(:hf_level), _hf_sym(level))) == 1
            f, a = _hf_left(ld, string(level, "_", what), _hf_goal(what))
            @test f == functors
            # a functor holds its name; a name the engine still protects may stay without one (swipl: 1 to 3 more)
            @test f <= a <= f + 3
        end
    end
    if get(ENV, "LOGICKERNEL_NO_SWIPL", "") != "1" && Sys.which("swipl") !== nothing
        @testset "f01 live: swipl answers the same" begin
            f = joinpath(realpath(mktempdir()), "s13hold3_live.pl")
            write(f, _HF_PROGRAM)
            rows = join(("r($l,$w,$(_hf_goal(w)))" for (l, w, _) in _HF_ROWS), ",")
            goal = string(
                "forall(member(r(L,W,G),[", rows,
                "]),(hf_level(L),atomic_list_concat([L,W],'_',P),hf_run(P,G,F-_),writeln(F))),halt"
            )
            out = read(
                pipeline(
                    `$(Sys.which("swipl")) -q -f none -F none -g $goal $f`; stdin=devnull
                ),
                String
            )
            @test parse.(Int, split(out)) == [n for (_, _, n) in _HF_ROWS]
        end
    end
end

_hf_functor(gd, def) = LK.valueFunctor(gd.functors, def.functor)
_hf_count(gd, def) = Int(LK.FUNCTOR_REF_COUNT(@atomic _hf_functor(gd, def).references))
_hf_permanent(gd, def) =
    (@atomic _hf_functor(gd, def).references) & LK.FUNCTOR_PERMANENT_REF != 0
_hf_predicates(gd) = @atomic gd.modules.gc_sync.statistics_predicates

@testset "f02 every definition has the functor of its name and arity, and a copy of the database has its own table" begin
    gd = LK.PL_global_data{_HF}()
    system = LK.MODULE_system(gd)
    procs = [p for (_, p) in system.procedures]
    @test length(procs) > 500
    defs = [p.definition for p in procs]
    @test count(d -> d.functor == 0, defs) == 0
    @test all(defs) do d
        fd = _hf_functor(gd, d)
        name = LK.atomSymbol(gd.atom_symbols, LK.indexAtom(fd.name))
        name !== nothing && sym_key(name) == d.functor_name && fd.arity == d.arity
    end
    @test all(d -> _hf_permanent(gd, d) && !d.functor_ref, defs)
    @test gd.modules.gc_sync.functor_atoms.functors === gd.functors
    @test gd.modules.gc_sync.functor_atoms.atoms === gd.atoms
    @test gd.modules.gc_sync.functor_atoms.symbols === gd.atom_symbols
    other = LK.PL_global_data{_HF}()
    n, o = gd.functors.statistics_functors, other.functors.statistics_functors
    LK.lookupProcedure(_hf_sym(:hf_only_here), 3, LK.MODULE_user(gd))
    @test gd.functors.statistics_functors == n + 1
    @test other.functors.statistics_functors == o
end

@testset "f03 a volatile procedure's definition counts, a second maker's goes back, a pin makes the functor permanent" begin
    gd, ld = _hf_env()
    user = LK.MODULE_user(gd)
    @atomic gd.modules.gc_sync.gc_level = LK.GC_CODE_PROCEDURE
    name = _hf_sym(:hf_volatile)
    proc = LK.lookupProcedureRef(gd, ld, name, 3, user)
    def = proc.definition
    @test def.functor_ref && !_hf_permanent(gd, def) && _hf_count(gd, def) == 1
    # the thread that lost the race (volatileProcedure: freeUnpublishedProcedure)
    p0, d0 = _hf_predicates(gd), (@atomic user.definitions)
    loser = LK.newDefinition(name, 3, user, false)
    @test loser.functor == def.functor && _hf_count(gd, def) == 2
    LK.unallocDefinition!(gd, loser, ld)
    @test _hf_count(gd, def) == 1 && !_hf_permanent(gd, def)
    @test _hf_predicates(gd) == p0 && (@atomic user.definitions) == d0
    # freeUnpublishedProcedure (pl-proc.c:360-378): the code size and the definition go back and the record is marked destroyed
    lost = LK.Procedure{_HF}(
        LK.newDefinition(name, 3, user, false), LK.PROC_VOLATILE | LK.PROC_CANDIDATE,
        UInt32(0), UInt32(0)
    )
    size0 = user.code_size
    LK.ATOMIC_ADD(user, Val(:code_size), LK.SIZEOF_PROC)
    LK.freeUnpublishedProcedure!(gd, ld, lost, user)
    @test user.code_size == size0 && (@atomic lost.flags) == LK.PROC_DESTROY
    @test _hf_count(gd, def) == 1 && _hf_predicates(gd) == p0
    # a lookup that does not count the procedure pins it
    @test LK.lookupProcedure(name, 3, user) === proc
    @test _hf_permanent(gd, def) && def.functor_ref
    LK.releaseProcedureRef(proc)
    # the source administration pins by the reference it has
    other = LK.lookupProcedureRef(gd, ld, _hf_sym(:hf_volatile2), 3, user)
    @test !_hf_permanent(gd, other.definition)
    LK.pinProcedureRef(gd, other)
    @test _hf_permanent(gd, other.definition)
    LK.releaseProcedureRef(other)
    # a definition that is not for a volatile procedure takes no counted reference
    plain = LK.newDefinition(_hf_sym(:hf_plain), 3, user, true)
    @test !plain.functor_ref && _hf_permanent(gd, plain) && _hf_count(gd, plain) == 0
    LK.unallocDefinition!(gd, plain, ld)
    @test _hf_permanent(gd, plain) && _hf_count(gd, plain) == 0
end

@testset "f04 a thread's instance of a thread-local predicate has the functor and no reference of its own" begin
    gd, ld = _hf_env()
    @atomic gd.modules.gc_sync.gc_level = LK.GC_CODE_PROCEDURE
    proc = LK.lookupProcedureRef(gd, ld, _hf_sym(:hf_local), 3, LK.MODULE_user(gd))
    def = proc.definition
    inst = LK.localiseDefinition(gd, ld, def)
    @test inst.functor == def.functor && def.functor != 0
    @test def.functor_ref && !inst.functor_ref && _hf_count(gd, def) == 1
    LK.unallocDefinition!(gd, inst, ld)
    @test _hf_count(gd, def) == 1 && !_hf_permanent(gd, def)
    LK.releaseProcedureRef(proc)
end

# ── what a workload leaves held (S13HOLD5) ──
const _HW_PROGRAM = raw"""
:- dynamic(wd/1).
:- dynamic(wd/2).
:- table wt/2.
wt(X, Y) :- wt(X, Z), we(Z, Y).
wt(X, Y) :- we(X, Y).
we(1, 2).
we(2, 3).
we(3, 1).
w_name(P, I, A) :- atomic_list_concat([P, I], A).
w_assert :- forall(between(1, 50, I), ( w_name(s13hw_a, I, A), assertz(wd(A)), assertz((wd(A, X) :- X = A)) )),
    retract(wd(_)), retractall(wd(_)), retractall(wd(_, _)).
w_abolish :- forall(between(1, 20, I), ( w_name(s13hw_p, I, P), T =.. [P, x], assertz(T), abolish(P/1) )).
w_table :- forall(wt(_, _), true), abolish_all_tables.
w_findall :- findall(A, ( between(1, 50, I), w_name(s13hw_f, I, A) ), L), length(L, 50).
w_raise :- forall(between(1, 30, I), ( w_name(s13hw_e, I, A), catch(( assertz(wd(A)), throw(A) ), _, true) )), retractall(wd(_)).
w_record :- forall(between(1, 30, I), ( w_name(s13hw_r, I, A), T =.. [A, 1, 2], recordz(s13hw_key, T) )),
    forall(recorded(s13hw_key, _, R), erase(R)).
w_trans :- transaction(( assertz(wd(w_own1)), snapshot(assertz(wd(w_own2))) )),
    catch(transaction(( assertz(wd(w_own3)), throw(x) )), _, true), retractall(wd(_)).
w_trie :- forall(between(1, 20, I), ( w_name(s13hw_k, I, A), trie_new(T), trie_insert(T, f(A), A), trie_gen(T, _, _), trie_destroy(T) )).
w_module :- forall(between(1, 10, I), ( w_name(s13hw_m, I, M), catch(M:nope(1), _, true), clause(M:nope(_), _) -> true ; true )).
w_gc :- garbage_collect, trim_stacks, garbage_collect_clauses, garbage_collect_atoms, garbage_collect_clauses, garbage_collect_atoms.
w_names(P, N) :- findall(A, ( current_atom(A), atom(A), atom_concat(P, D, A), atom_length(D, 1) ; current_atom(A), atom(A), atom_concat(P, D, A), atom_length(D, 2) ), L), length(L, N).
w_functors(P, N) :- findall(A, ( current_functor(A, K), K > 0, atom(A), atom_concat(P, D, A), atom_length(D, X), X > 0 ), L), length(L, N).
w_count(C, E) :- statistics(clauses, C), statistics(erased_clauses, E).
w_left(G, P, C, E, F, A) :-
    once(G), w_gc, w_count(C0, E0), once(G), once(G), w_gc, w_count(C1, E1), C is C1-C0, E is E1-E0, w_functors(P, F), w_names(P, A).
"""
# swipl 11.1.0 (af9e2e7e): the workload, the prefix of the names it makes; left after two more runs and the collections: clauses, erased
# clauses, functors, names. Every value but the last came three times out of three runs; a name the engine still protects varies.
const _HW_ROWS = [
    ("w_assert", "s13hw_a", 0, 0, 0, 0),
    ("w_abolish", "s13hw_p", 0, 0, 20, 20),
    ("w_table", "s13hw_z", 0, 0, 0, 0),
    ("w_findall", "s13hw_f", 0, 0, 0, 3),
    ("w_raise", "s13hw_e", 0, 0, 0, 3),
    ("w_record", "s13hw_r", 0, 0, 1, 1),
    ("w_trans", "s13hw_t", 0, 0, 0, 0),
    ("w_trie", "s13hw_k", 0, 0, 0, 2),
    ("w_module", "s13hw_m", 0, 0, 0, 10)
]

@testset "f05 nothing more stays held after a workload than in swipl 11.1.0" begin
    gd, ld = _hf_env()
    f = joinpath(realpath(mktempdir()), "s13hold5_left.pl")
    write(f, _HW_PROGRAM)
    @test LK.load_file!(gd, ld, f)[1] === :ok
    vars = [lk_var(_HF, UInt64(i)) for i in 1:4]
    for (goal, prefix, clauses, erased, functors, names) in _HW_ROWS
        @testset "$goal" begin
            a = only(
                _hf_query(ld, _hf_sym(:w_left), _hf_sym(goal), _hf_sym(prefix), vars...)
            )
            left = [lk_value(LK.child(LK.child(a, 3), i)) for i in 4:7]
            @test left[1:2] == [clauses, erased]
            @test abs(left[3] - functors) <= (goal == "w_record" ? 1 : 0)   # the last record's term may still be on the stacks
            @test abs(left[4] - names) <= 3                                 # of 10 to 50 names made
        end
    end
    @test (@atomic ld.thread_info.access_predicate) === nothing
    if get(ENV, "LOGICKERNEL_NO_SWIPL", "") != "1" && Sys.which("swipl") !== nothing
        @testset "f05 live: swipl answers the same" begin
            rows = join(("$g-$p" for (g, p) in _HW_ROWS), ",")
            goal = "forall(member(G-P,[$rows]),(w_left(G,P,C,E,F,_),writeln(C),writeln(E),writeln(F))),halt"
            out = read(
                pipeline(
                    `$(Sys.which("swipl")) -q -f none -F none -g $goal $f`; stdin=devnull
                ),
                String
            )
            @test parse.(Int, split(out)) == [r[i] for r in _HW_ROWS for i in 3:5]
        end
    end
end
