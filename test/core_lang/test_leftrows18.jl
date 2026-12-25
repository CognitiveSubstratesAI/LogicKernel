# ORIGINAL: white-box rows of the functions LEFTROWS18 ported — pl-wam.c PL_open_signal_foreign_frame, PL_query_arguments, loffset, chp_chars,
# findStartChoice, isCaughtInOuterQuery, dbgRedoFrame, dbg_except_unwind_ltop (src/pl-wam.jl) and pl-trace.c PL_put_choice, valid_choice,
# clear_skip, put_frame_port, put_frame_message (src/pl-trace.jl) — on an unbooted database. No swipl-devel counterpart: swipl cannot be asked
# for a C call (frames, choice points and the tracer's helpers are VM internals), so the rows call the Julia function directly.
# test/core_lang/test_leftrows18.jl — the expected values are written from src/pl-wam.c and src/pl-trace.c at the pin 18168e62 (a comment
# per row names the C line's logic), never from this kernel's own output.
# UNVERIFIED on the kernel: the gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/LEFTROWS18.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — frames and choice points hold atom words and term references of the term layer: src/pl-wam.jl, src/pl-trace.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
const _L18 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine without a boot: `(gd, ld)`, the local stack made big enough for the rows."
function _l18_engine()
    ld = LK.PL_local_data{_L18}(LK.PL_global_data{_L18}())
    gd = LK._query_gd(ld)
    LK.ensureLocalSpace(ld, 20000)
    return gd, ld
end

"A term reference holding the term `x`."
function _l18_ref(ld::LK.PL_local_data{T}, x::T)::Int where {T}
    r = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, r + 1, x)
    return r
end

"The term as text: atoms by name, strings quoted, integers, compounds `f(a,b)`, a variable `_`."
function _l18_enc(t)::String
    k = kind(t)
    if k === VAR
        return "_"
    elseif k === SYM
        return is_nil(t) ? "[]" : sym_text(t)
    elseif k === GND
        v = lk_value(t)
        return v isa AbstractString ? "\"" * String(v) * "\"" : string(v)
    end
    return _l18_enc(child(t, 1)) * "(" *
           join([_l18_enc(child(t, i)) for i in 2:nchildren(t)], ",") * ")"
end

"The text of the term reference `r`."
_l18_read(ld::LK.PL_local_data, r::Int)::String = _l18_enc(lk_answer(ld, r))

"""
The definition of `name/arity` in module `m` (user by default) with its TRACE_ME, HIDE_CHILDS and P_FOREIGN flags set as asked: the other
flags of a fresh definition are left as they are, and the flags the rows read are written, so the rows do not depend on a default.
"""
function _l18_def(
    gd::LK.PL_global_data{T}, name::Symbol, arity::Int; trace_me::Bool=true,
    hide_childs::Bool=false,
    foreign::Bool=false, m=nothing
) where {T}
    mod = m === nothing ? LK.MODULE_user(gd) : m
    def = LK.lookupProcedure(lk_sym(T, name), arity, mod).definition
    fl = def.flags
    fl = trace_me ? (fl | LK.TRACE_ME) : (fl & ~LK.TRACE_ME)
    fl = hide_childs ? (fl | LK.HIDE_CHILDS) : (fl & ~LK.HIDE_CHILDS)
    fl = foreign ? (fl | LK.P_FOREIGN) : (fl & ~LK.P_FOREIGN)
    def.flags = fl
    return def
end

"A frame record of `def` at `lTop` (normal_call's fill, without a query): its index; `lTop` goes above its arguments."
function _l18_frame!(
    ld::LK.PL_local_data{T}, def; parent::Int=0, level::Int=1, clause=nothing
) where {T}
    fr = LK.pushFrame!(ld, ld.lTop)
    f = ld.frames[fr]
    f.predicate = def
    f.parent = parent
    f.level = UInt32(level)
    f.flags = LK.FR_MAGIC
    f.clause = clause
    f.programPointer = ld.null_code
    ld.lTop = f.base + LK.SIZEOF_LOCALFRAME + def.arity
    return fr
end

