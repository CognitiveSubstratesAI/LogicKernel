# ORIGINAL: PORT-Q1 — the pl-prims.c functions the port queue listed without a counted marker:
# '$term_id'/2, '$unbind_template'/1 and var_number/2 (PRED_IMPLs), PL_is_ground, PL_is_acyclic,
# compareStandardOrder, initvisited, empty_visited, visited, initCyclic, ph_visited. Upstream's own tests
# of the predicates are run when plunit runs (R2), so this file shadows no upstream path.
# test/core_lang/test_prims_class_a_swipl.jl — on every term type:
#   * a differential against swipl through clause text: '$term_id'/2 (the same compound the same id, two
#     compounds two ids, an integer, a type error and an instantiation error), '$unbind_template'/1
#     (foreach/2's use: bind through a template, unbind, bind again; an atom is a template; an integer, a
#     non-reference argument and a variable are errors; the cell of the argument before the failing one is
#     unbound), var_number/2 (`'$VAR'(N)` with an integer, a negative one, a big one, an atom; a variable,
#     float, string, compound argument, another functor and arity fail; a bound second argument is compared);
#   * the C API and the walk helpers from Julia: PL_is_ground and PL_is_acyclic on a variable, a ground
#     term and `X = f(X)`; compareStandardOrder_cells on atoms and compounds; initvisited, empty_visited,
#     visited and unvisit; ph_visited in its two phases; initCyclic.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones: src/pl-prims.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

const _PQ_PROG = """
st(G, R) :- ( G -> R = true ; R = false ).
ti_same(R) :- T = f(a), '\$term_id'(T, I), '\$term_id'(T, J), st(I == J, R).
ti_other(R) :- '\$term_id'(f(a), I), '\$term_id'(g(a), J), st(I \\== J, R).
ti_int(R) :- '\$term_id'(f(a), I), st(integer(I), R).
ti_atom(R) :- catch('\$term_id'(a, _), error(type_error(T, V), _), true), R = T-V.
ti_bound(R) :- T = f(a), '\$term_id'(T, I), st('\$term_id'(T, I), R).
ti_wrong(R) :- T = f(a), '\$term_id'(T, I), J is I + 1, st('\$term_id'(T, J), R).
ut_unbound(R) :- term_variables(f(X,Y), Vs), T =.. [v|Vs], T = v(1,2), '\$unbind_template'(T), st((var(X), var(Y)), R).
ut_rebind(R) :- term_variables(f(X,Y), Vs), T =.. [v|Vs], T = v(1,2), '\$unbind_template'(T), T = v(3,4), R = X-Y.
ut_twice(R) :- term_variables(f(X,Y), Vs), T =.. [v|Vs], T = v(1,2), '\$unbind_template'(T), T = v(3,4), '\$unbind_template'(T), T = v(5,6), R = X-Y.
ut_atom(R) :- '\$unbind_template'(v), R = ok.
ut_nil(R) :- '\$unbind_template'([]), R = ok.
ut_int(R) :- catch('\$unbind_template'(1), error(type_error(T, V), _), true), R = T-V.
ut_notref(R) :- catch('\$unbind_template'(v(a)), error(type_error(T, V), _), true), R = T-V.
ut_partial(R) :- term_variables(f(X), [Z]), catch('\$unbind_template'(v(Z, b)), error(type_error(T, _), _), true), Z = 7, R = T-X.
vn_int(R) :- var_number('\$VAR'(1), N), R = N.
vn_neg(R) :- var_number('\$VAR'(-1), N), R = N.
vn_atom(R) :- var_number('\$VAR'(foo), N), R = N.
vn_big(R) :- X is 2**70, var_number('\$VAR'(X), N), st(N == X, R).
vn_deref(R) :- X = 3, var_number('\$VAR'(X), N), R = N.
vn_var(R) :- st(var_number('\$VAR'(_), _), R).
vn_float(R) :- st(var_number('\$VAR'(1.5), _), R).
vn_string(R) :- st(var_number('\$VAR'("s"), _), R).
vn_compound_arg(R) :- st(var_number('\$VAR'(f(x)), _), R).
vn_other(R) :- st(var_number(foo(1), _), R).
vn_atomic(R) :- st(var_number(foo, _), R).
vn_var_term(R) :- st(var_number(_, _), R).
vn_arity2(R) :- st(var_number('\$VAR'(1,2), _), R).
vn_match(R) :- st(var_number('\$VAR'(1), 1), R).
vn_mismatch(R) :- st(var_number('\$VAR'(1), 2), R).
vn_numbered(R) :- T = f(_, _), numbervars(T, 0, _), T = f(A, B), var_number(A, N1), var_number(B, N2), R = N1-N2.
"""

