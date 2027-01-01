# ORIGINAL: S13LV3 — the built-ins and the C-interface functions on an unbound LOCAL variable (the word 0 in a frame slot;
# swipl-devel 18168e629eab: pl-prims.c `unify_vp`, `unify_with_occurs_check`, `unifiable`, pl-fli.c `bindConsVal`, pl-cont.c
# `put_environment`, pl-gvar.c `setval`, pl-attvar.c `put_attr/3`, `$suspend/3`, `scan_trail`).
# test/core_lang/test_s13lv3_wb.jl — white-box, on every term type: the word 0 is put into a slot by hand, so that each arm is reached
# alone, with no swipl answer to compare with (B_VOID and L_VOID leave such slots: test_s13lv5_swipl.jl); each expected value is read off the C function named in its testset.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))
_l3_aw(ld, n) = LK._atom_word!(ld, _rs(n))
const _L3_CTX = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)

"An engine with a foreign frame and `n` slots set to the word 0; `(ld, i)`: term reference `i + k` is slot `i + k + 1`."
function _l3_engine(n::Int)
    ld = LK.PL_local_data{_R}(LK.PL_global_data{_R}())
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, n)
    for k in 1:n
        ld.slots[t + k] = LK.word(0)
    end
    return ld, t
end

"No word on the global stack is a reference to the local stack."
_l3_no_local_ref(ld) =
    all(
        p -> !(LK.isRef(ld.gstack[p]) && LK.storage(ld.gstack[p]) == LK.STG_LOCAL),
        1:(ld.gTop)
    )

"The locations of the trail entries above `n`."
_l3_trail(ld, n) = [LK._trail_loc(e) for e in ld.trail[(n + 1):end]]

"""
`p(X) :- r, q(X)` stopped at the first of `r`'s two answers: `f(gd, ld, fr, pc, s)` with `p`'s frame, the instruction it resumes at and
the slot of `X`, whose word `f` may change (given back afterwards).
"""
function _l3_in_clause(f)
    db = _RDB()
    _radd!(db, _rf("l3_p", _rv(1)), _rconj(_rs("l3_r"), _rf("l3_q", _rv(1))))
    _radd!(db, _rs("l3_r"))
    _radd!(db, _rs("l3_r"))
    _radd!(db, _rf("l3_q", _rv(1)))
    calls = 0
    answers = _rcall(
        db, _rf("l3_p", _rg(1));
        at=(qid, k) -> begin
            k == 1 || return nothing
            ld = db.ld
            r = ld.frames[ld.choices[ld.BFR].frame]
            fr = r.parent
            s = LK.argFrameP(ld.frames[fr].base, 0) + 1
            old = ld.slots[s]
            fid = LK.PL_open_foreign_frame(ld)
            f(db.gd, ld, fr, r.programPointer.pc, s)
            LK.PL_discard_foreign_frame(ld, fid)
            ld.slots[s] = old
            calls += 1
            return nothing
        end
    )
    @test calls == 1 && length(answers) == 2                     # the clause ran on afterwards
    return nothing
end

@testset "_trail_loc, _loc_store!: a trail entry's location, a word stored on either stack" begin
    @test LK._trail_loc(LK._trail_loc_addr(5)) == 5 &&
        LK._trail_loc(LK._trail_loc_addr(-5)) == -5
    ld, i = _l3_engine(1)
    g = LK.allocGlobalCells!(ld, 1)
    n, a, b = length(ld.trail), _l3_aw(ld, :a), _l3_aw(ld, :b)
    LK._loc_store!(ld, g, a)
    LK._loc_store!(ld, -(i + 1), b)
    @test ld.gstack[g] == a && ld.slots[i + 1] == b && length(ld.trail) == n
end

# SYNC: 11.1.3 9b471be31: the binding of the variable is trailed
@testset "unify_vp: a variable above the cell is bound to it, trailed" begin
    ld, i = _l3_engine(1)
    g = LK.allocGlobalCells!(ld, 1)
    n, top = length(ld.trail), ld.gTop
    ld.gstack[g] = _l3_aw(ld, :old)
    LK.unify_vp(ld, g, -(i + 1))                                 # vp < val: setVar(*vp); Trail(val, makeRefG(vp))
    @test ld.gstack[g] == 0 && ld.slots[i + 1] == LK.makeRefG(g)
    @test length(ld.trail) == n + 1 && LK._trail_loc(ld.trail[end]) == -(i + 1) &&
        ld.gTop == top
    lo = LK.allocGlobalCells!(ld, 2)
    LK.unify_vp(ld, lo + 1, lo)                                  # val < vp: *vp = makeRefG(val)
    @test ld.gstack[lo] == 0 && ld.gstack[lo + 1] == LK.makeRefG(lo)
    @test length(ld.trail) == n + 1                              # the cell itself is no variable of the program: not trailed