"The procedure `lr18_q/1`, loaded from a file of a fact: the goal the queries below are opened on."
function _l18_q_proc(gd::LK.PL_global_data{T}, ld::LK.PL_local_data{T}) where {T}
    path = joinpath(mktempdir(), "lr18_q.pl")
    write(path, "lr18_q(1).\n")
    st, _ = LK.load_file!(gd, ld, path)
    @test st === :ok
    proc = LK.isCurrentProcedure(sym_key(lk_sym(T, :lr18_q)), 1, LK.MODULE_user(gd))
    @test proc !== nothing
    return proc
end

# ── pl-wam.c loffset (also pl-trace.c): the offset of a position from lBase is the position ──
@testset "loffset (pl-wam.c, pl-trace.c): a position is the word offset from lBase" begin
    # `return (Word)p - (Word)lBase` (NULL: 0), and a position here IS that offset
    for p in (0, 1, 8, 4097)
        @test LK.loffset(p) == p
    end
end

# ── pl-wam.c PL_open_signal_foreign_frame ──
@testset "PL_open_signal_foreign_frame (pl-wam.c): a synchronous signal's frame opens at lTop, an asynchronous one's MAXARITY above" begin
    gd, ld = _l18_engine()
    # sync: `fr = addPointer(lTop, 0)`; size = 0; Mark; parent = fli_context; lTop = (LocalFrame)(fr+1); fli_context = fr; returns consTermRef(fr)
    lTop0 = ld.lTop
    ctx0 = ld.fli_context
    fid = LK.PL_open_signal_foreign_frame(ld, true)
    @test fid == lTop0
    fr = LK.fliFrameOfFid(ld, fid)
    @test fr != 0
    @test ld.fli_context == fr
    f = ld.fliframes[fr]
    @test f.size == 0
    @test f.parent == ctx0
    # `no_free_before` is not written by this function (as upstream's): the record keeps its old value, so no row reads it
    @test ld.lTop == lTop0 + LK.SIZEOF_FLIFRAME

    # async: `fr = addPointer(lTop, MAXARITY*sizeof(word))`: the frame leaves MAXARITY positions free for the running frame's arguments
    lTop1 = ld.lTop
    ctx1 = ld.fli_context
    fid2 = LK.PL_open_signal_foreign_frame(ld, false)
    @test fid2 == lTop1 + LK.MAXARITY
    fr2 = LK.fliFrameOfFid(ld, fid2)
    @test fr2 != 0 && fr2 != fr
    @test ld.fli_context == fr2
    @test ld.fliframes[fr2].size == 0
    @test ld.fliframes[fr2].parent == ctx1
    @test ld.lTop == lTop1 + LK.MAXARITY + LK.SIZEOF_FLIFRAME
end

@testset "PL_open_signal_foreign_frame (pl-wam.c): an asynchronous signal without room for MAXARITY positions is refused, nothing changed" begin
    gd, ld = _l18_engine()
    # `if ( !hasLocalSpace(minspace+margin) ) { if ( sync ) {...grow...} else return 0; }`
    ld.lTop = ld.lMax - 10
    lTop0 = ld.lTop
    ctx0 = ld.fli_context
    n0 = ld.nfliframes
    @test LK.PL_open_signal_foreign_frame(ld, false) == 0
    @test ld.lTop == lTop0
    @test ld.fli_context == ctx0
    @test ld.nfliframes == n0
end

@testset "PL_open_signal_foreign_frame (pl-wam.c): a synchronous signal without room grows the local stack" begin
    gd, ld = _l18_engine()
    # `if ( sync ) { if ( growLocalSpace__LD(minspace, ALLOW_SHIFT) != TRUE ) return 0; }` then the frame at lTop
    ld.lTop = ld.lMax - 10
    ctx0 = ld.fli_context
    fid = LK.PL_open_signal_foreign_frame(ld, true)
    @test fid != 0
    fr = LK.fliFrameOfFid(ld, fid)
    @test fr != 0
    @test ld.fli_context == fr
    @test ld.fliframes[fr].parent == ctx0
    @test ld.lTop == fid + LK.SIZEOF_FLIFRAME
end

