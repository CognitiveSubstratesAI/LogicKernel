# ORIGINAL: WAMGAP1b's gate (pl-wam.c PL_set_query_data PL_query_data print_unhandled_exception protect_var unify_gl put_call_goal grow_trail_ptr;
# swipl-devel pin cbf4e189 for the C text, SWI-Prolog.h PL_MAX_QUERY_DATA); evidence/WAMGAP1/handoff.md is the list of functions and divergences.
# test/core_lang/test_wamgap1_swipl.jl — the seven pl-wam.c helpers WAMGAP1 added, one testset each:
#   * PL_set_query_data / PL_query_data: two slots (offsets 0 and 1) per query, the old value returned, none (`C_NULL`, upstream's NULL) until set,
#     a `Ptr{Cvoid}` kept as given, offsets 2 and -1 are `PL_api_error` (an error here, upstream's message), the data of one query is not its
#     neighbour's, and a pool record reused by a fresh `PL_open_query` reads empty again;
#   * protect_var: a new term reference holding what the frame variable refers to (a variable: its reference; any other term: its word);
#   * unify_gl: the global cell takes the frame variable's content (variable, bound chain, atom, compound, small integer), `has_firstvar` protects it first;
#   * put_call_goal: the goal `Name(Arg1 .. ArgN)` of the call about to be made, built from the next frame's arguments, sharing their variables;
#   * grow_trail_ptr: one address entry on the trail, the position rides the temporary handle over a collection, `Undo!` resets the cell;
#   * print_unhandled_exception: `unhandled_exception(Ball)` as an error message, except for the `unwind(abort)` ball, a thread-exit ball a query handles, and a halt
#     ball a query handles or sent while the halt cleanup runs.
# Expected values: swipl cannot be queried for any of these (they are C-level: the query record, the frame cells, the trail, a C function that has no
# Prolog entry), so EVERY expectation is HAND-WRITTEN from the C at the pin; each testset says which lines. Rows that differ from the C by design are
# pinned with the C's answer in a comment (`# C:`) and listed in the handoff's divergence checklist.
# Mutation-tested by tools/mutants/WAMGAP1.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "rules_common.jl"))

"""
`goal`'s query opened (not run) on `db`, `(qid, args)`: the arguments are put as term references with ONE `PutVarMap` (a variable shared by two
arguments is one variable), as the other query tests do. The caller holds an open foreign frame.
"""
function _wq_open(db::_RDB, goal::_R, flags::UInt32=LK.PL_Q_NORMAL)::Tuple{Int, Int}
    ld = db.ld
    _, n = _rfunctor(goal)
    args = LK.PL_new_term_refs(ld, n)
    pvm = LK.PutVarMap()
    for i in 1:n
        LK.putSlotValue!(ld, args + i, child(goal, i + 1), pvm)
    end
    qid = LK.PL_open_query(db.gd, ld, nothing, flags, _rproc(db, goal), args)
    return (qid, args)
end

