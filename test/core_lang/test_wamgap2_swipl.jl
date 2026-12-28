# ORIGINAL: WAMGAP4's gate (pl-wam.c put_vm_call callBreakHook break_action; pl-trace.c PL_put_choice; pl-arith.h argvArithStack; swipl-devel pin 18168e62 for
# the C text); evidence/WAMGAP1/handoff.md is the list of functions and divergences, evidence/WAMGAP1/probe_wamgap4_*.pl/.out the swipl 10.1.20 probes.
# test/core_lang/test_wamgap2_swipl.jl — the break hook's pieces WAMGAP3 wrote, one testset each:
#   * put_vm_call: the goal `call(Goal)` a break-point on each opcode family of the pin describes: the calls (I_CALL .. I_DEPARTATMV, I_CALL1, I_CALLN), I_FAIL/I_TRUE,
#     B_ARG_CF, the comparison/unification opcodes (B_EQ_VC .. B_UNIFY_VV, B_UNIFY_EXIT), the type tests, the arithmetic opcodes (A_LT .. A_NE, A_IS, A_FIRSTVAR_IS,
#     A_ADD_FC; with the number of arithmetic-stack entries they pop), I_CUT, I_ENTER, I_EXIT, and an opcode with no goal;
#   * callBreakHook: no `prolog:break_hook/7` clause (the default action by exception / debugging), the BRK_* answers of a hook, a hook that fails, throws or answers
#     nonsense, the arguments the hook receives (PC - 1, the frame, `none` for no choice point, the debug flag, the clause reference), `call(Goal)` replies
#     (the goal lands in the next frame's first argument, the pop count comes back), B_UNIFY_EXIT's `=/2` goal, B_UNIFY_VAR/B_UNIFY_FIRSTVAR's default action, and the
#     parent query's saved PC put back after the hook ran;
#   * PL_put_choice, argvArithStack: the small callees written with them.
# Expected values: where swipl 10.1.20 can answer (the Goal and the action a real `$break_at` breakpoint gives `prolog:break_hook/7`) the value is its — the
# probes are evidence/WAMGAP1/probe_wamgap4_goals.pl/.out and probe_wamgap4_actions.pl/.out, and each row says which line it follows. What swipl cannot answer
# (the frame handed to the hook, the pop count, the C helpers' layout, B_UNIFY_EXIT's arguments (swipl gave the next frame's garbage), I_CALLATM and I_DEPARTATM(V):
# no swipl result for the I_CALLATM/I_DEPARTATM rows; hand-written from the C) is HAND-WRITTEN from the C
# at the pin; each row names the C lines. Rows that differ from the C by design carry a `# C:` comment and are in the handoff's divergence checklist.
# Mutation-tested by tools/mutants/WAMGAP1.py (the WAMGAP4 rows).
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "rules_common.jl"))

const _wg2_n = Ref(0)

"""
A hand-built clause `h(A1 .. An) :- g(A1 .. An)` whose codes are replaced by `I_ENTER, op, operands.., I_EXIT` (literals and procedures replaced by the row's), an
UNRUN query on it (its frame `fr` holds `args`, `next_environment` is the frame's base as `I_DEPART` stores it) and the frame's clause set. The opcode's `PC` is 2
(1-based position in `codes`). The caller holds the open foreign frame `fid`.
"""
function _wg2_open(
    db::_RDB, op::LK.code, operands::Vector{LK.code}, args::Vector{_R};
    lits::Vector{_R}=_R[], procs=[]
)
    gd, ld = db.gd, db.ld
    _wg2_n[] += 1
    n = length(args)
    vars = [_rv(i) for i in 1:n]
    hd = _rf("wg2_h$(_wg2_n[])", vars...)
    pr = _rproc(db, hd)
    cl = LK.compileClause(gd, ld, hd, _rf("g", vars...), pr, db.user)
    LK.assertDefinition!(gd, pr.definition, cl, LK.CL_END)
    new = vcat(LK.code[LK.I_ENTER, op], operands, LK.code[LK.I_EXIT])
    splice!(cl.codes, 1:length(cl.codes), new)
    empty!(cl.literals)
    append!(cl.literals, lits)
    empty!(cl.procedures)
    append!(cl.procedures, procs)
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, n)
    pvm = LK.PutVarMap()
    for i in 1:n
        LK.putSlotValue!(ld, a + i, args[i], pvm)
    end
    qid = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_NORMAL, pr, a)
    q = ld.queries[LK.QueryFromQid(ld, qid)]
    q.next_environment = ld.frames[q.frame].base
    ld.frames[q.frame].clause = pr.definition.impl_clauses.first_clause
    return (; fid, qid, q, a, fr=q.frame, PC=2, cl, base=ld.frames[q.frame].base)
end

function _wg2_close(db::_RDB, s)
    ld = db.ld
    s.q.next_environment = 0                                # as PL_open_query left it
    ld.frames[s.fr].clause = nothing
    ld.arith_top = 0
    LK.PL_close_query(ld, s.qid)
    LK.PL_discard_foreign_frame(ld, s.fid)
    return nothing
end

