# ORIGINAL: WAM3's gate: five leaves of pl-wam.c (src/pl-wam.jl), swipl-devel 18168e629eab; upstream reaches them only through its debugger, its signal handler and the C query API.
# test/core_lang/test_wam3_swipl.jl — do_undo (pl-wam.c:1644), PL_open_signal_foreign_frame (:372), findStartChoice (:2028),
# dbg_except_unwind_ltop (:2792), PL_query_arguments (:3268).
#   * EXPECTED VALUES are HAND-WRITTEN from the C (swipl cannot be asked: none of the five is a Prolog predicate; the callers are the
#     debugger's arms of pl-vmi.c, pl-setup.c's dispatch_signal and the foreign-language interface). Each row names the C line it
#     reads:
#       - do_undo: `__do_undo(m)` (pl-wam.c:1646-1648): the bindings after the mark undone, the global cells above it freed, the
#         bindings before it kept;
#       - PL_open_signal_foreign_frame (pl-wam.c:372-404): `minspace = sizeof(struct localFrame) + MINFOREIGNSIZE*sizeof(word)`,
#         `margin = sync ? 0 : MAXARITY*sizeof(word)`, no room -> 0 for an asynchronous call, the frame at `lTop + margin`, size 0,
#         `Mark`, parent = fli_context, `lTop = fr+1`, the handle `consTermRef(fr)`. The sizes are positions here, the handle is the
#         frame's base;
#       - findStartChoice (pl-wam.c:2028-2044): a choice point of the frame itself (`ch->frame == fr`) ends the walk, except a
#         CHP_JUMP of a predicate that is not P_FOREIGN, which is skipped; the walk stops at a choice point not above the frame;
#       - dbg_except_unwind_ltop (pl-wam.c:2792-2819): `e_top = argFrameP(fr, arity)`, `c_top = choicepoints+1`, the larger of the
#         two becomes `lTop`, `fr->clause = NULL`, and the foreign frames above `lTop` are left (`fli_context` moves to their parent);
#       - PL_query_arguments (pl-wam.c:3268-3277): the first argument of the query's frame, `PL_api_error` for a handle that
#         names no open query.
#   * the positions are read from the records the code itself uses (`q.frame`, `q.choice`, `q.base`); constants are the kernel's own.
#   * NOT TESTED: the synchronous arm of PL_open_signal_foreign_frame that grows the local stack (`growLocalSpace` with a forged
#     `lTop` would move the stacks under the test) and its refusal; a foreign frame at exactly `lTop` in dbg_except_unwind_ltop
#     (upstream's strict `>` keeps it as the context); the `QID_MAGIC` test of PL_query_arguments (a closed handle gives
#     `QueryFromQid` 0 first).
# UNVERIFIED on the kernel: gate decides (nothing was run when this file was written).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"""
Open a query of `goal`'s predicate on `vals` as its arguments (term references holding them), in the current foreign frame:
`(qid, the first argument reference)`. The query is never run.
"""
function _w3_open(db, goal::_R, vals::_R...)
    ld = db.ld
    av = LK.PL_new_term_refs(ld, length(vals))
    pvm = LK.PutVarMap()
    for (i, v) in enumerate(vals)
        LK.putSlotValue!(ld, av + i, v, pvm)
    end
    qid = LK.PL_open_query(db.gd, ld, nothing, LK.PL_Q_NORMAL, _rproc(db, goal), av)
    @assert qid != 0
    return qid, av
end

"The records of the open query `qid`: `(query index, frame, top frame, embedded choice point)`."
function _w3_rec(ld, qid::Int)
    qf = LK.QueryFromQid(ld, qid)
    @assert qf != 0
    q = ld.queries[qf]
    return qf, q.frame, q.top_frame, q.choice
end

"Pop the choice point `ch` (the newest) and make `BFR` its parent, as a backtrack onto it would leave them."
function _w3_pop_choice!(ld, ch::Int)
    parent = ld.choices[ch].parent
    LK.lowerLTop!(ld, ld.choices[ch].base)
    ld.BFR = parent
    return nothing
end

@testset "do_undo (pl-wam.c:1644): the bindings after the mark undone, the cells above it freed, the older bindings kept" begin
    db = _RDB()
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, 3)                       # three fresh variables
    foreach(k -> LK._slot_new_var!(ld, t + k + 1), 0:2)          # each with a global cell
    cell(k) = LK.unRef(ld.slots[t + k + 1])
    LK._bind_const!(ld, cell(1), LK._atom_word!(ld, _rs("a")))   # bound BEFORE the mark: stays
    m = LK.Mark(ld)
    @test ld.frozen_bar <= m.globaltop                  # (the guard: Undo!'s `max(frozen_bar, globaltop)` is `globaltop`)
    LK._bind_const!(ld, cell(0), LK._atom_word!(ld, _rs("b")))   # bound after it: undone
    LK.allocGlobalCells!(ld, 3)                          # cells allocated after it: freed
    @test !LK.PL_is_variable(ld, t) && !LK.PL_is_variable(ld, t + 1) &&
        LK.PL_is_variable(ld, t + 2)
    @test length(ld.trail) > m.trailtop && ld.gTop == m.globaltop + 3

    @test LK.do_undo(ld, m) === nothing
    @test LK.PL_is_variable(ld, t)                       # the binding after the mark is gone
    @test _rcanonical(lk_answer(ld, t + 1)) == "a"       # the one before it stays
    @test LK.PL_is_variable(ld, t + 2)
    @test length(ld.trail) == m.trailtop                 # the trail entries of the undone bindings are popped
    @test ld.gTop == m.globaltop                         # the cells above the mark are freed
    LK.PL_discard_foreign_frame(ld, fid)
end

@testset "PL_query_arguments (pl-wam.c:3268): the first argument of the query's frame, the handle checked" begin
    db = _RDB()
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    q1, _ = _w3_open(db, _rf("=", _rv(1), _rv(2)), _rs("a"), _rf("foo", _rs("x")))
    qf1, fr1, _, _ = _w3_rec(ld, q1)
    a1 = LK.PL_query_arguments(ld, q1)
    @test a1 == LK.argFrameP(ld.frames[fr1].base, 0)     # consTermRef(argFrameP(&qf->frame, 0))
    @test _rcanonical(lk_answer(ld, a1)) == "a"          # the two arguments follow one another
    @test _rcanonical(lk_answer(ld, a1 + 1)) == "foo(x)"

    # a nested query answers its own frame, the outer one its own
    fid2 = LK.PL_open_foreign_frame(ld)
    q2, _ = _w3_open(db, _rf("=", _rv(1), _rv(2)), _rs("b"), _rs("c"))
    _, fr2, _, _ = _w3_rec(ld, q2)
    @test fr2 != fr1
    a2 = LK.PL_query_arguments(ld, q2)
    @test a2 == LK.argFrameP(ld.frames[fr2].base, 0) && a2 != a1
    @test _rcanonical(lk_answer(ld, a2)) == "b" && _rcanonical(lk_answer(ld, a2 + 1)) == "c"
    @test LK.PL_query_arguments(ld, q1) == a1            # the outer query keeps its frame
    @test _rcanonical(lk_answer(ld, a1)) == "a"

    # a handle that names no open query is refused
    LK.PL_close_query(ld, q2)
    @test startswith(system_text(() -> LK.PL_query_arguments(ld, q2), ld), "API error: ")
    @test LK.PL_query_arguments(ld, q1) == a1
    @test startswith(system_text(() -> LK.PL_query_arguments(ld, 0), ld), "API error: ")
    LK.PL_discard_foreign_frame(ld, fid2)
    LK.PL_close_query(ld, q1)
    @test startswith(system_text(() -> LK.PL_query_arguments(ld, q1), ld), "API error: ")
    LK.PL_discard_foreign_frame(ld, fid)
end

@testset "findStartChoice (pl-wam.c:2028): the frame's own choice point, a CHP_JUMP of a non-foreign predicate skipped" begin
    db = _RDB()
    _radd!(db, _rf("p", _rs("a")))
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    q1, _ = _w3_open(db, _rf("p", _rv(1)), _rs("a"))
    _, fr1, top1, ch0 = _w3_rec(ld, q1)
    @test (ld.frames[fr1].predicate.flags & LK.P_FOREIGN) == 0      # a Prolog predicate
    @test ld.BFR == ch0 && ld.choices[ch0].type == LK.CHP_TOP
    @test ld.choices[ch0].base < ld.frames[fr1].base                 # the query's own choice point lies below its frame

    @test LK.findStartChoice(ld, fr1, 0) == 0                        # no choice point
    @test LK.findStartChoice(ld, fr1, ch0) == 0                      # not above the frame: the walk ends
    c1 = LK.newChoice(ld, LK.CHP_JUMP, fr1)
    @test LK.findStartChoice(ld, fr1, c1) == 0                       # `continue` over the CHP_JUMP, then the query's choice point
    c2 = LK.newChoice(ld, LK.CHP_CLAUSE, fr1)
    @test LK.findStartChoice(ld, fr1, c2) == c2                      # `default: return ch`
    @test LK.findStartChoice(ld, fr1, c1) == 0                       # the older chain does not see c2
    c3 = LK.newChoice(ld, LK.CHP_DEBUG, top1)                        # a choice point of another frame
    @test LK.findStartChoice(ld, fr1, c3) == c2                      # `ch = ch->parent`
    @test LK.findStartChoice(ld, top1, c3) == c3                     # its own frame: CHP_DEBUG ends the walk

    # a foreign predicate: its CHP_JUMP ends the walk
    fid2 = LK.PL_open_foreign_frame(ld)
    q2, _ = _w3_open(db, _rf("atom_length", _rv(1), _rv(2)), _rs("abc"), _rv(3))
    _, fr2, _, ch2 = _w3_rec(ld, q2)
    @test (ld.frames[fr2].predicate.flags & LK.P_FOREIGN) != 0
    @test ld.choices[ch2].parent == 0                                # a query's choice point starts a new chain
    c4 = LK.newChoice(ld, LK.CHP_JUMP, fr2)
    @test LK.findStartChoice(ld, fr2, c4) == c4                      # isoff(P_FOREIGN) is false: returned
    @test LK.findStartChoice(ld, fr1, c4) == 0                       # another frame's chain: c4, then q2's CHP_TOP (parent 0)

    _w3_pop_choice!(ld, c4)
    @test ld.BFR == ch2
    LK.PL_close_query(ld, q2)
    LK.PL_discard_foreign_frame(ld, fid2)
    @test ld.BFR == c3
    _w3_pop_choice!(ld, c3)
    _w3_pop_choice!(ld, c2)
    _w3_pop_choice!(ld, c1)
    @test ld.BFR == ch0
    LK.PL_close_query(ld, q1)
    LK.PL_discard_foreign_frame(ld, fid)
end

@testset "dbg_except_unwind_ltop (pl-wam.c:2792): lTop above the arguments or the newest choice point, the foreign frames above left" begin
    db = _RDB()
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    q, _ = _w3_open(db, _rf("=", _rv(1), _rv(2)), _rs("a"), _rs("b"))
    _, fr, top, ch0 = _w3_rec(ld, q)
    @test ld.environment_frame == fr && ld.BFR == ch0
    e_top = LK.argFrameP(ld.frames[fr].base, 2)                      # argFrameP(fr, fr->predicate->functor->arity)
    @test ld.lTop == e_top
    @test ld.choices[ch0].base + LK.SIZEOF_CHOICE < e_top            # the choice point's top is the lower one
    clause0 = ld.frames[top].clause
    @test clause0 !== nothing
    outer = ld.fli_context
    nf0 = ld.nfliframes

    # (1) the arguments are higher: lTop = e_top; the clause is cleared; the two foreign frames above are left
    ld.frames[fr].clause = clause0
    ld.lTop += 3
    fa = LK.PL_open_foreign_frame(ld)
    fb = LK.PL_open_foreign_frame(ld)
    @test fa > e_top && fb > fa && ld.fli_context != outer
    @test LK.dbg_except_unwind_ltop(ld) === nothing
    @test ld.lTop == e_top
    @test ld.fli_context == outer                                    # `while (fli_context > lTop) fli_context = parent`: two steps
    @test ld.nfliframes == nf0                                       # lowering lTop dropped their records
    @test ld.frames[fr].clause === nothing                           # fr->clause = NULL
    @test ld.BFR == ch0 && ld.environment_frame == fr

    # (2) a choice point above the arguments: lTop = choicepoints+1
    c = LK.newChoice(ld, LK.CHP_JUMP, fr)
    @test ld.choices[c].base == e_top
    ld.frames[fr].clause = clause0
    ld.lTop += 3
    fc = LK.PL_open_foreign_frame(ld)
    @test fc > ld.choices[c].base + LK.SIZEOF_CHOICE && ld.fli_context != outer
    @test LK.dbg_except_unwind_ltop(ld) === nothing
    @test ld.lTop == ld.choices[c].base + LK.SIZEOF_CHOICE == e_top + LK.SIZEOF_CHOICE
    @test ld.fli_context == outer
    @test ld.frames[fr].clause === nothing
    @test ld.BFR == c                                                # the choice point stays

    # (3) nothing above lTop: the foreign frame stays, lTop is unchanged
    @test LK.dbg_except_unwind_ltop(ld) === nothing
    @test ld.lTop == e_top + LK.SIZEOF_CHOICE && ld.fli_context == outer

    _w3_pop_choice!(ld, c)
    LK.PL_close_query(ld, q)
    LK.PL_discard_foreign_frame(ld, fid)
end

@testset "PL_open_signal_foreign_frame (pl-wam.c:372): MAXARITY above lTop unless synchronous, 0 without room" begin
    db = _RDB()
    ld = db.ld
    minspace = LK.SIZEOF_LOCALFRAME + LK.MINFOREIGNSIZE
    outer_fid = LK.PL_open_foreign_frame(ld)
    outer = ld.fli_context
    t = LK.PL_new_term_refs(ld, 1)                                   # a variable older than the frames below
    LK._slot_new_var!(ld, t + 1)                                     # (with a global cell)
    l0 = ld.lTop

    # asynchronous: `lTop + MAXARITY`
    fid = LK.PL_open_signal_foreign_frame(ld, false)
    @test fid == l0 + LK.MAXARITY
    f = ld.fliframes[ld.fli_context]
    @test ld.fli_context != outer && f.base == fid && f.parent == outer && f.size == 0
    @test f.mark.trailtop == length(ld.trail) && f.mark.globaltop == ld.gTop      # Mark(fr->mark)
    @test ld.lTop == fid + LK.SIZEOF_FLIFRAME                        # lTop = (LocalFrame)(fr+1)
    LK._bind_const!(ld, LK.unRef(ld.slots[t + 1]), LK._atom_word!(ld, _rs("a")))
    @test !LK.PL_is_variable(ld, t)
    LK.PL_new_term_refs(ld, 2)                                       # the frame's size is now 2: the record is dirty
    @test f.size == 2
    LK.PL_discard_foreign_frame(ld, fid)                             # the mark undoes the binding
    @test LK.PL_is_variable(ld, t)
    @test ld.fli_context == outer && ld.lTop == fid                  # the margin stays: dispatch_signal restores lTop
    LK.lowerLTop!(ld, l0)                                            # pl-setup.c:617
    @test ld.lTop == l0

    # synchronous: at lTop
    fid = LK.PL_open_signal_foreign_frame(ld, true)
    @test fid == l0
    f = ld.fliframes[ld.fli_context]
    @test f.base == l0 && f.parent == outer && f.size == 0 &&
        ld.lTop == l0 + LK.SIZEOF_FLIFRAME   # (the record of the last frame: size reset)
    LK.PL_discard_foreign_frame(ld, fid)
    @test ld.fli_context == outer && ld.lTop == l0

    # the room: asynchronous needs minspace + MAXARITY positions, synchronous minspace
    nf = ld.nfliframes
    ld.lTop = ld.lMax - (minspace + LK.MAXARITY) + 1                 # one position short
    top = ld.lTop
    @test LK.PL_open_signal_foreign_frame(ld, false) == 0
    @test ld.lTop == top && ld.nfliframes == nf && ld.fli_context == outer
    ld.lTop = ld.lMax - (minspace + LK.MAXARITY)                     # exactly enough
    fid = LK.PL_open_signal_foreign_frame(ld, false)
    @test fid == ld.lMax - minspace
    @test ld.lTop == fid + LK.SIZEOF_FLIFRAME && ld.fli_context != outer
    LK.PL_discard_foreign_frame(ld, fid)
    ld.lTop = ld.lMax - minspace                                     # synchronous: no margin
    fid = LK.PL_open_signal_foreign_frame(ld, true)
    @test fid == ld.lMax - minspace
    LK.PL_discard_foreign_frame(ld, fid)
    ld.lTop = l0
    @test ld.fli_context == outer && ld.nfliframes == nf
    LK.PL_discard_foreign_frame(ld, outer_fid)
end