# ── PL_set_query_data / PL_query_data ───────────────────────────────────────────────────────────────
# C (pl-wam.c:3304-3321 at the pin): `if ( offset < PL_MAX_QUERY_DATA ) { void *old = qid->data[offset]; qid->data[offset] = data; return old; }`,
# else `PL_api_error("PL_set_query_data(): invalid offset")` and NULL. `offset` is `unsigned int`, so -1 is a huge offset and an error too.
# C: a fresh `queryRef` has NULL data (PL_open_query zeroes it). Here the value is a `Ptr{Cvoid}` and NULL is `C_NULL`; the error THROWS (C returns NULL).
_wg1_qd(n) = Ptr{Cvoid}(UInt(n))      # `void *` user data; NULL is `C_NULL`
@testset "WAMGAP1: PL_set_query_data and PL_query_data: two slots per query, old value returned, offsets 2 and -1 refused" begin
    db = _RDB()
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    @test LK.PL_MAX_QUERY_DATA == 2
    qid, _ = _wq_open(db, _rs("true"))
    @test qid != 0

    # a fresh query holds no data in either slot
    @test LK.PL_query_data(ld, qid, 0) == C_NULL
    @test LK.PL_query_data(ld, qid, 1) == C_NULL

    # set returns the OLD value (none first), get returns the new one, by identity
    box0 = _wg1_qd(7)
    box1 = _wg1_qd(4096)
    @test LK.PL_set_query_data(ld, qid, 0, box0) == C_NULL
    @test LK.PL_query_data(ld, qid, 0) == box0
    @test LK.PL_query_data(ld, qid, 1) == C_NULL          # the slots are separate
    @test LK.PL_set_query_data(ld, qid, 1, box1) == C_NULL
    @test LK.PL_query_data(ld, qid, 1) == box1
    @test LK.PL_query_data(ld, qid, 0) == box0
    @test LK.PL_set_query_data(ld, qid, 0, _wg1_qd(9)) == box0    # the previous value comes back
    @test LK.PL_query_data(ld, qid, 0) == _wg1_qd(9)
    @test LK.PL_set_query_data(ld, qid, 0, C_NULL) == _wg1_qd(9) # NULL clears it
    @test LK.PL_query_data(ld, qid, 0) == C_NULL
    @test LK.PL_query_data(ld, qid, 1) == box1

    # offsets out of range: PL_api_error's text, upstream's, and nothing is stored
    for off in (2, 3, -1)
        msg = try
            LK.PL_query_data(ld, qid, off)
            "no error"
        catch e
            e isa ErrorException ? e.msg : "other: $(typeof(e))"
        end
        @test msg == "ERROR: API error: PL_query_data(): invalid offset"
        msg = try
            LK.PL_set_query_data(ld, qid, off, _wg1_qd(13))
            "no error"
        catch e
            e isa ErrorException ? e.msg : "other: $(typeof(e))"
        end
        @test msg == "ERROR: API error: PL_set_query_data(): invalid offset"
    end
    @test LK.PL_query_data(ld, qid, 0) == C_NULL
    @test LK.PL_query_data(ld, qid, 1) == box1

    # a nested query has data of its own; the outer one keeps its own
    fid2 = LK.PL_open_foreign_frame(ld)
    qid2, _ = _wq_open(db, _rs("true"))
    @test qid2 != 0 && qid2 != qid
    @test LK.PL_query_data(ld, qid2, 0) == C_NULL
    @test LK.PL_query_data(ld, qid2, 1) == C_NULL
    @test LK.PL_set_query_data(ld, qid2, 1, _wg1_qd(21)) == C_NULL
    @test LK.PL_query_data(ld, qid2, 1) == _wg1_qd(21)
    @test LK.PL_query_data(ld, qid, 1) == box1
    LK.PL_close_query(ld, qid2)
    LK.PL_discard_foreign_frame(ld, fid2)
    @test LK.PL_query_data(ld, qid, 1) == box1

    # the pool record is reused by the next query opened at the same place: its data is empty again (C: PL_open_query's fresh queryRef)
    LK.PL_close_query(ld, qid)
    qid3, _ = _wq_open(db, _rs("true"))
    @test qid3 == qid                                       # the same record: the reset is what makes it empty
    @test LK.PL_query_data(ld, qid3, 0) == C_NULL
    @test LK.PL_query_data(ld, qid3, 1) == C_NULL
    LK.PL_close_query(ld, qid3)
    LK.PL_discard_foreign_frame(ld, fid)
end