"""
`put_vm_call` on a fresh fixture: `(rc, pop, text, t, s, dl, dg)` with the local-stack and global-stack growth `dl`, `dg` around the put call alone;
the caller closes the state `s` with `_wg2_close`.
"""
function _wg2_put(
    db::_RDB, op::LK.code, operands::Vector{LK.code}, args::Vector{_R};
    lits::Vector{_R}=_R[], procs=[], has_firstvar::Bool=false
)
    ld = db.ld
    s = _wg2_open(db, op, operands, args; lits, procs)
    LK.PL_open_foreign_frame(ld)                # a term reference belongs to a frame newer than the running one (pl-fli.c valid_term_t)
    t = LK.PL_new_term_ref(ld)
    l0, g0 = ld.lTop, ld.gTop
    rc, pop = LK.put_vm_call(ld, t, s.fr, s.PC, op, has_firstvar)
    dl, dg = ld.lTop - l0, ld.gTop - g0
    return (; rc, pop, text=_rcanonical(lk_answer(ld, t)), t, s, dl, dg)
end

_wg2_call(g::_R) = _rf("call", g)
_wg2_var(i::Integer) = LK.VAROFFSET(i)
_wg2_int(i::Integer) = reinterpret(LK.code, Int64(i))

# the arithmetic stack gets `vals` (integers), the first at the bottom
function _wg2_stack!(ld, vals::Int...)
    ld.arith_top = 0
    for v in vals
        n = LK._number_alloc!(ld)
        n.type = LK.V_INTEGER
        n.i = v
    end
    return nothing
end

# ── put_vm_call: calls ──────────────────────────────────────────────────────────────────────────────────
# C (pl-wam.c put_vm_call at the pin): I_CALL/I_DEPART `put_call_goal(t, PC[1])` then `call/1`; I_CALLM/I_DEPARTM `call(M:Goal)`; I_CALLATM/I_DEPARTATM
# `call(@(ProcM:Goal, ContextM))`; the `V` forms take the context module from the frame variable PC[2]; I_CALL1 `call(Arg0)`; I_CALLN `call(call(Arg0, ..))`.
# swipl 10.1.20 (probe_wamgap4_goals.out): `t_last/1-2-call(bar(1))` (I_CALL), `t_callm/1-4-call(lists:append([],[],A))` (I_CALLM), `t_call1/1-2-call(true)`,
# `t_calln/1-4-call(call(true,1))`. The `@` forms: no swipl result for the I_CALLATM/I_DEPARTATM rows; hand-written from the C.
@testset "WAMGAP4: put_vm_call: the call opcodes" begin
    db = _RDB()
    ld, gd = db.ld, db.gd
    b1 = _rproc(db, _rf("wg2_b", _rs("a")))
    user_i = db.user.index
    sys_i = LK.lookupModule(gd, _rs("system")).index
    @test gd.modules[user_i] === db.user
    expect = _wg2_call(_rf("wg2_b", _rs("a")))

    # I_CALL and I_DEPART: `call(wg2_b(a))`, the argument is the next frame's first
    for op in (LK.I_CALL, LK.I_DEPART)
        r = _wg2_put(db, op, LK.code[LK.code(1)], _R[_rs("a")]; procs=[b1])
        @test r.rc === true
        @test r.pop == 0
        @test r.text == _rcanonical(expect)
        _wg2_close(db, r.s)
    end

    # I_CALLM and I_DEPARTM: `call(user:wg2_b(a))`
    for op in (LK.I_CALLM, LK.I_DEPARTM)
        r = _wg2_put(db, op, LK.code[LK.code(user_i), LK.code(1)], _R[_rs("a")]; procs=[b1])
        @test r.rc === true && r.pop == 0
        @test r.text ==
            _rcanonical(_wg2_call(_rf(":", _rs("user"), _rf("wg2_b", _rs("a")))))
        _wg2_close(db, r.s)
    end

    # I_CALLATM and I_DEPARTATM: `call(@(system:wg2_b(a), user))` (ProcM, ContextM, Proc)
    for op in (LK.I_CALLATM, LK.I_DEPARTATM)
        r = _wg2_put(
            db,
            op,
            LK.code[LK.code(sys_i), LK.code(user_i), LK.code(1)],
            _R[_rs("a")];
            procs=[b1]
        )
        @test r.rc === true && r.pop == 0
        @test r.text == _rcanonical(
            _wg2_call(
                _rf("@", _rf(":", _rs("system"), _rf("wg2_b", _rs("a"))), _rs("user"))
            )
        )
        _wg2_close(db, r.s)
    end

    # I_CALLATMV and I_DEPARTATMV: the context module is the frame variable PC[2] (argument 1: here the atom `ctx`)
    for op in (LK.I_CALLATMV, LK.I_DEPARTATMV)
        r = _wg2_put(
            db,
            op,
            LK.code[LK.code(sys_i), _wg2_var(1), LK.code(1)],
            _R[_rs("a"), _rs("ctx")];
            procs=[b1]
        )
        @test r.rc === true && r.pop == 0
        @test r.text == _rcanonical(
            _wg2_call(_rf("@", _rf(":", _rs("system"), _rf("wg2_b", _rs("a"))), _rs("ctx")))
        )
        _wg2_close(db, r.s)
    end

    # I_CALL1: `call(G)` for the goal G held in the next frame's argument 0 (probe: `call(true)`)
    r = _wg2_put(db, LK.I_CALL1, LK.code[], _R[_rf("wg2_g", _rs("x"))])
    @test r.rc === true && r.pop == 0
    @test r.text == _rcanonical(_wg2_call(_rf("wg2_g", _rs("x"))))
    _wg2_close(db, r.s)

    # I_CALLN with one extra argument: `call(call(G, X))` (probe: `call(call(true,1))`); with two: `call(call(G, X, Y))`
    r = _wg2_put(db, LK.I_CALLN, LK.code[LK.code(1)], _R[_rs("wg2_g"), _rg(1)])
    @test r.rc === true && r.pop == 0
    @test r.text == _rcanonical(_wg2_call(_rf("call", _rs("wg2_g"), _rg(1))))
    _wg2_close(db, r.s)
    r = _wg2_put(db, LK.I_CALLN, LK.code[LK.code(2)], _R[_rs("wg2_g"), _rg(1), _rg(2)])
    @test r.text == _rcanonical(_wg2_call(_rf("call", _rs("wg2_g"), _rg(1), _rg(2))))
    _wg2_close(db, r.s)

    # I_FAIL and I_TRUE: `call(fail)`, `call(true)` (probe: `t_fail/0-1-call(fail)`), one binary compound, two cells
    for (op, nm) in ((LK.I_FAIL, "fail"), (LK.I_TRUE, "true"))
        r = _wg2_put(db, op, LK.code[], _R[_rs("a")])
        @test r.rc === true && r.pop == 0
        @test r.text == _rcanonical(_wg2_call(_rs(nm)))
        @test r.dg == 2                                     # the functor cell and its argument: one `call/1` compound
        _wg2_close(db, r.s)
    end

    # I_CUT, I_ENTER, I_EXIT: the atoms `!`, `:-` (ATOM_prove; the probe: `t_cut/1-1-!`, every clause's pc 0 `(:-)`), `exit` (probe: `t_var/1-3-exit`)
    for (op, nm) in ((LK.I_CUT, "!"), (LK.I_ENTER, ":-"), (LK.I_EXIT, "exit"))
        r = _wg2_put(db, op, LK.code[], _R[_rs("a")])
        @test r.rc === true && r.pop == 0
        @test lk_eq(lk_answer(ld, r.t), _rs(nm))
        _wg2_close(db, r.s)
    end
