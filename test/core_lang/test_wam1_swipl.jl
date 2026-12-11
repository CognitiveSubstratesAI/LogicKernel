# ORIGINAL: WAM1's gate: the leaf helpers of pl-wam.c's break hook (src/pl-wam.jl), swipl-devel 18168e629eab.
# test/core_lang/test_wam1_swipl.jl — grow_trail_ptr (pl-wam.c:1528), protect_var (:1046), unify_gl (:1058), put_call_goal (:1078).
#   * EXPECTED VALUES: none of the four is reachable from a predicate (they run only inside callBreakHook, which `prolog:break_hook/7`
#     reaches under the debugger's break points; swipl 10.1.20 cannot be asked about them alone), so every value is HAND-WRITTEN from the C
#     at the pin: what the C stores where (unify_gl: `setVar(*g); *l = makeRefG(g)` for an unbound variable, `*g = *l` for a constant),
#     the order of put_call_goal's arguments (`*gp++ = fd->functor; unify_gl(gp++, ap++, false)`), protect_var's one new term
#     reference, grow_trail_ptr's push after `ensureGlobalSpace(0, ALLOW_GC)`. Each row's value is written in the row, not read back
#     from the function under test; a model is plain Julia arithmetic (positions, counts), never the kernel's own helper.
#   * DIVERGES (see src/pl-wam.jl): no variable lives in a frame slot, so "the local variable is bound to `g`" is the slot's global cell
#     `q` bound to a reference to `g` (trailed below `mark_bar`); the rows read `ld.gstack[q]` and the trail for it.
#   * The rows are white-box on `ld` (the kernel has no other view of a slot or the trail); a deliberate wrong value MUST fail a row
#     (the mutants of tools/mutants/WAM1.py name the rows they expect to fail).
# UNVERIFIED on the kernel: gate decides (nothing was run when this file was written).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"A database with the facts `facts` (heads) and its engine; `(db, ld)`."
function _w1_db(facts::_R...)
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    for f in facts
        _radd!(db, f)
    end
    return db, db.ld
end

"A fresh unbound global cell at position `q` (its word 0)."
function _w1_cell!(ld)
    q = LK.allocGlobalCells!(ld, 1)
    ld.gstack[q] = LK.word(0)
    return q
end

@testset "grow_trail_ptr: one trail entry for the cell, in order; a refused limit pushes nothing" begin
    db, ld = _w1_db()
    c1 = _w1_cell!(ld)
    c2 = _w1_cell!(ld)
    fid = LK.PL_open_foreign_frame(ld)
    n0 = length(ld.trail)
    @test LK.grow_trail_ptr(ld, c1) === true
    @test length(ld.trail) == n0 + 1                            # exactly one entry
    @test LK._trail_pos(ld.trail[n0 + 1]) == c1                 # the cell's position
    @test !LK.isTrailVal(ld.trail[n0 + 1])                      # an address entry, not an assignment's value entry
    @test LK.grow_trail_ptr(ld, c2) === true
    @test length(ld.trail) == n0 + 2
    @test LK._trail_pos(ld.trail[n0 + 1]) == c1                 # the earlier entry is left alone
    @test LK._trail_pos(ld.trail[n0 + 2]) == c2                 # and the new one is on top
    # the limit AT the use (not below it): zero cells asked for still fit, so the call goes through
    c4 = _w1_cell!(ld)
    lim1 = ld.stacks_limit
    ld.stacks_limit = LK._stacks_in_use(ld, 0)
    @test LK.grow_trail_ptr(ld, c4) === true
    @test length(ld.trail) == n0 + 3
    @test LK._trail_pos(ld.trail[n0 + 3]) == c4
    ld.stacks_limit = lim1
    # the limit refuses: `ensureGlobalSpace(0)` raises the overflow, nothing is trailed (the third cell is not on the trail)
    c3 = _w1_cell!(ld)
    lim0 = ld.stacks_limit
    ld.stacks_limit = 0
    @test LK.grow_trail_ptr(ld, c3) === false
    @test length(ld.trail) == n0 + 3
    @test ld.exception_term != 0                                # the pending resource error
    ld.stacks_limit = lim0
    LK.PL_clear_exception(ld)
