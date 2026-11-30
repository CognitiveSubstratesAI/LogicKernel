# ORIGINAL: partial_compare/3 (pl-prims.c PRED_IMPL("partial_compare", 3, partial_compare, 0) and
# CMP_MODE_PARTIAL of `compare_primitives`/`do_compare`/`compare_fast`/`compare_descend`/`compare_std`,
# as `pl_partial_compare3_va` and the `_cells` walk, src/pl-prims.jl). test/core_lang/test_partial_compare_swipl.jl
# — on every term type, against swipl 10.1.20 through the rules differential:
#   * the walk decides or refuses: a pair with a variable is `undecided(Sub1, Sub2)` — the FIRST such
#     pair, in the standard order's lexicographic walk, the subterms SHARING the caller's variables —
#     and everything else is as compare/3 (`1` vs `1.0`, strings, atoms, arity before name before arguments);
#   * an equal variable pair continues, a different one stops (`f(X, b)` against `f(X, c)` is `<`);
#   * the order argument given: `<`, `=`, `>`, `undecided/2`, `incomparable/2` — unified or refused —
#     and any other term `domain_error(partial_order, T)`;
#   * rational trees: bisimilar ones are `=`, two with no order are `incomparable(Sub1, Sub2)`
#     (the slow `compare_descend` walk in partial mode), one with a variable inside;
#   * attributed variables are variables; a DAG (shared, equal but distinct subterms: a link without a cycle);
#   * the walk itself (`compare_std_cells` with a `cul` out argument): the culprit LOCATIONS, and the other
#     modes never touching them.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

# R = yes when `o` is `kind(P, Q)` with P == a and Q == b, else no
_pc_is(kind, o, p, q, a, b, r) = _rite(
    _rconj(_rf("=", o, _rf(kind, p, q)), _rf("==", p, a), _rf("==", q, b)),
    _rf("=", r, _rs("yes")),
    _rf("=", r, _rs("no"))
)