end

# ── put_vm_call: type tests, comparisons, unification ────────────────────────────────────────────────────
# swipl 10.1.20 (probe): `t_var/1-1-call(var(A))`, `t_atom/1-1-call(atom(a))`, `t_unify_vv/2-1-call(A=B)`, `t_eq_vv/2-1-call(a==a)`, `t_neq_vv/2-1-call(a\==b)`,
# `t_eq_vc/1-1-call(a==a)`, `t_neq_vc/1-1-call(b\==a)`, `t_unify_fv/1-1-call(A=1)`, `t_arg2/2-5-call(arg(1,f(a),A))`.
@testset "WAMGAP4: put_vm_call: type tests, comparisons, unifications, B_ARG_CF" begin
    db = _RDB()
    ld = db.ld

    # the ten type tests: `call(Test(Arg))` of the frame variable (probe: var(A) unbound, atom(a), integer(1), float(1.0), string("s"), compound(f(a)))
    for (op, nm, arg) in (
        (LK.I_VAR, "var", _rv(1)), (LK.I_NONVAR, "nonvar", _rg(1)),
        (LK.I_INTEGER, "integer", _rg(1)),
        (LK.I_FLOAT, "float", _rg(1.0)), (LK.I_NUMBER, "number", _rg(1)),
        (LK.I_ATOMIC, "atomic", _rs("a")),
        (LK.I_ATOM, "atom", _rs("a")), (LK.I_STRING, "string", _rg("s")),
        (LK.I_COMPOUND, "compound", _rf("f", _rs("a"))),
        (LK.I_CALLABLE, "callable", _rs("a"))
    )
        r = _wg2_put(db, op, LK.code[_wg2_var(0)], _R[arg])
        @test r.rc === true && r.pop == 0
        @test r.text == _rcanonical(_wg2_call(_rf(nm, arg)))
        _wg2_close(db, r.s)
    end

    # an unbound variable stays THE variable: binding the frame's argument shows in the goal (unify_gl)
    r = _wg2_put(db, LK.I_VAR, LK.code[_wg2_var(0)], _R[_rv(1)])
    @test LK.PL_unify_atom(ld, r.s.a + 0, _rs("z"))
    @test _rcanonical(lk_answer(ld, r.t)) == _rcanonical(_wg2_call(_rf("var", _rs("z"))))
    _wg2_close(db, r.s)

    # has_firstvar: one term reference more (protect_var) around the put call, the goal is the same
    r1 = _wg2_put(db, LK.I_VAR, LK.code[_wg2_var(0)], _R[_rv(1)]; has_firstvar=true)
    r0 = _wg2_put(db, LK.I_VAR, LK.code[_wg2_var(0)], _R[_rv(1)]; has_firstvar=false)
    @test r1.dl - r0.dl == 1
    @test r1.text == r0.text
    _wg2_close(db, r0.s)
    _wg2_close(db, r1.s)

    # B_EQ_VV, B_NEQ_VV, B_UNIFY_VV: two frame variables
    for (op, nm) in ((LK.B_EQ_VV, "=="), (LK.B_NEQ_VV, "\\=="), (LK.B_UNIFY_VV, "="))
        r = _wg2_put(db, op, LK.code[_wg2_var(0), _wg2_var(1)], _R[_rs("a"), _rs("b")])
        @test r.rc === true && r.pop == 0
        @test r.text == _rcanonical(_wg2_call(_rf(nm, _rs("a"), _rs("b"))))
        _wg2_close(db, r.s)
    end
    # one variable twice stays one variable (`call(A=A)`)
    r = _wg2_put(db, LK.B_UNIFY_VV, LK.code[_wg2_var(0), _wg2_var(1)], _R[_rv(1), _rv(1)])
    @test r.text == _rcanonical(_wg2_call(_rf("=", _rv(1), _rv(1))))
    _wg2_close(db, r.s)

    # B_UNIFY_FV / B_UNIFY_VF / B_UNIFY_FF: the first-occurrence variable is made fresh first (setVar), the other is read
    r = _wg2_put(
        db, LK.B_UNIFY_FV, LK.code[_wg2_var(0), _wg2_var(1)], _R[_rs("junk"), _rg(1)]
    )
    @test r.text == _rcanonical(_wg2_call(_rf("=", _rv(1), _rg(1))))                 # probe: `call(A=1)`
    _wg2_close(db, r.s)
    # B_UNIFY_VF is B_UNIFY_FV with the operands swapped by the compiler (pl-vmi.jl: both have CA1_FVAR first): the FIRST operand is the fresh one
    r = _wg2_put(
        db, LK.B_UNIFY_VF, LK.code[_wg2_var(0), _wg2_var(1)], _R[_rs("junk"), _rg(1)]
    )
    @test r.text == _rcanonical(_wg2_call(_rf("=", _rv(1), _rg(1))))
    _wg2_close(db, r.s)
    r = _wg2_put(
        db, LK.B_UNIFY_FF, LK.code[_wg2_var(0), _wg2_var(1)], _R[_rs("j1"), _rs("j2")]
    )
    @test r.text == _rcanonical(_wg2_call(_rf("=", _rv(1), _rv(2))))                 # two different fresh variables
    _wg2_close(db, r.s)

    # B_EQ_VC, B_NEQ_VC, B_UNIFY_VC: the frame variable and the clause's literal (probe: `call(a==a)`, `call(b\==a)`)
    for (op, nm, v) in
        ((LK.B_EQ_VC, "==", "a"), (LK.B_NEQ_VC, "\\==", "b"), (LK.B_UNIFY_VC, "=", "a"))
        r = _wg2_put(
            db, op, LK.code[_wg2_var(0), LK.code(1)], _R[_rs(v)]; lits=_R[_rs("a")]
        )
        @test r.rc === true && r.pop == 0
        @test r.text == _rcanonical(_wg2_call(_rf(nm, _rs(v), _rs("a"))))
        _wg2_close(db, r.s)
    end
    # B_UNIFY_FC: the variable is fresh (first occurrence), the constant the literal
    r = _wg2_put(
        db,
        LK.B_UNIFY_FC,
        LK.code[_wg2_var(0), LK.code(1)],
        _R[_rs("junk")];
        lits=_R[_rs("a")]
    )
    @test r.text == _rcanonical(_wg2_call(_rf("=", _rv(1), _rs("a"))))
    _wg2_close(db, r.s)

    # B_ARG_CF: `call(arg(N, T, F))`, N the code's integer, T the variable's term, F a fresh variable (probe: `call(arg(1,f(a),A))`)
    r = _wg2_put(
        db,
        LK.B_ARG_CF,
        LK.code[_wg2_int(2), _wg2_var(0), _wg2_var(1)],
        _R[_rf("f", _rs("a"), _rs("b")), _rs("junk")]
    )
    @test r.rc === true && r.pop == 0
    @test r.text ==
        _rcanonical(_wg2_call(_rf("arg", _rg(2), _rf("f", _rs("a"), _rs("b")), _rv(1))))
    _wg2_close(db, r.s)