# ── pl-wam.c PL_query_arguments ──
@testset "PL_query_arguments (pl-wam.c): the term reference of the query goal's first argument; an invalid qid is an API error" begin
    gd, ld = _l18_engine()
    proc = _l18_q_proc(gd, ld)
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, lk_gnd(_L18, Int64(7)))
    qid = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_NORMAL, proc, a)
    @test qid != 0
    # `consTermRef(argFrameP(&qf->frame, 0))`: the query frame's goal frame sits QF_FRAME after the query frame, its first argument
    # SIZEOF_LOCALFRAME after the frame
    r = LK.PL_query_arguments(ld, qid)
    @test r == qid + LK.QF_FRAME + LK.SIZEOF_LOCALFRAME
    @test _l18_read(ld, r) == "7"                    # the argument the query was opened with
    # `PL_api_error` for a handle that is no query
    invalid = "API error: PL_query_arguments(): invalid qid"
    @test system_text(() -> LK.PL_query_arguments(ld, qid + 1), ld) == invalid
    # pl-wam.c:3317, pl-fli.c:569: no foreign frame inside the running Prolog frame
    q = ld.queries[LK.QueryFromQid(ld, qid)]
    ctx = ld.fliframes[ld.fli_context]
    env, base, ex = ld.environment_frame, ctx.base, q.exception
    ld.environment_frame, ctx.base, q.exception = q.frame, 0, a
    seen = Ref(-1)
    @test fatal_text(() -> (seen[] = LK.PL_exception(ld, qid)), ld) ==
        "PL_exception(): No foreign environment"
    @test seen[] == -1                                  # it never returns
    @test fatal_text(() -> (seen[] = LK.PL_new_nil_ref(ld)), ld) ==
        "PL_new_term_ref(): No foreign environment"
    @test seen[] == 0
    ld.environment_frame, ctx.base, q.exception = env, base, ex
    LK.PL_cut_query(ld, qid)
    @test system_text(() -> LK.PL_query_arguments(ld, qid), ld) == invalid    # the query is closed: QID_CMAGIC, not QID_MAGIC
    LK.PL_close_foreign_frame(ld, fid)
end

# ── pl-wam.c chp_chars ──
@testset "chp_chars (pl-wam.c:2624): `Choice at #CH for frame #FR (pred), type T`" begin
    gd, ld = _l18_engine()
    def = _l18_def(gd, :lr18_p, 2)
    fr = _l18_frame!(ld, def)
    ch = LK.newChoice(ld, LK.CHP_CLAUSE, fr)
    cb = ld.choices[ch].base
    fb = ld.frames[fr].base
    @test cb != fb
    # the type is the switch of `chp_chars`: JUMP, CLAUSE, TOP, DEBUG, CATCH
    for (ty, txt) in (
        (LK.CHP_JUMP, "JUMP"), (LK.CHP_CLAUSE, "CLAUSE"), (LK.CHP_TOP, "TOP"),
        (LK.CHP_DEBUG, "DEBUG"), (LK.CHP_CATCH, "CATCH")
    )
        ld.choices[ch].type = ty
        @test LK.chp_chars(gd, ld, ch) ==
            "Choice at #$cb for frame #$fb (lr18_p/2), type $txt"
    end
    # predicateName: a predicate of another module than user is prefixed `module:`
    m = LK.lookupModule(gd, lk_sym(_L18, :lr18_m))
    def2 = _l18_def(gd, :lr18_r, 3; m=m)
    fr2 = _l18_frame!(ld, def2)
    ch2 = LK.newChoice(ld, LK.CHP_TOP, fr2)
    @test LK.chp_chars(gd, ld, ch2) ==
        "Choice at #$(ld.choices[ch2].base) for frame #$(ld.frames[fr2].base) (lr18_m:lr18_r/3), type TOP"
end