end

@testset "bindConsVal: a local variable becomes the argument cell, no cell of its own, untrailed" begin
    ld, i = _l3_engine(3)
    n, top = length(ld.trail), ld.gTop
    fd = LK.lookupFunctorDef(ld.functors, _l3_aw(ld, :f), 1)
    @test LK.PL_cons_functor(ld, i, fd, i + 1)
    @test ld.gTop == top + 2 && ld.gstack[top + 2] == 0
    @test ld.slots[i + 2] == LK.makeRefG(top + 2)
    @test LK.PL_cons_list(ld, i, i + 1, i + 2)                   # the head's variable is an older cell now, the tail's a slot
    @test ld.gTop == top + 5 && ld.gstack[top + 4] == LK.makeRefG(top + 2)
    @test ld.gstack[top + 5] == 0 && ld.slots[i + 3] == LK.makeRefG(top + 5)
    @test length(ld.trail) == n && _l3_no_local_ref(ld)
end

@testset "put_environment: a local variable becomes the environment's cell, trailed" begin
    _l3_in_clause() do gd, ld, fr, pc, s
        env = LK.PL_new_term_ref(ld)
        ld.slots[s] = LK.word(0)
        m = LK.Mark(ld)
        @test LK.put_environment(gd, ld, env, fr, pc, false)
        c = LK.valPtr(ld.slots[env + 1]) + 4                     # after the functor, Context, Clause and PC
        @test ld.gTop == c && ld.gstack[c] == 0                  # setVar(*p), no cell of its own
        @test ld.slots[s] == LK.makeRefG(c)                      # *vp = makeRefG(p)
        @test _l3_trail(ld, m.trailtop) == [-s]                  # LTrail(vp)
        LK.Undo!(ld, m)
        LK.DiscardMark(ld, m)
        @test ld.slots[s] == 0
    end
end

@testset "scan_trail: the mark goes to the assigned slot, and off again" begin
    _l3_in_clause() do gd, ld, fr, pc, s
        a = _l3_aw(ld, :a)
        ld.slots[s] = a
        m = LK.Mark(ld)
        LK.TrailAssignment!(ld, -s)
        cells = ld.gstack[1:(ld.gTop)]
        LK.scan_trail(ld, ld.BFR, true)
        @test ld.slots[s] == a | LK.MARK_MASK && ld.gstack[1:(ld.gTop)] == cells
        LK.scan_trail(ld, ld.BFR, false)
        @test ld.slots[s] == a && ld.gstack[1:(ld.gTop)] == cells
        LK.Undo!(ld, m)
        LK.DiscardMark(ld, m)
    end
end

@testset "\$suspend/3: a local goal variable is copied as the word 0, not globalised (linkValNoG)" begin
    _l3_in_clause() do gd, ld, fr, pc, s
        t = LK.PL_new_term_refs(ld, 3)
        ld.slots[t + 1] = LK.word(0)
        ld.slots[t + 2] = _l3_aw(ld, :l3_attr)
        ld.slots[t + 3] = LK.word(0)
        env, ld.environment_frame = ld.environment_frame, fr
        m = LK.Mark(ld)
        @test LK.pl_dsuspend3_va(ld, t, 3, _L3_CTX) == LK.FTRUE
        ld.environment_frame = env
        c = m.globaltop + 1                                      # t = gTop: `Module:Goal`
        @test ld.gstack[c] == LK.lookupFunctorDef(ld.functors, _l3_aw(ld, :(:)), 2)
        @test ld.gstack[c + 2] == 0 && ld.slots[t + 3] == 0
        @test LK._deref_loc(ld, -(t + 1))[1] == LK.DU_ATTVAR
        LK.Undo!(ld, m)
        LK.DiscardMark(ld, m)
        @test ld.slots[t + 1] == 0
    end
end

@testset "b_setval: a local value is globalised, trailed" begin
    ld, i = _l3_engine(2)
    name = _l3_aw(ld, :l3_key)
    ld.slots[i + 1] = name
    m = LK.Mark(ld)
    @test LK.gvar_setval(ld, i, i + 1, LK.SETVAL_BACKTRACKABLE)
    v = m.globaltop + 1
    @test ld.slots[i + 2] == LK.makeRefG(v) && ld.gstack[v] == 0
    @test -(i + 2) in _l3_trail(ld, m.trailtop)
    g = LK.lookup_gvar(ld, name)
    @test LK.isRef(g) && LK._deref_loc(ld, LK.unRef(g)) == (LK.DU_CELL, LK.word(0), v)
    @test _l3_no_local_ref(ld)
end