end

# ── put_vm_call: arithmetic ──────────────────────────────────────────────────────────────────────────────
# C: A_LT .. A_NE `call(N1 Op N2)` from the top two numbers of the arithmetic stack, popping 2; A_IS `call(R is N)` (R = next frame's argument 0), popping 1;
# A_FIRSTVAR_IS the same with the frame variable PC[1] made fresh; A_ADD_FC `call(A is B+Int)`, popping none.
# swipl 10.1.20 (probe): `t_lt/2-4-call(1<2)`, `t_le`: `=<`, `t_gt`: `>`, `t_ge`: `>=`, `t_eq`: `=:=`, `t_ne`: `=\=`, `t_is/2-7-call(A is 2)`, `t_add_fc/1-1-call(A is 1+3)`.
@testset "WAMGAP4: put_vm_call: the arithmetic opcodes and the entries they pop" begin
    db = _RDB()
    ld = db.ld
    for (op, nm) in (
        (LK.A_LT, "<"),
        (LK.A_LE, "=<"),
        (LK.A_GT, ">"),
        (LK.A_GE, ">="),
        (LK.A_EQ, "=:="),
        (LK.A_NE, "=\\=")
    )
        s = _wg2_open(db, op, LK.code[], _R[_rs("a")])
        _wg2_stack!(ld, 7, 1, 2)                           # 7 under the pair: it must stay out of the goal
        LK.PL_open_foreign_frame(ld)                # as in `_wg2_put`: the reference is in a frame newer than the query
        t = LK.PL_new_term_ref(ld)
        rc, pop = LK.put_vm_call(ld, t, s.fr, s.PC, op, false)
        @test rc === true
        @test pop == 2
        @test _rcanonical(lk_answer(ld, t)) ==
            _rcanonical(_wg2_call(_rf(nm, _rg(1), _rg(2))))
        _wg2_close(db, s)
    end

    # A_IS: `call(R is 5)`, R the next frame's argument 0, pops 1
    s = _wg2_open(db, LK.A_IS, LK.code[], _R[_rv(1)])
    _wg2_stack!(ld, 9, 5)
    LK.PL_open_foreign_frame(ld)                # as in `_wg2_put`: the reference is in a frame newer than the query
    t = LK.PL_new_term_ref(ld)
    rc, pop = LK.put_vm_call(ld, t, s.fr, s.PC, LK.A_IS, false)
    @test rc === true && pop == 1
    @test _rcanonical(lk_answer(ld, t)) == _rcanonical(_wg2_call(_rf("is", _rv(1), _rg(5))))
    # R is the argument's own variable: binding it through the query's argument is seen in the goal (`call(z is 5)`)
    @test LK.PL_unify_atom(ld, s.a + 0, _rs("z"))
    @test _rcanonical(lk_answer(ld, t)) ==
        _rcanonical(_wg2_call(_rf("is", _rs("z"), _rg(5))))
    _wg2_close(db, s)

    # A_FIRSTVAR_IS: the frame variable PC[1] (argument 1) is made fresh, then `call(V is 5)`, pops 1
    s = _wg2_open(db, LK.A_FIRSTVAR_IS, LK.code[_wg2_var(1)], _R[_rs("a"), _rs("junk")])
    _wg2_stack!(ld, 5)
    LK.PL_open_foreign_frame(ld)                # as in `_wg2_put`: the reference is in a frame newer than the query
    t = LK.PL_new_term_ref(ld)
    rc, pop = LK.put_vm_call(ld, t, s.fr, s.PC, LK.A_FIRSTVAR_IS, false)
    @test rc === true && pop == 1
    @test _rcanonical(lk_answer(ld, t)) == _rcanonical(_wg2_call(_rf("is", _rv(1), _rg(5))))
    _wg2_close(db, s)

    # A_ADD_FC: `call(A is B+3)`, B read (here 1), A fresh (probe: `call(A is 1+3)`), pops 0; a negative addend keeps its sign
    for add in (3, -2)
        s = _wg2_open(
            db,
            LK.A_ADD_FC,
            LK.code[_wg2_var(0), _wg2_var(1), _wg2_int(add)],
            _R[_rs("junk"), _rg(1)]
        )
        LK.PL_open_foreign_frame(ld)                # as in `_wg2_put`: the reference is in a frame newer than the query
        t = LK.PL_new_term_ref(ld)
        rc, pop = LK.put_vm_call(ld, t, s.fr, s.PC, LK.A_ADD_FC, false)
        @test rc === true && pop == 0
        @test _rcanonical(lk_answer(ld, t)) ==
            _rcanonical(_wg2_call(_rf("is", _rv(1), _rf("+", _rg(1), _rg(add)))))
        _wg2_close(db, s)
    end
