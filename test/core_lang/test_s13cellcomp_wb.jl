# ORIGINAL: S13CELLCOMP — white-box test of the compiler's two sources of a term (pl-comp.c compileClause): a clause compiled from the cells of
# the stacks (`comp_cell`, upstream's `Word`) and the same clause as a term of the interface give the same code, literals, frame and flags.
# The interface of `comp_cell` is checked against the term the cells stand for.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the compiler reads the cells of the stacks, whose payloads differ by term type: src/pl-comp.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _cc_engine()
    gd = LK.PL_global_data{_CC}()
    ld = LK.PL_local_data{_CC}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

function _cc_read(ld, text::String)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t)
    return t
end

"`Head`, `Body` of the clause at `t`, each a term reference (`Body` is `true` for a fact)."
function _cc_parts(ld, t)
    h, b = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    if first(LK.is_neck(ld, t))
        LK._PL_get_arg(ld, 1, t, h)
        LK._PL_get_arg(ld, 2, t, b)
    else
        LK.PL_put_term(ld, h, t)
        LK.PL_put_atom(ld, b, lk_sym(_CC, Symbol("true")))
    end
    return h, b
end

const _CC_FLAGS = (UInt32(0), LK.SSU_COMMIT_CLAUSE, LK.SSU_CHOICE_CLAUSE)

"What a compiled clause holds, its procedures by identity."
_cc_seen(c) = (c.codes, c.variables, c.prolog_vars, c.flags, c.shared_base)

const _CC_CLAUSES = (
    "a", "f(X, Y, X, _)", "f([a, B|B], [C, D])", "f(a:b, {x}, '[]', [], 'hello world', -5)",
    "f(1.5, 3r4, 123456789012345678901234567890, \"s\", 0.1)", "f(g(h(X), X), g(h(_)))",
    "f(foo(), X) :- X",
    "f(X, Y) :- ( X = f(Y, Z), Z > 1 -> q(Z) ; X == Y, \\+ q(Y) ; X \\== Y *-> true ; Y = \"str\" )",
    "f(X) :- var(X), !, nonvar(_), atom(X), arg(1, X, Y), Y = X",
    "f(X) :- X is 3*X + 1, X =:= 0'a, X < \"b\"",
    "f(X, _) :- user:p(X, _), M = user, M:q(X), @(q(X), user), system:true",
    "f(X) :- ( a(X), b(_) ; c(X, Y), d(Y) ), \$, \$(t(X))",
    "f(X) :- call((a(X), b)), findall(Y, m(X, Y), _)",
    "f(X) :- X = 1, X = \"s\", X = a, a = b, X == 1.5, 123456789012345678901234567890 \\== X",
    # the pairs of a dict stand in the order of their keys' words, which differs between processes: only here, in one process, can the two
    # ways be compared pair by pair (library(http/hub), library(prolog_profile))
    "f(H, L, R, O) :- q(O, hub{data: t{zeta: L, reason: R, alpha: H, left: L}, name: L})",
    "f(t{zeta: X, alpha: Y, mid: X, beta: _}, Y) :- X = _{nodes: Y, summary: s{ticks: T, samples: T}}"
)

@testset "S13CELLCOMP r01: cells and terms compile to one clause: $text" for text in
                                                                             _CC_CLAUSES

    gd, ld = _cc_engine()
    user = LK.MODULE_user(gd)
    h, b = _cc_parts(ld, _cc_read(ld, text))
    name, arity = LK.get_head_functor(ld, h, 0)
    proc = LK.lookupProcedure(name, arity, user)
    for flags in _CC_FLAGS
        cells = LK.compileClause(
            gd, ld, LK._cell_node(ld, -(h + 1), 0x00), LK._cell_node(ld, -(b + 1), 0x00),
            proc, user, 0, flags
        )
        ex = LK.cell_export{_CC}()
        th, tb = LK.export_cells(ld, ex, -(h + 1)), LK.export_cells(ld, ex, -(b + 1))
        terms = LK.compileClause(gd, ld, th, tb, proc, user, 0, flags; ex)
        @test cells isa LK.Clause{_CC}
        @test terms isa LK.Clause{_CC}
        @test _cc_seen(cells) == _cc_seen(terms)
        @test !isempty(cells.codes)
        @test length(cells.literals) == length(terms.literals)
        @test all(
            LK.compareStandard(x, y) == 0 for (x, y) in zip(cells.literals, terms.literals)
        )
        @test length(cells.procedures) == length(terms.procedures)
        @test all(cells.procedures .=== terms.procedures)
    end