end

@testset "protect_var: one new term reference holding the slot's word" begin
    db, ld = _w1_db()
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_ref(ld)                                  # a slot holding a reference to a fresh cell
    atomw = LK._atom_word!(ld, _rs("w1atom"))
    b = LK.PL_new_term_ref(ld)
    ld.slots[b + 1] = atomw                                     # a slot holding an atom
    top0 = ld.lTop
    size0 = ld.fliframes[ld.fli_context].size
    @test LK.isRef(ld.slots[a + 1])                             # (guard: the slot is a reference)
    t = LK.protect_var(ld, a + 1)
    @test t == top0                                             # the reference is made at the old top
    @test ld.lTop == top0 + 1                                   # one slot more
    @test ld.fliframes[ld.fli_context].size == size0 + 1        # owned by the open foreign frame
    @test ld.slots[t + 1] == ld.slots[a + 1]                    # the same reference to the same cell
    @test LK.unRef(ld.slots[t + 1]) == LK.unRef(ld.slots[a + 1])   # (the cell the reference names)
    t2 = LK.protect_var(ld, b + 1)
    @test t2 == top0 + 1 && ld.lTop == top0 + 2
    @test ld.slots[t2 + 1] == atomw                             # an atom is copied as it is
    @test ld.slots[b + 1] == atomw                              # and the source slot is left alone
    # a side value (a float in a slot older than the innermost foreign frame): the entry is copied with the word
    c = LK.PL_new_term_ref(ld)
    fid2 = LK.PL_open_foreign_frame(ld)
    LK.setSlotValue!(ld, c + 1, _rg(2.5))
    @test ld.slots[c + 1] == LK.SLOT_VALUE                      # (guard: the slot carries its own side entry)
    t3 = LK.protect_var(ld, c + 1)
    @test ld.slots[t3 + 1] == LK.SLOT_VALUE
    @test ld.slot_values[t3 + 1] == ld.slot_values[c + 1]
    LK.PL_discard_foreign_frame(ld, fid2)
    LK.PL_discard_foreign_frame(ld, fid)
end