end

# ── put_vm_call: B_UNIFY_EXIT, an opcode with no goal ─────────────────────────────────────────────────────
# C: B_UNIFY_EXIT `if (debugstatus.debugging) put_call_goal(=/2) + call/1 else the atom unify_exit`; any other opcode `assert(0)`.
@testset "WAMGAP4: put_vm_call: B_UNIFY_EXIT by the debug flag, an opcode with no goal" begin
    db = _RDB()
    ld = db.ld
    s = _wg2_open(db, LK.B_UNIFY_EXIT, LK.code[], _R[_rs("x"), _rs("y")])
    ld.debugstatus_debugging = false
    LK.PL_open_foreign_frame(ld)                # as in `_wg2_put`: the reference is in a frame newer than the query
    t = LK.PL_new_term_ref(ld)
    rc, pop = LK.put_vm_call(ld, t, s.fr, s.PC, LK.B_UNIFY_EXIT, false)
    @test rc === true && pop == 0
    @test lk_eq(lk_answer(ld, t), _rs("unify_exit"))
    ld.debugstatus_debugging = true
    t = LK.PL_new_term_ref(ld)
    rc, pop = LK.put_vm_call(ld, t, s.fr, s.PC, LK.B_UNIFY_EXIT, false)
    ld.debugstatus_debugging = false
    @test rc === true && pop == 0
    @test _rcanonical(lk_answer(ld, t)) ==
        _rcanonical(_wg2_call(_rf("=", _rs("x"), _rs("y"))))
    # C: `assert(0)` for an opcode that has no goal here (the type is Julia's AssertionError)
    t = LK.PL_new_term_ref(ld)
    @test_throws AssertionError LK.put_vm_call(ld, t, s.fr, s.PC, LK.H_VOID, false)
    _wg2_close(db, s)
end

