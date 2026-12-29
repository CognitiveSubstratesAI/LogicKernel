# ORIGINAL: LK-ONLY — TRACE1E: the registration of prolog_interrupt/0 (pl-trace.c:2073 PRED_IMPL, :2839 PRED_DEF at the pin 18168e62, flag PL_FA_NOTRACE) in `PL_predicates_from_trace` and so in the `system` module's built-ins (src/pl-ext.jl `initBuildIns!`).
# allow-new-artifact: TRACE1E, the test of the registration of prolog_interrupt/0 (pl-trace.c:2073, 2834-2840)
# test/core_lang/test_trace1e_registration.jl — what TRACE1E added, checked on the code:
#   * the trace table: the four entries in upstream's order (prolog_current_choice/1, prolog_frame_attribute/3, prolog_skip_level/2, prolog_interrupt/0), each with its flags;
#   * the database `setupProlog` builds: `prolog_interrupt/0` is a foreign, locked, vararg predicate of `system` that is not traced (`TRACE_ME` cleared by `PL_FA_NOTRACE`), its dispatch entry names the port's function;
#   * the dispatch (`_fcall_va`) runs the interrupt handler: `c` leaves no exception (true), `a` leaves the unwind pending (false).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-trace.jl, src/pl-ext.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TE = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# frames as test_trace1d.jl's `_tchand`: z (off the stack) <- fr1 (thra9p/0, a clause, level 1) <- fr2 (thra9p/0, no clause, level 2)
# an UNBOOTED database (`setupProlog`): a booted copy (`PL_global_data{T}()`) defines print_message/2, which prints nothing for kind `debug`, and
# `printMessage` then collects nothing on `ld.messages` (pl-error.c printMessagev)
function _tehand(::Type{T}) where {T}
    gd = LK.setupProlog(T)
    ld = LK.PL_local_data{T}(gd)
    ld.GD = gd
    user = LK.MODULE_user(gd)
    head = LK.mk_sym(T, :thra9p)
    proc = LK.lookupProcedure(head, 0, user)
    cl = LK.compileClause(gd, ld, head, nothing, proc, user)
    cref = LK.ClauseRef{T}(nothing, LK.word(0), cl, nothing)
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
    ld.frames[z].base = 1 << 60
    LK.PL_open_foreign_frame(ld)
    ld.frames[fr2].programPointer = LK.Code(cl, 3)
    ld.environment_frame = fr2
    gd.bootsession = true
    gd.initialised = true                                     # the handler halts a system that is still starting
    gd.halt_exit = false                                      # PL_halt records the status, the process stays
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_TTY_CONTROL)        # a key is a line: getSingleChar reads up to the newline
    return gd, ld, cl, (; z, fr1, fr2)
end

# what `f()` writes to the stream slot `slot`, the slot restored afterwards
function _tecap(f, ld, slot::Int)::String
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    orig = ld.IO_streams[slot + 1]
    ld.IO_streams[slot + 1] = s
    try
        f()
    finally
        ld.IO_streams[slot + 1] = orig
    end
    LK.Sflush(s)
    b = bufp[]
    out = b === nothing ? "" : String(b[1:sizep[]])
    LK.Sclose(s)
    return out
end

# run `f()` with `user_input` reading `text`, the slot restored afterwards
function _tekeys(f, ld, text::String)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(Vector{UInt8}(codeunits(text)))
    s = LK.Sopenmem(bufp, Ref(sizeof(text)), "r")
    orig = ld.IO_streams[LK.SNO_USER_INPUT + 1]
    ld.IO_streams[LK.SNO_USER_INPUT + 1] = s
    try
        f()
    finally
        ld.IO_streams[LK.SNO_USER_INPUT + 1] = orig
    end
    LK.Sclose(s)
    return nothing
end

_tectx(::Type{T}) where {T} = LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)

# the dispatch index of the built-in `name/arity` in `_FOREIGN_VA` (0: none)
_teindex(name::String, arity::Int) =
    something(
        findfirst(e -> e.predicate_name == name && e.arity == arity, LK._FOREIGN_VA), 0
    )

@testset "TRACE1E the trace table (pl-trace.c:2834-2840)" begin
    tab = LK.PL_predicates_from_trace
    @test length(tab) == 5
    @test [(e.predicate_name, e.arity) for e in tab] ==
        [("prolog_current_choice", 1), ("prolog_frame_attribute", 3),
        ("prolog_choice_attribute", 3),
        ("prolog_skip_level", 2), ("prolog_interrupt", 0)]
    ent = tab[5]
    @test ent.flags == (LK.PL_FA_NOTRACE | LK.PL_FA_VARARGS)         # PL_FA_NOTRACE, and the vararg call convention of the port
    @test (ent.flags & LK.PL_FA_NOTRACE) != 0
    @test (ent.flags & LK.PL_FA_TRANSPARENT) == 0 &&
        (ent.flags & LK.PL_FA_NONDETERMINISTIC) == 0
    @test ent.function_ === LK.pl_prolog_interrupt0_va
    @test tab[4].flags == (LK.PL_FA_NOTRACE | LK.PL_FA_VARARGS)        # prolog_skip_level/2 keeps its flags
    @test tab[2].flags == (LK.PL_FA_TRANSPARENT | LK.PL_FA_VARARGS)
    @test tab[3].flags == LK.PL_FA_VARARGS                             # prolog_choice_attribute/3
    @test tab[1].flags == LK.PL_FA_VARARGS
    # the table sits in the dispatch tables, once
    @test count(e -> e.predicate_name == "prolog_interrupt", LK._FOREIGN_VA) == 1
    i = _teindex("prolog_interrupt", 0)
    @test i > 0 && LK._FOREIGN_VA[i].function_ === LK.pl_prolog_interrupt0_va
    # upstream's order: prolog_interrupt/0 follows prolog_skip_level/2 directly
    @test i == _teindex("prolog_skip_level", 2) + 1
    @test LK.PL_predicates_from_trace[5].function_ === LK._FOREIGN_VA[i].function_