@testset "put_attr/3: a local value is globalised before the attributed variable is made" begin
    ld, i = _l3_engine(3)
    name = _l3_aw(ld, :l3_attr)
    ld.slots[i + 2] = name
    m = LK.Mark(ld)
    @test LK.pl_put_attr3_va(ld, i, 3, _L3_CTX) == LK.FTRUE
    v = m.globaltop + 1                                          # p = gTop++
    @test ld.slots[i + 3] == LK.makeRefG(v) && ld.gstack[v] == 0
    k, _, av = LK._deref_loc(ld, -(i + 1))
    @test k == LK.DU_ATTVAR && av > v
    found, vp = LK.find_attr(ld, av, name)
    @test found && LK._deref_loc(ld, vp) == (LK.DU_CELL, LK.word(0), v)
    @test _l3_no_local_ref(ld)
    LK.Undo!(ld, m)
    @test ld.slots[i + 1] == 0 && ld.slots[i + 3] == 0
end

@testset "unify_with_occurs_check: a local variable is bound, in both orders" begin
    for swap in (false, true)
        ld, i = _l3_engine(2)
        c = LK.allocGlobalCells!(ld, 2)
        ld.gstack[c] = LK.lookupFunctorDef(ld.functors, _l3_aw(ld, :f), 1)
        w = LK.consPtr(c, LK.TAG_COMPOUND | LK.STG_GLOBAL)       # f(_)
        ld.slots[i + 2] = w
        l1, l2 = swap ? (-(i + 2), -(i + 1)) : (-(i + 1), -(i + 2))
        rc = LK.unify_with_occurs_check_cells(ld, l1, l2, LK.OCCURS_CHECK_TRUE)
        @test rc == LK.BOOLEX_TRUE && ld.slots[i + 1] == w
    end
end

@testset "unifiable/3: a local variable becomes the substitution's cell" begin
    for swap in (false, true)
        ld, i = _l3_engine(3)
        a = _l3_aw(ld, :a)
        x, y = swap ? (2, 1) : (1, 2)
        ld.slots[i + y] = a
        top = ld.gTop
        @test LK.unifiable_cells(ld, i, i + 1, i + 2)            # [X = a]
        @test ld.gTop == top + 6                                 # '[|]'(=, []) and =(X, a): no cell for X itself
        @test ld.slots[i + x] == LK.makeRefG(top + 5) && ld.gstack[top + 5] == 0
        @test ld.gstack[top + 6] == a
        @test LK._deref_loc(ld, -(i + 3))[2] ==
            LK.consPtr(top + 1, LK.TAG_COMPOUND | LK.STG_GLOBAL)
        @test _l3_no_local_ref(ld)
    end
end

@testset "unifiable's restore of one assignment works on the entry's stack" begin
    ld, i = _l3_engine(1)
    a, n = _l3_aw(ld, :a), length(ld.trail)
    ld.slots[i + 1] = a
    LK.TrailAssignment!(ld, -(i + 1))
    ld.slots[i + 1] = _l3_aw(ld, :b)
    LK._unifiable_restore_wakeup_cell!(ld)                       # *tt->address = trailVal(p)
    @test ld.slots[i + 1] == a && length(ld.trail) == n
    LK._trail_push!(ld, LK._trail_loc_addr(-(i + 1)))
    LK._unifiable_restore_wakeup_cell!(ld)                       # setVar(*p)
    @test ld.slots[i + 1] == 0 && length(ld.trail) == n
end

# The walks that name variables by term reference take an unbound slot at the root as it is (DIVERGES in src/pl-prims.jl): no global
# cell, no trail entry, no mark; the term reference made names the slot (pl-prims.c `term_variables_loop`, read from the C).
@testset "term_variables_to_termv: a local variable at the root stays a slot, both functions" begin
    for (f, flags, count) in (
        (LK.term_variables_to_termv_cells, 0, 1),
        (LK.term_variables_to_termv_first_cells, LK.TV_SINGLETON, 1),
        (LK.term_variables_to_termv_first_cells, LK.TV_SHARED, 0)
    )
        ld, i = _l3_engine(1)
        top, n = ld.gTop, length(ld.trail)
        c, v0 = f(ld, i, typemax(Int), flags)
        @test c == count
        count == 1 && @test ld.slots[v0 + 1] == LK.makeRefLok(i + 1)
        @test ld.slots[i + 1] == 0 && ld.gTop == top && length(ld.trail) == n
        @test isempty(ld.cycle_vstack) && !any(ld.tv_seen)
    end
end