@testset "unify_gl: an unbound variable becomes the new cell; a constant is copied; firstvar protects" begin
    db, ld = _w1_db()
    qold = _w1_cell!(ld)                                        # older than the frame: its binding is trailed
    fid = LK.PL_open_foreign_frame(ld)
    ld.mark_bar = ld.gTop                                       # (a fresh engine may hold NO_MARK_BAR, every binding trailed: set the bar here)
    qnew = _w1_cell!(ld)                                        # newer than the frame: its binding is not trailed
    @test qold <= ld.mark_bar && qnew > ld.mark_bar             # (guards: the two sides of the trail test)
    a = LK.PL_new_term_ref(ld)
    ld.slots[a + 1] = LK.makeRefG(qold)
    b = LK.PL_new_term_ref(ld)
    ld.slots[b + 1] = LK.makeRefG(qnew)
    # an unbound variable of the slot, older than the mark: the cell `g` is the variable, `q` points at it, the binding is trailed
    g1 = _w1_cell!(ld)
    ld.gstack[g1] = LK.word(0x77)                               # (a leftover: unify_gl must clear it, `setVar(*g)`)
    n0 = length(ld.trail)
    @test LK.unify_gl(ld, g1, a + 1, false) === nothing
    @test ld.gstack[g1] == LK.word(0)                           # g is unbound
    @test ld.gstack[qold] == LK.makeRefG(g1)                    # the old variable is bound to g
    @test ld.slots[a + 1] == LK.makeRefG(qold)                  # the slot still names its cell
    @test length(ld.trail) == n0 + 1
    @test LK._trail_pos(ld.trail[n0 + 1]) == qold               # the binding of the older cell is trailed
    # the same for a variable newer than the mark: bound, not trailed
    g2 = _w1_cell!(ld)
    n1 = length(ld.trail)
    LK.unify_gl(ld, g2, b + 1, false)
    @test ld.gstack[g2] == LK.word(0)
    @test ld.gstack[qnew] == LK.makeRefG(g2)
    @test length(ld.trail) == n1
    # a constant: copied, nothing bound, nothing trailed; an atom, a small integer
    atomw = LK._atom_word!(ld, _rs("w1const"))
    intw = LK.consInt(Int64(42))
    s1 = LK.PL_new_term_ref(ld)
    s2 = LK.PL_new_term_ref(ld)
    ld.slots[s1 + 1] = atomw
    ld.slots[s2 + 1] = intw
    g3 = _w1_cell!(ld)
    g4 = _w1_cell!(ld)
    n2 = length(ld.trail)
    LK.unify_gl(ld, g3, s1 + 1, false)
    LK.unify_gl(ld, g4, s2 + 1, false)
    @test ld.gstack[g3] == atomw
    @test ld.gstack[g4] == intw
    @test length(ld.trail) == n2
    # a bound variable: the reference is followed to its value (two links, then an atom)
    q3 = _w1_cell!(ld)
    q2 = _w1_cell!(ld)
    ld.gstack[q3] = atomw
    ld.gstack[q2] = LK.makeRefG(q3)
    s3 = LK.PL_new_term_ref(ld)
    ld.slots[s3 + 1] = LK.makeRefG(q2)
    g5 = _w1_cell!(ld)
    LK.unify_gl(ld, g5, s3 + 1, false)
    @test ld.gstack[g5] == atomw                                # the value, not the reference
    @test ld.gstack[q2] == LK.makeRefG(q3)                      # the chain is left as it was
    # a chain of references that ends in an unbound variable: that variable (not the first link) is bound to g
    q5 = _w1_cell!(ld)
    q6 = _w1_cell!(ld)
    ld.gstack[q6] = LK.makeRefG(q5)                             # q6 -> q5, q5 unbound
    s7 = LK.PL_new_term_ref(ld)
    ld.slots[s7 + 1] = LK.makeRefG(q6)
    g9 = _w1_cell!(ld)
    LK.unify_gl(ld, g9, s7 + 1, false)
    @test ld.gstack[g9] == LK.word(0)
    @test ld.gstack[q5] == LK.makeRefG(g9)                      # the end of the chain is bound to g
    @test ld.gstack[q6] == LK.makeRefG(q5)                      # the link is left as it was
    # has_firstvar: protect_var runs (one new term reference), and a slot of no variable yet gets a fresh cell
    s4 = LK.PL_new_term_ref(ld)
    ld.slots[s4 + 1] = LK.word(0)                               # a firstvar slot: never written
    g6 = _w1_cell!(ld)
    top0 = ld.lTop
    size0 = ld.fliframes[ld.fli_context].size
    LK.unify_gl(ld, g6, s4 + 1, true)
    @test ld.lTop == top0 + 1 && ld.fliframes[ld.fli_context].size == size0 + 1   # the protecting reference
    @test ld.slots[top0 + 1] == ld.slots[s4 + 1] != LK.word(0)  # it holds the slot's (new) reference
    q4 = LK.unRef(ld.slots[s4 + 1])
    @test ld.gstack[g6] == LK.word(0) && ld.gstack[q4] == LK.makeRefG(g6)   # the fresh variable is bound to g
    # has_firstvar with a slot that holds a variable already: the slot is not given another cell
    s5 = LK.PL_new_term_ref(ld)
    w5 = ld.slots[s5 + 1]
    g7 = _w1_cell!(ld)
    top1 = ld.lTop
    LK.unify_gl(ld, g7, s5 + 1, true)
    @test ld.slots[s5 + 1] == w5
    @test ld.lTop == top1 + 1
    @test ld.gstack[LK.unRef(w5)] == LK.makeRefG(g7)
    # without has_firstvar no term reference is made
    s6 = LK.PL_new_term_ref(ld)
    g8 = _w1_cell!(ld)
    top2 = ld.lTop
    LK.unify_gl(ld, g8, s6 + 1, false)
    @test ld.lTop == top2
    LK.PL_discard_foreign_frame(ld, fid)
end

