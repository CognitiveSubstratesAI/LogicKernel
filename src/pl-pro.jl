# UPSTREAM: swipl-devel src/pl-pro.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-fli.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-funct.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2022, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# PIN1 ledger (V10.1.20): structure only, d755bdc4 — pl-pro.c: cell-tag access behind pl-data.h macros, no change of value, order, error or side effect. Also re-cited: pl-fli.c: access-only (d755bdc4), the validate_api flag ported; PL_get_arg_values, PL_get_list_slice and the validateAPI gate are in src/pl-fli.jl.
# PORTED FROM pl-pro.c, exactly these: `callProlog` — calling a goal from foreign code, in a query
# of its own — and `sig_atomic/1`, its first caller: boot/init.pl's `setup_call_cleanup/3` and
# `setup_call_catcher_cleanup/4` run their Setup goal through it, as once/1; and (BOOTPRED3)
# `'$notrace'/2` and `'$restore_trace'/2`, which boot/init.pl's notrace/1 and print_message/2 use to
# switch the debugger off around a goal; since DBG1-SMALL they save and restore the debugger status of the local data
# (`ld.debugstatus_*`, R2 F1c) and `'$notrace'/2` sets the normal run mode, as upstream does.
#
# Since HALT1: `abortProlog` and `abort/0` (the `unwind(abort)` ball), `raise_halt_exception` (the
# `unwind(halt(Status))` ball `halt/1` raises). `halt_from_exception` and `restore_after_exception` are
# ported with `query_loop` since R2 TOP1.
#
# Since R2 TOP1: `resetProlog` (it resets the autoloader's chain and loop mark, `autoload_nesting`, `autoload_loop`),
# `restore_after_exception`, `halt_from_exception` and `query_loop`. Since R2 TOP1b: `currentBreakLevel` (`LD->break_level`, -1
# outside a toplevel); `prologToplevel`, `pl_break1`, `pl_break` (`break/0`) and, from pl-fli.c, `PL_toplevel`.
#
# `'$call_no_catch'/1` and `'$can_yield'/0` since LEFTROWS12c (`pl_call_no_catch1_va`, `pl_can_yield0_va`).
#
# Since PRO2: `setAccessLevel`, `getAccessLevelMask`, `accessLevel`, `pl_metacut`, `trap_gdb` and `'$trap_gdb'/0`, `is_ht_capacity`
# and `llvm_dummy`.
#
# LEFT OUT: the rest of pl-pro.c — `checkStacks`.
#
# Since MISC1: `PL_check_data` (false, as the release build answers) and the data checkers it calls in a debug build (`printk`,
# `unmark_data`, `check_data`, `checkDataEx`, `checkData`, which a release build does not compile: no-ops here).

# No upstream twin: the label `error:` of callProlog (pl-pro.c:492-496), reached when there is no C stack, no term reference or no query.
"The answer of `callProlog` when it cannot start the goal: false, the pending exception in `ex[]` where the caller gave one."
function _callProlog_error(
    ld::PL_local_data, ex::Union{Nothing, Base.RefValue{Int}}
)::Bool
    ex !== nothing && (ex[] = ld.exception_term)
    return false
end

# PORT: pl-pro.c callProlog
# DIVERGES: the database `gd` is an argument; `module` is an index into its module table (0 for
# NULL: the context module). The functor is its name and arity. `ex` is a reference
# to a term_t (upstream: `term_t *ex`), `nothing` for NULL.
"""
    callProlog(gd, ld, module, goal, flags[, ex]) -> Bool

Call the goal in term reference `goal` once, in a query of its own with `flags`, keeping its
bindings (pl-pro.c). False when it fails or raises; with `PL_Q_PASS_EXCEPTION` the exception stays
pending. With `ex` (a reference to a term reference) an exception is handed to the caller in `ex[]`
(0: none) and cleared; the term references from `ex`'s on stay for the caller to reset. The caller
provides the foreign frame.
"""
function callProlog(
    gd::PL_global_data{T}, ld::PL_local_data{T}, module_::Int, goal::term_t, flags::UInt32,
    ex::Union{Nothing, Base.RefValue{Int}}
)::Bool where {T}
    @assert ld.lTop ==
        refFliP(ld.fliframes[ld.fli_context].base, ld.fliframes[ld.fli_context].size)

    reset = 0
    ex2 = 0
    if ex !== nothing
        ex2 = PL_new_term_ref(ld)
        ex2 == 0 && return _callProlog_error(ld, ex)    # goto error
        ex[] = 0
    end

    require_c_stack(ld, C_STACK_MIN) || return _callProlog_error(ld, ex)
    g = PL_new_term_ref(ld)
    g == 0 && return _callProlog_error(ld, ex)
    ok, m = PL_strip_module(gd, ld, goal, module_, g)
    ok || return false
    fd = @inline PL_get_functor(ld, g)                  # the pair in registers (C writes through `&fd`)
    if fd === nothing                                   # !PL_get_functor(g, &fd)
        PL_error(ld, ERR_TYPE, mk_sym(T, :callable), goal)  # ERR_TYPE: `rewrite_callable` strips `goal`'s qualifiers
        ex !== nothing && (ex[] = ld.exception_term)

        PL_reset_term_refs(ld, g)
        return false
    end
    name, arity = fd

    # Quick check for sig_atomic(true) resulting from the call_cleanup series
    if arity == 0 && sym_key(name) == gd.subclause_names.atom_true     # fd == FUNCTOR_true0
        return true
    end

    proc = resolveProcedure(gd, name, arity, gd.modules[m])

    args = PL_new_term_refs(ld, arity)
    args == 0 && return _callProlog_error(ld, ex)       # goto error
    for n in 0:(arity - 1)
        _PL_get_arg(ld, n + 1, g, args + n)
    end

    if (flags & PL_Q_PASS_EXCEPTION) != 0
        used, rc = call_internal_det_foreign(gd, ld, proc, args)
        if used
            rval = rc != FFALSE && ld.exception_term == 0
            if !rval && ex !== nothing && ld.exception_term != 0
                PL_put_term(ld, ex2, ld.exception_term)
                ex[] = ex2
                reset = g
            end
            reset == 0 && (reset = ex2 != 0 ? ex2 : g)
            PL_reset_term_refs(ld, reset)
            return rval
        end
    end

    qid = PL_open_query(gd, ld, gd.modules[m], flags, proc, args)
    qid == 0 && return _callProlog_error(ld, ex)        # goto error
    rval = PL_next_solution(gd, ld, qid) != 0

    if !rval && ex !== nothing
        qex = PL_exception(ld, qid)
        if qex != 0
            PL_put_term(ld, ex2, qex)
            ex[] = ex2
            reset = g
        else
            ex[] = 0
        end
    end

    PL_cut_query(ld, qid)
    if rval && ld.exception_term != 0
        if ex !== nothing
            PL_put_term(ld, ex2, ld.exception_term)
            PL_clear_exception(ld)
            ex[] = ex2
            reset = g
        end
        rval = false
    end

    reset == 0 && (reset = ex2 != 0 ? ex2 : g)
    PL_reset_term_refs(ld, reset)

    return rval