# ── pl-wam.c findStartChoice ──
@testset "findStartChoice (pl-wam.c): the choice point made at the start of the frame, a CHP_JUMP of a non-foreign frame not counting" begin
    gd, ld = _l18_engine()
    def = _l18_def(gd, :lr18_s, 1)
    fr1 = _l18_frame!(ld, def)
    c1 = LK.newChoice(ld, LK.CHP_CLAUSE, fr1)
    c2 = LK.newChoice(ld, LK.CHP_JUMP, fr1)            # newer, same frame, a JUMP: "need not reflect the frame's initial state"
    fr2 = _l18_frame!(ld, def)
    c3 = LK.newChoice(ld, LK.CHP_CLAUSE, fr2)          # a newer frame's choice: not fr1's
    fr3 = _l18_frame!(ld, def)
    j3 = LK.newChoice(ld, LK.CHP_JUMP, fr3)            # a JUMP is all fr3 has
    fdef = _l18_def(gd, :lr18_fo, 0; foreign=true)
    fr4 = _l18_frame!(ld, fdef)
    j4 = LK.newChoice(ld, LK.CHP_JUMP, fr4)            # a JUMP of a FOREIGN frame counts

    @test LK.findStartChoice(ld, fr1, c2) == c1        # c2 is skipped (JUMP), its parent c1 is the frame's
    @test LK.findStartChoice(ld, fr1, c1) == c1
    @test LK.findStartChoice(ld, fr1, c3) == c1        # c3 belongs to fr2: down the chain to c1
    @test LK.findStartChoice(ld, fr2, c3) == c3
    @test LK.findStartChoice(ld, fr3, j3) == 0         # only a JUMP: none, the chain runs out below the frame
    @test LK.findStartChoice(ld, fr4, j4) == j4        # foreign: the JUMP counts
    @test LK.findStartChoice(ld, fr1, 0) == 0          # no choice point
    @test LK.findStartChoice(ld, fr3, c1) == 0         # `(void*)ch > (void*)fr` fails: c1 is older than fr3
    @test LK.findStartChoice(ld, fr2, c2) == 0         # c2 is older than fr2 and not its own
end

# ── pl-wam.c dbgRedoFrame ──
@testset "dbgRedoFrame (pl-wam.c): the frame the debugger reports for a retry" begin
    gd, ld = _l18_engine()
    cht = LK.CHP_CLAUSE
    # normal user code (isDebugFrame, not HIDE_CHILDS): the frame itself, its box flag untouched
    udef = _l18_def(gd, :lr18_u, 0)
    u = _l18_frame!(ld, udef)
    @test LK.dbgRedoFrame(ld, u, cht) == u
    @test (ld.frames[u].flags & LK.FR_INBOX) == 0

    # a hidden frame whose parent hides its children: the top of the hidden children, FR_INBOX set; a second retry: 0
    gdef = _l18_def(gd, :lr18_g, 0; hide_childs=true)
    hdef = _l18_def(gd, :lr18_h, 0; trace_me=false)
    p = _l18_frame!(ld, gdef)
    c = _l18_frame!(ld, hdef; parent=p)
    @test LK.dbgRedoFrame(ld, c, cht) == p
    @test (ld.frames[p].flags & LK.FR_INBOX) != 0      # `set(fr, FR_INBOX)`: External retry
    @test (ld.frames[c].flags & LK.FR_INBOX) == 0
    @test LK.dbgRedoFrame(ld, c, cht) == 0             # already in its box

    # two levels of hidden children: the top one
    a = _l18_frame!(ld, gdef)
    b = _l18_frame!(ld, gdef; parent=a)
    d = _l18_frame!(ld, hdef; parent=b)
    @test LK.dbgRedoFrame(ld, d, cht) == a
    @test (ld.frames[a].flags & LK.FR_INBOX) != 0
    @test (ld.frames[b].flags & LK.FR_INBOX) == 0

    # a hidden frame whose parent does not hide its children is its own top
    e = _l18_frame!(ld, udef)
    g = _l18_frame!(ld, hdef; parent=e)
    @test LK.dbgRedoFrame(ld, g, cht) == g
    @test (ld.frames[g].flags & LK.FR_INBOX) != 0
    @test LK.dbgRedoFrame(ld, g, cht) == 0

    # system mode: debug everything, the frame itself, no flag
    h = _l18_frame!(ld, hdef)
    LK.setAccessLevel!(ld, LK.ACCESS_LEVEL_SYSTEM)
    @test LK.dbgRedoFrame(ld, h, cht) == h
    @test (ld.frames[h].flags & LK.FR_INBOX) == 0
end