end

"Whether the node `n` and the term `t` answer the interface alike, their children too."
function _cc_alike(n, t)::Bool
    LK.kind(n) === LK.kind(t) && LK.nchildren(n) == LK.nchildren(t) || return false
    LK.number_kind(n) === LK.number_kind(t) || return false
    LK.is_reserved_symbol(n) == LK.is_reserved_symbol(t) &&
    LK.is_blob(n) == LK.is_blob(t) || return false
    LK.is_nil(n) == LK.is_nil(t) || return false
    LK.kind(t) === LK.SYM && LK.sym_key(n) != LK.sym_key(t) && return false
    return all(_cc_alike(LK.child(n, i), LK.child(t, i)) for i in 1:LK.nchildren(t))
end

@testset "S13CELLCOMP r02: the interface of a term on the cells" begin
    _, ld = _cc_engine()
    r = _cc_read(
        ld,
        "f(X, g(X, Y), [1, a|Y], \"s\", 1.5, 3r4, 123456789012345678901234567890, foo(), [], '[]', -7)"
    )
    n = LK._cell_node(ld, -(r + 1), 0x00)
    t = LK.export_cells(ld, LK.cell_export{_CC}(), -(r + 1))
    @test _cc_alike(n, t)
    @test LK.nchildren(n) == 12
    @test LK.var_key(LK.child(n, 2)) == LK.var_key(LK.child(LK.child(n, 3), 2))    # one cell, one key
    @test LK.var_key(LK.child(n, 2)) != LK.var_key(LK.child(LK.child(n, 3), 3))
    @test LK.int64_value(LK.child(n, 12)) == -7
end

@testset "S13CELLCOMP r03: an attributed variable is a variable of a clause and none of a goal" begin
    _, ld = _cc_engine()
    v = LK.PL_new_term_ref(ld)
    @test LK.PL_put_variable(ld, v)
    @test LK.PL_chars_to_term(ld, Vector{UInt8}("f(k)"), LK.PL_new_term_ref(ld))
    k, _, p = LK._deref_loc(ld, -(v + 1))
    @test k == LK.DU_CELL
    clause = LK.comp_cell{_CC}(ld, LK.DU_ATTVAR, LK.word(0), 1)
    goal = LK.comp_cell{_CC}(ld, LK.DU_ATTVAR | LK.CT_LOCAL, LK.word(0), 1)
    @test LK.kind(clause) === LK.VAR
    @test LK.kind(goal) === LK.EXPR
    @test LK.nchildren(goal) == 0
    @test LK._node_word(goal) == LK.makeRefG(1)
    # so `X = b` stays a call when X has attributes, and is nothing when X is a plain variable met once (S13CELLCOMP-M5; swipl 11.1.0: the
    # first clause names (=)/2, the second does not)
    gd, ld = _cc_engine()
    user = LK.MODULE_user(gd).index
    for (attr, neg) in (("put_attr(X, avm, 1), ", ""), ("", "\\+ "))
        goal =
            attr * "assertz((av4(a) :- X = b, av1(c))), clause(av4(a), _, R), " *
            neg * "'\$xr_member'(R, system:(_=_)), retract((av4(a) :- _))"
        @test LK.callProlog(gd, ld, user, _cc_read(ld, goal), LK.PL_Q_NORMAL)
    end