end

function callProlog(
    gd::PL_global_data{T}, ld::PL_local_data{T}, module_::Int, goal::term_t, flags::UInt32
)::Bool where {T}
    return callProlog(gd, ld, module_, goal, flags, nothing)
end

# PORT: pl-pro.c sig_atomic as pl_sig_atomic1_va
# (PRED_IMPL("sig_atomic", 1, sig_atomic, PL_FA_TRANSPARENT|PL_FA_SIG_ATOMIC))
# (pl-pro.c:419-430 at the pin)
"`sig_atomic(:Goal)`: execute `Goal` as once/1 while blocking signals (pl-pro.c)."
function pl_sig_atomic1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0

    startCritical(ld)
    rval = callProlog(_query_gd(ld), ld, 0, A1, PL_Q_PASS_EXCEPTION)
    endCritical(ld) || return FFALSE                    # aborted

    return rval ? FTRUE : FFALSE
end

# PORT: pl-pro.c abortProlog
# DIVERGES: left out: the O_MAINTENANCE backtrace. `Sreset` takes the streams of `ld` (`S__getiob`). The cycle stacks (`LD->cycle.lstack`,
# `LD->cycle.vstack`) are the kernel's `cycle_cells` with its saved words and `cycle_vstack`, cleared as upstream
# clears them. The ball is built from term references, as `PL_unify_term(ex, PL_FUNCTOR, FUNCTOR_unwind1,
# PL_ATOM, ATOM_abort)` (see src/pl-error.jl); a foreign frame brackets it, as upstream.
"Raise `unwind(abort)`: false, the exception pending (pl-pro.c)."
function abortProlog(ld::PL_local_data{T})::Bool where {T}
    rc = false

    tracemode(ld, false, nothing)                       # tracemode(false, NULL)
    debugmode(ld, false, nothing, UInt32(0))            # debugmode(NULL, false, NULL, 0)
    Sreset(S__getiob(ld)...)                            # Sreset(): discard pending IO

    ld.exception_processing = true                      # allow using spare stack
    fid = PL_open_foreign_frame(ld)
    ex = _message_term(ld, :unwind, _err_atom(ld, mk_sym(T, :abort)))   # PL_unify_term(ex, …unwind1, PL_ATOM, ATOM_abort)
    empty!(ld.cycle_cells)                              # clearSegStack(&LD->cycle.lstack) (with its saved words)
    empty!(ld.cycle_saved)
    empty!(ld.cycle_vstack)                             # clearSegStack(&LD->cycle.vstack)
    rc = PL_raise_exception(ld, ex)
    PL_close_foreign_frame(ld, fid)

    return rc
end

# PORT: pl-pro.c abort as pl_abort0_va
# (PRED_IMPL("abort", 0, abort, 0))
"`abort/0`: raise `unwind(abort)` (pl-pro.c); `catch/3` sees the ball."
function pl_abort0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return abortProlog(ld) ? FTRUE : FFALSE
end

# PORT: pl-pro.c raise_halt_exception
# DIVERGES: the running-query form of `handles_unwind` is `handles_unwind(ld, 0, …)` (src/pl-wam.jl). The ball is built as `abortProlog`'s. Upstream's allocation-failure paths (the frame, the
# reference or the unification failing: the ball is not raised) cannot happen here, as in src/pl-error.jl.
"""
    raise_halt_exception(ld, status, force) -> Bool

Raise `unwind(halt(Code))`, `Code = status & PL_CLEANUP_STATUS_MASK`, where the running query can handle it
(`PL_Q_EXCEPT_HALT`) or `force` is set, and return true; false, nothing raised, where it cannot (pl-pro.c).
"""
function raise_halt_exception(
    ld::PL_local_data{T}, status::Int, force::Bool
)::Bool where {T}
    code = status & PL_CLEANUP_STATUS_MASK

    pl_notrace(ld)                                      # pl_notrace()
    ld.exception_processing = true                      # allow using spare stack

    if force || handles_unwind(ld, 0, PL_Q_EXCEPT_HALT)
        fid = PL_open_foreign_frame(ld)
        ex = _message_term(ld, :unwind, _message_term(ld, :halt, _err_int(ld, code)))   # PL_unify_term(ex, …unwind1, …halt1, PL_INT, code)
        PL_raise_exception(ld, ex)
        PL_close_foreign_frame(ld, fid)
        return true
    end

    return false
end

# PORT: pl-pro.c NOTRACE_TRACE
"The bits of `'\$notrace'/2`'s saved flags (pl-pro.c): tracing, debugging, last-call optimisation, VMI built-ins."
const NOTRACE_TRACE = 0x1
# PORT: pl-pro.c NOTRACE_DEBUG
const NOTRACE_DEBUG = 0x2
# PORT: pl-pro.c NOTRACE_LCO
const NOTRACE_LCO = 0x4
# PORT: pl-pro.c NOTRACE_VMI
const NOTRACE_VMI = 0x8