# pc_t(A, B, O) :- partial_compare(O, A, B).   and the programs of the rational-tree, DAG and attributed rows
_pc_clauses() = Tuple{_R, Union{Nothing, _R}}[
    (_rf("pc_t", _rv(1), _rv(2), _rv(3)), _rf("partial_compare", _rv(3), _rv(1), _rv(2))),
    # pc_cy1(O) :- X = f(X), Y = f(Y), partial_compare(O, X, Y).
    (
        _rf("pc_cy1", _rv(9)),
        _rconj(_rf("=", _rv(1), _rf("f", _rv(1))), _rf("=", _rv(2), _rf("f", _rv(2))),
            _rf("partial_compare", _rv(9), _rv(1), _rv(2)))
    ),
    # pc_cy2(R): X = f(X, V), Y = f(Y, W), partial_compare(O, X, Y), O = incomparable(X, Y)
    (
        _rf("pc_cy2", _rv(9)),
        _rconj(_rf("=", _rv(1), _rf("f", _rv(1), _rv(3))),
            _rf("=", _rv(2), _rf("f", _rv(2), _rv(4))),
            _rf("partial_compare", _rv(5), _rv(1), _rv(2)),
            _pc_is("incomparable", _rv(5), _rv(6), _rv(7), _rv(1), _rv(2), _rv(9)))
    ),
    # pc_cy3(R): A = f(B, 0), B = f(A, 1), partial_compare(O1, A, B), partial_compare(O2, B, A):
    # incomparable(A, B) and incomparable(B, A)
    (
        _rf("pc_cy3", _rv(9)),
        _rconj(_rf("=", _rv(1), _rf("f", _rv(2), _rg(Int64(0)))),
            _rf("=", _rv(2), _rf("f", _rv(1), _rg(Int64(1)))),
            _rf("partial_compare", _rv(3), _rv(1), _rv(2)),
            _rf("partial_compare", _rv(4), _rv(2), _rv(1)),
            _pc_is("incomparable", _rv(3), _rv(5), _rv(6), _rv(1), _rv(2), _rv(7)),
            _pc_is("incomparable", _rv(4), _rv(8), _rv(10), _rv(2), _rv(1), _rv(11)),
            _rf("=", _rv(7), _rv(11)), _rf("=", _rv(9), _rv(7)))
    ),
    # pc_cy5(O) :- A = f(B, 0), B = f(A, 0), partial_compare(O, A, B).   (bisimilar)
    (
        _rf("pc_cy5", _rv(9)),
        _rconj(_rf("=", _rv(1), _rf("f", _rv(2), _rg(Int64(0)))),
            _rf("=", _rv(2), _rf("f", _rv(1), _rg(Int64(0)))),
            _rf("partial_compare", _rv(9), _rv(1), _rv(2)))
    ),
    # pc_cy7(R): A = f(A, a), B = f(B, b): the fast walk says `<`, the descent finds no order
    (
        _rf("pc_cy7", _rv(9)),
        _rconj(_rf("=", _rv(1), _rf("f", _rv(1), _rs("a"))),
            _rf("=", _rv(2), _rf("f", _rv(2), _rs("b"))),
            _rf("partial_compare", _rv(3), _rv(1), _rv(2)),
            _pc_is("incomparable", _rv(3), _rv(4), _rv(5), _rv(1), _rv(2), _rv(9)))
    ),
    # pc_cy8(R): A = f(A, a), B = f(B, V): as pc_cy7 with a variable in the second tree
    (
        _rf("pc_cy8", _rv(9)),
        _rconj(_rf("=", _rv(1), _rf("f", _rv(1), _rs("a"))),
            _rf("=", _rv(2), _rf("f", _rv(2), _rv(10))),
            _rf("partial_compare", _rv(3), _rv(1), _rv(2)),
            _pc_is("incomparable", _rv(3), _rv(4), _rv(5), _rv(1), _rv(2), _rv(9)))
    ),
    # pc_cy9(R): X = f(X), partial_compare(O, X, f(f(W))), O = undecided(X, W). The fast walk's first
    # undecided pair is (f(W), W); the descent's, which replaces it, is (X, W)
    (
        _rf("pc_cy9", _rv(9)),
        _rconj(_rf("=", _rv(1), _rf("f", _rv(1))),
            _rf("partial_compare", _rv(3), _rv(1), _rf("f", _rf("f", _rv(2)))),
            _pc_is("undecided", _rv(3), _rv(5), _rv(6), _rv(1), _rv(2), _rv(9)))
    ),
    # pc_cy10(R): A = f(C, V), B = f(A, b), C = f(C, C): the fast walk decides (`>`, no culprit), the
    # descent is undecided at (C, V)
    (
        _rf("pc_cy10", _rv(9)),
        _rconj(_rf("=", _rv(1), _rf("f", _rv(3), _rv(4))),
            _rf("=", _rv(2), _rf("f", _rv(1), _rs("b"))),
            _rf("=", _rv(3), _rf("f", _rv(3), _rv(3))),
            _rf("partial_compare", _rv(5), _rv(1), _rv(2)),
            _pc_is("undecided", _rv(5), _rv(6), _rv(7), _rv(3), _rv(4), _rv(9)))
    ),
    # a DAG: P and Q distinct and equal (sharing V), each shared twice; the second (P, Q) pair follows a link
    (
        _rf("pc_dag1", _rv(9)),
        _rconj(_rf("=", _rv(1), _rf("g", _rv(3))), _rf("=", _rv(2), _rf("g", _rv(3))),
            _rf("partial_compare", _rv(9),
                _rf("f", _rv(1), _rv(1), _rs("a")), _rf("f", _rv(2), _rv(2), _rs("b"))))
    ),
    # ... with two different variables: the first undecided pair is (V, W)
    (
        _rf("pc_dag2", _rv(9)),
        _rconj(_rf("=", _rv(1), _rf("g", _rv(3))), _rf("=", _rv(2), _rf("g", _rv(4))),
            _rf("partial_compare", _rv(5),
                _rf("f", _rv(1), _rv(1), _rs("a")), _rf("f", _rv(2), _rv(2), _rs("b"))),
            _pc_is("undecided", _rv(5), _rv(6), _rv(7), _rv(3), _rv(4), _rv(9)))
    ),
    # ... and ground: decided by the third argument
    (
        _rf("pc_dag3", _rv(9)),
        _rconj(_rf("=", _rv(1), _rf("g", _rs("a"))),
            _rf("=", _rv(2), _rf("g", _rs("a"))),
            _rf("partial_compare", _rv(9),
                _rf("f", _rv(1), _rv(1), _rs("a")), _rf("f", _rv(2), _rv(2), _rs("b"))))
    ),
    # attributed variables are variables: the culprits are the attributed variable itself and the other side
    (
        _rf("pc_av1", _rv(9)),
        _rconj(_rf("put_attr", _rv(1), _rs("user"), _rg(Int64(1))),
            _rf("partial_compare", _rv(2), _rv(1), _rs("a")),
            _pc_is("undecided", _rv(2), _rv(3), _rv(4), _rv(1), _rs("a"), _rv(9)))
    ),
    (
        _rf("pc_av2", _rv(9)),
        _rconj(_rf("put_attr", _rv(1), _rs("user"), _rg(Int64(1))),
            _rf("partial_compare", _rv(2), _rv(1), _rv(5)),
            _pc_is("undecided", _rv(2), _rv(3), _rv(4), _rv(1), _rv(5), _rv(9)))
    ),
    (
        _rf("pc_av3", _rv(9)),
        _rconj(_rf("put_attr", _rv(1), _rs("user"), _rg(Int64(1))),
            _rf("partial_compare", _rv(9), _rv(1), _rv(1)))
    ),
    (
        _rf("pc_av4", _rv(9)),
        _rconj(_rf("put_attr", _rv(1), _rs("user"), _rg(Int64(1))),
            _rf("partial_compare", _rv(2), _rf("f", _rv(1)), _rf("f", _rs("a"))),
            _pc_is("undecided", _rv(2), _rv(3), _rv(4), _rv(1), _rs("a"), _rv(9)))
    ),
    (
        _rf("pc_av5", _rv(9)),
        _rconj(_rf("put_attr", _rv(1), _rs("user"), _rg(Int64(1))),
            _rf("put_attr", _rv(5), _rs("user"), _rg(Int64(2))),
            _rf("partial_compare", _rv(2), _rv(1), _rv(5)),
            _pc_is("undecided", _rv(2), _rv(3), _rv(4), _rv(1), _rv(5), _rv(9)))
    ),
    (
        _rf("pc_av6", _rv(9)),
        _rconj(_rf("put_attr", _rv(1), _rs("user"), _rg(Int64(1))),
            _rf("partial_compare", _rv(2), _rg(Int64(1)), _rv(1)),
            _pc_is("undecided", _rv(2), _rv(3), _rv(4), _rg(Int64(1)), _rv(1), _rv(9)))
    ),
    # an ATTRIBUTED VARIABLE as the Order (kills PC-E10, which validates it like a given order and raises
    # domain_error(partial_order, _) where swipl unifies it): `canBind(*d)` is true for an attvar, so the
    # answer is unified and the hook of module `user` runs with the answer as the value (swipl 10.1.20:
    # `<`, `>`, `=`, `undecided(X, Y)`; a failing hook fails partial_compare/3, a throwing one raises its ball).
    # The hooks (attribute value -> clause): pcy succeeds, pcn fails, pcl(R) binds R to the value, pct throws.
    (_rf("attr_unify_hook", _rs("pcy"), _rv(1)), nothing),
    (_rf("attr_unify_hook", _rs("pcn"), _rv(1)), _rs("fail")),
    (_rf("attr_unify_hook", _rf("pcl", _rv(1)), _rv(2)), _rf("=", _rv(1), _rv(2))),
    (_rf("attr_unify_hook", _rs("pct"), _rv(1)), _rf("throw", _rs("hook_ball"))),
    # pc_ao1/2/3(O): the three orders, the attvar bound and the hook run
    (
        _rf("pc_ao1", _rv(9)),
        _rconj(_rf("put_attr", _rv(1), _rs("user"), _rs("pcy")),
            _rf("partial_compare", _rv(1), _rs("a"), _rs("b")), _rf("=", _rv(9), _rv(1)))
    ),
    (
        _rf("pc_ao2", _rv(9)),
        _rconj(_rf("put_attr", _rv(1), _rs("user"), _rs("pcy")),
            _rf("partial_compare", _rv(1), _rs("b"), _rs("a")), _rf("=", _rv(9), _rv(1)))
    ),
    (
        _rf("pc_ao3", _rv(9)),
        _rconj(_rf("put_attr", _rv(1), _rs("user"), _rs("pcy")),
            _rf("partial_compare", _rv(1), _rs("a"), _rs("a")), _rf("=", _rv(9), _rv(1)))
    ),
    # pc_ao4: the failing hook makes partial_compare/3 fail (no answer line)
    (
        _rf("pc_ao4", _rv(9)),
        _rconj(_rf("put_attr", _rv(1), _rs("user"), _rs("pcn")),
            _rf("partial_compare", _rv(1), _rs("a"), _rs("b")), _rf("=", _rv(9), _rv(1)))
    ),
    # pc_ao5: the undecided answer binds the attvar, the culprits share the caller's variables
    (
        _rf("pc_ao5", _rv(9)),
        _rconj(_rf("put_attr", _rv(1), _rs("user"), _rs("pcy")),
            _rf("partial_compare", _rv(1), _rf("f", _rv(2)), _rf("f", _rv(3))),
            _pc_is("undecided", _rv(1), _rv(4), _rv(5), _rv(2), _rv(3), _rv(9)))
    ),
    # pc_ao6: the hook is called with the answer as the value (the attribute's own variable sees it)
    (
        _rf("pc_ao6", _rv(9)),
        _rconj(_rf("put_attr", _rv(1), _rs("user"), _rf("pcl", _rv(2))),
            _rf("partial_compare", _rv(1), _rv(3), _rs("a")),
            _pc_is("undecided", _rv(2), _rv(4), _rv(5), _rv(3), _rs("a"), _rv(9)))
    ),
    # pc_ao7: a throwing hook raises its ball out of partial_compare/3
    (
        _rf("pc_ao7", _rv(9)),
        _rconj(_rf("put_attr", _rv(1), _rs("user"), _rs("pct")),
            _rf("partial_compare", _rv(1), _rs("a"), _rs("b")), _rf("=", _rv(9), _rv(1)))
    ),
    # pc_ao8: as pc_ao1, the value read from the attribute's variable
    (
        _rf("pc_ao8", _rv(9)),
        _rconj(_rf("put_attr", _rv(1), _rs("user"), _rf("pcl", _rv(9))),
            _rf("partial_compare", _rv(1), _rs("a"), _rs("b")))
    ),
    # pc_ao9: the failing hook after an undecided answer
    (
        _rf("pc_ao9", _rv(9)),
        _rconj(_rf("put_attr", _rv(1), _rs("user"), _rs("pcn")),
            _rf("partial_compare", _rv(1), _rv(2), _rs("a")), _rf("=", _rv(9), _rv(1)))
    ),
    # the culprits SHARE the caller's variables: partial_compare(O, f(X), f(Y)), O = undecided(X, Y)
    (
        _rf("pc_sh1", _rv(9)),
        _rconj(_rf("partial_compare", _rv(3), _rf("f", _rv(1)), _rf("f", _rv(2))),
            _pc_is("undecided", _rv(3), _rv(4), _rv(5), _rv(1), _rv(2), _rv(9)))
    ),
    # an equal variable pair continues: only the second argument pair is undecided
    (
        _rf("pc_sh2", _rv(9)),
        _rconj(
            _rf("partial_compare", _rv(3),
                _rf("f", _rf("g", _rv(1)), _rv(2)), _rf("f", _rf("g", _rv(1)), _rv(4))),
            _pc_is("undecided", _rv(3), _rv(5), _rv(6), _rv(2), _rv(4), _rv(9)))
    )
]