# ── pl-wam.c dbg_except_unwind_ltop ──
@testset "dbg_except_unwind_ltop (pl-wam.c): lTop goes above the frame's arguments and the newest choice point, foreign frames above it are left" begin
    # (a) the frame, then a choice point above it: lTop = choice point's end; the clause is forgotten; the foreign frame above is left
    gd, ld = _l18_engine()
    fid0 = LK.PL_open_foreign_frame(ld)
    ctx0 = ld.fli_context
    def = _l18_def(gd, :lr18_x, 2)
    fr = _l18_frame!(ld, def; clause=gd.clauses_top_cref)
    ch = LK.newChoice(ld, LK.CHP_CLAUSE, fr)
    ctop = ld.choices[ch].base + LK.SIZEOF_CHOICE
    ld.environment_frame = fr
    ld.lTop += 20
    fid1 = LK.PL_open_foreign_frame(ld)
    @test ld.fli_context != ctx0
    @test ld.fliframes[ld.fli_context].base > ctop
    LK.dbg_except_unwind_ltop(ld)
    @test ld.lTop == ctop                              # `if ( e_top < c_top ) e_top = c_top; lTop = e_top`
    @test ld.frames[fr].clause === nothing             # `fr->clause = NULL`
    @test ld.fli_context == ctx0                       # `while( (void*)fli_context > (void*)lTop ) fli_context = fli_context->parent`

    # (b) the choice point, then a frame of arity 2 above it: lTop = the end of the frame's arguments
    gd, ld = _l18_engine()
    c0 = LK.newChoice(ld, LK.CHP_TOP, 0)
    def = _l18_def(gd, :lr18_y, 2)
    fr = _l18_frame!(ld, def; clause=gd.clauses_top_cref)
    etop = LK.argFrameP(ld.frames[fr].base, 2)
    @test etop > ld.choices[c0].base + LK.SIZEOF_CHOICE
    ld.environment_frame = fr
    ld.lTop = etop + 20                                # lowered to e_top
    LK.dbg_except_unwind_ltop(ld)
    @test ld.lTop == etop
    @test ld.frames[fr].clause === nothing

    # (c) the same with lTop BELOW the arguments (`else lTop = e_top`: lTop rises)
    ld.frames[fr].clause = gd.clauses_top_cref
    ld.lTop = ld.frames[fr].base + LK.SIZEOF_LOCALFRAME
    LK.dbg_except_unwind_ltop(ld)
    @test ld.lTop == etop
    @test ld.frames[fr].clause === nothing
end

# ── pl-trace.c PL_put_choice ──
@testset "PL_put_choice (pl-trace.c): the choice point's position, `none` for none" begin
    gd, ld = _l18_engine()
    def = _l18_def(gd, :lr18_pc, 1)
    fr = _l18_frame!(ld, def)
    ch = LK.newChoice(ld, LK.CHP_CLAUSE, fr)
    LK.PL_open_foreign_frame(ld)                       # the handles below are above the frame (pl-fli.c:240 check_term_t)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_choice(ld, t, ch)
    @test _l18_read(ld, t) == string(ld.choices[ch].base)     # `(Word)ch - (Word)lBase`
    @test LK.PL_put_choice(ld, t, 0)
    @test _l18_read(ld, t) == "none"
    # the same value PL_unify_choice unifies
    u = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_variable(ld, u)
    @test LK.PL_unify_choice(ld, u, ch)
    @test _l18_read(ld, u) == string(ld.choices[ch].base)
end

# ── pl-trace.c valid_choice ──
@testset "valid_choice (pl-trace.c): a type in range and a frame on the local stack" begin
    gd, ld = _l18_engine()
    def = _l18_def(gd, :lr18_vc, 0)
    fr = _l18_frame!(ld, def)
    chs = [
        LK.newChoice(ld, ty, fr) for
        ty in (LK.CHP_JUMP, LK.CHP_CLAUSE, LK.CHP_TOP, LK.CHP_CATCH, LK.CHP_DEBUG)
    ]
    for ch in chs
        @test LK.valid_choice(ld, ch)                  # every type up to CHP_DEBUG
    end
    # `onStack(local, ch->frame)`: no frame (0) and a frame record that is not live are not on the stack
    ch0 = LK.newChoice(ld, LK.CHP_TOP, 0)
    @test !LK.valid_choice(ld, ch0)
    cx = LK.newChoice(ld, LK.CHP_CLAUSE, fr)
    ld.choices[cx].frame = ld.nframes + 1
    @test !LK.valid_choice(ld, cx)
    ld.choices[cx].frame = fr
    @test LK.valid_choice(ld, cx)
    # the frame at or above lTop is not on the stack
    top = ld.lTop
    ld.lTop = ld.frames[fr].base
    @test !LK.valid_choice(ld, chs[1])
    ld.lTop = top
    @test LK.valid_choice(ld, chs[1])
    # no such choice point
    @test !LK.valid_choice(ld, 0)
    @test !LK.valid_choice(ld, ld.nchoices + 1)