# ── PL_put_choice, argvArithStack ─────────────────────────────────────────────────────────────────────────
# C (pl-trace.c PL_put_choice): `ch ? PL_put_intptr(t, (Word)ch - (Word)lBase) : PL_put_atom(t, ATOM_none)`; (pl-arith.h argvArithStack(n)): the first of the top n numbers.
@testset "WAMGAP4: PL_put_choice and argvArithStack" begin
    db = _RDB()
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    args = LK.PL_new_term_refs(ld, 0)
    qid = LK.PL_open_query(
        db.gd, ld, nothing, LK.PL_Q_NORMAL, _rproc(db, _rs("true")), args
    )
    q = ld.queries[LK.QueryFromQid(ld, qid)]
    fid2 = LK.PL_open_foreign_frame(ld)                     # a handle is in a frame (pl-fli.c:240 check_term_t)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_choice(ld, t, 0) === true
    @test lk_eq(lk_answer(ld, t), _rs("none"))
    @test q.choice != 0
    @test LK.PL_put_choice(ld, t, q.choice) === true
    @test lk_eq(lk_answer(ld, t), _rg(ld.choices[q.choice].base))
    LK.PL_close_foreign_frame(ld, fid2)
    LK.PL_close_query(ld, qid)
    LK.PL_discard_foreign_frame(ld, fid)

    _wg2_stack!(ld, 10, 20, 30)
    @test LK.argvArithStack(ld, 1) == 3
    @test LK.argvArithStack(ld, 2) == 2
    @test LK.argvArithStack(ld, 3) == 1
    @test ld.arith_numbers[LK.argvArithStack(ld, 2)].i == 20
    ld.arith_top = 0
end

# ── callBreakHook ───────────────────────────────────────────────────────────────────────────────────────
"A clause `prolog:break_hook(args..) :- body` added to a fresh database's `prolog` module (body `nothing`: a fact)."
function _wg2_hook!(db::_RDB, args::Vector{_R}, body::Union{Nothing, _R}=nothing)
    gd, ld = db.gd, db.ld
    pm = LK.lookupModule(gd, _rs("prolog"))
    hd = _rf("break_hook", args...)
    pr = LK.lookupProcedure(_rs("break_hook"), 7, pm)
    cl = LK.compileClause(gd, ld, hd, body, pr, pm)
    LK.assertDefinition!(gd, pr.definition, cl, LK.CL_END)
    return nothing
end

# a hook whose action is `act` whatever it is asked
_wg2_always!(db::_RDB, act::_R) =
    _wg2_hook!(db, _R[_rv(1), _rv(2), _rv(3), _rv(4), _rv(5), _rv(6), act])

"`callBreakHook(ld, fr, bfr, PC, op)` on the fixture `s` (opcode `op`); `(action, pop)`."
_wg2_hookcall(db::_RDB, s, op::LK.code; bfr::Int=0) =
    LK.callBreakHook(db.ld, s.fr, bfr, s.PC, op)

# the action constants as upstream numbers them (pl-wam.c break_action)
@testset "WAMGAP4: BRK_* numbering" begin
    @test (LK.BRK_ERROR, LK.BRK_CONTINUE, LK.BRK_TRACE, LK.BRK_DEBUG, LK.BRK_CALL) ==
        (0, 1, 2, 3, 4)
end

# C (callBreakHook at the pin): `if (!def->impl.any.defined) goto default_action` and default_action: `exception_term ? BRK_ERROR : debugging ? BRK_TRACE : BRK_CONTINUE`.
@testset "WAMGAP4: callBreakHook without a hook: the default action" begin
    db = _RDB()
    ld = db.ld
    s = _wg2_open(db, LK.I_VAR, LK.code[_wg2_var(0)], _R[_rs("a")])
    @test _wg2_hookcall(db, s, LK.I_VAR) == (LK.BRK_CONTINUE, 0)
    ld.debugstatus_debugging = true
    @test _wg2_hookcall(db, s, LK.I_VAR) == (LK.BRK_TRACE, 0)
    ld.debugstatus_debugging = false
    ld.exception_term = 1                                   # a pending exception wins over debugging
    ld.debugstatus_debugging = true
    @test _wg2_hookcall(db, s, LK.I_VAR) == (LK.BRK_ERROR, 0)
    ld.exception_term = 0
    ld.debugstatus_debugging = false
    _wg2_close(db, s)
end