"Open the query of `goal` (a fact of `db`) and put argument words `argwords` in the frame being made; `(fid, t, qid, nfr)`."
function _w1_query(db, goal::_R, argwords::Vector{UInt64})
    gd, ld = db.gd, db.ld
    _, n = _rfunctor(goal)
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    args = LK.PL_new_term_refs(ld, n)
    qid = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_NORMAL, _rproc(db, goal), args)
    @assert LK.ensureLocalSpace(ld, 64)
    nfr = ld.lTop + 8                                           # not lTop: the frame being made is found through the query
    ld.queries[ld.query].next_environment = nfr                 # LD->query->next_environment
    for (i, w) in enumerate(argwords)
        ld.slots[LK.argFrameP(nfr, i - 1) + 1] = w
    end
    return fid, t, qid, nfr
end

@testset "put_call_goal: the goal of the call from the frame being made" begin
    foo3 = _rf("w1foo", _rs("a"), _rg(7), _rs("c"))
    db, ld = _w1_db(foo3, _rs("w1bar"))
    aw = LK._atom_word!(ld, _rs("a"))
    cw = LK._atom_word!(ld, _rs("c"))
    iw = LK.consInt(Int64(7))
    # arity 3: functor, then the three arguments in order (an atom, a small integer, an atom)
    fid, t, qid, nfr = _w1_query(db, foo3, [aw, iw, cw])
    top0 = ld.lTop
    @test LK.put_call_goal(ld, t, _rproc(db, foo3)) === true
    @test ld.lTop == top0                                       # has_firstvar is false: no protecting reference
    x = lk_answer(ld, t)
    @test kind(x) === EXPR && nchildren(x) == 4                 # w1foo/3: the functor and three arguments
    @test sym_text(child(x, 1)) == "w1foo"
    @test sym_text(child(x, 2)) == "a"
    @test lk_value(child(x, 3)) == 7
    @test sym_text(child(x, 4)) == "c"
    @test LK._is_gcompound(ld.slots[t + 1])                     # the reference holds a compound on the global stack
    LK.PL_close_query(ld, qid)
    LK.PL_discard_foreign_frame(ld, fid)
    # an unbound argument: the new compound's argument cell is that variable, and the frame's variable is bound to it
    db2, ld2 = _w1_db(_rf("w1v", _rs("a"), _rs("b")))
    q = _w1_cell!(ld2)
    aw2 = LK._atom_word!(ld2, _rs("a"))
    goalv = _rf("w1v", _rs("a"), _rs("b"))
    fid2, t2, qid2, nfr2 = _w1_query(db2, goalv, [aw2, LK.makeRefG(q)])
    @test LK.put_call_goal(ld2, t2, _rproc(db2, goalv)) === true
    gt = LK.valPtr(ld2.slots[t2 + 1])                           # the compound: functor cell, then the arguments
    @test ld2.gstack[gt + 1] == aw2
    @test ld2.gstack[gt + 2] == LK.word(0)                      # an unbound argument cell
    @test ld2.gstack[q] == LK.makeRefG(gt + 2)                  # the frame's variable is bound to it
    LK.PL_close_query(ld2, qid2)
    LK.PL_discard_foreign_frame(ld2, fid2)
    # arity 1: still a compound, of one argument
    foo1 = _rf("w1one", _rs("a"))
    db4, ld4 = _w1_db(foo1)
    fid4, t4, qid4, nfr4 = _w1_query(db4, foo1, [LK._atom_word!(ld4, _rs("a"))])
    @test LK.put_call_goal(ld4, t4, _rproc(db4, foo1)) === true
    x4 = lk_answer(ld4, t4)
    @test kind(x4) === EXPR && nchildren(x4) == 2 && sym_text(child(x4, 1)) == "w1one" && sym_text(child(x4, 2)) == "a"
    LK.PL_close_query(ld4, qid4)
    LK.PL_discard_foreign_frame(ld4, fid4)
    # arity 0: the name atom itself
    db3, ld3 = _w1_db(_rs("w1bar"))
    fid3, t3, qid3, nfr3 = _w1_query(db3, _rs("w1bar"), UInt64[])
    @test LK.put_call_goal(ld3, t3, _rproc(db3, _rs("w1bar"))) === true
    @test ld3.slots[t3 + 1] == LK._atom_word!(ld3, _rs("w1bar"))
    LK.PL_close_query(ld3, qid3)
    LK.PL_discard_foreign_frame(ld3, fid3)
end