end

# ── pl-trace.c clear_skip ──
@testset "clear_skip (pl-trace.c): a skip ends at any port but call, cut and unify, on the skipping frame's level" begin
    gd, ld = _l18_engine()
    def = _l18_def(gd, :lr18_cs, 0)
    fr = _l18_frame!(ld, def; level=5)
    f = ld.frames[fr]
    arm() = (f.flags |= LK.FR_SKIPPED; ld.debugstatus_skiplevel=UInt(5))
    # `if ( !(port&(CALL_PORT|CUT_PORT|UNIFY_PORT)) && debugstatus.skiplevel == levelFrame(frame) ) { clear(frame, FR_SKIPPED); skiplevel = SKIP_VERY_DEEP }`
    for port in (
        Int(LK.EXIT_PORT),
        Int(LK.FAIL_PORT),
        Int(LK.REDO_PORT),
        Int(LK.EXCEPTION_PORT),
        Int(LK.NO_PORT)
    )
        arm()
        @test LK.clear_skip(ld, port, fr, 42) == 42    # `return action`
        @test (f.flags & LK.FR_SKIPPED) == 0
        @test ld.debugstatus_skiplevel == LK.SKIP_VERY_DEEP
    end
    for port in (
        Int(LK.CALL_PORT),
        Int(LK.UNIFY_PORT),
        Int(LK.CUT_CALL_PORT),
        Int(LK.CUT_EXIT_PORT),
        Int(LK.CUT_PORT)
    )
        arm()
        @test LK.clear_skip(ld, port, fr, 7) == 7
        @test (f.flags & LK.FR_SKIPPED) != 0
        @test ld.debugstatus_skiplevel == UInt(5)
    end
    # another skip level: nothing is cleared
    f.flags |= LK.FR_SKIPPED
    ld.debugstatus_skiplevel = UInt(6)
    @test LK.clear_skip(ld, Int(LK.EXIT_PORT), fr, 3) == 3
    @test (f.flags & LK.FR_SKIPPED) != 0
    @test ld.debugstatus_skiplevel == UInt(6)
    # only FR_SKIPPED goes: the other flags stay
    arm()
    f.flags |= LK.FR_INBOX
    LK.clear_skip(ld, Int(LK.FAIL_PORT), fr, 0)
    @test (f.flags & LK.FR_INBOX) != 0
    @test (f.flags & LK.FR_MAGIC_MASK) == LK.FR_MAGIC
end

# ── pl-trace.c put_frame_port ──
"`put_frame_port` on a fresh variable: `(result, the term as text)`."
function _l18_port(ld, fr::Int, flags::Int, PC=nothing)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_variable(ld, t)
    ok = LK.put_frame_port(ld, t, fr, flags, PC)
    return ok, ok ? _l18_read(ld, t) : ""
end