# swipl 10.1.20 (probe_wamgap4_actions.out): `continue` goes on, `debug` goes on with the debug flag set, `fail` is the default action (the instruction runs),
# `throw(B)` raises B. The BRK numbers are C's; swipl shows the effect.
@testset "WAMGAP4: callBreakHook: the answers of a hook" begin
    for (ans, expected) in
        (("continue", LK.BRK_CONTINUE), ("trace", LK.BRK_TRACE), ("debug", LK.BRK_DEBUG))
        db = _RDB()
        _wg2_always!(db, _rs(ans))
        s = _wg2_open(db, LK.I_VAR, LK.code[_wg2_var(0)], _R[_rs("a")])
        @test _wg2_hookcall(db, s, LK.I_VAR) == (expected, 0)
        _wg2_close(db, s)
    end

    # a hook that FAILS gives the default action (probe `fail`: the instruction runs), TRACE while debugging
    db = _RDB()
    _wg2_hook!(db, _R[_rv(1), _rv(2), _rv(3), _rv(4), _rv(5), _rv(6), _rv(7)], _rs("fail"))
    s = _wg2_open(db, LK.I_VAR, LK.code[_wg2_var(0)], _R[_rs("a")])
    @test _wg2_hookcall(db, s, LK.I_VAR) == (LK.BRK_CONTINUE, 0)
    db.ld.debugstatus_debugging = true
    @test _wg2_hookcall(db, s, LK.I_VAR) == (LK.BRK_TRACE, 0)
    db.ld.debugstatus_debugging = false
    _wg2_close(db, s)

    # a hook that THROWS: the exception is pending, so the default action is BRK_ERROR (probe `throw`: the ball is raised in the clause)
    db = _RDB()
    _wg2_hook!(
        db,
        _R[_rv(1), _rv(2), _rv(3), _rv(4), _rv(5), _rv(6), _rv(7)],
        _rf("throw", _rs("wg2_ball"))
    )
    s = _wg2_open(db, LK.I_VAR, LK.code[_wg2_var(0)], _R[_rs("a")])
    @test _wg2_hookcall(db, s, LK.I_VAR) == (LK.BRK_ERROR, 0)
    @test db.ld.exception_term != 0
    LK.PL_clear_exception(db.ld)
    @test db.ld.exception_term == 0
    _wg2_close(db, s)

    # an answer that is none of the four: a message `prolog:break_hook/7: invalid action`, then the default action.
    # swipl then starts the tracer (probe `bogus`/`42`/`unbound`: "Call: (34) t:marker(1) ?"): `PL_warning` switches it on under the flag
    # `debug_on_error` (pl-init.c vwarning), so default_action finds `debugging` set: BRK_TRACE. With the flag off it is BRK_CONTINUE.
    for ans in (_rs("bogus"), _rg(42), _rf("call", _rg(1), _rg(2)), _rv(7)),
        on in (true, false)

        db = _RDB()
        if on
            LK.setPrologFlagMask!(db.ld, LK.PLFLAG_DEBUG_ON_ERROR)
        else
            LK.clearPrologFlagMask!(db.ld, LK.PLFLAG_DEBUG_ON_ERROR)
        end
        _wg2_hook!(db, _R[_rv(1), _rv(2), _rv(3), _rv(4), _rv(5), _rv(6), ans])
        s = _wg2_open(db, LK.I_VAR, LK.code[_wg2_var(0)], _R[_rs("a")])
        @test _wg2_hookcall(db, s, LK.I_VAR) == (on ? LK.BRK_TRACE : LK.BRK_CONTINUE, 0)
        _wg2_close(db, s)
    end
end

# C: the hook gets (ClauseRef, PC offset, Frame, Choice, Goal, Debug, Action): `PL_put_intptr(argv+1, PC - clause->codes)` (PC-1 here: PC is the 1-based opcode
# position), `PL_put_choice` (`none` for no choice point), `PL_put_bool(debugging)`, the goal from put_vm_call. swipl 10.1.20 (probe_wamgap4_goals.out): the hook gets
# `call(atom(a))` and `false` at pc 1; the clause is a blob.
@testset "WAMGAP4: callBreakHook: what the hook receives" begin
    db = _RDB()
    # matches only the exact arguments: PC offset 1 (opcode at position 2), no choice point, goal `call(var(a))`, debug false; the frame is an integer
    fr = _rv(3)
    _wg2_hook!(
        db,
        _R[
            _rv(1),
            _rg(1),
            fr,
            _rs("none"),
            _wg2_call(_rf("var", _rs("a"))),
            _rs("false"),
            _rv(7)
        ],
        _rf(",", _rf("integer", fr), _rf("=", _rv(7), _rs("trace")))
    )
    s = _wg2_open(db, LK.I_VAR, LK.code[_wg2_var(0)], _R[_rs("a")])
    @test _wg2_hookcall(db, s, LK.I_VAR) == (LK.BRK_TRACE, 0)
    _wg2_close(db, s)

    db = _RDB()
    _wg2_hook!(db, _R[_rv(1), _rv(2), _rv(3), _rv(4), _rv(5), _rs("true"), _rs("debug")])
    s = _wg2_open(db, LK.I_VAR, LK.code[_wg2_var(0)], _R[_rs("a")])
    @test _wg2_hookcall(db, s, LK.I_VAR) == (LK.BRK_CONTINUE, 0)       # debugging false: the hook's `true` does not match
    db.ld.debugstatus_debugging = true
    @test _wg2_hookcall(db, s, LK.I_VAR) == (LK.BRK_DEBUG, 0)
    db.ld.debugstatus_debugging = false
    _wg2_close(db, s)

    # a choice point is its position (an integer), not `none`
    db = _RDB()
    _wg2_hook!(
        db,
        _R[_rv(1), _rv(2), _rv(3), _rv(4), _rv(5), _rv(6), _rv(7)],
        _rf(",", _rf("integer", _rv(4)), _rf("=", _rv(7), _rs("debug")))
    )
    s = _wg2_open(db, LK.I_VAR, LK.code[_wg2_var(0)], _R[_rs("a")])
    @test _wg2_hookcall(db, s, LK.I_VAR) == (LK.BRK_CONTINUE, 0)        # bfr 0: `none` is no integer
    @test _wg2_hookcall(db, s, LK.I_VAR; bfr=s.q.choice) == (LK.BRK_DEBUG, 0)
    _wg2_close(db, s)
end