# ── protect_var, unify_gl: the frame variable at position `l` (a slot) ──────────────────────────────
# C (pl-wam.c:1044-1073 at the pin): protect_var(v) takes `PL_new_term_ref_noshift()` and stores `makeRefLok(v)` in it. unify_gl(g, l, has_firstvar)
# calls protect_var(l) when `has_firstvar`, then `deRef(l)`: an unbound variable -> `setVar(*g); *l = makeRefG(g); LTrail(l)`; a cell that
# `needsRef` -> `*g = makeRefG(l)`; anything else -> `*g = *l`.
# C vs here: no slot is an unbound local variable (a frame variable is a reference to a global cell), so the first branch (and its LTrail) cannot occur:
# `# C:` lines below name the C's word where it differs. The term reference is the position `l` itself (a term_t is its slot's position).
@testset "WAMGAP1: protect_var makes a new term reference holding what the frame variable refers to" begin
    db = _RDB()
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    foow = LK._atom_word!(ld, _rs("foo"))
    barw = LK._atom_word!(ld, _rs("bar"))

    # an unbound variable: the new reference IS the variable's reference (C: makeRefLok of the local; here the global cell's)
    v = LK.PL_new_term_ref(ld)
    l0 = ld.lTop
    sz0 = ld.fliframes[ld.fli_context].size
    @test LK.protect_var(ld, v) === nothing
    @test ld.lTop == l0 + 1                                 # one term reference more
    @test ld.fliframes[ld.fli_context].size == sz0 + 1
    @test LK.isRef(ld.slots[l0 + 1])
    @test ld.slots[l0 + 1] == ld.slots[v + 1]
    # it is the same variable: binding the original is seen through the new reference
    @test LK.PL_is_variable(ld, l0)
    @test LK.PL_unify_atom(ld, v, _rs("foo"))
    @test lk_eq(LK.PL_get_atom(ld, l0), _rs("foo"))

    # a bound variable: the new reference holds the VALUE's word (the reference is followed), not a reference
    b = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_atom(ld, b, _rs("bar"))
    @test LK.isRef(ld.slots[b + 1])                         # the slot still refers to the (now bound) cell
    l1 = ld.lTop
    LK.protect_var(ld, b)
    @test ld.lTop == l1 + 1
    @test ld.slots[l1 + 1] == barw
    @test !LK.isRef(ld.slots[l1 + 1])

    # an atom in the slot, a compound, a small integer: the word itself
    a = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, a, _rs("foo"))
    l2 = ld.lTop
    LK.protect_var(ld, a)
    @test ld.slots[l2 + 1] == foow == ld.slots[a + 1]

    c = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, c + 1, _rf("f", _rs("a")))
    @test LK._is_gcompound(ld.slots[c + 1])
    l3 = ld.lTop
    LK.protect_var(ld, c)
    @test ld.slots[l3 + 1] == ld.slots[c + 1]
    @test lk_eq(lk_answer(ld, l3), _rf("f", _rs("a")))

    n = LK.PL_new_term_ref(ld)
    LK.PL_put_integer(ld, n, 42)
    @test LK.isTaggedIntW(ld.slots[n + 1])
    l4 = ld.lTop
    LK.protect_var(ld, n)
    @test ld.slots[l4 + 1] == ld.slots[n + 1]
    @test LK.PL_get_integer(ld, l4) == 42
    LK.PL_discard_foreign_frame(ld, fid)
end