# swipl: `'$free_variable_set'(G, O, V)` on an unbound G gives `V = v(G)` and O a variable of its own.
@testset "\$free_variable_set/3: an unbound local goal is its own free variable" begin
    ld, i = _l3_engine(3)
    top = ld.gTop
    @test LK.pl_free_variable_set3_va(ld, i, 3, _L3_CTX) == LK.FTRUE
    k, w, _ = LK._deref_loc(ld, -(i + 3))
    @test k == LK.DU_WORD && LK._is_gcompound(w)
    g = LK._deref_loc(ld, -(i + 1))
    @test g == (LK.DU_CELL, LK.word(0), top + 2)                   # the argument of v/1: no cell of its own
    @test ld.gTop == top + 3                                       # v/1 and the cell GoalOut and the goal are bound to
    @test isempty(ld.cycle_vstack) && !any(ld.tv_seen)
    @test LK._deref_loc(ld, LK.valPtr(w) + 1) == g                 # v(G)
    @test LK._deref_loc(ld, -(i + 2))[1] == LK.DU_CELL && LK._deref_loc(ld, -(i + 2)) != g
    @test _l3_no_local_ref(ld)
end

@testset "ground_cells, nonground/2: a local variable is the variable found" begin
    ld, i = _l3_engine(2)
    @test LK.ground_cells(ld, -(i + 1)) == -(i + 1)
    @test LK.pl_nonground2_va(ld, i, 2, _L3_CTX) == LK.FTRUE       # swipl: V == Term
    v = LK._deref_loc(ld, -(i + 1))
    @test v[1] == LK.DU_CELL && v[3] > 0 && LK._deref_loc(ld, -(i + 2)) == v
    @test _l3_no_local_ref(ld)
end

# swipl: `numbervars(N, 0, E)` gives N = '$VAR'(0), E = 1
@testset "numberVars: a local variable is bound to '\$VAR'(0)" begin
    ld, i = _l3_engine(1)
    opts = LK.nv_options{_R}(LK.mk_sym(_R, Symbol("\$VAR")), 0, LK.AV_SKIP, 0, false)
    @test LK.numberVars(ld, i, opts, 0) == 1
    k, w, _ = LK._deref_loc(ld, -(i + 1))
    @test k == LK.DU_WORD && LK._is_gcompound(w)
    @test _l3_no_local_ref(ld)
end

# swipl (occurs_check=true): put_attr(W, a, 1), unifiable(W, f(W), L) fails, in both orders; with `error` both orders raise
# occurs_check(W, f(W)). A variable not in the term: `[W = f(x)]`, in both orders.
@testset "unifiable/3: an attributed variable under the occurs check" begin
    for flag in (LK.OCCURS_CHECK_TRUE, LK.OCCURS_CHECK_ERROR), swap in (false, true),
        cyclic in (true, false)

        ld, i = _l3_engine(5)
        ld.slots[i + 2] = _l3_aw(ld, :l3_attr)
        ld.slots[i + 3] = _l3_aw(ld, :x)
        @test LK.pl_put_attr3_va(ld, i, 3, _L3_CTX) == LK.FTRUE
        k, _, av = LK._deref_loc(ld, -(i + 1))
        @test k == LK.DU_ATTVAR
        c = LK.allocGlobalCells!(ld, 2)
        ld.gstack[c] = LK.lookupFunctorDef(ld.functors, _l3_aw(ld, :f), 1)
        ld.gstack[c + 1] = cyclic ? LK.makeRefG(av) : _l3_aw(ld, :x)
        ld.slots[i + 4] = LK.consPtr(c, LK.TAG_COMPOUND | LK.STG_GLOBAL)
        ld.prolog_flag_occurs_check = flag
        t1, t2 = swap ? (i + 3, i) : (i, i + 3)
        @test LK.unifiable_cells(ld, t1, t2, i + 4) == !cyclic
        @test (ld.exception_term != 0) == (cyclic && flag == LK.OCCURS_CHECK_ERROR)
    end
end

# pl-copyterm.c `mark_vars`: the only variable is in the term reference itself, which no other term refers to.
@testset "mark_vars, copy_term/4: a local variable as the variables to copy (S13LV5)" begin
    ld, i = _l3_engine(1)
    n, g = length(ld.trail), ld.gTop                # (a new engine has cells of its own)
    for set in (true, false)
        @test LK.mark_vars(ld, i, set)
        @test ld.slots[i + 1] == LK.word(0) && length(ld.trail) == n && ld.gTop == g
    end
    p = LK.allocGlobalCells!(ld, 1)                     # a global variable's mark is set and cleared as before
    ld.gstack[p] = LK.word(0)
    ld.slots[i + 1] = LK.makeRefG(p)
    LK.mark_vars(ld, i, true)
    @test LK._cp_vm(ld, p) == LK._CPV_FIRST
    LK.mark_vars(ld, i, false)
    @test LK._cp_vm(ld, p) == 0x00
end