const _PQ_GOALS = (
    "ti_same", "ti_other", "ti_int", "ti_atom", "ti_bound", "ti_wrong",
    "ut_unbound", "ut_rebind", "ut_twice", "ut_atom", "ut_nil", "ut_int", "ut_notref",
    "ut_partial",
    "vn_int", "vn_neg", "vn_atom", "vn_big", "vn_deref", "vn_var", "vn_float", "vn_string",
    "vn_compound_arg", "vn_other", "vn_atomic", "vn_var_term", "vn_arity2", "vn_match",
    "vn_mismatch", "vn_numbered"
)

"A database holding `_PQ_PROG`."
function _pq_db()::_RDB
    db = _RDB()
    f = joinpath(mktempdir(), "pq.pl")
    write(f, _PQ_PROG)
    st, _ = LK.load_file!(db.gd, db.ld, f)
    @assert st === :ok "test_prims_class_a_swipl: the program did not load: $st"
    return db
end

# the goals whose answer holds a variable name or a machine word are written as text of the answer
# swipl 10.1.20 gave (probed 2026-12-05): `T-V` pairs print as `-(T,V)` in write_canonical
const _PQ_EXPECTED = (
    ("ti_same", "true"), ("ti_other", "true"), ("ti_int", "true"),
    ("ti_atom", "-(compound,a)"), ("ti_bound", "true"), ("ti_wrong", "false"),
    ("ut_unbound", "true"), ("ut_rebind", "-(3,4)"), ("ut_twice", "-(5,6)"),
    ("ut_atom", "ok"), ("ut_nil", "ok"), ("ut_int", "-(template,1)"),
    ("ut_notref", "-(template,v(a))"), ("ut_partial", "-(template,7)"),
    ("vn_int", "1"), ("vn_neg", "-1"), ("vn_atom", "foo"), ("vn_big", "true"),
    ("vn_deref", "3"), ("vn_var", "false"), ("vn_float", "false"), ("vn_string", "false"),
    ("vn_compound_arg", "false"), ("vn_other", "false"), ("vn_atomic", "false"),
    ("vn_var_term", "false"), ("vn_arity2", "false"), ("vn_match", "true"),
    ("vn_mismatch", "false"), ("vn_numbered", "-(0,1)")
)

@testset "'\$term_id'/2, '\$unbind_template'/1, var_number/2, as swipl" begin
    goals = _R[_rf(n, _rv(70)) for n in _PQ_GOALS]
    ours = _rlines(_pq_db(), goals)
    @test count(==("end"), ours) == length(goals)
    @test !any(l -> startswith(l, "exception("), ours)
    # the kernel's side alone (also where no swipl binary is installed: Pkg.test) — swipl 10.1.20's answers
    for (g, r) in _PQ_EXPECTED
        @test "$g($r) det" in ours
    end
    if _R_SWIPL
        theirs = _rswipl(Tuple{_R, Union{Nothing, _R}}[], goals; extra=_PQ_PROG)
        @test ours == theirs
        ours == theirs || @info "prims class-A differential" ours theirs
    elseif _R_SWIPL_REQUIRED
        @test false
    end
end

# an unbound argument to '$term_id'/2 and '$unbind_template'/1 is an instantiation error, as swipl's
# PL_type_error on a variable (pl-error.c); the error line of the driver is `exception(F) det`
const _PQ_ERR_PROG = """
ti_var(R) :- '\$term_id'(_, R).
ut_var(R) :- '\$unbind_template'(_), R = ok.
"""

@testset "an unbound argument is an instantiation error, as swipl" begin
    db = _RDB()
    f = joinpath(mktempdir(), "pqe.pl")
    write(f, _PQ_ERR_PROG)
    st, _ = LK.load_file!(db.gd, db.ld, f)
    @test st === :ok
    goals = _R[_rf("ti_var", _rv(1)), _rf("ut_var", _rv(1))]
    ours = _rlines(db, goals)
    @test ours == ["exception(instantiation_error) det", "end",
        "exception(instantiation_error) det", "end"]
    if _R_SWIPL
        @test _rswipl(Tuple{_R, Union{Nothing, _R}}[], goals; extra=_PQ_ERR_PROG) == ours
    elseif _R_SWIPL_REQUIRED
        @test false
    end
end

"A compound `f(arg)` on the global stack: the position of its functor cell."
function _pq_f1(ld, arg::LK.word)::Int
    fw = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _rs("f")), 1)
    p = LK._alloc_compound!(ld, fw, 1)
    ld.gstack[p + 1] = arg
    return p
end