# PORT: pl-pro.c notrace as pl_notrace2_va
# (PRED_IMPL("$notrace", 2, notrace, PL_FA_NOTRACE), pl-pro.c:317-348 at the pin)
# DIVERGES: `debugstatus` is the local data's `debugstatus_*` fields (src/pl-global.jl); the two prolog-flag
# bits are the kernel's `prolog_flag_mask`; `setPrologRunMode(RUN_MODE_NORMAL)` is `setPrologRunMode!(ld, RUN_MODE_NORMAL)`.
"""
    '\$notrace'(-Flags, -SkipLevel)

Unify `Flags` with the debugger's saved state (pl-pro.c: `NOTRACE_*` bits) and `SkipLevel` with its skip level
(-1: `SKIP_VERY_DEEP`, -2: `SKIP_REDO_IN_SKIP`), then switch tracing and debugging off. Used by boot/init.pl's
notrace/1 and print_message/2 with `'\$restore_trace'/2`.
"""
function pl_notrace2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    flags = 0

    ld.debugstatus_tracing && (flags |= NOTRACE_TRACE)
    ld.debugstatus_debugging && (flags |= NOTRACE_DEBUG)
    truePrologFlag(ld, PLFLAG_LASTCALL) && (flags |= NOTRACE_LCO)
    truePrologFlag(ld, PLFLAG_VMI_BUILTIN) && (flags |= NOTRACE_VMI)

    if ld.debugstatus_skiplevel == SKIP_VERY_DEEP
        sl = -1                                         # debugstatus.skiplevel == SKIP_VERY_DEEP
    elseif ld.debugstatus_skiplevel == SKIP_REDO_IN_SKIP
        sl = -2
    else
        @assert ld.debugstatus_skiplevel <= UInt(typemax(Int64))        # assert(sl >= 0 && sl <= SIZE_MAX)
        sl = Int64(ld.debugstatus_skiplevel)
    end

    if PL_unify_integer(ld, A1, flags) && PL_unify_int64(ld, A2, sl)
        ld.debugstatus_tracing = false
        ld.debugstatus_debugging = false
        ld.debugstatus_skiplevel = SKIP_VERY_DEEP
        setPrologRunMode!(ld, RUN_MODE_NORMAL)
        updateAlerted(ld)

        return FTRUE
    end

    return FFALSE
end

# PORT: pl-pro.c restoretrace as pl_restore_trace2_va
# (PRED_IMPL("$restore_trace", 2, restoretrace, PL_FA_NOTRACE), pl-pro.c:350-390 at the pin)
# DIVERGES: as `pl_notrace2_va` (the debugger status is the local data's fields). A depth beyond `SIZE_MAX` cannot
# occur in an `Int` (`depthi > SIZE_MAX` is upstream's second refusal).
"""
    '\$restore_trace'(+Flags, +SkipLevel)

Restore what `'\$notrace'/2` saved: the tracing and debugging status, the skip level and the last-call optimisation and
VMI built-in flag bits (pl-pro.c); `Flags` must be an `int` and `SkipLevel` an `int64` (`representation_error(size_t)` for a negative depth other than -1 and -2).
"""
function pl_restore_trace2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1

    flags = PL_get_integer_ex(ld, A1)
    flags === nothing && return FFALSE
    depthi = PL_get_int64_ex(ld, A2)
    depthi === nothing && return FFALSE

    if depthi != -1 && depthi != -2 && depthi < 0
        return PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :size_t)) ? FTRUE : FFALSE   # PL_representation_error("size_t")
    end

    depth = if depthi == -1
        SKIP_VERY_DEEP
    elseif depthi == -2
        SKIP_REDO_IN_SKIP
    else
        UInt(depthi)
    end
    ld.debugstatus_tracing = (flags & NOTRACE_TRACE) != 0
    ld.debugstatus_debugging = (flags & NOTRACE_DEBUG) != 0
    ld.debugstatus_skiplevel = depth

    if (flags & NOTRACE_LCO) != 0
        setPrologFlagMask!(ld, PLFLAG_LASTCALL)
    else
        clearPrologFlagMask!(ld, PLFLAG_LASTCALL)
    end

    if (flags & NOTRACE_VMI) != 0
        setPrologFlagMask!(ld, PLFLAG_VMI_BUILTIN)
    else
        clearPrologFlagMask!(ld, PLFLAG_VMI_BUILTIN)
    end

    updateAlerted(ld)

    return FTRUE
end

# PORT: pl-pro.c notrace as pl_notrace1_va
# (PRED_IMPL("$notrace", 1, notrace, PL_FA_TRANSPARENT|PL_FA_NOTRACE), pl-pro.c:392-410 at the pin)
# DIVERGES: the debugger status is the local data's fields; `term_t ex` is a `Ref`; the goal runs in the database of the
# running query.
"""
    '\$notrace'(:Goal)

Call `Goal` once, with no debugging in its query, and put the skip level and the tracing status back to what they were;
an error of the goal is raised again (pl-pro.c).
"""
function pl_notrace1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    ex = Ref(0)
    skipSave = ld.debugstatus_skiplevel
    traceSave = ld.debugstatus_tracing

    rval = callProlog(
        _query_gd(ld), ld, 0, A1, PL_Q_CATCH_EXCEPTION | PL_Q_NODEBUG, ex
    )

    ld.debugstatus_skiplevel = skipSave
    ld.debugstatus_tracing = traceSave

    !rval && ex[] != 0 && return PL_raise_exception(ld, ex[]) ? FTRUE : FFALSE

    return rval ? FTRUE : FFALSE
end