@testset "put_frame_port (pl-trace.c): the port's name as an atom or `redo(PC)`, `cut_call(PC)`, `cut_exit(PC)`, `exception(Ball)`" begin
    gd, ld = _l18_engine()
    def = _l18_def(gd, :lr18_fp, 1)
    fr = _l18_frame!(ld, def; clause=gd.clauses_top_cref)
    pc = LK.Code(gd.clauses_top_clause, 5)             # `PC - frame->clause->value.clause->codes`: offset 4
    LK.PL_open_foreign_frame(ld)                       # the handles below are above the frame (pl-fli.c:240 check_term_t)
    # the plain ports
    for (port, name) in (
        (Int(LK.NO_PORT), "none"), (Int(LK.CALL_PORT), "call"), (Int(LK.EXIT_PORT), "exit"),
        (Int(LK.FAIL_PORT), "fail"), (Int(LK.UNIFY_PORT), "unify"),
        (Int(LK.WFG_BACKTRACE), "backtrace"), (Int(LK.WFG_CHOICE), "choice")
    )
        @test _l18_port(ld, fr, port) == (true, name)
    end
    # `flags & (PORT_MASK|WFG_BACKTRACE|WFG_CHOICE)`: another bit is ignored
    @test _l18_port(ld, fr, Int(LK.CALL_PORT) | 0x20000) == (true, "call")
    @test _l18_port(ld, fr, Int(LK.WFG_BACKTRACE) | 0x20000) == (true, "backtrace")
    # the ports with the code offset
    @test _l18_port(ld, fr, Int(LK.REDO_PORT), pc) == (true, "redo(4)")
    @test _l18_port(ld, fr, Int(LK.CUT_CALL_PORT), pc) == (true, "cut_call(4)")
    @test _l18_port(ld, fr, Int(LK.CUT_EXIT_PORT), pc) == (true, "cut_exit(4)")
    # no code: 0
    @test _l18_port(ld, fr, Int(LK.REDO_PORT)) == (true, "redo(0)")
    @test _l18_port(ld, fr, Int(LK.REDO_PORT), LK.Code(gd.clauses_top_clause, 0)) ==
        (true, "redo(0)")
    # a foreign frame has no clause code, a frame with no clause none either
    fdef = _l18_def(gd, :lr18_ffo, 0; foreign=true)
    ff = _l18_frame!(ld, fdef; clause=gd.clauses_top_cref)
    LK.PL_open_foreign_frame(ld)                       # as above
    @test _l18_port(ld, ff, Int(LK.REDO_PORT), pc) == (true, "redo(0)")
    nc = _l18_frame!(ld, def)
    LK.PL_open_foreign_frame(ld)                       # as above
    @test _l18_port(ld, nc, Int(LK.CUT_EXIT_PORT), pc) == (true, "cut_exit(0)")
    # the exception port holds the pending exception
    ball = _l18_ref(ld, lk_sym(_L18, :lr18_ball))
    ld.exception_pending = ball
    @test _l18_port(ld, fr, Int(LK.EXCEPTION_PORT)) == (true, "exception(lr18_ball)")
    ld.exception_pending = 0
    # a mask that is no port: `default: assert(0); return false;` upstream, and assert() is live in the pin's released binary
    # (cmake/BuildType.cmake: no build type defines NDEBUG), so the C assertion fires
    @test_throws AssertionError _l18_port(ld, fr, Int(0x020))
end

# ── pl-trace.c put_frame_message ──
@testset "put_frame_message (pl-trace.c): `frame(Frame, Choice, Port, PC)`" begin
    gd, ld = _l18_engine()
    def = _l18_def(gd, :lr18_fm, 1)
    fr = _l18_frame!(ld, def; clause=gd.clauses_top_cref)
    ch = LK.newChoice(ld, LK.CHP_CLAUSE, fr)
    fb = ld.frames[fr].base
    cb = ld.choices[ch].base
    pc = LK.Code(gd.clauses_top_clause, 5)
    LK.PL_open_foreign_frame(ld)                       # the handles below are above the frame (pl-fli.c:240 check_term_t)
    msg(frame, bfr, PC, flags) = begin
        t = LK.PL_new_term_refs(ld, 1)
        LK.PL_put_variable(ld, t)
        ok = LK.put_frame_message(ld, t, frame, bfr, PC, flags)
        (ok, ok ? _l18_read(ld, t) : "")
    end
    @test msg(fr, ch, pc, Int(LK.CALL_PORT)) == (true, "frame($fb,$cb,call,4)")
    @test msg(fr, ch, pc, Int(LK.EXIT_PORT)) == (true, "frame($fb,$cb,exit,4)")
    @test msg(fr, ch, pc, Int(LK.REDO_PORT)) == (true, "frame($fb,$cb,redo(4),4)")
    # no choice point: none
    @test msg(fr, 0, pc, Int(LK.FAIL_PORT)) == (true, "frame($fb,none,fail,4)")
    # no PC: the fourth argument is `[]`
    @test msg(fr, ch, nothing, Int(LK.CALL_PORT)) == (true, "frame($fb,$cb,call,[])")
    @test msg(fr, ch, LK.Code(gd.clauses_top_clause, 0), Int(LK.CALL_PORT)) ==
        (true, "frame($fb,$cb,call,[])")
    # a frame with no clause has no code either
    nc = _l18_frame!(ld, def)
    LK.PL_open_foreign_frame(ld)                       # as above
    @test msg(nc, ch, pc, Int(LK.CALL_PORT)) ==
        (true, "frame($(ld.frames[nc].base),$cb,call,[])")
    # a foreign frame: `foreign`
    fdef = _l18_def(gd, :lr18_fmf, 0; foreign=true)
    ff = _l18_frame!(ld, fdef; clause=gd.clauses_top_cref)
    LK.PL_open_foreign_frame(ld)                       # as above
    @test msg(ff, ch, pc, Int(LK.CALL_PORT)) ==
        (true, "frame($(ld.frames[ff].base),$cb,call,foreign)")
    # a port that is none: put_frame_port's `default: assert(0)` fires (assert() is live in the pin's released binary)
    @test_throws AssertionError msg(fr, ch, pc, Int(0x020))
