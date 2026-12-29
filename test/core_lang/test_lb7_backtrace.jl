# ORIGINAL: LK-ONLY — the printing of a backtrace of pl-trace.c at af9e2e7e (LB7): PL_describe_context, writeFrameGoal, writeContextFrame, save_context, restore_context, writeContextFrameSafe, _PL_backtrace, PL_backtrace, PL_backtrace_string. Expected values are hand-written from the C source (static functions and a public API that need a running engine's stack; swipl cannot be asked for them): each testset names the lines it follows. The text of a frame is `[Level] name/arity ` plus `[PC=N in clause K]`, `[PC=N in supervisor]`, `<no clause>` or `<foreign>` (pl-trace.c:1761-1810); the goal line of writeFrameGoal is `<^ or space><* or space><port prompt>(<level>) <goal>` (pl-trace.c:1133-1200); the backtrace walk follows pl-trace.c:1411-1480.
# allow-new-artifact: LB7, the test of the printing of a backtrace (pl-trace.c:1133-1200, 1359-1500, 1683-1810)
# test/core_lang/test_lb7_backtrace.jl — what LB7 added, checked on the code (target af9e2e7e):
#   * `PL_describe_context` on each kind of frame (clause, no clause, foreign, supervisor, top query clause, no predicate, off the stack, none);
#   * `writeFrameGoal`'s three branches (a collection running, the goal line of the boot, the print_message/2 one);
#   * `save_context`/`restore_context`, `writeContextFrame`, `writeContextFrameSafe`;
#   * `_PL_backtrace` (the walk, the depth, the negative depth, the run of ten and more frames of one predicate), `PL_backtrace`, `PL_backtrace_string`.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-trace.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# frames built by the primitives (as test_thr_a9_swipl.jl's `_hand`), with a bottom frame `z` that lies off the stack (so a walk ends there
# and never asks for a query): z (level 0) <- fr1 (thra9p/0, a clause, level 1) <- fr2 (thra9p/0, no clause, level 2) <- frF (between/3, foreign, level 3)
function _lbhand(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    ld.GD = gd
    user = LK.MODULE_user(gd)
    head = LK.mk_sym(T, :thra9p)
    proc = LK.lookupProcedure(head, 0, user)
    # the second of two clauses: `thra9p.` and `thra9p :- thra9p, thra9p.`, whose code is long enough for the PCs below
    LK.assertDefinition!(
        gd, ld, proc.definition, LK.compileClause(gd, ld, head, nothing, proc, user),
        LK.CL_END
    )
    body = LK.mk_expr(T, T[LK.mk_sym(T, Symbol(",")), head, head])
    cl = LK.compileClause(gd, ld, head, body, proc, user)
    cref = LK.assertDefinition!(gd, ld, proc.definition, cl, LK.CL_END)
    z = LK.pushFrame!(ld, ld.lTop)
    ld.frames[z].predicate = cl.predicate
    ld.frames[z].parent = 0
    ld.frames[z].level = UInt32(0)
    ld.lTop = LK.argFrameP(ld.frames[z].base, 0)
    function push(pred, clause, parent, level, nargs)
        fr = LK.pushFrame!(ld, ld.lTop)
        ld.frames[fr].predicate = pred
        ld.frames[fr].clause = clause
        ld.frames[fr].parent = parent
        ld.frames[fr].level = UInt32(level)
        ld.lTop = LK.argFrameP(ld.frames[fr].base, nargs)
        return fr
    end
    fr1 = push(cl.predicate, cref, z, 1, Int(cl.variables))
    fr2 = push(cl.predicate, nothing, fr1, 2, 0)
    fdef =
        LK.isCurrentProcedure(LK.sym_key(LK.mk_sym(T, :between)), 3, LK.MODULE_system(gd)).definition
    frF = push(fdef, nothing, fr2, 3, 3)
    ld.frames[z].base = 1 << 60                    # off the stack: `PL_step_context` stops at z
    LK.PL_open_foreign_frame(ld)
    return gd, ld, cl, fdef, (; z, fr1, fr2, frF)
end

# what `f(stream)` writes, with `stream` the engine's user_error (restored afterwards)
function _cap(f, ld)::String
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    slot = LK.SNO_USER_ERROR + 1
    orig = ld.IO_streams[slot]
    ld.IO_streams[slot] = s
    try
        f(s)
    finally
        ld.IO_streams[slot] = orig
    end
    LK.Sflush(s)
    b = bufp[]
    out = b === nothing ? "" : String(b[1:sizep[]])
    LK.Sclose(s)
    return out
end

_ctx(ld, fr, pc=nothing) = (c=LK.pl_context_t{_P}(ld, 0, fr, pc); c)

@testset "LB7 PL_describe_context (pl-trace.c:1761-1810)" begin
    gd, ld, cl, fdef, h = _lbhand(_P)
    n1 = LK.clauseNo(ld, cl, LK.gen_t(0))
    @test n1 == 2 && length(cl.codes) >= 3
    # a clause frame: the PC inside the clause code is its offset (1-based position - 1), else -1
    @test LK.PL_describe_context(ld, _ctx(ld, h.fr1, LK.Code(cl, 3)), 256) ==
        "[1] thra9p/0 [PC=2 in clause $(n1)]"
    @test LK.PL_describe_context(ld, _ctx(ld, h.fr1, nothing), 256) ==
        "[1] thra9p/0 [PC=-1 in clause $(n1)]"
    # a code vector that is not the clause's: -1
    other = LK.Code{_P}(copy(cl.codes), cl.literals, 3)
    @test LK.PL_describe_context(ld, _ctx(ld, h.fr1, other), 256) ==
        "[1] thra9p/0 [PC=-1 in clause $(n1)]"
    # no clause, a foreign predicate
    @test LK.PL_describe_context(ld, _ctx(ld, h.fr2), 256) == "[2] thra9p/0 <no clause>"
    d = LK.PL_describe_context(ld, _ctx(ld, h.frF), 256)
    @test startswith(d, "[3] ") && endswith(d, "between/3 <foreign>")
    # a PC inside the predicate's supervisor
    def = ld.frames[h.fr2].predicate
    saved = def.codes
    def.codes = LK.code[1, 2, 3]
    @test LK.PL_describe_context(
        ld, _ctx(ld, h.fr2, LK.Code{_P}(def.codes, _P[], 2)), 256
    ) == "[2] thra9p/0 [PC=1 in supervisor]"
    @test LK.PL_describe_context(
        ld, _ctx(ld, h.fr2, LK.Code{_P}(def.codes, _P[], 4)), 256
    ) == "[2] thra9p/0 <no clause>"
    def.codes = saved
    # the top query clause
    ld.frames[h.fr1].predicate = gd.procedures_dc_call_prolog0.definition
    d = LK.PL_describe_context(ld, _ctx(ld, h.fr1, LK.Code(cl, 2)), 256)
    @test startswith(d, "[1] ") && endswith(d, "[PC=1 in top query clause]")
    ld.frames[h.fr1].predicate = cl.predicate
    # no predicate, off the stack, no frame
    ld.frames[h.fr1].predicate = nothing
    @test LK.PL_describe_context(ld, _ctx(ld, h.fr1), 256) == "[1] <no predicate>"
    ld.frames[h.fr1].predicate = cl.predicate
    @test LK.PL_describe_context(ld, _ctx(ld, h.z), 256) ==
        "<invalid frame reference $(h.z)>"
    @test LK.PL_describe_context(ld, _ctx(ld, 0), 256) == ""
    # the cut of snprintf: len - 1 bytes
    @test LK.PL_describe_context(ld, _ctx(ld, h.fr2), 10) == "[2] thra9"
    # the text "[2] thra9p/0 <no clause>" is 24 bytes: it fits in 25 and is cut to 23 bytes in 24
    @test LK.PL_describe_context(ld, _ctx(ld, h.fr2), 25) == "[2] thra9p/0 <no clause>"
    @test LK.PL_describe_context(ld, _ctx(ld, h.fr2), 24) == "[2] thra9p/0 <no clause"
end

@testset "LB7 writeFrameGoal (pl-trace.c:1133-1200)" begin
    gd, ld, cl, fdef, h = _lbhand(_P)
    # a collection running: one short line
    ld.gc.status.active = true
    @test _cap(s -> LK.writeFrameGoal(ld, s, h.fr2, 0, nothing, LK.WFG_BACKTRACE), ld) ==
        " (2): thra9p/0\n"
    ld.gc.status.active = false
    # the goal line of a boot session: `<^ ><* ><prompt>(<level>) <goal>` and a newline for a backtrace or choice line
    gd.bootsession = true
    ld.debugstatus_debugging = true
    @test _cap(s -> LK.writeFrameGoal(ld, s, h.fr2, 0, nothing, LK.WFG_BACKTRACE), ld) ==
        "  (2) thra9p\n"
    @test ld.debugstatus_debugging                         # restored
    @test _cap(s -> LK.writeFrameGoal(ld, s, h.fr2, 0, nothing, LK.WFG_CHOICE), ld) ==
        "  (2) thra9p\n"
    @test _cap(s -> LK.writeFrameGoal(ld, s, h.fr2, 0, nothing, LK.CALL_PORT), ld) ==
        "   Call:  (2) thra9p"
    def = ld.frames[h.fr2].predicate
    def.flags |= LK.P_TRANSPARENT
    @test _cap(s -> LK.writeFrameGoal(ld, s, h.fr2, 0, nothing, LK.CALL_PORT), ld) ==
        "^  Call:  (2) thra9p"
    def.flags &= ~LK.P_TRANSPARENT
    def.flags |= LK.SPY_ME
    @test _cap(s -> LK.writeFrameGoal(ld, s, h.fr2, 0, nothing, LK.CALL_PORT), ld) ==
        " * Call:  (2) thra9p"
    def.flags &= ~LK.SPY_ME
    ld.depth_info_limit = 1
    @test _cap(s -> LK.writeFrameGoal(ld, s, h.fr2, 0, nothing, LK.CALL_PORT), ld) ==
        "   Call:  (2) [depth-limit exceeded] thra9p"
    @test _cap(s -> LK.writeFrameGoal(ld, s, h.fr1, 0, nothing, LK.CALL_PORT), ld) ==
        "   Call:  (1) thra9p"
    gd.bootsession = false
    # outside the boot session with a debug level: the same line, no message (`GD->debug_level == 0`, pl-trace.c:1150; S13RULE1K)
    gd.debug_level = 1
    @test _cap(s -> LK.writeFrameGoal(ld, s, h.fr1, 0, nothing, LK.CALL_PORT), ld) ==
        "   Call:  (1) thra9p"
    gd.debug_level = 0
    # print_message/2: the user_error of the engine is the stream for the call and is restored; nothing reaches the stream in a bare database
    orig = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    seen = Ref{Any}(nothing)
    cap = Ref{Any}(nothing)
    txt = _cap(ld) do s
        cap[] = s
        # `writeFrameGoal` is given a stream other than the slot's: the slot holds it only for the call
        bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
        sizep = Ref(0)
        other = LK.Sopenmem(bufp, sizep, "w")
        LK.writeFrameGoal(ld, other, h.fr2, 0, nothing, LK.WFG_BACKTRACE)
        seen[] = ld.IO_streams[LK.SNO_USER_ERROR + 1]
        LK.Sclose(other)
    end
    @test txt == ""
    @test seen[] === cap[]                                  # restored to the capture's stream, not the one printMessage was given
    @test ld.IO_streams[LK.SNO_USER_ERROR + 1] === orig
end

@testset "LB7 save_context, restore_context, writeContextFrame, writeContextFrameSafe (pl-trace.c:1359-1410)" begin
    gd, ld, cl, fdef, h = _lbhand(_P)
    c = LK.pl_context_t{_P}(ld, 7, h.fr2, nothing)
    r = LK.context_refs(0, 0)
    LK.save_context(ld, c, r)
    @test (r.fr, r.qf) == (h.fr2, 7)
    c.fr = 0
    c.qf = 0
    LK.restore_context(ld, c, r)
    @test (c.fr, c.qf) == (h.fr2, 7)
    c0 = LK.pl_context_t{_P}(ld, 0, 0, nothing)
    LK.save_context(ld, c0, r)
    @test (r.fr, r.qf) == (0, 0)
    c.fr = 5
    c.qf = 5
    LK.restore_context(ld, c, r)
    @test (c.fr, c.qf) == (0, 0)
    # the safe flag writes the description, two spaces and a newline; no flag writes the goal
    ctx = _ctx(ld, h.fr2)
    @test _cap(s -> LK.writeContextFrame(ld, s, ctx, LK.PL_BT_SAFE), ld) ==
        "  [2] thra9p/0 <no clause>\n"
    gd.bootsession = true
    @test _cap(s -> LK.writeContextFrame(ld, s, ctx, 0), ld) == "  (2) thra9p\n"
    gd.bootsession = false
    # the Safe wrapper leaves both contexts as they were
    ctx2 = LK.pl_context_t{_P}(ld, 3, h.fr1, nothing)
    @test _cap(s -> LK.writeContextFrameSafe(ld, s, ctx, ctx2, LK.PL_BT_SAFE), ld) ==
        "  [2] thra9p/0 <no clause>\n"
    @test (ctx.fr, ctx.qf, ctx2.fr, ctx2.qf) == (h.fr2, 0, h.fr1, 3)
    @test LK.PL_BT_SAFE == 0x1 && LK.PL_BT_USER == 0x2
end

@testset "LB7 _PL_backtrace, PL_backtrace, PL_backtrace_string (pl-trace.c:1411-1510)" begin
    gd, ld, cl, fdef, h = _lbhand(_P)
    n1 = LK.clauseNo(ld, cl, LK.gen_t(0))
    fname = LK._autoload_predicate_name(gd, fdef)
    ld.frames[h.frF].programPointer = LK.Code(cl, 4)
    ld.frames[h.fr2].programPointer = LK.Code(cl, 3)
    ld.environment_frame = h.frF
    l3 = "  [3] $(fname) <foreign>\n"
    l2 = "  [2] thra9p/0 <no clause>\n"
    l1 = "  [1] thra9p/0 [PC=2 in clause $(n1)]\n"
    bt(depth, flags) = _cap(s -> LK._PL_backtrace(ld, s, depth, flags), ld)
    # the walk, innermost first, `depth` frames
    @test bt(3, LK.PL_BT_SAFE) == l3 * l2 * l1
    @test bt(2, LK.PL_BT_SAFE) == l3 * l2
    @test bt(1, LK.PL_BT_SAFE) == l3
    @test bt(0, LK.PL_BT_SAFE) == ""
    # a negative depth: the `depth` frames at the outer end of the stack, outermost last (z is not written when `depth` ends first)
    @test bt(-2, LK.PL_BT_SAFE) == l2 * l1
    @test bt(-1, LK.PL_BT_SAFE) == l1
    # a collection running makes the walk safe whatever the flags say
    ld.gc.status.active = true
    @test bt(2, 0) == l3 * l2
    ld.gc.status.active = false
    # PL_backtrace writes to the engine's user_error; PL_backtrace_string returns the text
    @test _cap(s -> LK.PL_backtrace(ld, 2, LK.PL_BT_SAFE), ld) == l3 * l2
    @test LK.PL_backtrace_string(ld, 3, LK.PL_BT_SAFE) == l3 * l2 * l1
    @test LK.PL_backtrace_string(ld, 0, LK.PL_BT_SAFE) == ""
end

@testset "LB7 _PL_backtrace: ten and more frames of one predicate (pl-trace.c:1440-1475)" begin
    # fr1 gets between/3 as its predicate; `nrep` frames of thra9p/0 above it (levels 2 .. nrep+1)
    function rep(nrep, depth)
        gd, ld, cl, fdef, h = _lbhand(_P)
        ld.frames[h.fr1].predicate = fdef
        ld.frames[h.fr1].clause = nothing
        prev = h.fr1
        for k in 1:nrep
            fr = LK.pushFrame!(ld, ld.lTop)
            ld.frames[fr].predicate = cl.predicate
            ld.frames[fr].clause = nothing
            ld.frames[fr].parent = prev
            ld.frames[fr].level = UInt32(k + 1)
            ld.lTop = LK.argFrameP(ld.frames[fr].base, 0)
            prev = fr
        end
        ld.environment_frame = prev
        fname = LK._autoload_predicate_name(gd, fdef)
        return _cap(s -> LK._PL_backtrace(ld, s, depth, LK.PL_BT_SAFE), ld), fname, h.z
    end
    line(l) = "  [$(l)] thra9p/0 <no clause>\n"
    dots = "    ...\n    ...\n"
    # twelve: b12 .. b3 (levels 13 .. 4) are written, b2 and b1 are the run: two `...` lines, then b1 (level 2) and the frame below it
    txt, fname, z = rep(12, 12)
    @test txt ==
        join(line(l) for l in 13:-1:4) * dots * line(2) * "  [1] $(fname) <foreign>\n"
    # eleven: the run is the one frame b1 (level 2), the eleventh repeat
    txt, fname, z = rep(11, 12)
    @test txt ==
        join(line(l) for l in 12:-1:3) * dots * line(2) * "  [1] $(fname) <foreign>\n"
    # ten: nine repeats after the first are no run, every frame is written: eleven frames
    txt, fname, z = rep(10, 11)
    @test txt == join(line(l) for l in 11:-1:2) * "  [1] $(fname) <foreign>\n"
    @test !occursin("...", txt)
    # depth 12 has one left for the frame z, which is off the stack (`for(; depth > 0 && ctx.fr; ..)`, pl-trace.c:1405)
    txt, fname, z = rep(10, 12)
    @test txt ==
        join(line(l) for l in 11:-1:2) * "  [1] $(fname) <foreign>\n" *
          "  <invalid frame reference $(z)>\n"
    @test !occursin("...", txt)
    # the run is over: a walk that goes on past the foreign frame meets the off-stack frame z, written as the invalid reference (C: the
    # step at z does not move `ctx`, the loop ends with the depth); the run's frame is not written a second time
    txt, fname, z = rep(11, 13)
    @test txt ==
        join(line(l) for l in 12:-1:3) * dots * line(2) * "  [1] $(fname) <foreign>\n" *
          "  <invalid frame reference $(z)>\n"
    # depth 11: the run's frame takes the last of the depth, and the frame below it is written too (the `SHOW_FRAME(frame)` after it, as C)
    txt, fname, z = rep(11, 11)
    @test txt ==
        join(line(l) for l in 12:-1:3) * dots * line(2) * "  [1] $(fname) <foreign>\n"
end