# PORT: pl-pro.c resetProlog
# DIVERGES: the local data is the only argument (upstream's `GET_LD`); `clear_stacks` is a Bool.
# `Scurin = in` and `Scurout = Suser_output` are the raw assignments of upstream's macros (no reference
# counts). `LD->depth_info.limit = DEPTH_NO_LIMIT` is the depth limit's (P3, the
# `$depth_limit*` family, ported). The nesting is a vector (A2), emptied; `autoload.loop` is `nothing`.
"""
    resetProlog(ld, clear_stacks) -> true

Bring the engine back to a sane state before the toplevel runs a goal again: clear an error on `user_input` (the next read
prompts), make the user streams the current ones, clear the pending exception, reset the debugger and, with `clear_stacks`
and no global variable, empty the stacks; the autoloader's chain and loop mark are reset (pl-pro.c).
"""
function resetProlog(ld::PL_local_data, clear_stacks::Bool)::Bool
    in = Suser_input(ld)

    if in !== nothing && Sferror(in) != 0
        Sclearerr(in, ld)
        ld.prompt_next = true
    end

    ld.IO_streams[SNO_CURRENT_INPUT + 1] = in                   # Scurin  = in
    ld.IO_streams[SNO_CURRENT_OUTPUT + 1] = Suser_output(ld)    # Scurout = Suser_output

    PL_clear_exception(ld)
    resetTracer(ld)

    if clear_stacks
        if isempty(ld.gvar_nb_vars)                             # we would loose nb_setval/2 vars
            emptyStacks!(ld)
        end
        ld.gc.status.blocked = 0                                # gc_status.blocked = 0
        ld.shift_status.blocked = 0                             # LD->shift_status.blocked = 0
        ld.in_print_message = 0                                 # LD->in_print_message = 0
    end

    ld.depth_info_limit = DEPTH_NO_LIMIT                        # LD->depth_info.limit = DEPTH_NO_LIMIT (P3)

    empty!(ld.autoload_nesting)                                 # LD->autoload.nesting = NULL
    ld.autoload_loop = nothing                                  # LD->autoload.loop = NULL
    updateAlerted(ld)

    return true
end

# PORT: pl-pro.c restore_after_exception
# DIVERGES: the database and the local data are arguments; `except` is a term reference. The message term is built as
# `abortProlog`'s.
"Switch tracing and debugging off after an exception; after `unwind(abort)` call the `abort` event and print the message (pl-pro.c)."
function restore_after_exception(
    gd::PL_global_data{T}, ld::PL_local_data{T}, except::term_t
)::Bool where {T}
    rc = true

    tracemode(ld, false, nothing)
    debugmode(ld, false, nothing, UInt32(0))
    if classify_exception(ld, except) == EXCEPT_ABORT
        rc =
            callEventHook(gd, ld, PLEV_ABORT) &&
            printMessage(                                       # PL_FUNCTOR, FUNCTOR_unwind1, PL_ATOM, ATOM_abort
                ld, :informational,
                _message_term(ld, :unwind, _err_atom(ld, mk_sym(T, :abort)))
            )
    end

    return rc
end

# PORT: pl-pro.c call_no_catch as pl_call_no_catch1_va
# (PRED_IMPL("$call_no_catch", 1, call_no_catch, PL_FA_TRANSPARENT))
# DIVERGES: the database is `_query_gd(ld)`, `ex` a reference as `callProlog`'s.
"`\$call_no_catch(:Goal)`: run `Goal` for the toplevel: an exception is taken as uncaught, handled as `restore_after_exception` does and cleared; the truth value is ignored (pl-pro.c)."
function pl_call_no_catch1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    ex = Ref(0)
    gd = _query_gd(ld)
    rc = callProlog(gd, ld, 0, A1, PL_Q_NORMAL, ex)
    if !rc && ex[] != 0
        restore_after_exception(gd, ld, ex[])
        PL_clear_exception(ld)
    end

    return FTRUE
end

# PORT: pl-pro.c can_yield as pl_can_yield0_va
# (PRED_IMPL("$can_yield", 0, can_yield, 0))
# DIVERGES: no query open (`LD->query` 0) answers false.
"`\$can_yield`: true if the current query can use foreign yielding, i.e. was opened with `PL_Q_ALLOW_YIELD` (pl-pro.c)."
function pl_can_yield0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ld.query == 0 && return FFALSE
    return (ld.queries[ld.query].flags & PL_Q_ALLOW_YIELD) != 0 ? FTRUE : FFALSE
end

# PORT: pl-pro.c setAccessLevel
# (pl-pro.c:682-689; `access_level_t`, pl-incl.h:3046-3049)
# DIVERGES: a function of the local data (`GET_LD`); the level is an `Int` (`ACCESS_LEVEL_USER`, `ACCESS_LEVEL_SYSTEM`). The kernel's
# callers keep using `setAccessLevel!` (src/pl-global.jl), which does not return the old level.
"Set the access level of the local data to `accept` and return the old one (pl-pro.c)."
function setAccessLevel(ld::PL_local_data{T}, accept::Int)::Int where {T}
    old = ld.prolog_flag_access_level
    ld.prolog_flag_access_level = accept
    return old
end

# PORT: pl-pro.c getAccessLevelMask
# (pl-pro.c:1026-1037)
# DIVERGES: the atom is a term `a` of the term type (`ATOM_user` is `mk_sym(T, :user)`, compared by `sym_key`); the out parameter
# `*val` is a `Ref`. The kernel's `setAccessLevelFromAtom` (src/os/pl-prologflag.jl) still inlines the two names.
"""
    getAccessLevelMask(a, val)

Put the access level named by the atom `a` (`user` or `system`) in `val[]` and return true; false for any other atom (pl-pro.c).
"""
function getAccessLevelMask(a, val::Base.RefValue{Int})::Bool
    T = term_type(a)                                    # the term type, not a subtype of it the atom may be
    k = sym_key(a)
    if k == sym_key(mk_sym(T, :user))
        val[] = ACCESS_LEVEL_USER
    elseif k == sym_key(mk_sym(T, :system))
        val[] = ACCESS_LEVEL_SYSTEM
    else
        return false
    end

    return true