const _PC_PAIRS = [
    (_rv(1), _rs("a")), (_rs("a"), _rv(1)), (_rv(1), _rv(1)), (_rv(1), _rv(2)),
    (_rg(Int64(1)), _rg(1.0)), (_rg(1.0), _rg(Int64(1))), (_rg(Int64(1)), _rg(Int64(2))),
    (_rs("a"), _rs("b")), (_rs("a"), _rs("a")), (_rs("a"), _rf("f", _rs("a"))),
    (_rf("f", _rv(1)), _rf("g", _rv(2))), (_rf("f", _rv(1)), _rf("f", _rs("a"))),
    (_rf("f", _rv(1), _rs("b")), _rf("f", _rs("a"), _rs("c"))),
    (_rf("f", _rs("a"), _rs("b")), _rf("f", _rs("a"), _rs("c"))),
    (_rf("f", _rv(1), _rs("b")), _rf("f", _rv(1), _rs("c"))),
    (_rf("f", _rs("a"), _rv(1)), _rf("f", _rs("a"), _rv(2))),
    (_rf("f", _rf("g", _rv(1))), _rf("f", _rf("g", _rs("a")))),
    (_rf("f", _rf("g", _rv(1)), _rg(Int64(1))), _rf("f", _rf("g", _rv(1)), _rg(Int64(2)))),
    (_rf("f", _rv(1)), _rf("g", _rs("a"), _rs("b"))),
    (_rg(Int64(1)), _rv(1)), (_rg("s"), _rv(1)), (_rf("f", _rv(1)), _rs("a")),
    (_rf("f", _rv(1)), _rg(Int64(1))), (_rv(1), _rf("f", _rs("a"))),
    (_rlist(_rs("a"), _rs("b")), _rlist(_rs("a"), _rs("c"))),
    (_rcons(_rs("a"), _rv(1)), _rlist(_rs("a"), _rs("b"))),
    (_rcons(_rs("a"), _rv(1)), _rcons(_rs("b"), _rv(2))),
    (_rf("f", _rv(1), _rv(2)), _rf("f", _rv(2), _rv(1))),
    (_rf("f", _rv(1), _rv(2)), _rf("f", _rv(3), _rv(3))),
    (_rg(-0.0), _rg(0.0)), (_rg("s"), _rs("s")), (_rnil(), _rs("[]"))
]