# PL_is_ground and PL_is_acyclic are what ground/1 and acyclic_term/1 call; swipl's answers on the same
# terms (probed 2026-12-05): f(_) is not ground, a cyclic `X = f(X)` is ground and cyclic, f(a) is both
# ground and acyclic
@testset "PL_is_ground and PL_is_acyclic from Julia" begin
    db = _RDB()
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    @test !LK.PL_is_ground(ld, t) && LK.PL_is_acyclic(ld, t)         # a fresh variable
    p = _pq_f1(ld, LK._atom_word!(ld, _rs("a")))
    ld.slots[t + 1] = LK.consPtr(p, LK.TAG_COMPOUND | LK.STG_GLOBAL)
    @test LK.PL_is_ground(ld, t) && LK.PL_is_acyclic(ld, t)          # f(a)
    q = _pq_f1(ld, LK.word(0))
    ld.slots[t + 1] = LK.consPtr(q, LK.TAG_COMPOUND | LK.STG_GLOBAL)
    @test !LK.PL_is_ground(ld, t) && LK.PL_is_acyclic(ld, t)         # f(_)
    @test LK.empty_visited(ld)                                       # no mark left behind
    c = _pq_f1(ld, LK.word(0))
    ld.gstack[c + 1] = LK.consPtr(c, LK.TAG_COMPOUND | LK.STG_GLOBAL)   # X = f(X)
    ld.slots[t + 1] = LK.consPtr(c, LK.TAG_COMPOUND | LK.STG_GLOBAL)
    @test LK.PL_is_ground(ld, t) && !LK.PL_is_acyclic(ld, t)
    @test (ld.gstack[c] & LK.MARK_MASK) == 0                         # the functor cell is unmarked
end

# swipl's compare/3 (probed 2026-12-05): a @< b, b @> a, a = a, f(a) @< f(b), f(b) @> f(a), 1 @< a, f(a) @< g(a)
@testset "compareStandardOrder_cells, as compare/3" begin
    db = _RDB()
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    a, b, c, d, e = (LK.PL_new_term_ref(ld) for _ in 1:5)
    ld.slots[a + 1] = LK._atom_word!(ld, _rs("a"))
    ld.slots[b + 1] = LK._atom_word!(ld, _rs("b"))
    loc(t) = -(t + 1)
    ord(x, y) = LK.compareStandardOrder_cells(ld, loc(x), loc(y))
    @test ord(a, b) == -1 && ord(b, a) == 1 && ord(a, a) == 0
    fa = _pq_f1(ld, LK._atom_word!(ld, _rs("a")))
    fb = _pq_f1(ld, LK._atom_word!(ld, _rs("b")))
    ld.slots[c + 1] = LK.consPtr(fa, LK.TAG_COMPOUND | LK.STG_GLOBAL)
    ld.slots[d + 1] = LK.consPtr(fb, LK.TAG_COMPOUND | LK.STG_GLOBAL)
    @test ord(c, d) == -1 && ord(d, c) == 1 && ord(c, c) == 0
    ld.slots[e + 1] = LK.consInt(1)
    @test ord(e, a) == -1 && ord(a, e) == 1                          # numbers before atoms
    @test ord(c, a) == 1                                             # compounds after atoms
    @test ord(c, d) == LK.compareStandard_cells(ld, loc(c), loc(d), false)
end

@testset "the visit stack and ph_visited from Julia" begin
    db = _RDB()
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    p = _pq_f1(ld, LK._atom_word!(ld, _rs("a")))
    @test LK.empty_visited(ld)
    @test LK.initvisited(ld) === nothing && LK.initCyclic(ld) === nothing
    @test isempty(ld.cycle_cells)
    @test !LK.visited_cells(ld, p)                  # the first visit marks the functor cell
    @test !LK.empty_visited(ld)
    @test (ld.gstack[p] & LK.MARK_MASK) != 0
    @test LK.visited_cells(ld, p)                   # a second visit finds it marked
    LK.unvisit_cells(ld)
    @test LK.empty_visited(ld) && (ld.gstack[p] & LK.MARK_MASK) == 0
    @test !LK.visited_cells(ld, p)                  # unmarked: first again
    LK.unvisit_cells(ld)
    # ph_visited: phase mark sets the mark and reports not-visited; unmark clears it, in turn
    @test !LK.ph_visited_functor_cells(ld, p, true)
    @test LK.ph_visited_functor_cells(ld, p, true)
    @test !LK.ph_visited_functor_cells(ld, p, false)
    @test LK.ph_visited_functor_cells(ld, p, false)
    @test (ld.gstack[p] & LK.MARK_MASK) == 0
end