end

# PORT: pl-pro.c accessLevel
# (pl-pro.c:1039-1049)
# DIVERGES: a function of the local data; `NULL_ATOM` is `nothing`. The kernel's `access_level` flag read (src/os/pl-prologflag.jl)
# still builds the atom itself.
"The atom naming the access level of the local data, `user` or `system`; `nothing` (`NULL_ATOM`) for any other level (pl-pro.c)."
function accessLevel(ld::PL_local_data{T})::Union{Nothing, T} where {T}
    level = ld.prolog_flag_access_level
    level == ACCESS_LEVEL_USER && return mk_sym(T, :user)
    level == ACCESS_LEVEL_SYSTEM && return mk_sym(T, :system)

    return nothing
end

# PORT: pl-pro.c pl_metacut
# (pl-pro.c:697-700, `succeed`)
# DIVERGES: it takes the engine's local data, as every FRG function of the `foreigns` table does (upstream's takes nothing).
"Cut (`!`) as called through the meta-call mechanism has no effect: succeeds (pl-pro.c)."
function pl_metacut(ld::PL_local_data)::foreign_t
    return FTRUE
end

# PORT: pl-pro.c trap_gdb
# (pl-pro.c:706-709)
"A place to put a debugger breakpoint: does nothing and returns 0 (pl-pro.c)."
function trap_gdb()::Int
    return 0
end

# PORT: pl-pro.c $trap_gdb as pl_trap_gdb0_va
# (PRED_IMPL("$trap_gdb", 0, trap_gdb, 0), pl-pro.c:711-715)
"`\$trap_gdb`: call `trap_gdb()` (a breakpoint place) and succeed (pl-pro.c)."
function pl_trap_gdb0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    trap_gdb()
    return FTRUE
end

# PORT: pl-pro.c is_ht_capacity
# (pl-pro.c:782-789)
# DIVERGES: upstream compiles it under `#ifdef O_DEBUG`, as a helper of its debug data walk `check_data`; here it is always defined.
"Is `arity` one of the capacities a CHR hash table (chr_hashtable_store.pl) grows through: 89, 179, 359, ... (pl-pro.c)."
function is_ht_capacity(arity::Int)::Bool
    cap = 89                            # chr_hashtable_store.pl

    while cap < arity
        cap = cap * 2 + 1
    end

    return cap == arity
end

# PORT: pl-pro.c llvm_dummy
# (pl-pro.c:1016-1019)
# DIVERGES: upstream defines it only `#if defined(__llvm__) && defined(VMCODE_IS_ADDRESS)`, for an optimizer bug of llvm-gcc-4.2 in
# the I_EXITCLEANUP of pl-vmi.c; the kernel has no such VM and no caller: always defined and returns 0.
"Does nothing and returns 0: a workaround of an old llvm-gcc optimizer bug (pl-pro.c)."
function llvm_dummy()::Int
    return 0
end

# PORT: pl-pro.c halt_from_exception
# DIVERGES: the database and the local data are arguments; the ball is read on its words as `classify_exception_cells` reads it.
"Halt the system with the status of the ball `unwind(halt(Status))` in `ex` (`Status & 0xff`); false for another ball (pl-pro.c)."
function halt_from_exception(
    gd::PL_global_data{T}, ld::PL_local_data{T}, ex::term_t
)::Bool where {T}
    unwind1 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :unwind)), 1)
    halt1 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :halt)), 1)
    k, w, _ = _deref_loc(ld, -(ex + 1))                         # valTermRef(ex); deRef
    if k == DU_WORD && _is_gcompound(w)
        q = valPtr(w)
        if ld.gstack[q] == unwind1                              # hasFunctor(*p, FUNCTOR_unwind1)
            ka, wa, _ = _deref_loc(ld, q + 1)                   # p = argTermP(*p, 0); deRef(p)
            if ka == DU_WORD && _is_gcompound(wa)
                qa = valPtr(wa)
                if ld.gstack[qa] == halt1                       # hasFunctor(*p, FUNCTOR_halt1)
                    kb, wb, _ = _deref_loc(ld, qa + 1)
                    if kb == DU_VALUE && isTaggedIntW(wb)
                        status = valInt(wb)

                        return PL_halt(gd, ld, Int(status & 0xff))
                    end
                end
            end
        end
    end

    return false
end

# PORT: pl-pro.c query_loop
# DIVERGES: the database and the local data are arguments; `goal` is the atom, its predicate `system:Goal/0` (`PL_pred`, which
# creates it: `lookupProcedure`). The error exit (`goto error`) leaves the loop with the foreign frame still open, as upstream: the
# next `resetProlog` that empties the stacks closes it. The result is an Int, `rc` of upstream: 1, 0, -1.
"""
    query_loop(gd, ld, goal, loop) -> Int

Run the zero-argument predicate `system:goal` on behalf of the toplevel and return 1 (success), 0 (failure) or -1 (exception).
After an exception, with `loop` and unless it is a halt or a thread exit, the goal is run again once the system is restored
to a sane state (`resetProlog`, `restore_after_exception`); a halt ball halts the system (`halt_from_exception`) (pl-pro.c).
"""
function query_loop(
    gd::PL_global_data{T}, ld::PL_local_data{T}, goal::T, loop::Bool
)::Int where {T}
    rc = 0
    clear_stacks = ld.query == 0                                # LD->query == NULL

    if loop
        enable_debug_on_interrupt(ld, true)
    end

    while true                                                  # do { … } while(loop)
        fid = 0
        qid = 0
        except = 0

        ok = resetProlog(ld, clear_stacks)
        if ok
            fid = PL_open_foreign_frame(ld)
            ok = fid != 0
        end
        if ok
            p = lookupProcedure(goal, 0, MODULE_system(gd))         # PL_pred(PL_new_functor(goal, 0), MODULE_system)
            qid = PL_open_query(
                gd, ld, MODULE_system(gd), PL_Q_NORMAL | PL_Q_EXCEPT_HALT, p,
                PL_new_term_refs(ld, 0)
            )
            if qid != 0
                rc = PL_next_solution(gd, ld, qid)
            else
                ok = false
            end
        end
        if !ok                                                  # error:
            except = ld.exception_term
            rc = -1                                             # Won't get any better
            break
        end

        if rc == 0 && (except = PL_exception(ld, qid)) != 0
            exclass = classify_exception(ld, except)

            if exclass == EXCEPT_ABORT
                Sclearerr(Suser_input(ld)::IOSTREAM, ld)
            elseif exclass == EXCEPT_HALT
                loop = false
                me = PL_thread_self()
                (me < 0 || me == 1) && halt_from_exception(gd, ld, except)   # no threads or main thread
            elseif exclass == EXCEPT_THREAD_EXIT
                loop = false
            end

            validUserStreams(ld) || (loop = false)

            restore_after_exception(gd, ld, except)
            rc = -1
        end

        qid != 0 && PL_close_query(ld, qid)
        fid != 0 && PL_discard_foreign_frame(ld, fid)
        except == 0 && break
        ld.thread_exit_requested != 0 && (loop = false)         # O_ENGINES
        loop || break                                           # } while(loop)
    end

    return rc