@testset "WAMGAP1: unify_gl stores the frame variable's content in the global cell; has_firstvar protects it first" begin
    db = _RDB()
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    foow = LK._atom_word!(ld, _rs("foo"))
    barw = LK._atom_word!(ld, _rs("bar"))
    cell() = LK.allocGlobalCells!(ld, 1)                    # a fresh global cell, unbound (`setVar`)
    # `unify_gl`, and how many trail entries it made (C's first branch trails; here no binding is made, so none)
    function ug(g, l, fv)
        ntrail = length(ld.trail)                           # not `n`: the testset's own `n` (a term reference, below) is captured by this closure
        LK.unify_gl(ld, g, l, fv)
        return length(ld.trail) - ntrail
    end

    # an unbound variable (C's first branch: `*l = makeRefG(g)`, trailed; here the slot already refers to a cell, so the cell `g` gets that reference:
    # C: the cell is the variable and the slot a reference to it; here: the slot's cell is the variable and `g` a reference to it. No binding is made, no trail entry)
    v = LK.PL_new_term_ref(ld)
    g = cell()
    l0 = ld.lTop
    @test LK.unify_gl(ld, g, v, false) === nothing
    @test LK.isRef(ld.gstack[g])
    @test ld.gstack[g] == ld.slots[v + 1]
    @test ld.lTop == l0                                     # has_firstvar false: no term reference made
    # the cell is the variable now: binding it shows through a reference to `g`
    w = LK._new_term_ref_word!(ld, LK.makeRefG(g))
    @test LK.PL_unify_atom(ld, v, _rs("bar"))
    @test lk_eq(LK.PL_get_atom(ld, w), _rs("bar"))
    gt = cell()
    @test ug(gt, LK.PL_new_term_ref(ld), false) == 0        # C: LTrail(l) of the unbound local; here no binding is made

    # a variable bound to a variable (a reference chain): the cell refers to the end of the chain, so a later binding is seen
    x = LK.PL_new_term_ref(ld)
    y = LK.PL_new_term_ref(ld)
    @test LK.PL_unify(ld, x, y)
    g2 = cell()
    @test ug(g2, x, false) == 0
    @test LK.isRef(ld.gstack[g2])
    w2 = LK._new_term_ref_word!(ld, LK.makeRefG(g2))
    @test LK.PL_unify_atom(ld, y, _rs("foo"))
    @test lk_eq(LK.PL_get_atom(ld, w2), _rs("foo"))

    # a variable bound to an atom: the cell takes the atom's word (the reference is followed, not copied)
    bnd = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_atom(ld, bnd, _rs("bar"))
    g3 = cell()
    @test ug(g3, bnd, false) == 0
    @test ld.gstack[g3] == barw

    # an atom in the slot, a compound, a small integer: `*g = *l` (C's third branch)
    a = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, a, _rs("foo"))
    g4 = cell()
    @test ug(g4, a, false) == 0
    @test ld.gstack[g4] == foow

    c = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, c + 1, _rf("f", _rs("a")))
    g5 = cell()
    @test ug(g5, c, false) == 0
    @test ld.gstack[g5] == ld.slots[c + 1]
    @test LK._is_gcompound(ld.gstack[g5])

    n = LK.PL_new_term_ref(ld)
    LK.PL_put_integer(ld, n, 42)
    g6 = cell()
    @test ug(g6, n, false) == 0
    @test ld.gstack[g6] == ld.slots[n + 1]
    @test LK.isTaggedIntW(ld.gstack[g6])

    # has_firstvar: the variable is protected first (one term reference more, holding the variable), then stored
    f = LK.PL_new_term_ref(ld)
    g7 = cell()
    l1 = ld.lTop
    @test ug(g7, f, true) == 0
    @test ld.lTop == l1 + 1
    @test ld.slots[l1 + 1] == ld.slots[f + 1]
    @test ld.gstack[g7] == ld.slots[f + 1]
    # … and with has_firstvar false the same call makes none
    l2 = ld.lTop
    @test ug(cell(), f, false) == 0
    @test ld.lTop == l2
    LK.PL_discard_foreign_frame(ld, fid)
end