# C: `call(Goal)` as the answer: `argFrame(NFR, 0) = Goal's argument` and BRK_CALL; `*pop` is what put_vm_call put there.
@testset "WAMGAP4: callBreakHook: call(Goal) replies, the pop count, B_UNIFY_EXIT, the clause reference" begin
    # the hook answers `call(G)` for the goal G it is given (`call(var(a))`): the next frame's argument 0 becomes that goal
    db = _RDB()
    _wg2_hook!(db, _R[_rv(1), _rv(2), _rv(3), _rv(4), _rv(5), _rv(6), _rf("call", _rv(5))])
    s = _wg2_open(db, LK.I_VAR, LK.code[_wg2_var(0)], _R[_rs("a")])
    act, pop = _wg2_hookcall(db, s, LK.I_VAR)
    @test act == LK.BRK_CALL && pop == 0
    @test _rcanonical(lk_answer(db.ld, LK.argFrameP(s.base, 0))) ==
        _rcanonical(_wg2_call(_rf("var", _rs("a"))))
    _wg2_close(db, s)

    # A_LT: the pop count 2 comes back with BRK_CALL, the goal is `call(1<2)` (put_vm_call's)
    db = _RDB()
    _wg2_hook!(db, _R[_rv(1), _rv(2), _rv(3), _rv(4), _rv(5), _rv(6), _rf("call", _rv(5))])
    s = _wg2_open(db, LK.A_LT, LK.code[], _R[_rs("a")])
    _wg2_stack!(db.ld, 1, 2)
    act, pop = _wg2_hookcall(db, s, LK.A_LT)
    @test act == LK.BRK_CALL && pop == 2
    @test _rcanonical(lk_answer(db.ld, LK.argFrameP(s.base, 0))) ==
        _rcanonical(_wg2_call(_rf("<", _rg(1), _rg(2))))
    _wg2_close(db, s)

    # B_UNIFY_EXIT: the goal is `x=y` of the next frame's arguments whatever the debug flag (callBreakHook calls put_call_goal itself;
    # swipl 10.1.20 gave `call(448=439)`, the next frame's arguments as they were)
    db = _RDB()
    _wg2_hook!(db, _R[_rv(1), _rv(2), _rv(3), _rv(4), _rv(5), _rv(6), _rf("call", _rv(5))])
    s = _wg2_open(db, LK.B_UNIFY_EXIT, LK.code[], _R[_rs("x"), _rs("y")])
    act, pop = _wg2_hookcall(db, s, LK.B_UNIFY_EXIT)
    @test act == LK.BRK_CALL && pop == 0
    @test _rcanonical(lk_answer(db.ld, LK.argFrameP(s.base, 0))) ==
        _rcanonical(_wg2_call(_rf("=", _rs("x"), _rs("y"))))
    _wg2_close(db, s)

    # the first argument is the clause's reference: the same atom as PL_put_clref gives
    db = _RDB()
    _wg2_hook!(db, _R[_rv(1), _rv(2), _rv(3), _rv(4), _rv(5), _rv(6), _rf("call", _rv(1))])
    s = _wg2_open(db, LK.I_VAR, LK.code[_wg2_var(0)], _R[_rs("a")])
    act, _ = _wg2_hookcall(db, s, LK.I_VAR)
    @test act == LK.BRK_CALL
    got = db.ld.slots[LK.argFrameP(s.base, 0) + 1]
    ref = LK.PL_new_term_ref(db.ld)
    LK.PL_put_clref(db.gd, db.ld, ref, s.cl)
    @test got == db.ld.slots[ref + 1]
    _wg2_close(db, s)
end

# C: `case B_UNIFY_VAR: case B_UNIFY_FIRSTVAR: LD->slow_unify = true; goto default_action` — whatever a hook is defined, it is not called.
# Divergence: there is no `slow_unify` field to set, so only the default action is the answer.
@testset "WAMGAP4: callBreakHook: B_UNIFY_VAR and B_UNIFY_FIRSTVAR take the default action" begin
    for op in (LK.B_UNIFY_VAR, LK.B_UNIFY_FIRSTVAR)
        db = _RDB()
        _wg2_always!(db, _rs("debug"))                      # not asked
        s = _wg2_open(db, op, LK.code[_wg2_var(0)], _R[_rs("a")])
        @test _wg2_hookcall(db, s, op) == (LK.BRK_CONTINUE, 0)
        db.ld.debugstatus_debugging = true
        @test _wg2_hookcall(db, s, op) == (LK.BRK_TRACE, 0)
        db.ld.debugstatus_debugging = false
        _wg2_close(db, s)
    end
end

# C: `LD->query->parent->registers.pc += pc_offset` for the hook's run and `-= pc_offset` after it; pc_offset is `PC - clause->codes + 1 + arity` for an opcode with
# a first-variable operand (`CA1_FVAR`), 0 else. The parent's PC is put back whatever the hook answered.
@testset "WAMGAP4: callBreakHook: the parent query's PC is put back" begin
    for (op, operands, args) in (
        (LK.B_UNIFY_FV, LK.code[_wg2_var(0), _wg2_var(1)], _R[_rs("junk"), _rg(1)]),
        (LK.I_VAR, LK.code[_wg2_var(0)], _R[_rs("a")])
    )
        for ans in ("continue", "bogus")
            db = _RDB()
            _wg2_always!(db, _rs(ans))
            s = _wg2_open(db, op, operands, args)
            pc0 = s.q.registers_pc.pc
            _wg2_hookcall(db, s, op)
            @test s.q.registers_pc.pc == pc0
            _wg2_close(db, s)
        end
    end
end