end

# PORT: pl-pro.c currentBreakLevel
# (swipl-devel cbf4e189, src/pl-pro.c:303-308)
# DIVERGES: the local data is the argument (upstream's `GET_LD`).
"The nesting level of the toplevel: 0 in the first, higher in a `break/0`, -1 when no toplevel runs (pl-pro.c)."
currentBreakLevel(ld::PL_local_data)::Int = ld.break_level

# PORT: pl-pro.c pl_break1
# (swipl-devel cbf4e189, src/pl-pro.c:227-276)
# DIVERGES: the database and the local data are arguments; `goal` is the atom as a term. `Sinput` and `Soutput` are
# `process_stream`'s (src/os/pl-file.jl). `debugstatus.suspendTrace` is saved and restored as upstream (since WAM2D);
# `save_tabling_status`/`restore_tabling_status` (pl-tabling.c, src/pl-tabling.jl) are called as upstream. The two `break(begin|end, Level)`
# messages are built from term references as `printMessage`'s other callers.
"""
    pl_break1(gd, ld, goal) -> Bool

Run a nested toplevel: reset the current streams to the user's and switch the debugger off, raise the break level,
tell `break(begin, Level)` where the level is above 0, run `system:goal` as `query_loop` with `loop`, tell
`break(end, Level)`, and restore the level, the debugger and the current streams (pl-pro.c).
"""
function pl_break1(gd::PL_global_data{T}, ld::PL_local_data{T}, goal::T)::Bool where {T}
    rc = true
    old_level = ld.break_level

    inSave = ld.IO_streams[SNO_CURRENT_INPUT + 1]           # Scurin
    outSave = ld.IO_streams[SNO_CURRENT_OUTPUT + 1]         # Scurout
    skipSave = ld.debugstatus_skiplevel
    suspSave = ld.debugstatus_suspendTrace                  # int suspSave = debugstatus.suspendTrace
    traceSave = Ref(false)
    debugSave = Ref(false)

    tracemode(ld, false, traceSave)
    debugmode(ld, false, debugSave, UInt32(0))
    tblstat = tbl_status{T}()
    save_tabling_status(ld, tblstat)

    ld.IO_streams[SNO_CURRENT_INPUT + 1] = process_stream(ld, SNO_USER_INPUT)       # Scurin  = Sinput
    ld.IO_streams[SNO_CURRENT_OUTPUT + 1] = process_stream(ld, SNO_USER_OUTPUT)     # Scurout = Soutput

    ld.break_level += 1
    if ld.break_level > 0
        rc = printMessage(                                  # PL_FUNCTOR, FUNCTOR_break2, PL_ATOM, ATOM_begin, PL_INT, break_level
            ld, :informational,
            _message_term(
                ld, :break, _err_atom(ld, mk_sym(T, :begin)), _err_int(ld, ld.break_level)
            )
        )
    end

    rc = rc && query_loop(gd, ld, goal, true) == 1

    if ld.break_level > 0
        rc =
            rc && printMessage(                             # PL_FUNCTOR, FUNCTOR_break2, PL_ATOM, ATOM_end, PL_INT, break_level
                ld, :informational,
                _message_term(
                    ld, :break, _err_atom(ld, mk_sym(T, :end)), _err_int(ld, ld.break_level)
                )
            )
    end
    ld.break_level = old_level

    restore_tabling_status(ld, tblstat)
    ld.debugstatus_suspendTrace = suspSave                  # debugstatus.suspendTrace = suspSave
    ld.debugstatus_skiplevel = skipSave
    tracemode(ld, traceSave[], nothing)
    debugmode(ld, debugSave[], nothing, UInt32(0))

    ld.IO_streams[SNO_CURRENT_OUTPUT + 1] = outSave         # Scurout = outSave
    ld.IO_streams[SNO_CURRENT_INPUT + 1] = inSave           # Scurin  = inSave

    return rc
end