# the order argument given (and the refused ones): partial_compare(O, A, B) as a goal of its own
_pc_given() = _R[
    _rf("partial_compare", _rs("<"), _rs("a"), _rs("b")),
    _rf("partial_compare", _rs(">"), _rs("a"), _rs("b")),
    _rf("partial_compare", _rs("="), _rs("a"), _rs("a")),
    _rf("partial_compare", _rs("="), _rs("a"), _rs("b")),
    _rf("partial_compare", _rs("<"), _rv(1), _rs("a")),
    _rf("partial_compare", _rf("undecided", _rv(1), _rv(2)), _rv(3), _rs("a")),
    _rf("partial_compare", _rf("undecided", _rs("a"), _rs("b")), _rv(3), _rs("a")),
    _rf("partial_compare", _rf("undecided", _rv(1), _rv(2)), _rs("a"), _rs("b")),
    _rf("partial_compare", _rf("incomparable", _rv(1), _rv(2)), _rs("a"), _rs("b")),
    _rf("partial_compare", _rf("incomparable", _rv(1), _rv(2)), _rv(3), _rs("a")),
    _rf("partial_compare", _rs("foo"), _rs("a"), _rs("b")),
    _rf("partial_compare", _rg(Int64(1)), _rs("a"), _rs("b")),
    _rf("partial_compare", _rg(1.0), _rs("a"), _rs("b")),
    _rf("partial_compare", _rg("<"), _rs("a"), _rs("b")),
    _rf("partial_compare", _rnil(), _rs("a"), _rs("b")),
    _rf("partial_compare", _rf("f", _rs("x")), _rs("a"), _rs("b")),
    _rf("partial_compare", _rf("undecided", _rs("x")), _rs("a"), _rs("b")),
    _rf(
        "partial_compare",
        _rf("undecided", _rs("x"), _rs("y"), _rs("z")),
        _rs("a"),
        _rs("b")
    ),
    _rf("partial_compare", _rf("foo", _rs("x"), _rs("y")), _rs("a"), _rs("b")),
    _rf("partial_compare", _rlist(_rs("<")), _rs("a"), _rs("b"))
]