end

# ── pl-wam.c isCaughtInOuterQuery ──
@testset "isCaughtInOuterQuery (pl-wam.c): a single query answers by its flags" begin
    gd, ld = _l18_engine()
    proc = _l18_q_proc(gd, ld)
    ball = _l18_ref(ld, lk_sym(_L18, :lr18_ball))
    for (flags, want) in (
        (LK.PL_Q_NORMAL, 0), (LK.PL_Q_CATCH_EXCEPTION, -1), (LK.PL_Q_PASS_EXCEPTION, -1)
    )
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        qid = LK.PL_open_query(gd, ld, nothing, flags, proc, a)
        @test qid != 0
        # no outer query: the PASS loop ends on `saved_environment == 0`; `-1` where the query catches or passes, else 0
        @test LK.isCaughtInOuterQuery(ld, qid, ball) == want
        LK.PL_cut_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
end

@testset "isCaughtInOuterQuery (pl-wam.c): a catch/3 frame of an outer query that catches the ball, found through a nested query" begin
    for (catcher, want_found) in ((:lr18_ball, true), (:lr18_other, false))
        gd, ld = _l18_engine()
        # the guard of the row: catch/3's definition is not the top frame's `$c_call_prolog/0`
        @test gd.procedures_catch3.definition !== gd.procedures_dc_call_prolog0.definition
        proc = _l18_q_proc(gd, ld)
        ball = _l18_ref(ld, lk_sym(_L18, :lr18_ball))
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        # the outer query catches (it does not pass): the walk from the inner one ends in it
        qo = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, a)
        @test qo != 0
        qfo = LK.QueryFromQid(ld, qo)
        # a catch/3 frame in the outer query, called from its frame: argument 2 (index 1) is the catcher
        cdef = gd.procedures_catch3.definition
        cfr = _l18_frame!(ld, cdef; parent=ld.queries[qfo].frame)
        cb = ld.frames[cfr].base
        LK.putSlotValue!(ld, LK.argFrameP(cb, 1) + 1, lk_sym(_L18, catcher))
        ld.environment_frame = cfr
        fid2 = LK.PL_open_foreign_frame(ld)
        a2 = LK.PL_new_term_refs(ld, 1)
        # the inner query passes its exceptions: `while ( qf && (qf->flags & PL_Q_PASS_EXCEPTION) )`, `fr = qf->saved_environment` = the catch frame
        qi = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_PASS_EXCEPTION, proc, a2)
        @test qi != 0
        rc = LK.isCaughtInOuterQuery(ld, qi, ball)
        if want_found
            @test rc == cfr                            # `return fref`: the catch frame (an index here, `consTermRef(fr)` upstream)
        else
            @test rc == -1                             # not caught here, the outer query catches: `-1`
        end
        # `can_unify` binds nothing: the ball is as it was
        @test _l18_read(ld, ball) == "lr18_ball"
        @test _l18_read(ld, LK.argFrameP(cb, 1)) == string(catcher)
    end
end

@testset "isCaughtInOuterQuery (pl-wam.c): the walk's other answers" begin
    gd, ld = _l18_engine()
    proc = _l18_q_proc(gd, ld)
    ball = _l18_ref(ld, lk_sym(_L18, :lr18_ball))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    # an inner query that neither passes nor catches, under an outer one that catches: the loop is not entered, the query's own flags are read
    qo = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, a)
    fid2 = LK.PL_open_foreign_frame(ld)
    a2 = LK.PL_new_term_refs(ld, 1)
    qi = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_NORMAL, proc, a2)
    @test LK.isCaughtInOuterQuery(ld, qi, ball) == 0
    # a qid that names no open query: no query, 0
    @test LK.isCaughtInOuterQuery(ld, qi + 1, ball) == 0
end