# ── put_call_goal ───────────────────────────────────────────────────────────────────────────────────
# C (pl-wam.c:1076-1102 at the pin): arity > 0: `gt = allocGlobal(arity+1)`, `*gp++ = fd->functor`, each argument `unify_gl(gp++, ap++, false)` from
# `argFrameP(LD->query->next_environment, 0)`, `*valTermRef(t) = consCompound(gt)`; arity 0: `*valTermRef(t) = fd->name`; returns true.
# The next frame is the query's own frame here (an opened, unrun query: its arguments are at `argFrameP(frame.base, 0)`), `next_environment` set by hand
# to that frame as `I_DEPART` stores `lTop` there (src/pl-incl.jl).
@testset "WAMGAP1: put_call_goal builds Name(Args) from the next frame's arguments, sharing their variables" begin
    p0 = _rs("wg1_p0")
    p2 = _rf("wg1_p2", _rs("a"), _rv(1))
    p3 = _rf("wg1_p3", _rv(1), _rs("a"), _rv(1))
    p4 = _rf("wg1_p4", _rg(42), _rf("f", _rs("b")), _rs("c"), _rv(1))
    db = _rdb([(p0, nothing), (p2, nothing), (p3, nothing), (p4, nothing)])
    ld = db.ld

    # runs `goal` as the next frame, returns the goal term `put_call_goal` put in a reference, its text, and what was done to the global stack
    function goal_of(goal::_R)
        fid = LK.PL_open_foreign_frame(ld)
        t = LK.PL_new_term_ref(ld)
        qid, args = _wq_open(db, goal)
        q = ld.queries[LK.QueryFromQid(ld, qid)]
        q.next_environment = ld.frames[q.frame].base
        g0 = ld.gTop
        rc = LK.put_call_goal(ld, t, _rproc(db, goal))
        grown = ld.gTop - g0
        text = _rcanonical(lk_answer(ld, t))
        return (; rc, grown, text, t, qid, args, fid)
    end
    function done(r)
        ld.queries[LK.QueryFromQid(ld, r.qid)].next_environment = 0     # as PL_open_query left it
        LK.PL_close_query(ld, r.qid)
        LK.PL_discard_foreign_frame(ld, r.fid)
    end

    # arity 0: the atom, nothing allocated
    r = goal_of(p0)
    @test r.rc === true
    @test r.grown == 0
    @test lk_eq(lk_answer(ld, r.t), p0)
    done(r)

    # arity 2: `p2(a, _)`, arity + 1 cells on the global stack
    r = goal_of(p2)
    @test r.rc === true
    @test r.grown == 3
    @test r.text == _rcanonical(p2)
    @test LK.PL_is_compound(ld, r.t)
    # the variable is the query's argument variable: binding the argument is seen in the goal
    @test LK.PL_unify_atom(ld, r.args + 1, _rs("z"))
    @test _rcanonical(lk_answer(ld, r.t)) == _rcanonical(_rf("wg1_p2", _rs("a"), _rs("z")))
    done(r)

    # one variable in two arguments stays ONE variable: `p3(A, a, A)`; binding it binds both
    r = goal_of(p3)
    @test r.grown == 4
    @test r.text == _rcanonical(p3)
    @test LK.PL_unify_atom(ld, r.args, _rs("z"))
    @test _rcanonical(lk_answer(ld, r.t)) ==
        _rcanonical(_rf("wg1_p3", _rs("z"), _rs("a"), _rs("z")))
    done(r)

    # arity 4: a small integer, a compound argument, an atom and a variable, every argument in its place
    r = goal_of(p4)
    @test r.grown == 5
    @test r.text == _rcanonical(p4)
    done(r)
end