@testset "partial_compare/3 on cells, as swipl: order, undecided, incomparable, errors" begin
    db = _rdb(_pc_clauses())
    goals = _R[]
    for (a, b) in _PC_PAIRS
        push!(goals, _rf("pc_t", a, b, _rv(50)))
    end
    n_pairs = length(goals)
    append!(goals, _pc_given())
    n_given = length(goals) - n_pairs
    append!(
        goals,
        _R[_rf("pc_cy1", _rv(50)), _rf("pc_cy2", _rv(50)), _rf("pc_cy3", _rv(50)),
            _rf("pc_cy5", _rv(50)), _rf("pc_cy7", _rv(50)), _rf("pc_cy8", _rv(50)),
            _rf("pc_cy9", _rv(50)), _rf("pc_cy10", _rv(50)),
            _rf("pc_dag1", _rv(50)), _rf("pc_dag2", _rv(50)), _rf("pc_dag3", _rv(50)),
            _rf("pc_av1", _rv(50)), _rf("pc_av2", _rv(50)), _rf("pc_av3", _rv(50)),
            _rf("pc_av4", _rv(50)), _rf("pc_av5", _rv(50)), _rf("pc_av6", _rv(50)),
            _rf("pc_sh1", _rv(50)), _rf("pc_sh2", _rv(50)),
            _rf("pc_ao1", _rv(50)), _rf("pc_ao2", _rv(50)), _rf("pc_ao3", _rv(50)),
            _rf("pc_ao4", _rv(50)), _rf("pc_ao5", _rv(50)), _rf("pc_ao6", _rv(50)),
            _rf("pc_ao7", _rv(50)), _rf("pc_ao8", _rv(50)), _rf("pc_ao9", _rv(50))]
    )
    ours = _rlines(db, goals)
    # the kernel's side alone (also in the Pkg.test run): every goal ends; the refused order
    # arguments raise (ten of them), and the throwing hook of pc_ao7 its ball: nothing else does
    @test count(==("end"), ours) == length(goals)
    @test count(l -> startswith(l, "exception("), ours) == 11
    @test "exception(hook_ball) det" in ours
    @test count(l -> occursin("exception(domain_error(partial_order,", l), ours) == 10
    # the shape rows answer `yes`: the culprits ARE the caller's variables and the cyclic trees
    @test count(
        l -> occursin(r"^pc_(cy([235789]|10)|dag2|av[12456]|sh[12]|ao[56])\(yes\) det$", l),
        ours
    ) == 16
    # an attributed variable as the Order is unified (PC-E10): the answers, the failing hooks give none
    @test all(
        in(ours), ["pc_ao1(<) det", "pc_ao2(>) det", "pc_ao3(=) det", "pc_ao8(<) det"]
    )
    @test count(l -> startswith(l, "pc_ao"), ours) == 6
    @test "pc_cy1(=) det" in ours && "pc_cy5(=) det" in ours && "pc_av3(=) det" in ours
    @test "pc_dag1(<) det" in ours && "pc_dag3(<) det" in ours
    if _R_SWIPL
        theirs = _rswipl(_pc_clauses(), goals)
        @test ours == theirs
        if ours != theirs
            k = findfirst(i -> i > length(theirs) || ours[i] != theirs[i], eachindex(ours))
            @info "first difference" k ours[something(k, 1)] get(
                theirs, something(k, 1), "—"
            )
        end
    elseif _R_SWIPL_REQUIRED
        @test false
    end
    @test n_pairs == length(_PC_PAIRS) && n_given == 20