end

@testset "S13CELLCOMP r04: a cyclic clause or goal ends in cyclic_term" begin
    gd, ld = _cc_engine()
    user = LK.MODULE_user(gd).index
    # swipl 11.1.0: catch((X = (a,X), call(X)), error(E,_), true) gives E = representation_error(cyclic_term); so do the two assertz
    for goal in (
        "catch((X = (a, X), call(X)), error(E, _), true), E == representation_error(cyclic_term)",
        "catch((X = f(X), assertz(p(X))), error(E, _), true), E == representation_error(cyclic_term)",
        "catch((X = f(X), assertz((p(1) :- q(X)))), error(E, _), true), E == representation_error(cyclic_term)"
    )
        @test LK.callProlog(gd, ld, user, _cc_read(ld, goal), LK.PL_Q_NORMAL)
    end
    # a cyclic argument of a sub-goal is not entered (swipl 11.1.0: true)
    @test LK.callProlog(
        gd, ld, user, _cc_read(ld, "X = f(X), call((true, X = f(_)))"), LK.PL_Q_NORMAL
    )
end

"The references word of the valid text atom `name`, `nothing` without one. Not a lookup: that would hold the atom."
function _cc_find(atoms, name::String)::Union{Nothing, UInt32}
    bytes = Vector{UInt8}(codeunits(name))
    for i in (atoms.builtin):((@atomic atoms.highest) - 1)
        a = LK.fetchAtomArray(atoms, i)
        LK.ATOM_IS_VALID(@atomic a.references) && a.type === LK.text_atom || continue
        a.name[1:(a.length)] == bytes && return (@atomic a.references)
    end
    return nothing
end

# upstream's compiler copies the words of the term and holds nothing: what keeps the atoms of the code until `register_clause_symbols` is
# the mark of a collection on the stacks (pl-gc.c markAtomsOnStacks), the functors of the global stack among them (since 10.1.21)
@testset "S13CELLCOMP r05: a collection by another engine between the code and its registration keeps the code's atoms" begin
    gd, ld = _cc_engine()
    ld.GD = gd
    LK._set_main_engine!(gd, ld)
    user = LK.MODULE_user(gd)
    LK.TLD_set_LD(nothing)
    e = LK.PL_create_engine(ld)
    @test e !== nothing && e !== ld
    LK.TLD_set_LD(ld)
    h, b = _cc_parts(
        ld,
        _cc_read(
            ld,
            "s13cc_p(s13cc_a1, s13cc_f1(s13cc_a2, X)) :- s13cc_q(s13cc_a3, s13cc_f2(s13cc_a4, X)), s13cc_f3 : r(X)"
        )
    )
    names = ("s13cc_a1", "s13cc_a2", "s13cc_a3", "s13cc_a4", "s13cc_f1", "s13cc_f2")
    name, arity = LK.get_head_functor(ld, h, 0)
    proc = LK.lookupProcedure(name, arity, user)
    N = LK.comp_cell{_CC}
    ci = LK.compileInfo{_CC}(gd, 2, user, proc, LK.comp_buffers{_CC, N}())
    ci.ld = ld
    head, body = LK._cell_node(ld, -(h + 1), 0x00), LK._cell_node(ld, -(b + 1), 0x00)
    @test LK._compile_clause_head!(gd, ci, head, body) >= 0
    @test LK.compileBody!(gd, ld, ci, body, LK.I_DEPART) == LK.BOOLEX_TRUE
    @test isempty(ci.held_atoms) && isempty(ci.held_functors)
    codes = copy(ci.codes)
    LK._atom_word!(ld, LK.mk_sym(_CC, :s13cc_last))                 # the last one looked up is the engine's `atoms_unregistering`
    LK._atom_word!(e, LK.mk_sym(_CC, :s13cc_nobody))                # an atom no stack holds: it shows that the collection collects
    LK._atom_word!(e, LK.mk_sym(_CC, :s13cc_last))
    refs = map(n -> _cc_find(gd.atoms, n), names)
    @test all(!isnothing, refs)
    @test all(LK.ATOM_REF_COUNT(_cc_find(gd.atoms, n)) == 0 for n in names[1:4])    # nothing but a mark keeps them
    n = gd.atoms.gc
    LK.TLD_set_LD(e)
    @test LK.pl_garbage_collect_atoms(gd, e) === true
    LK.TLD_set_LD(ld)
    @test gd.atoms.gc == n + 1
    @test _cc_find(gd.atoms, "s13cc_nobody") === nothing
    @test all(_cc_find(gd.atoms, n) !== nothing for n in names)
    @test ci.codes == codes
    # the same clause compiled now has the same code: every word of it still names what it named
    cl = LK.compileClause(gd, ld, head, body, proc, user, 0)
    @test cl isa LK.Clause{_CC}
    @test all(LK.ATOM_REF_COUNT(_cc_find(gd.atoms, n)) > 0 for n in names[1:4])     # `register_clause_symbols`
    LK._ci_release_symbols!(ci)
    LK.release_compile_procs(ci)
    LK.TLD_set_LD(nothing)