# ── grow_trail_ptr ──────────────────────────────────────────────────────────────────────────────────
# C (pl-wam.c:1548-1558): `PushPtr(p); rc = ensureGlobalSpace(0, ALLOW_GC); PopPtr(p); if (!rc) return false; (tTop++)->address = p; return true`.
# C vs here: the trail is a vector that grows on demand, so no trail space is ever missing; the entry is the address entry of the global cell (`TRAIL_GLOBAL`).
@testset "WAMGAP1: grow_trail_ptr trails the cell, keeps its position over a collection, undone by Undo!" begin
    gd = LK.PL_global_data{_R}()
    ld = LK.PL_local_data{_R}(gd)

    # a collection while room is made moves the cell: the entry names its NEW position (C: PopPtr gives it back as the GC left it)
    top0 = ld.tmp_top
    LK.allocGlobalCells!(ld, 4)                             # garbage: nothing refers to these cells
    r = LK.allocGlobalCells!(ld, 1)
    ld.gstack[r] = LK.consInt(7)
    ld.gc_force = true
    try
        @test LK.grow_trail_ptr(ld, r)
        @test length(ld.trail) >= 1                         # (the collection may drop older entries of cells it freed)
        pos = LK._trail_pos(ld.trail[end])
        @test pos < r                                       # the garbage below went: the cell moved down
        @test ld.gstack[pos] == LK.consInt(7)               # and the entry names the cell, not its old place
        @test LK._trail_stack(ld.trail[end]) == LK.TRAIL_GLOBAL
    finally
        ld.gc_force = false
    end
    @test ld.tmp_top == top0

    # one address entry, the cell's; the temporary handle is back where it was
    p = LK.allocGlobalCells!(ld, 1)
    n0 = length(ld.trail)
    @test LK.grow_trail_ptr(ld, p) === true
    @test length(ld.trail) == n0 + 1
    @test ld.trail[end] == LK._trail_addr(p, LK.TRAIL_GLOBAL)
    @test LK._trail_pos(ld.trail[end]) == p
    @test ld.tmp_top == top0

    # a binding made after a mark and trailed through it is reset by Undo! (C: the address entry resets the cell, `setVar`)
    q = LK.allocGlobalCells!(ld, 1)
    m = LK.Mark(ld)
    ld.gstack[q] = LK.consInt(5)
    n1 = length(ld.trail)
    @test LK.grow_trail_ptr(ld, q)
    @test length(ld.trail) == n1 + 1
    LK.Undo!(ld, m)
    @test length(ld.trail) == n1
    @test ld.gstack[q] == UInt64(0)
    @test ld.tmp_top == top0
end

# ── print_unhandled_exception ───────────────────────────────────────────────────────────────────────
# C (pl-wam.c:2261-2284 at the pin): `exclass = classify_exception(ex)`; EXCEPT_ABORT -> false; EXCEPT_THREAD_EXIT and
# `handles_unwind(qid, PL_Q_EXCEPT_THREAD_EXIT)` -> false; EXCEPT_HALT and (`handles_unwind(qid, PL_Q_EXCEPT_HALT)` or `GD->halt.cleaning != CLN_NORMAL`)
# -> false; else `printMessage(ATOM_error, unhandled_exception(ex))`. `handles_unwind` walks the query and its parents (qid 0: the running one).
# The message is read through the `user:message_hook/3` collector of test/term_under_test.jl (an `error` message is recorded, not printed).
"Run `print_unhandled_exception` on `ball`: with no query (`chain` empty), or inside the queries opened with the flags of `chain`, innermost named (or qid 0 with `running`)."
function _wp_run(
    db::_RDB, ball::_R, chain::Vector{UInt32}=UInt32[]; running::Bool=false
)
    ld = db.ld
    fids = Int[LK.PL_open_foreign_frame(ld)]
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, ball)
    qids = Int[]
    for fl in chain
        push!(qids, _wq_open(db, _rs("true"), fl)[1])
        push!(fids, LK.PL_open_foreign_frame(ld))           # the foreign environment printMessage is called from
    end
    qid = (isempty(qids) || running) ? 0 : last(qids)
    rc = LK.print_unhandled_exception(ld, qid, t)
    for i in length(qids):-1:1
        LK.PL_discard_foreign_frame(ld, pop!(fids))
        LK.PL_close_query(ld, qids[i])
    end
    LK.PL_discard_foreign_frame(ld, pop!(fids))
    return (rc, lk_take_messages!(ld))
end