end

"An engine with the values of `vs` put into term references; `(ld, t)` (reference `i` is slot `t + i`)."
function _pc_engine(vs::Vector{_R}; pvm=LK.PutVarMap())
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, length(vs))
    for (i, v) in enumerate(vs)
        LK.putSlotValue!(ld, t + i, v, pvm)
    end
    return ld, t
end

"Whether the location `l` holds the unbound variable cell `p` (a global position)."
_pc_is_var(ld, l, p) = ((k, _, q)=LK._deref_loc(ld, l); k == LK.DU_CELL && q == p)

@testset "the walk in partial mode: the culprit locations; the other modes leave them alone" begin
    X, Y = _rv(1), _rv(2)
    pvm = LK.PutVarMap()
    ld, t = _pc_engine(
        _R[_rf("f", X, _rs("b")), _rf("f", _rs("a"), _rs("c")), X, Y, _rs("a")]; pvm=pvm
    )
    f1, f2, x, y, a = -(t + 1), -(t + 2), -(t + 3), -(t + 4), -(t + 5)
    _, _, px = LK._deref_loc(ld, x)
    _, _, py = LK._deref_loc(ld, y)
    # f(X, b) against f(a, c): decided by nothing — X is the first pair
    cul = Int[0, 0]
    @test LK.compare_std_cells(ld, f1, f2, LK.CMP_MODE_PARTIAL, cul) == LK.CMP_UNDECIDED
    @test _pc_is_var(ld, cul[1], px)
    k, w, _ = LK._deref_loc(ld, cul[2])
    @test k == LK.DU_WORD && w == LK._atom_word!(ld, _rs("a"))
    # the same pair in the other two modes: ordered, no culprit written
    cul = Int[0, 0]
    @test LK.compare_std_cells(ld, f1, f2, LK.CMP_MODE_ORDER, cul) == LK.CMP_LESS   # a variable first
    @test cul == [0, 0]
    @test LK.compare_std_cells(ld, f1, f2, LK.CMP_MODE_EQUAL, cul) == LK.CMP_NOTEQ
    @test cul == [0, 0]
    @test LK.compare_std_cells(ld, f1, f2, LK.CMP_MODE_ORDER) == LK.CMP_LESS         # `cul` is optional
    # two variables: the top pair itself; the same variable twice is equal
    cul = Int[0, 0]
    @test LK.compare_std_cells(ld, x, y, LK.CMP_MODE_PARTIAL, cul) == LK.CMP_UNDECIDED
    @test _pc_is_var(ld, cul[1], px) && _pc_is_var(ld, cul[2], py)
    @test LK.compare_std_cells(ld, x, x, LK.CMP_MODE_PARTIAL, cul) == LK.CMP_EQUAL
    # a variable against a number, atom and compound (either side): undecided, not ordered
    for (l1, l2) in ((x, a), (a, x), (x, f1), (f1, x))
        @test LK.compare_std_cells(ld, l1, l2, LK.CMP_MODE_PARTIAL, Int[0, 0]) ==
            LK.CMP_UNDECIDED
        @test LK.compare_std_cells(ld, l1, l2, LK.CMP_MODE_ORDER) != LK.CMP_UNDECIDED
    end
    # two non-variables of different kinds are ordered as in compare/3, a variable inside or not
    @test LK.compare_std_cells(ld, f1, a, LK.CMP_MODE_PARTIAL, Int[0, 0]) == LK.CMP_GREATER
    @test LK.compare_std_cells(ld, a, f1, LK.CMP_MODE_PARTIAL, Int[0, 0]) == LK.CMP_LESS
    @test isempty(ld.cycle_cells)                   # every link made by the walks is gone
