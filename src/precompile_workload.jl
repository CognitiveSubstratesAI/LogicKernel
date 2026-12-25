# ORIGINAL: the precompile workload — PrecompileTools runs it while LogicKernel precompiles, so a fresh process starts with the hot paths compiled; swipl-devel is C and has no JIT to warm.
#
# MEASURED before it (2026-10-03, three fresh processes, a quiet machine): `using LogicKernel` took
# 0.02 s, then ~10 s (10.0–13.3) went to JIT these hot paths at their first call — in EVERY fresh
# process. The workload pays that once, at precompile time, for every later process: CI, the test
# runner, a fresh clone.
#
# SMALL AND REPRESENTATIVE (user, 2026-10-03): the hot paths on `DefaultTerm` only — nothing
# test-only, no other term implementation. Since T1 `DefaultTerm` has the payload the test files ask for, so they run on
# this code; its number types need no step of their own (src/default_term.jl splits a value's type inside each method, so
# compiling the method compiles every branch). A developer can switch it off for one checkout, so an edit
# to src/ does not pay it at every precompile: `tools/warm.sh workload off` (PrecompileTools'
# `precompile_workload` preference, in the gitignored LocalPreferences.toml). CI and fresh clones
# keep it.
using PrecompileTools: @compile_workload

"""
The hot paths on `DefaultTerm`, once each: terms, the standard order, unification, `=@=`, the term
hashes, numbers by kind, the clause database (assert, call through the index, retract), the local
stack, and a query through the VM's run loop — one very large function, so the workload is where a
fresh process stops paying for it (V4a). Nothing test-only, no other term implementation (user,
2026-10-03).
"""
function _precompile_workload()::Nothing
    T = DefaultTerm
    a, b, nil = mk_sym(T, :a), mk_sym(T, :b), mk_nil(T)
    one, half, s = mk_gnd(T, 1), mk_gnd(T, 1.5), mk_gnd(T, "s")
    x, y = mk_var(T, UInt64(1)), mk_var(T, UInt64(2))
    f, cons = mk_sym(T, :f), mk_sym(T, Symbol("[|]"))
    l = mk_expr(T, T[cons, one, mk_expr(T, T[cons, s, nil])])
    t1 = mk_expr(T, T[f, a, x, l, half])
    t2 = mk_expr(T, T[f, y, b, l, half])
    compareStandard(t1, t2)
    compareStandard(t1, t2, true)
    gd = setupProlog(T)                         # unbooted (LB4 b2-1): the workload neither boots nor fills the template registry
    ld = PL_local_data{T}(gd)
    u = PL_new_term_refs(ld, 2)                 # unification on the cells: `=`, then under the
    vm = PutVarMap()                            # `occurs_check` flag (unify_with_occurs_check/2)
    putSlotValue!(ld, u + 1, t1, vm)
    putSlotValue!(ld, u + 2, t2, vm)
    m = Mark(ld)
    PL_unify(ld, u, u + 1)
    Undo!(ld, m)
    ld.prolog_flag_occurs_check = OCCURS_CHECK_TRUE
    PL_unify(ld, u, u + 1)
    ld.prolog_flag_occurs_check = OCCURS_CHECK_FALSE
    Undo!(ld, m)
    PL_reset_term_refs(ld, u)
    is_variant_ptr(t1, t2)
    pl_variant_sha1(t1)
    pl_variant_hash(t1)
    pl_term_hash(mk_expr(T, T[f, a, one]))
    number_kind(one) === NUM_INTEGER && int64_value(one)
    number_kind(half) === NUM_FLOAT && float_value(half)
    user = MODULE_user(gd)
    proc = lookupProcedure(mk_sym(T, :p), 2, user)
    def = proc.definition
    setDynamicDefinition!(gd, def, true)
    for i in 1:20
        h = mk_expr(T, T[mk_sym(T, :p), mk_gnd(T, i), i % 2 == 0 ? a : nil])
        assertDefinition!(                      # a fact into a fresh predicate: never refused
            gd, ld, def, compileClause(gd, ld, h, nothing, proc, user)::Clause{T}, CL_END
        )::ClauseRef{T}
    end
    lookupBodyProcedure(gd, mk_expr(T, T[mk_sym(T, :p), x, a]), user)
    # a rule (V2): q(X, Y) :- p(X, a), p(Y, X) — a call, and a last call with its LCO block
    q = lookupProcedure(mk_sym(T, :q), 2, user)
    body = mk_expr(
        T,
        T[
            mk_sym(T, Symbol(",")), mk_expr(T, T[mk_sym(T, :p), x, a]),
            mk_expr(T, T[mk_sym(T, :p), y, x])
        ]
    )
    compileClause(gd, ld, mk_expr(T, T[mk_sym(T, :q), x, y]), body, q, user)
    goal = PL_new_term_ref(ld)                  # clause/2, retract/1: the head in a term reference
    putSlotValue!(ld, goal + 1, mk_expr(T, T[mk_sym(T, :p), mk_gnd(T, 7), x]))
    pl_clause!(gd, ld, def, goal, _ -> true)
    putSlotValue!(ld, goal + 1, mk_expr(T, T[mk_sym(T, :p), x, nil]))
    pl_retract!(gd, ld, def, goal, _ -> false)
    PL_reset_term_refs(ld, goal)
    # the local stack (V3): a frame, a choice point, a foreign frame with term references
    fr = pushFrame!(ld, ld.lTop)
    ld.lTop = argFrameP(ld.frames[fr].base, 2)
    newChoice(ld, CHP_CLAUSE, fr)
    fid = PL_open_foreign_frame(ld)
    r = PL_new_term_refs(ld, 2)
    PL_put_term(ld, r, r + 1)
    PL_close_foreign_frame(ld, fid)
    ld.BFR = 0
    lowerLTop!(ld, ld.frames[fr].base)
    # a query (V4a): p(7, X) through the run loop, every answer
    fid = PL_open_foreign_frame(ld)
    args = PL_new_term_refs(ld, 2)
    setSlotValue!(ld, args + 1, mk_gnd(T, 7))                   # term reference args + 0
    qid = PL_open_query(gd, ld, nothing, PL_Q_NORMAL | PL_Q_EXT_STATUS, proc, args)
    rc = PL_next_solution(gd, ld, qid)
    while rc == PL_S_TRUE
        rc = PL_next_solution(gd, ld, qid)
    end
    PL_close_query(ld, qid)
    PL_close_foreign_frame(ld, fid)
    return nothing
end

@compile_workload _precompile_workload()