@testset "WAMGAP1: print_unhandled_exception prints unhandled_exception(Ball), except unwind(abort) and the unwinds a query handles" begin
    db = _RDB()
    ld = db.ld
    lk_install_message_collector!(db.gd, ld)
    lk_take_messages!(ld)
    unwind_ball = _rf("unwind", _rs("abort"))
    halt3 = _rf("unwind", _rf("halt", _rg(3)))
    texit = _rf("unwind", _rf("thread_exit", _rs("x")))
    other = _rf("boom", _rg(1))
    errorb = _rf("error", _rf("type_error", _rs("integer"), _rs("a")), _rs("ctx"))
    HALT, TEXIT = LK.PL_Q_EXCEPT_HALT, LK.PL_Q_EXCEPT_THREAD_EXIT
    NORMAL = LK.PL_Q_NORMAL

    # one printed message: `rc` true, kind `error`, the term `unhandled_exception(ball)`
    function printed(rc, msgs, ball)
        @test rc === true
        @test length(msgs) == 1
        if length(msgs) == 1
            @test msgs[1][1] === :error
            @test lk_eq(msgs[1][2], _rf("unhandled_exception", ball))
        end
    end
    # nothing printed: `rc` false and no message
    function silent(rc, msgs)
        @test rc === false
        @test isempty(msgs)
    end

    # unwind(abort): never printed (C: EXCEPT_ABORT), with or without a query, whatever its flags
    silent(_wp_run(db, unwind_ball)...)
    silent(_wp_run(db, unwind_ball, UInt32[NORMAL | HALT | TEXIT])...)

    # the other classes print: an ordinary ball, an error ball, no query at all
    printed(_wp_run(db, other)..., other)
    printed(_wp_run(db, errorb)..., errorb)
    printed(_wp_run(db, _rs("time_limit_exceeded"))..., _rs("time_limit_exceeded"))
    printed(_wp_run(db, _rf("unwind", _rs("foo")))..., _rf("unwind", _rs("foo")))
    # … and with a query that has both flags: the flags concern halt and thread_exit only
    printed(_wp_run(db, other, UInt32[NORMAL | HALT | TEXIT])..., other)
    printed(_wp_run(db, errorb, UInt32[NORMAL | HALT | TEXIT])..., errorb)

    # halt: handled by a query with PL_Q_EXCEPT_HALT (qid named or 0 = the running one), printed otherwise
    printed(_wp_run(db, halt3)..., halt3)                                       # no query: none handles it
    silent(_wp_run(db, halt3, UInt32[NORMAL | HALT])...)
    silent(_wp_run(db, halt3, UInt32[NORMAL | HALT]; running=true)...)
    printed(_wp_run(db, halt3, UInt32[NORMAL])..., halt3)
    printed(_wp_run(db, halt3, UInt32[NORMAL | TEXIT])..., halt3)               # the thread-exit flag is not the halt flag
    printed(_wp_run(db, halt3, UInt32[NORMAL]; running=true)..., halt3)
    # the parents count: outer with the flag, inner without; and the other way round (the flag of an inner query is not the outer's)
    silent(_wp_run(db, halt3, UInt32[NORMAL | HALT, NORMAL])...)
    silent(_wp_run(db, halt3, UInt32[NORMAL, NORMAL | HALT])...)

    # thread_exit: handled by PL_Q_EXCEPT_THREAD_EXIT, printed otherwise (the halt flag is not it)
    printed(_wp_run(db, texit)..., texit)
    silent(_wp_run(db, texit, UInt32[NORMAL | TEXIT])...)
    silent(_wp_run(db, texit, UInt32[NORMAL | TEXIT]; running=true)...)
    printed(_wp_run(db, texit, UInt32[NORMAL])..., texit)
    printed(_wp_run(db, texit, UInt32[NORMAL | HALT])..., texit)
    silent(_wp_run(db, texit, UInt32[NORMAL | TEXIT, NORMAL])...)

    # the halt cleanup running (GD->halt.cleaning != CLN_NORMAL): a halt ball is not printed, whatever the query; the others still are
    try
        db.gd.halt_cleaning = LK.CLN_PROLOG
        silent(_wp_run(db, halt3)...)
        silent(_wp_run(db, halt3, UInt32[NORMAL])...)
        printed(_wp_run(db, texit)..., texit)               # C: the cleanup clause is on EXCEPT_HALT only
        printed(_wp_run(db, errorb)..., errorb)
        db.gd.halt_cleaning = LK.CLN_NORMAL
        printed(_wp_run(db, halt3)..., halt3)
    finally
        db.gd.halt_cleaning = LK.CLN_NORMAL
    end
end