end

@testset "the walk in partial mode on rational trees: the slow walk's undecided and incomparable" begin
    X, Y, V, W = _rv(1), _rv(2), _rv(3), _rv(4)
    pvm = LK.PutVarMap()
    ld, t = _pc_engine(
        _R[X, _rf("f", X, _rs("a")), Y, _rf("f", Y, _rs("b")), V, W]; pvm=pvm
    )
    @test LK.do_unify_cells(ld, -(t + 1), -(t + 2)) == LK.BOOLEX_TRUE      # X = f(X, a)
    @test LK.do_unify_cells(ld, -(t + 3), -(t + 4)) == LK.BOOLEX_TRUE      # Y = f(Y, b)
    before = Dict(p => ld.gstack[p] for p in 1:(ld.gTop) if LK.isFunctor(ld.gstack[p]))
    cul = Int[0, 0]
    # the fast walk says `<` (a before b); the descent cycles: no order (swipl: incomparable(X, Y))
    @test LK.compare_std_cells(ld, -(t + 1), -(t + 3), LK.CMP_MODE_PARTIAL, cul) ==
        LK.CMP_INCOMPARABLE
    @test LK.compareStandard_cells(ld, -(t + 1), -(t + 3), false) == LK.CMP_LESS   # arbitrary: the fast answer
    @test LK.compare_std_cells(ld, -(t + 1), -(t + 3), LK.CMP_MODE_ORDER, nothing) ==
        LK.CMP_LESS
    @test before ==
        Dict(p => ld.gstack[p] for p in 1:(ld.gTop) if LK.isFunctor(ld.gstack[p]))
    @test isempty(ld.cycle_cells)
    # the culprits are the two compounds
    @test LK._deref_loc(ld, cul[1])[3] == LK._deref_loc(ld, -(t + 1))[3] ||
        LK._deref_loc(ld, cul[1])[2] == LK._deref_loc(ld, -(t + 1))[2]
    @test LK._deref_loc(ld, cul[2])[2] == LK._deref_loc(ld, -(t + 3))[2]
end