end

@testset "TRACE1E the registered predicate (pl-ext.c registerBuiltins)" begin
    gd = LK.setupProlog(_TE)
    sys = LK.MODULE_system(gd)
    key = LK.sym_key(LK.mk_sym(_TE, :prolog_interrupt))
    proc = LK.isCurrentProcedure(key, 0, sys)
    @test proc !== nothing
    def = proc.definition
    @test def.module_ == sys.index
    @test (def.flags & LK.P_FOREIGN) != 0
    @test (def.flags & LK.P_VARARG) != 0
    @test (def.flags & LK.P_LOCKED) != 0
    @test (def.flags & LK.HIDE_CHILDS) != 0
    @test (def.flags & LK.TRACE_ME) == 0                        # PL_FA_NOTRACE
    @test (def.flags & LK.P_TRANSPARENT) == 0 && (def.flags & LK.P_NONDET) == 0
    @test def.impl_foreign_function == _teindex("prolog_interrupt", 0)
    # the neighbours: skip level is untraced too, frame attribute is transparent and traced
    skip =
        LK.isCurrentProcedure(LK.sym_key(LK.mk_sym(_TE, :prolog_skip_level)), 2, sys).definition
    @test (skip.flags & LK.TRACE_ME) == 0 && (skip.flags & LK.P_VARARG) != 0
    attr =
        LK.isCurrentProcedure(LK.sym_key(LK.mk_sym(_TE, :prolog_frame_attribute)), 3, sys).definition
    @test (attr.flags & LK.TRACE_ME) != 0 && (attr.flags & LK.P_TRANSPARENT) != 0
    # only the arity 0 is registered
    @test LK.isCurrentProcedure(key, 1, sys) === nothing
end

@testset "TRACE1E the dispatch runs the interrupt handler (pl-trace.c:2073-2077)" begin
    gd, ld, cl, h = _tehand(_TE)
    P = LK
    i = _teindex("prolog_interrupt", 0)
    @test i > 0
    r = Ref(-1)
    ld.signal_is_sync = true                                    # else the interrupt is made pending (pl-trace.c:1957-1965)
    n0 = length(ld.messages)
    _tecap(
        () -> _tekeys(() -> r[] = P._fcall_va(i, ld, 0, 0, _tectx(_TE)), ld, "c\n"),
        ld,
        P.SNO_USER_ERROR
    )
    @test r[] == P.FTRUE                                        # `!PL_exception(0)`: no unwind pending
    @test length(ld.messages) > n0                              # the handler ran: it printed its messages
    r[] = -1
    _tecap(
        () -> _tekeys(() -> r[] = P._fcall_va(i, ld, 0, 0, _tectx(_TE)), ld, "a\n"),
        ld,
        P.SNO_USER_ERROR
    )
    @test r[] == P.FFALSE                                       # the unwind is pending
    @test P.PL_exception(ld, 0) != 0
    P.PL_clear_exception(ld)
end

# The leaves of `_fcall_va`'s tree: a built-in's function is called statically; a static extension's (upstream: a function of a shared
# object) by one dynamic call, so that the first engine compiles no package. Both sides are read: neither can be empty.
@testset "the dispatch tree calls a static extension's predicates dynamically" begin
    P = LK
    n, all_ = P._N_BUILTIN_VA, length(P._FOREIGN_VA)
    dynamic(k) = occursin("invokelatest", string(P._va_leaf(k)))
    @test 0 < n < all_
    @test !any(dynamic, 1:n)
    @test all(dynamic, (n + 1):all_)
    ci = only(
        code_typed(
            P._fcall_va, Tuple{Int, P.PL_local_data{_TE}, Int, Int, P.foreign_context{_TE}};
            optimize=true
        )
    )[1]
    callees = Set{Symbol}()
    for st in ci.code
        st isa Expr && st.head === :invoke || continue
        mi = st.args[1]
        mi isa Core.CodeInstance && (mi = mi.def)
        mi isa Core.MethodInstance && mi.def isa Method && push!(callees, mi.def.name)
    end
    name(k) = nameof(P._FOREIGN_VA[k].function_)
    @test name(1) in callees                                # the check sees the static calls
    @test isempty(intersect(callees, Set(name(k) for k in (n + 1):all_)))
end