# PORT: pl-pro.c pl_break
# (swipl-devel cbf4e189, src/pl-pro.c:285-300)
# DIVERGES: the database and the local data are arguments.
"""
    pl_break(gd, ld) -> Bool

`break/0`: run a nested toplevel (`'\$query_loop'`) with the pending exception and wakeup list set aside (pl-pro.c).
"""
function pl_break(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    wstate = saveWakeup(ld, true)
    if wstate !== nothing
        rc = pl_break1(gd, ld, mk_sym(T, Symbol("\$query_loop")))
        restoreWakeup(ld, wstate)

        return rc
    end

    return false
end

# ORIGINAL (R2 TOP1b): the registration form of `pl_break` (upstream: `FRG("break", 0, pl_break, 0)`, pl-ext.c:108).
"`break/0`, as the foreign-predicate table calls it: `pl_break` (pl-ext.c's `FRG`)."
function pl_break_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pl_break(_query_gd(ld), ld) ? FTRUE : FFALSE
end

# PORT: pl-pro.c prologToplevel
# (swipl-devel cbf4e189, src/pl-pro.c:662-679)
# DIVERGES: the database and the local data are arguments; `goal` is the atom as a term, compared with `$query_loop` and
# `$toplevel` by its atom word (upstream compares `atom_t`).
"""
    prologToplevel(gd, ld, goal) -> Bool

Run `system:goal` as the toplevel: `'\$query_loop'` and `'\$toplevel'` count as a toplevel (the break level is raised and the
goal restarted after an exception, `loop`), any other goal (`'\$initialise'`, `'\$compile'`) runs once. True when the goal
succeeded; the break level is restored (pl-pro.c).
"""
function prologToplevel(
    gd::PL_global_data{T}, ld::PL_local_data{T}, goal::T
)::Bool where {T}
    old_level = ld.break_level

    g = _atom_word!(ld, goal)
    if g == _atom_word!(ld, mk_sym(T, Symbol("\$query_loop"))) ||
        g == _atom_word!(ld, mk_sym(T, Symbol("\$toplevel")))
        ld.break_level += 1
        loop = true
    else
        loop = false
    end
    rc = query_loop(gd, ld, goal, loop)
    ld.break_level = old_level

    return rc == 1
end

# PORT: pl-fli.c PL_toplevel
# (swipl-devel cbf4e189, src/pl-fli.c:5019-5027)
# DIVERGES: the database and the local data are arguments; the atom `$toplevel` is a term (`PL_new_atom` and
# `PL_unregister_atom` have no counterpart: the symbol is not counted).
"Run the interactive toplevel, `prologToplevel` of `'\$toplevel'`; true when it succeeded (pl-fli.c)."
PL_toplevel(gd::PL_global_data{T}, ld::PL_local_data{T}) where {T} =
    prologToplevel(gd, ld, mk_sym(T, Symbol("\$toplevel")))::Bool

# PORT: pl-pro.c chk_data
# DIVERGES: only the `HAVE_CHECK_DATA` block of pl-pro.c (`#if O_DEBUG || defined(O_MAINTENANCE)`, pl-pro.c:716) declares it; a
# release build, the pin, leaves it and its five functions out. They are kept as the no-ops of that build: `printk`, `unmark_data`,
# `check_data`, `checkDataEx` and `checkData` write nothing, count nothing and answer 0, as the kernel's stacks are vectors whose
# words `p` the VM keeps valid. `p` is a term reference where upstream has a `Word`.
"The state of one data check (pl-pro.c `chk_data`): references to itself, errors found, the `CHK_DATA_*` flags."
mutable struct chk_data
    recursive::Int
    errors::Int
    flags::Int
end
chk_data() = chk_data(0, 0, 0)

# PORT: pl-pro.c printk
"Report a data inconsistency: nothing in a release build (pl-pro.c; see `chk_data`)."
function printk(
    ld::PL_local_data{T}, context::chk_data, fm::AbstractString
)::Nothing where {T}
    return nothing
end

# PORT: pl-pro.c unmark_data
"Remove the marks `check_data` set: nothing in a release build (pl-pro.c; see `chk_data`)."
function unmark_data(ld::PL_local_data{T}, p::term_t)::Nothing where {T}
    return nothing
end

# PORT: pl-pro.c check_data
"Check the data below `p`, answer its key: 0 in a release build (pl-pro.c; see `chk_data`)."
function check_data(ld::PL_local_data{T}, p::term_t, context::chk_data)::word where {T}
    return word(0)
end

# PORT: pl-pro.c checkDataEx
"`check_data` with the `CHK_DATA_*` `flags`, then `unmark_data`: 0 in a release build (pl-pro.c; see `chk_data`)."
function checkDataEx(ld::PL_local_data{T}, p::term_t, flags::Int)::word where {T}
    context = chk_data()
    context.flags = flags
    key = check_data(ld, p, context)
    unmark_data(ld, p)
    return key
end

# PORT: pl-pro.c checkData
"`checkDataEx` with no flags (pl-pro.c; see `chk_data`)."
function checkData(ld::PL_local_data{T}, p::term_t)::word where {T}
    return checkDataEx(ld, p, 0)
end

# PORT: pl-pro.c PL_check_data
# DIVERGES: the local data is an argument. Without `HAVE_CHECK_DATA` upstream answers false, as here.
"`PL_check_data(data)`: check the data below the term reference; false in a release build, which has no checker (pl-pro.c)."
function PL_check_data(ld::PL_local_data{T}, data::term_t)::Bool where {T}
    return false
end

# PORT: pl-pro.c BeginPredDefs as PL_predicates_from_pro
# DIVERGES: upstream's eight entries (pl-pro.c:1056-1063) and `break/0`, which is registered here, where
# upstream's pl-ext.c has it (`FRG("break", 0, pl_break, 0)`, pl-ext.c:108), next to the function it calls.
"pl-pro.c's registration table (`BeginPredDefs(pro)`): the registered entries."
const PL_predicates_from_pro = (
    PL_extension("abort", 0, pl_abort0_va, PL_FA_VARARGS),
    PL_extension(
        "sig_atomic", 1, pl_sig_atomic1_va,
        PL_FA_VARARGS | PL_FA_TRANSPARENT | PL_FA_SIG_ATOMIC
    ),
    PL_extension("\$notrace", 2, pl_notrace2_va, PL_FA_VARARGS | PL_FA_NOTRACE),
    PL_extension("\$restore_trace", 2, pl_restore_trace2_va, PL_FA_VARARGS | PL_FA_NOTRACE),
    PL_extension(
        "\$notrace", 1, pl_notrace1_va,
        PL_FA_VARARGS | PL_FA_TRANSPARENT | PL_FA_NOTRACE
    ),
    PL_extension("\$trap_gdb", 0, pl_trap_gdb0_va, PL_FA_VARARGS),
    PL_extension(
        "\$call_no_catch", 1, pl_call_no_catch1_va, PL_FA_VARARGS | PL_FA_TRANSPARENT
    ),
    PL_extension("\$can_yield", 0, pl_can_yield0_va, PL_FA_VARARGS),
    PL_extension("break", 0, pl_break_va, PL_FA_VARARGS)
)

# Placed in pl-pro.jl, not pl-funct.jl: pl-funct.jl loads before `PL_local_data`/`control_t` exist (a signature naming them fails to load there).
# PORT: pl-funct.c pl_current_functor as pl_current_functor_va
# (`foreign_t pl_current_functor(term_t name, term_t arity, control_t h)`, a non-deterministic predicate, `current_functor/2` of pl-ext.c's table)
# DIVERGES: the registration form (`PL__t0`, `PL__ctx`); `isCurrentFunctor` takes the functors of `ld.functors`; the atom of `name` is its word
# (`_atom_word!`), a functor's name is turned into the term by the atom's recorded symbol (`atomSymbol`; a functor whose name has none is skipped). The foreign frame is closed before `PL_retry` returns
# (`ForeignRedoInt(index+1)` after `PL_close_foreign_frame`, as the other ports do). A block of the array that is `nothing` is skipped; upstream's
# are all allocated up to `highest`. `PL_LOCK(L_FUNCTOR)` is `functors.lock`, held for each entry and not over
# the unification (see the loop).
"`current_functor(?Name, ?Arity)` (pl-funct.c `pl_current_functor`): true when the functor exists; enumerates the functors by index, with `Name` bound the functors of that name."
function pl_current_functor_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    name, arity = PL__t0, PL__t0 + 1
    nm = UInt64(0)
    index = 0
    ctl = PL_foreign_control(PL__ctx)

    if ctl == FRG_FIRST_CALL
        nmt = PL_get_atom(ld, name)
        nmt === nothing || (nm = _atom_word!(ld, nmt))            # PL_get_atom(name, &nm) stays set when the arity is no integer
        ar = PL_get_integer(ld, arity)
        if nmt !== nothing && ar !== nothing
            return isCurrentFunctor(ld.functors, nm, ar) != 0 ? FTRUE : FFALSE
        end

        if !(PL_is_integer(ld, arity) || PL_is_variable(ld, arity))
            return if PL_error(
                ld, "current_functor", 2, "", ERR_TYPE, mk_sym(T, :integer), arity
            )
                FTRUE
            else
                FFALSE
            end
        end

        if !(PL_is_atom(ld, name) || PL_is_variable(ld, name))
            return if PL_error(
                ld, "current_functor", 2, "", ERR_TYPE, mk_sym(T, :atom), name
            )
                FTRUE
            else
                FFALSE
            end
        end
        index = 1
    elseif ctl == FRG_REDO
        nmt = PL_get_atom(ld, name)
        nmt === nothing || (nm = _atom_word!(ld, nmt))
        index = PL_foreign_context(PL__ctx)
    else
        return FTRUE                                              # FRG_CUTTED
    end

    functors = ld.functors
    fid = PL_open_foreign_frame(ld)
    last = false
    i = MSB(index)
    while !last
        upto = 2 << i
        high = functors.highest
        b = functors.array[i + 1]
        if upto >= high
            upto = high
            last = true
        end

        if b === nothing
            index = max(index, upto)
        else
            while index < upto
                fd = b[index - (1 << i) + 1]
                # the name's term is the atom's recorded symbol, as `current_blob` reads it: `_atom_value` would THROW for an atom word with
                # no symbol (an atom no Prolog term can hold), so such a functor is skipped, not raised.
                # The built-in atoms have theirs (`registerBuiltinAtomSymbols!`), so the built-in functors are all enumerated.
                # DIVERGES: upstream holds L_FUNCTOR during the whole walk. Here a unification may look an atom up, which waits for the
                # atom table's lock, and the collector takes these two the other way round: the functor is read under the lock, unified after.
                sym = nothing
                far = 0
                lock(functors.lock)                     # SYNC: 10.1.21: the functor may be collected
                try
                    if (
                        fd !== nothing && FUNCTOR_IS_VALID(fd.flags) &&
                        (nm == 0 || nm == fd.name)
                    )
                        sym = atomSymbol(ld.atom_symbols, indexAtom(fd.name))
                        far = fd.arity
                    end
                finally
                    unlock(functors.lock)
                end
                if sym !== nothing
                    if PL_unify_atom(ld, name, sym) && PL_unify_integer(ld, arity, far)
                        PL_close_foreign_frame(ld, fid)
                        return PL_retry(index + 1)                # ForeignRedoInt(index+1)
                    else
                        PL_rewind_foreign_frame(ld, fid)
                    end
                end
                index += 1
            end
        end
        i += 1
    end

    PL_close_foreign_frame(ld, fid)
    return FFALSE
end

# PORT: pl-funct.c pl_current_functor
# (FRG("current_functor", 2, pl_current_functor, NDET), pl-ext.c:119)
# DIVERGES: the FRG calling form of the kernel (`ld`, the term references, the control) over `pl_current_functor_va`, which holds the
# port; `arity` is `name + 1` there, as the FRG dispatch passes consecutive references (both 0 on the cut call).
"`current_functor/2` as the `foreigns` table calls it: see `pl_current_functor_va` (pl-funct.c)."
function pl_current_functor(
    ld::PL_local_data{T}, name::term_t, arity::term_t, ctx::control_t{T}
)::foreign_t where {T}
    return pl_current_functor_va(ld, name, 2, ctx)
end