end

const _CC_STRESS = raw"""
:- dynamic d/3, e/2.
collector(Main) :- garbage_collect_atoms, thread_send_message(Main, ready), repeat, garbage_collect_atoms, ( thread_peek_message(stop) -> ! ; fail ), thread_send_message(Main, stopped).
names(I, A, F, G) :- atom_concat(s13cc_atom_, I, A), atom_concat(s13cc_functor_, I, F), atom_concat(s13cc_goal_, I, G).
add(I) :-
    names(I, A, F, G), T =.. [F, A, X], B =.. [G, A, T],
    assertz(d(I, A, T)), assertz((e(I, X) :- ( X == A -> B ; X = A, atom(A) ))),
    ( atom_concat(s13cc_call_, I, C), Y = C, call(( Y == C, R =.. [C, C] )), R =.. [C1, C2], C1 == C2, atom_concat(s13cc_call_, I, C1) -> true ).
seen(I) :-
    names(I, A, F, G), d(I, A0, T0), A0 == A, T0 =.. [F0, A1, _], F0 == F, A1 == A,
    clause(e(I, X), ( X == A2 -> B0 ; X = A3, atom(A4) )), A2 == A, A3 == A, A4 == A,
    B0 =.. [G0, A5, T1], G0 == G, A5 == A, T1 =.. [F1, A6, X1], F1 == F, A6 == A, X1 == X, e(I, Z), Z == A.
stress(N) :-
    thread_self(Main), thread_create(collector(Main), Id, []), thread_get_message(ready),
    forall(between(1, N, I), add(I)),
    thread_send_message(Id, stop), thread_get_message(stopped), thread_join(Id, true),
    garbage_collect_atoms, forall(between(1, N, I), seen(I)).
stress :- stress(400).
"""

# swipl 11.1.0: `stress` is true. The clauses wait for the first collection: on a term type compiled here the collector itself is compiled first, and
# all clauses were made before it began.
@testset "S13CELLCOMP r06: clauses and goals with new atoms compile while another thread collects atoms" begin
    gd, ld = _cc_engine()
    ld.GD = gd
    LK._set_main_engine!(gd, ld)
    f = joinpath(mktempdir(), "s13cellcomp.pl")
    write(f, _CC_STRESS)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    n = gd.atoms.gc
    @test LK.callProlog(
        gd, ld, LK.MODULE_user(gd).index, _cc_read(ld, "stress"), LK.PL_Q_NORMAL
    )
    @test gd.atoms.gc >= n + 5                                      # the other thread collected all the while
    println("S13CELLCOMP r06: ", gd.atoms.gc - n, " collections")
end
