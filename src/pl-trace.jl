# UPSTREAM: swipl-devel src/pl-trace.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-trace.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-incl.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-thread.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/SWI-Prolog.h @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# What the kernel takes from SWI-Prolog's tracer support (pl-trace.c): the two built-ins that report
# POSITIONS on the local stack — `prolog_current_frame/1` (registered by pl-ext.c's FRG table, so
# called with the `a1` convention, `I_FCALLDET1`) and `prolog_current_choice/1` (a `PRED_DEF`,
# `I_FCALLDETVA`). Their differences are V3's oracle for frame and choice-point placement: a
# position is a word offset from `lBase`, so the kernel's equals swipl's (src/pl-incl.jl § the local
# stack). The debugger itself is deferred (DBG1). Since R2 F1c: `debugmode` and `tracemode`, the two functions the flag `debug` calls
# (pl-prologflag.c set_flag_value), over the debugger-status fields of the local data (`ld.debugstatus_*`, src/pl-global.jl).
# Since R2 TOP1: `resetTracer` and `enable_debug_on_interrupt`, which `resetProlog` and `query_loop` (src/pl-pro.jl) call.
# Since WAM2D: `suspendTrace`, which `PL_open_query`/`restore_after_query` (src/pl-wam.jl) and `getSingleChar` (src/os/pl-file.jl) call.
# Since DBG1's first piece: `prolog_frame_attribute/3` and its helpers (`PL_get_frame`, `isDebugFrame`, `alternativeFrame`, …), over the
# kernel's frame, choice-point and query pools.
# Since CLAPROC2: `set_max_len` (the column-width helper of `helpTrace`).
# Since THR-A7: `prolog_choice_attribute/3` (`PL_put_choice`, `PL_get_choice`, `valid_choice`, `in_clause_jump`, `choice_type_atom`), `have_space_for_debugging`
# and `trace_if_space`.
# Since THR-A9: the port masks, `pl_trace`/`pl_notrace`/`pl_tracing`, `prolog_skip_level/2`, `portPrompt`, `clear_skip`, `put_frame_port`,
# `put_frame_message`, `helpTrace`, `helpInterrupt`, and the safe stack walk (`PL_get_context`, `PL_step_context`, `frameAtLevel`).
# Since LB7 (af9e2e7e): `PL_describe_context`, `writeFrameGoal`, `writeContextFrame`, `save_context`/`restore_context`, `writeContextFrameSafe`,
# `_PL_backtrace`, `PL_backtrace`, `PL_backtrace_string` (the printing of a backtrace).

# PORT: pl-trace.c PL_unify_frame
"Unify `t` with frame `fr`'s position, or `none` for no frame (pl-trace.c)."
function PL_unify_frame(ld::PL_local_data{T}, t::term_t, fr::Int)::Bool where {T}
    if fr != 0
        b = ld.frames[fr].base
        @assert 0 <= b < ld.lTop                        # fr >= lBase && fr < lTop
        return PL_unify_integer(ld, t, b)               # (Word)fr - (Word)lBase
    end
    return PL_unify_atom(ld, t, mk_sym(T, :none))
end

# PORT: pl-trace.c PL_put_frame
"Make `t` hold frame `fr`'s position, or `none` for no frame (pl-trace.c): the `frame_finished` event's argument."
function PL_put_frame(ld::PL_local_data{T}, t::term_t, fr::Int)::Bool where {T}
    if fr != 0
        b = ld.frames[fr].base
        @assert 0 <= b < ld.lTop                        # fr >= lBase && fr < lTop
        return PL_put_intptr(ld, t, b)                  # (Word)fr - (Word)lBase
    end
    return PL_put_atom(ld, t, mk_sym(T, :none))
end

# PORT: pl-trace.c PL_unify_choice
"Unify `t` with choice point `ch`'s position, or `none` for none (pl-trace.c)."
function PL_unify_choice(ld::PL_local_data{T}, t::term_t, ch::Int)::Bool where {T}
    if ch != 0
        b = ld.choices[ch].base
        @assert 0 <= b < ld.lTop                        # ch >= lBase && ch < lTop
        return PL_unify_integer(ld, t, b)               # (Word)ch - (Word)lBase
    end
    return PL_unify_atom(ld, t, mk_sym(T, :none))
end

# PORT: pl-trace.c put_frame_goal
# DIVERGES: on the cells. Upstream's `a > argp` branch (a LOCAL variable, or one newer than the goal, bound to the goal's
# argument) is `_cell_link_lower!`'s (S13LV3); its other branch, `Trail(&argp[i], makeRefG(a))`, binds a cell of the new
# compound — above `mark_bar`, which `Trail` does not record — so it is the store `_cell_link!` makes (`linkValI`: an
# unbound or attributed cell its reference, any other term its word). No `ensureTrailSpace` (the
# trail is a vector). For the same reason no `gen_assign` (V10.1.21): the goal's cells are new, no collection runs between making and filling them.
# Its tracer callers are pl-trace.c:1282, :1334, :2583; SSU's error is the first and `writeFrameGoal` (:1165, since LB7) the second.
"""
    put_frame_goal(ld, goal, fr) -> Bool

Unify the fresh term reference `goal` with the goal of frame `fr` (pl-trace.c): its predicate's
name applied to the frame's arguments as they are now, qualified `Module:Goal` when the predicate's
module is not `user` and is not a system module.
"""
function put_frame_goal(ld::PL_local_data{T}, goal::term_t, fr::Int)::Bool where {T}
    gd = _query_gd(ld)
    f = ld.frames[fr]
    def = f.predicate::Definition{T}
    argc = def.arity

    PL_unify_functor(ld, goal, def.name, argc) || return false
    if argc > 0
        argv = argFrameP(f.base, 0)                     # Word argv = argFrameP(frame, 0)
        _, gw, _ = _deref_loc(ld, -(goal + 1))          # argp = valTermRef(goal); deRef(argp)
        argp = valPtr(gw)                               # argp = argTermP(*argp, 0), less one
        for i in 1:argc
            _cell_link_lower!(ld, argp + i, argv + i)   # deRef2(argv+i, a); a > argp: a to argp[i], else argp[i] = linked a
        end
    end

    m = gd.modules[def.module_]
    if m.index != MODULE_user(gd).index && ((m.flags & M_SYSTEM) == 0 || SYSTEM_MODE(ld))   # pl-trace.c:1009
        a = PL_new_term_ref(ld)
        a == 0 && return false
        PL_put_atom(ld, a, m.atom)                      # PL_put_atom(a, def->module->name)
        colon2 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :(:))), 2)
        return PL_cons_functor(ld, goal, colon2, a, goal)   # FUNCTOR_colon2
    end

    return true
end

# PORT: pl-trace.c pl_prolog_current_frame
# DIVERGES: "that's me" compares the frame's predicate with this built-in by name, arity and
# `P_FOREIGN` — upstream compares `impl.foreign.function` with the C function's address, which a
# table index (decision 5) is not; only a registered built-in is foreign. (The index would serve if
# qualified by its table, FRG or PRED_DEF, both numbered from 1; with the built-ins all in `system`
# and no `PL_register_foreign`, the name test is equivalent.)
"`prolog_current_frame/1` (pl-trace.c): the running frame's position — the caller's, not this call's."
function pl_prolog_current_frame(ld::PL_local_data{T}, frame::term_t)::foreign_t where {T}
    fr = ld.environment_frame
    def = ld.frames[fr].predicate::Definition{T}
    if (def.flags & P_FOREIGN) != 0 && def.arity == 1 &&
        def.functor_name == sym_key(mk_sym(T, :prolog_current_frame))
        fr = parentFrame(ld, fr)                        # thats me!
    end
    return PL_unify_frame(ld, frame, fr) ? FTRUE : FFALSE
end

# PORT: pl-trace.c prolog_current_choice as pl_prolog_current_choice1_va
# (PRED_IMPL("prolog_current_choice", 1, prolog_current_choice, 0))
"`prolog_current_choice/1` (pl-trace.c): the newest choice point's position (not the debugger's)."
function pl_prolog_current_choice1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    ch = ld.BFR                                         # LD->choicepoints
    while ch != 0 && ld.choices[ch].type == CHP_DEBUG
        ch = ld.choices[ch].parent
    end
    if ch != 0
        return PL_unify_choice(ld, A1, ch) ? FTRUE : FFALSE
    end
    return FFALSE
end

# PORT: pl-trace.c PL_get_frame
# (pl-trace.c:115 at the pin 18168e62; `static int PL_get_frame` in the pin, unchanged in substance at af9e2e7e)
# DIVERGES: returns `(ok, fr)` where upstream writes `*fr` and returns a bool: `fr` is the pool INDEX of the frame (`existingFrame`,
# src/pl-wam.jl, which takes the position `PL_unify_frame` hands out), 0 for upstream's NULL (the atom `none`). `PL_get_intptr` is
# `PL_get_long` (a `long` is 64 bits).
"The frame term reference `t` holds — a position or `none` — as `(true, index)` (0 for `none`), else `(false, 0)` (pl-trace.c)."
function PL_get_frame(ld::PL_local_data{T}, t::term_t)::Tuple{Bool, Int} where {T}
    i = PL_get_long(ld, t)                              # PL_get_intptr(r, &i)
    if i !== nothing
        f = existingFrame(ld, i)                        # existingFrame((LocalFrame)((Word)lBase + i))
        f != 0 && return (true, f)
    else
        a = PL_get_atom(ld, t)
        if a !== nothing && isTextAtom(a) && sym_key(a) == sym_key(mk_sym(T, :none))     # a == ATOM_none
            return (true, 0)                            # *fr = NULL
        end
    end
    return (false, 0)
end

# PORT: pl-trace.c is_meta_call
# (pl-trace.c:200 at the pin 18168e62: "True when `FR` is created through a meta-call"; unchanged at af9e2e7e)
# DIVERGES: the frames are indices; `parent->clause->value.clause` is the parent's `ClauseRef`'s clause, and a parent without one (a
# foreign frame: upstream reads its `clause` word, which is the redo context) is no meta-call (false), not a read through a NULL.
"Whether frame `fr` was created through a meta-call: its parent's clause called it by `I_CALL1`, `I_CALLATM`, … (pl-trace.c)."
function is_meta_call(ld::PL_local_data{T}, fr::Int)::Bool where {T}
    f = ld.frames[fr]
    parent = f.parent
    if parent != 0
        pf = ld.frames[parent]
        if levelFrame(f) == levelFrame(pf) + 1 &&
            ((f.predicate::Definition{T}).flags & P_FOREIGN) == 0
            pcr = pf.clause
            pcr === nothing && return false
            cl = pcr.clause
            cl === nothing && return false
            pc = prevPC(_query_gd(ld), cl, f.programPointer)           # prevPC(cl, fr->programPointer)
            if pc !== nothing
                op = fetchop(_query_gd(ld), pc)                         # fetchop(pc)
                if op == I_CALL1 || op == I_CALLATM || op == I_DEPARTATMV ||
                    op == I_CALLATMV || op == I_CALLM || op == I_CALLN
                    return true
                end
            end
        end
    end
    return false
end

# PORT: pl-trace.c isDebugFrame
# (pl-trace.c:242 at the pin 18168e62; af9e2e7e changes only the callers' neighbourhood)
# DIVERGES: the frame is an index; the `DEBUG(MSG_TRACE_FRAME, ...)` diagnostics are left out (void without
# O_DEBUG); `ison(parent, FR_HIDE_CHILDS)` is the parent FRAME's flag, as upstream. `queryOfFrame(FR)` of a top frame is the
# query's record. `port` is not read (as upstream).
"Whether the call of frame `FR` must be visible in the tracer: user code, user hooks of system code, real meta-calls (pl-trace.c)."
function isDebugFrame(ld::PL_local_data{T}, FR::Int, port::Int)::Bool where {T}
    f = ld.frames[FR]
    def = f.predicate::Definition{T}
    (def.flags & TRACE_ME) == 0 && return false         # hidden predicate
    (def.flags & HIDE_CHILDS) == 0 && return true       # user pred

    parent = f.parent
    if parent != 0
        pdef = ld.frames[parent].predicate::Definition{T}
        mask = P_NOPROFILE | HIDE_CHILDS
        if (def.flags & mask) == mask && (pdef.flags & mask) == mask
            return false                                # noprof system-system
        end

        while parent != 0 &&
              (((ld.frames[parent].predicate::Definition{T}).flags & P_NOPROFILE) != 0)
            parent = ld.frames[parent].parent           # parent=parent->parent
        end
    end

    if parent != 0
        pf = ld.frames[parent]
        if levelFrame(f) == levelFrame(pf) + 1
            # not last-call optimized
            if (((pf.predicate::Definition{T}).flags & HIDE_CHILDS) == 0)
                return true                             # user calls system
            end
            return false                               # system calls system
        else
            if (pf.flags & FR_HIDE_CHILDS) == 0 && is_meta_call(ld, FR)
                return true
            end
            return false
        end
    else
        qf = ld.queries[queryOfFrame(ld, FR)]
        return (qf.flags & PL_Q_NODEBUG) == 0
    end
end

# PORT: pl-trace.c findQuery
# (pl-trace.c:1779 at the pin 18168e62; unchanged at af9e2e7e)
# DIVERGES: the frame and the query are indices (0 = NULL).
"The query (an index) whose top frame is the oldest ancestor of `fr`, 0 for no frame (pl-trace.c)."
function findQuery(ld::PL_local_data{T}, fr::Int)::Int where {T}
    while fr != 0 && ld.frames[fr].parent != 0
        fr = ld.frames[fr].parent
    end
    fr != 0 && return queryOfFrame(ld, fr)
    return 0
end

# PORT: pl-trace.c hasAlternativesFrame
# (pl-trace.c:1790 at the pin 18168e62; unchanged at af9e2e7e)
# DIVERGES: frames, choice points and queries are indices; `(void *)ch < (void *)frame` compares their positions (`base`);
# `LD->choicepoints` is `ld.BFR`.
"Whether frame `frame` has a clause or jump choice point left, looking through the queries' saved states (pl-trace.c)."
function hasAlternativesFrame(ld::PL_local_data{T}, frame::Int)::Bool where {T}
    fr = ld.environment_frame
    ch = ld.BFR                                         # LD->choicepoints
    fbase = ld.frames[frame].base

    while true
        while ch != 0
            c = ld.choices[ch]
            c.base < fbase && return false              # (void *)ch < (void *)frame
            if c.frame == frame
                if c.type == CHP_CLAUSE || c.type == CHP_JUMP
                    return true
                end                                     # CHP_TOP, CHP_CATCH, CHP_DEBUG: continue
            end
            ch = c.parent
        end
        qi = findQuery(ld, fr)
        if qi != 0
            fr = ld.queries[qi].saved_environment
            ch = ld.queries[qi].saved_bfr
        else
            return false
        end
    end
end

# PORT: pl-trace.c alternativeFrame
# (pl-trace.c:1836 at the pin 18168e62; unchanged at af9e2e7e)
# DIVERGES: as `hasAlternativesFrame`; 0 is upstream's NULL. The `DEBUG(3, ...)` traces (`loffset`, `chp_chars`) are not ported.
"The frame of the first clause or jump choice point after those of `frame` (an index), 0 for none (pl-trace.c)."
function alternativeFrame(ld::PL_local_data{T}, frame::Int)::Int where {T}
    fr = ld.environment_frame
    ch = ld.BFR                                         # LD->choicepoints
    fbase = ld.frames[frame].base

    while true
        while ch != 0
            c = ld.choices[ch]
            c.base < fbase && return 0                  # (void *)ch < (void *)frame
            if c.frame == frame
                ch = c.parent                           # for(ch = ch->parent; ch; ch = ch->parent )
                while ch != 0
                    c2 = ld.choices[ch]
                    if c2.frame != frame && (c2.type == CHP_CLAUSE || c2.type == CHP_JUMP)
                        return c2.frame
                    end                                 # a choice of `frame` itself: skipped; the others: default: break
                    ch = c2.parent
                end
                return 0
            end
            ch = c.parent
        end
        qi = findQuery(ld, fr)
        if qi != 0
            fr = ld.queries[qi].saved_environment
            ch = ld.queries[qi].saved_bfr
        else
            return 0
        end
    end
end

# PORT: pl-trace.c clear_frame_vars
# (pl-trace.c:2433 at the pin 18168e62; unchanged at af9e2e7e)
# DIVERGES: frames, choice points and queries are indices, `(fr >= target)` a comparison of positions. `PC` is a `Code` (a code
# vector and an index) or `nothing` for NULL, and a JUMP choice's `value.pc` is `value_pc`, an index into its frame's clause code;
# `clearUninitialisedVarsFrame` is not called for a NULL or position-0 `PC` (upstream's own no-op). The function returns upstream's
# NULL (`QueryFrame`) as `nothing`. Upstream spins forever where it prints "FAILED to find frame (...) to clear!?" under
# `DEBUG(0, ...)` (the target is not on the chain walked), and where a top frame of the outermost query is still at or above the
# target; here that is an `error`. The `DEBUG` diagnostics and assertion are not ported.
"Clear (make variables) the uninitialised variables of frame `target` for the code position its newest callee returns to (pl-trace.c)."
function clear_frame_vars(ld::PL_local_data{T}, target::Int)::Nothing where {T}
    fr = ld.environment_frame
    ch = ld.BFR                                         # LD->choicepoints
    PC = nothing                                        # Code PC = NULL
    tbase = ld.frames[target].base

    while true
        while fr != 0 && ld.frames[fr].base >= tbase    # fr && fr >= target
            f = ld.frames[fr]
            if fr == target
                if PC !== nothing && PC.pc != 0
                    clearUninitialisedVarsFrame(ld, fr, PC.codes, PC.pc)
                end
                return nothing
            end

            PC = f.programPointer
            if f.parent != 0
                fr = f.parent
            else
                qf = ld.queries[queryOfFrame(ld, fr)]
                if qf.parent != 0
                    fr = qf.saved_environment
                    PC = nothing
                    ch = qf.saved_bfr
                else
                    error(
                        "clear_frame_vars: frame to clear not found on the environment chain"
                    )    # (upstream spins)
                end
            end
        end

        if ch != 0
            ch = ld.choices[ch].parent
            if ch != 0
                c = ld.choices[ch]
                fr = c.frame
                PC = nothing
                if c.type == CHP_JUMP
                    cr = fr != 0 ? ld.frames[fr].clause : nothing
                    cl = cr === nothing ? nothing : cr.clause
                    if cl !== nothing
                        PC = Code(cl, c.value_pc)       # PC = ch->value.pc
                    end
                end
                continue
            end
        end
        error("clear_frame_vars: FAILED to find frame to clear")    # (DEBUG(0, ...); upstream then loops)
    end
end

# PORT: pl-trace.c prolog_frame_attribute
# (pl-trace.c:2490 at the pin 18168e62: `static bool prolog_frame_attribute(term_t frame, term_t what, term_t value)`; the function
# and every helper it calls are unchanged at af9e2e7e)
# DIVERGES: frames are indices of the frame pool (`PL_get_frame`); the module is an index into `gd`'s table (`PL_strip_module`).
# `fref` (upstream saves and restores `fr` as a term reference over possible stack shifts) is not needed: a pool index is stable.
# `PL_get_arg_ex(1, what, arg)` is `_PL_get_arg`: the compound check is made already (`what` has arity 1 there). In
# `argument(N)` the room for the binding is asked as upstream asks it; a frame is an index, so it is not read again after a collection.
# `O_DEBUGLOCAL`'s assert and `checkData` are under a build option that is off.
# `unknown_key:` (a `goto`) is `_frame_attribute_unknown`. A frame whose `ClauseRef` holds no clause (upstream would read a NULL)
# counts as having none: `argument(N)` is then bounded by the predicate's arity, and `clause` fails. `pc`: upstream's
# `fr->programPointer - clause->codes` is the 0-BASED offset in code words; the kernel's `Code.pc` is a 1-based index into the
# parent clause's code vector, so it is `pc - 1` (an offset in the kernel's code words). `depth_limit_exceeded`: `O_LIMIT_DEPTH`'s
# branch, over the query's `saved_depth_limit` (`DEPTH_NO_LIMIT` never exceeded). `parent_goal` falls out of its loop with
# `fr` NULL to the final `PL_unify(value, result)` with `result` unbound, as upstream's structure does. `set(fr, FR_NOTIFY)`
# watches the frame: `frameFinished` and `frameFailed` (src/pl-wam.jl) raise the `frame_finished` event for it, and the VM's
# FR_WATCHED branches (I_DEPART, I_EXITQUERY, I_LCALL, I_TCALL, exit_watched, c_cut, ...) call them, as upstream.
# `DEBUG(CHK_SECURE, scan_global(0))` of the PRED_IMPL wrapper is dropped.
"""
    prolog_frame_attribute(ld, frame, what, value) -> Bool

`prolog_frame_attribute(+Frame, +Key, -Value)` (pl-trace.c): the value of attribute `Key` (`level`, `parent`, `predicate_indicator`,
`clause`, `pc`, `goal`, `hidden`, `context_module`, `depth_limit_exceeded`, `parent_goal`, `argument(N)`, `alternative`,
`has_alternatives`, `skipped`, `top`) of the frame `frame` names.
"""
function prolog_frame_attribute(
    ld::PL_local_data{T}, frame::term_t, what::term_t, value::term_t
)::Bool where {T}
    gd = _query_gd(ld)
    result = PL_new_term_ref(ld)

    ok, fr = PL_get_frame(ld, frame)
    ok || return PL_error(ld, ERR_TYPE, mk_sym(T, :frame_reference), frame)
    fr == 0 && return false                             # frame == 'none'
    nm = PL_get_name_arity(ld, what)
    nm === nothing && return PL_error(ld, ERR_TYPE, mk_sym(T, :callable), what)
    key, arity = nm
    kk = sym_key(key)
    ok, m = PL_strip_module(gd, ld, value, 0, value)    # PL_strip_module(value, &m, value)
    ok || return false

    ld.frames[fr].flags |= FR_NOTIFY                    # set(fr, FR_NOTIFY)

    if kk == sym_key(mk_sym(T, :argument)) && arity == 1
        arg = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, what, arg)                   # PL_get_arg_ex(1, what, arg)
        argn = PL_get_size_ex(ld, arg)
        argn === nothing && return false
        argn < 1 && return PL_error(ld, ERR_DOMAIN, mk_sym(T, :natural), arg)

        f = ld.frames[fr]
        def = f.predicate::Definition{T}
        cr = f.clause
        cl = cr === nothing ? nothing : cr.clause
        if (def.flags & P_FOREIGN) != 0 || cl === nothing
            argn > def.arity && return false
        else
            argn > cl.prolog_vars && return false
        end

        ensureGlobalSpace(ld, 0, ALLOW_GC, :prolog_frame_attribute) || return false   # if ( !hasGlobalSpace(0) ) ..   # G1-GC safe point: prolog_frame_attribute
        return PL_unify(ld, value, argFrameP(f.base, argn - 1)) # PL_unify(value, consTermRef(argFrameP(fr, argn-1)))
    end

    if !(arity == 0 || (arity == 1 && kk == sym_key(mk_sym(T, :parent_goal))))
        return _frame_attribute_unknown(ld, what)       # unknown_key:
    end

    f = ld.frames[fr]
    def = f.predicate::Definition{T}
    if kk == sym_key(mk_sym(T, :level))
        PL_put_integer(ld, result, Int(levelFrame(f)))
    elseif kk == sym_key(mk_sym(T, :has_alternatives))
        PL_put_atom(
            ld,
            result,
            mk_sym(T, hasAlternativesFrame(ld, fr) ? Symbol("true") : Symbol("false"))
        )
    elseif kk == sym_key(mk_sym(T, :skipped))
        PL_put_atom(
            ld,
            result,
            mk_sym(T, (f.flags & FR_SKIPPED) != 0 ? Symbol("true") : Symbol("false"))
        )
    elseif kk == sym_key(mk_sym(T, :alternative))
        alt = alternativeFrame(ld, fr)
        alt != 0 || return false
        PL_put_frame(ld, result, alt)
    elseif kk == sym_key(mk_sym(T, :parent))
        parent = parentFrame(ld, fr)
        parent != 0 || return false
        clear_frame_vars(ld, parent)
        PL_put_frame(ld, result, parent)
    elseif kk == sym_key(mk_sym(T, :top))
        PL_put_atom(ld, result, mk_sym(T, f.parent != 0 ? Symbol("false") : Symbol("true")))
    elseif kk == sym_key(mk_sym(T, :context_module))
        PL_put_atom(ld, result, gd.modules[contextModule(gd, ld, fr)].atom)
    elseif kk == sym_key(mk_sym(T, :clause))
        cr = f.clause
        cl = cr === nothing ? nothing : cr.clause
        if (def.flags & P_FOREIGN) == 0 && cl !== nothing &&
            def !== gd.procedures_dc_call_prolog0.definition &&
            def !== gd.procedures_dcall1.definition
            PL_unify_clref(gd, ld, result, cl) || return false
        else
            return false
        end
    elseif kk == sym_key(mk_sym(T, :goal))
        put_frame_goal(ld, result, fr) || return false
    elseif kk == sym_key(mk_sym(T, :predicate_indicator))
        unify_definition(gd, ld, gd.modules[m], result, def, 0, GP_NAMEARITY) ||
            return false
    elseif kk == sym_key(mk_sym(T, :parent_goal))
        head = PL_new_term_ref(ld)
        a = PL_new_term_ref(ld)

        proc = get_procedure(gd, ld, value, GP_FIND, head)
        proc === nothing && return false

        fid = PL_open_foreign_frame(ld)
        cur = fr
        while cur != 0
            while cur != 0 && ld.frames[cur].predicate !== proc.definition
                cur = parentFrame(ld, cur)
            end

            if cur != 0
                garity = (ld.frames[cur].predicate::Definition{T}).arity
                i = 0
                while i < garity
                    fa = argFrameP(ld.frames[cur].base, i)  # consTermRef(argFrameP(fr, i))
                    _PL_get_arg(ld, i + 1, head, a)
                    PL_unify(ld, a, fa) || break                # Argument does not unify
                    i += 1
                end
                if i == garity                                  # All arguments unified: found a match
                    if arity == 1                               # parent_frame(Next)
                        arg = PL_new_term_ref(ld)

                        _PL_get_arg(ld, 1, what, arg)
                        parent = parentFrame(ld, cur)
                        if parent != 0
                            PL_unify_frame(ld, arg, parent) && return true
                        else
                            PL_unify_atom(ld, arg, mk_sym(T, :none)) && return true
                        end
                    else
                        return true
                    end
                end

                if PL_exception(ld, 0) != 0
                    return false
                else
                    PL_rewind_foreign_frame(ld, fid)
                    cur = parentFrame(ld, cur)
                end
            else
                PL_close_foreign_frame(ld, fid)
                return false                                    # No frame running this predicate
            end
        end
    elseif kk == sym_key(mk_sym(T, :pc))
        pp = f.programPointer
        parent = f.parent
        if pp.pc != 0 && parent != 0
            pf = ld.frames[parent]
            pcr = pf.clause
            if ((pf.predicate::Definition{T}).flags & P_FOREIGN) == 0 && pcr !== nothing &&
                pf.predicate !== gd.procedures_dcall1.definition
                PL_put_intptr(ld, result, pp.pc - 1)    # fr->programPointer - clause->codes (0-based)
            else
                return false
            end
        else
            return false
        end
    elseif kk == sym_key(mk_sym(T, :hidden))
        hv = if SYSTEM_MODE(ld)
            Symbol("true")
        else
            isDebugFrame(ld, fr, 0) ? Symbol("false") : Symbol("true")
        end
        PL_put_atom(ld, result, mk_sym(T, hv))
    elseif kk == sym_key(mk_sym(T, :depth_limit_exceeded))
        qi = findQuery(ld, ld.environment_frame)        # get limit from saved query
        dv = if qi != 0 && UInt(levelFrame(f)) > ld.queries[qi].saved_depth_limit
            Symbol("true")
        else
            Symbol("false")
        end
        PL_put_atom(ld, result, mk_sym(T, dv))
    else
        return _frame_attribute_unknown(ld, what)       # goto unknown_key
    end

    return PL_unify(ld, value, result)
end

# ORIGINAL (DBG1): the `unknown_key:` label of `prolog_frame_attribute` (pl-trace.c), which C reaches by `goto`.
"Raise `domain_error(frame_attribute, What)` (the label `unknown_key` of `prolog_frame_attribute`, pl-trace.c)."
function _frame_attribute_unknown(ld::PL_local_data{T}, what::term_t)::Bool where {T}
    return PL_error(ld, ERR_DOMAIN, mk_sym(T, :frame_attribute), what)
end

# PORT: pl-trace.c prolog_frame_attribute as pl_prolog_frame_attribute3_va
# (PRED_IMPL("prolog_frame_attribute", 3, prolog_frame_attribute, PL_FA_TRANSPARENT), pl-trace.c:2706 at the pin 18168e62)
"`prolog_frame_attribute(+Frame, +Key, -Value)` (pl-trace.c): the registered entry of `prolog_frame_attribute/3`."
function pl_prolog_frame_attribute3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    A2 = PL__t0 + 1
    A3 = PL__t0 + 2
    return prolog_frame_attribute(ld, A1, A2, A3) ? FTRUE : FFALSE
end

# ── THR-A7: `prolog_choice_attribute/3` and its helpers (pl-trace.c:138-190 and :2715-2800 at the pin 18168e62; unchanged at af9e2e7e),
# and the stack-space test of `trace_if_space` (pl-trace.c:2163-2187). Not in `PL_predicates_from_trace` (the pins are not touched). ──

# PORT: pl-trace.c PL_put_choice
"Make `t` hold choice point `ch`'s position, or `none` for none (pl-trace.c)."
function PL_put_choice(ld::PL_local_data{T}, t::term_t, ch::Int)::Bool where {T}
    if ch != 0
        b = ld.choices[ch].base
        @assert 0 <= b < ld.lTop                        # ch >= lBase && ch < lTop
        return PL_put_intptr(ld, t, b)                  # (Word)ch - (Word)lBase
    end
    return PL_put_atom(ld, t, mk_sym(T, :none))
end

# PORT: pl-trace.c valid_choice
# DIVERGES: `ch` is a pool index; `(int)ch->type >= 0 && <= CHP_DEBUG` holds for every record (`choice_type` is an enum), so only
# `onStack(local, ch->frame)` is tested: a live frame record whose position lies below `lTop`.
"Whether choice point `ch` names a live frame (pl-trace.c)."
function valid_choice(ld::PL_local_data{T}, ch::Int)::Bool where {T}
    1 <= ch <= ld.nchoices || return false         # a `ch` that names no record is false (upstream's `PL_get_choice` range-checks first)
    c = ld.choices[ch]
    0 <= Int(c.type) <= Int(CHP_DEBUG) || return false
    fr = c.frame
    return fr != 0 && 1 <= fr <= ld.nframes && 0 <= ld.frames[fr].base < ld.lTop
end

# ORIGINAL (THR-A7): upstream reads the choice point at `(Choice)((Word)lBase + i)` whatever `i` is; a pool has no memory at an arbitrary
# position, so the record is looked up by its `base` on the chain from `BFR` (as `existingChoice`, src/pl-wam.jl, but without its test of
# the frame: that is `valid_choice`'s).
"The index of the choice point at local-stack position `off` on the chain from `BFR`, 0 for none."
function _choice_at(ld::PL_local_data{T}, off::Int)::Int where {T}
    0 <= off < ld.lTop || return 0
    ch = ld.BFR
    while ch != 0 && ld.choices[ch].base > off
        ch = ld.choices[ch].parent
    end
    return ch != 0 && ld.choices[ch].base == off ? ch : 0
end

# PORT: pl-trace.c PL_get_choice
# (pl-trace.c:175 at the pin 18168e62: `static bool PL_get_choice(term_t r, Choice *chp)`)
# DIVERGES: returns `(ok, ch)` where upstream writes `*chp` and returns a bool; `ch` is the pool index. A position that holds no choice
# point of the chain is `existence_error(choice, R)`, as the range test of upstream's (`!(ch >= lBase && ch < lTop) || !valid_choice(ch)`);
# upstream reads whatever memory a position in range names. `PL_get_intptr` is `PL_get_long`.
"The choice point term reference `t` holds — a position — as `(true, index)`; else raises `existence_error` or `type_error` and answers `(false, 0)` (pl-trace.c)."
function PL_get_choice(ld::PL_local_data{T}, t::term_t)::Tuple{Bool, Int} where {T}
    i = PL_get_long(ld, t)                              # PL_get_intptr(r, &i)
    if i !== nothing
        ch = _choice_at(ld, i)                          # (Choice)((Word)lBase + i)
        if ch == 0 || !valid_choice(ld, ch)
            PL_error(ld, ERR_EXISTENCE, mk_sym(T, :choice), t)
            return (false, 0)
        end
        return (true, ch)
    end
    PL_error(ld, ERR_TYPE, mk_sym(T, :choice), t)
    return (false, 0)
end

# PORT: pl-trace.c in_clause_jump
# DIVERGES: `-1` is upstream's `(size_t)-1`. The jump's `value_pc` is a 1-BASED index into its frame's clause code (`setJumpChoice!`), so the
# offset in code words is `value_pc - 1`, as `prolog_frame_attribute`'s `pc`; `pc >= cl->codes && pc < &cl->codes[code_size]` is
# `1 <= value_pc <= length(cl.codes)`.
"The 0-based offset in its clause's code a CHP_JUMP choice point `ch` resumes at, -1 when it is no jump inside a clause (pl-trace.c)."
function in_clause_jump(ld::PL_local_data{T}, ch::Int)::Int where {T}
    c = ld.choices[ch]
    if c.type == CHP_JUMP && c.frame != 0
        f = ld.frames[c.frame]
        def = f.predicate
        cr = f.clause
        if def !== nothing && (def.flags & P_FOREIGN) == 0 && cr !== nothing
            cl = cr.clause
            if cl !== nothing && 1 <= c.value_pc <= length(cl.codes)
                return c.value_pc - 1
            end
        end
    end
    return -1
end

# PORT: pl-trace.c choice_type_atom
# DIVERGES: a CHP_JUMP outside its clause is a non-deterministic foreign predicate's (`I_FOPENNDET` ... `I_FREDO`, src/pl-supervisor.jl): its
# `value_pc` indexes the foreign supervisor at the `I_FREDO`, and the answer is `foreign`. That supervisor is the innermost one of a
# wrapped predicate, as for the redo (`innermost_supervisor`, src/pl-wrap.jl). The `pc == SUPERVISOR(next_clause)` arm (`clause`) has no
# counterpart: nothing makes such a choice point, neither here nor in the C. Upstream's `assert(0)` is `@assert false`.
"The atom naming what choice point `ch` resumes: `jump`, `clause`, `top`, `catch`, `debug` or `foreign` (pl-trace.c)."
function choice_type_atom(ld::PL_local_data{T}, ch::Int)::T where {T}
    c = ld.choices[ch]
    if c.type == CHP_JUMP && in_clause_jump(ld, ch) == -1
        def = ld.frames[c.frame].predicate
        if def !== nothing && (def.flags & P_FOREIGN) != 0
            codes = innermost_supervisor(_query_gd(ld), def)[1]
            if 1 <= c.value_pc <= length(codes) && codes[c.value_pc] == I_FREDO    # decode(ch->value.pc[0]) == I_FREDO
                return mk_sym(T, :foreign)
            end
        end
        @assert false "choice_type_atom(): a jump outside a clause that is no foreign redo"
        return mk_sym(T, :jump)
    end
    return mk_sym(T, (:jump, :clause, :top, :catch, :debug)[Int(c.type) + 1])    # types[ch->type]
end

# PORT: pl-trace.c prolog_choice_attribute
# (PRED_IMPL("prolog_choice_attribute", 3, prolog_choice_attribute, 0), pl-trace.c:2762 at the pin 18168e62)
# DIVERGES: choice points and frames are pool indices (`PL_get_choice`). A key that is a blob (no text) is `domain_error(key, K)`. A
# `clause` key of a choice point without a clause reference fails (upstream asserts `CHP_CLAUSE` and reads the reference).
"""
    prolog_choice_attribute(ld, choice, key, value) -> Bool

`prolog_choice_attribute(+Choice, +Key, -Value)` (pl-trace.c): the `parent` choice point (debug choice points skipped), the `frame`,
the `type` (see `choice_type_atom`), the `pc` (a jump inside a clause) or the `clause` of a clause choice point.
"""
function prolog_choice_attribute(
    ld::PL_local_data{T}, choice::term_t, key::term_t, value::term_t
)::Bool where {T}
    ok, ch = PL_get_choice(ld, choice)
    ok || return false
    a = PL_get_atom_ex(ld, key)
    a === nothing && return false
    kk = isTextAtom(a) ? sym_key(a) : nothing

    if kk == sym_key(mk_sym(T, :parent))
        while true                                      # do { ch = ch->parent; } while(ch && ch->type == CHP_DEBUG)
            ch = ld.choices[ch].parent
            (ch != 0 && ld.choices[ch].type == CHP_DEBUG) || break
        end
        ch != 0 && return PL_unify_choice(ld, value, ch)
        return false
    elseif kk == sym_key(mk_sym(T, :frame))
        return PL_unify_frame(ld, value, ld.choices[ch].frame)
    elseif kk == sym_key(mk_sym(T, :type))
        return PL_unify_atom(ld, value, choice_type_atom(ld, ch))
    elseif kk == sym_key(mk_sym(T, :pc))
        offset = in_clause_jump(ld, ch)
        offset != -1 && return PL_unify_integer(ld, value, offset)
        return false
    elseif kk == sym_key(mk_sym(T, :clause))
        @assert ld.choices[ch].type == CHP_CLAUSE
        cr = ld.choices[ch].value_clause.cref
        cl = cr === nothing ? nothing : cr.clause
        cl === nothing && return false
        return PL_unify_clref(_query_gd(ld), ld, value, cl)
    end
    return PL_error(ld, ERR_DOMAIN, mk_sym(T, :key), key)
end

# PORT: pl-trace.c prolog_choice_attribute as pl_prolog_choice_attribute3_va
# (PRED_IMPL("prolog_choice_attribute", 3, prolog_choice_attribute, 0), pl-trace.c:2762 at the pin 18168e62)
"`prolog_choice_attribute(+Choice, +Key, -Value)` (pl-trace.c): the entry of `PL_predicates_from_trace`."
function pl_prolog_choice_attribute3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return prolog_choice_attribute(ld, PL__t0, PL__t0 + 1, PL__t0 + 2) ? FTRUE : FFALSE
end

# PORT: pl-trace.c have_space_for_debugging
# DIVERGES: `usedStack` of the three stacks is `_used_stack` (bytes, src/pl-prims.jl); `LD->stacks.limit` (bytes) is `stacks_limit`, in
# positions (words, 8 bytes).
"Whether the stacks leave room for the debugger: their use plus 100000 words is below the stack limit (pl-trace.c)."
function have_space_for_debugging(ld::PL_local_data{T})::Bool where {T}
    return _used_stack(ld, :local) + _used_stack(ld, :global) + _used_stack(ld, :trail) +
           100000 * 8 < 8 * ld.stacks_limit
end

# PORT: pl-trace.c trace_if_space
"Switch the tracer on when `have_space_for_debugging` (used to trace an uncaught overflow exception); whether it was (pl-trace.c)."
function trace_if_space(ld::PL_local_data{T})::Bool where {T}
    if have_space_for_debugging(ld)
        tracemode(ld, true, nothing)
        return true
    end
    return false
end

# PORT: pl-trace.h DBG_ALL
"`debugmode`'s flag: switch debugging on in all queries (pl-trace.h)."
const DBG_ALL = UInt32(0x1)

# Not in pl-trace.c: pl-incl.h's SKIP_VERY_DEEP.
"The skip level of no skipping, `(size_t)-1` (pl-incl.h)."
const SKIP_VERY_DEEP = typemax(UInt)

# Not in pl-trace.c: pl-incl.h's SKIP_REDO_IN_SKIP.
"The skip level of a redo inside a skip, `SKIP_VERY_DEEP-1` (pl-incl.h)."
const SKIP_REDO_IN_SKIP = SKIP_VERY_DEEP - UInt(1)

# PORT: pl-trace.c enlargeMinFreeStacks
# DIVERGES: the three sizes are in BYTES as upstream's arguments (`8*1024*sizeof(word)`), the records of `ld.gc` hold `min_free` in WORDS, so each size is
# divided by `sizeof(word)` before it is compared and stored. The trail's test compares with `l` and assigns `t`, as upstream. The stacks of an engine are
# shifted by that engine alone: when `me` is another one the new `min_free` counts from the next growth of `ld`, and the answer is true.
"Raise the minimum free space of the local, global and trail stack to `l`, `g`, `t` bytes, then shift tight stacks (pl-trace.c)."
function enlargeMinFreeStacks(
    ld::PL_local_data{T}, l::Int, g::Int, t::Int, me::PL_local_data{T}=ld
)::boolex_t where {T}
    lw = l ÷ sizeof(word)
    gw = g ÷ sizeof(word)
    tw = t ÷ sizeof(word)
    if ld.gc.local_policy.min_free < lw
        ld.gc.local_policy.min_free = lw                # LD->stacks.local.min_free = l
    end
    if ld.gc.global_policy.min_free < gw
        ld.gc.global_policy.min_free = gw               # LD->stacks.global.min_free = g
    end
    if ld.gc.trail_policy.min_free < lw                 # if ( LD->stacks.trail.min_free < l )
        ld.gc.trail_policy.min_free = tw                #   LD->stacks.trail.min_free = t
    end

    return shiftTightStacks!(me)                        # no GC: we want to keep variables!
end

# PORT: pl-trace.c debugmode
# DIVERGES: the local data is its argument (never NULL); the calling engine (upstream's `LD`) is `me`, which a caller names when `ld` is another
# thread's, so the message is sent only by the engine whose mode changed (`set && ld == LD`); `old` is a `Ref{Bool}` or `nothing`. The messages go through the kernel's `printMessage`
# (a `silent` `debug_mode(Bool)`, print_message/2's since LB4 b2: a test reads it through a `user:message_hook/3` collector).
# The message goes as its parts, as in the C: `printMessagev` makes the references inside the frame `saveWakeup` opens. The run loop starts the tracer
# (`_vmi_d_break!`: a breakpoint answered by BRK_TRACE or BRK_DEBUG) with no foreign frame open above its query, where a reference would count in the
# frame of the query's caller: that frame's slots end where the query begins, and the stack collector would take old words of the query for them.
# Another thread's engine (audit D-1665 item 2): `have_space_for_debugging(void)` and `shiftTightStacks(void)` take the calling thread's `LD` (`GET_LD`), not the
# one of `WITH_LD(ld)`: the caller's own tight stacks are shifted, those of `ld` only get the larger `min_free`, which their thread meets at its next check.
"Set the debug mode of the engine `ld` to `doit`, writing the old mode to `old`; the run mode and `debugstatus.skiplevel` follow; the calling engine is `me` (pl-trace.c)."
function debugmode(
    ld::PL_local_data{T}, doit::Bool, old::Union{Nothing, Base.RefValue{Bool}},
    flags::UInt32, me::PL_local_data{T}=ld
)::Bool where {T}
    set = false
    old === nothing || (old[] = ld.debugstatus_debugging)

    if ld.debugstatus_debugging != doit
        if doit
            if have_space_for_debugging(me) &&
                enlargeMinFreeStacks(
                ld, 8 * 1024 * sizeof(word), 8 * 1024 * sizeof(word),
                8 * 1024 * sizeof(word), me
            ) == BOOLEX_FALSE
                return false
            end

            ld.debugstatus_skiplevel = SKIP_VERY_DEEP       # debugstatus.skiplevel = SKIP_VERY_DEEP
            clearPrologRunMode!(ld, RUN_MODE_NORMAL)        # clearPrologRunMode(RUN_MODE_NORMAL)
            if (flags & DBG_ALL) != 0
                qi = ld.query                               # for(qf = LD->query; qf; qf = qf->parent)
                while qi != 0
                    qf = ld.queries[qi]
                    qf.debugSave = true
                    qi = qf.parent
                end
            end
        else
            setPrologRunMode!(ld, RUN_MODE_NORMAL)          # setPrologRunMode(RUN_MODE_NORMAL)
        end
        ld.debugstatus_debugging = doit                     # debugstatus.debugging = doit
        updateAlerted(ld)
        set = true
    elseif !doit
        setPrologRunMode!(ld, RUN_MODE_NORMAL)
    end

    if set && ld === me                                     # if ( set && ld == LD )
        return validUserStreams(ld) && Base.invokelatest(  # printMessage(ATOM_silent, PL_FUNCTOR_CHARS, "debug_mode", 1, PL_BOOL, doit)
            printMessagev, ld, :silent, (PL_FUNCTOR_CHARS, b"debug_mode", 1, PL_BOOL, doit)
        )::Bool
    end
    return true
end

# PORT: pl-trace.c pl_spy
# (FRG("$spy", 1, pl_spy, META), pl-ext.c:143)
# DIVERGES: the procedure is `get_procedure`'s return (`nothing`: false); `printMessage` sends
# `spy(Spec)` as `informational`; `debugmode(ld, true, nothing, DBG_ALL)` is the kernel's.
"`\$spy(:Spec)`: set the spy point on the predicate `Spec` and switch debug mode on (pl-trace.c)."
function pl_spy(ld::PL_local_data{T}, p::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    proc = get_procedure(gd, ld, p, GP_FIND)
    if proc !== nothing
        def = getProcDefinition(gd, ld, proc)           # a spy point on a thread-local predicate is this thread's
        if (def.flags & SPY_ME) == 0
            set(def, SPY_ME)
            if !printMessage(ld, :informational, _message_term(ld, :spy, p))
                return FFALSE
            end
        end
        return debugmode(ld, true, nothing, DBG_ALL) ? FTRUE : FFALSE
    end

    return FFALSE
end

# PORT: pl-trace.c pl_nospy
# (FRG("$nospy", 1, pl_nospy, META), pl-ext.c:144)
# DIVERGES: as `pl_spy` (the procedure is returned; `GP_EXISTENCE_ERROR` raises the error in `ld`).
"`\$nospy(:Spec)`: clear the spy point on the predicate `Spec` (pl-trace.c)."
function pl_nospy(ld::PL_local_data{T}, p::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    proc = get_procedure(gd, ld, p, GP_FIND | GP_EXISTENCE_ERROR)
    if proc !== nothing
        def = getProcDefinition(gd, ld, proc)           # a spy point on a thread-local predicate is this thread's
        if (def.flags & SPY_ME) != 0
            clear(def, SPY_ME)
            return if printMessage(ld, :informational, _message_term(ld, :nospy, p))
                FTRUE
            else
                FFALSE
            end
        end
        return FTRUE
    end

    return FFALSE
end

# PORT: pl-trace.c tracemode
# DIVERGES: as `debugmode`: the local data is an argument and `old` a `Ref` or `nothing`. Since TRACE1D `LD->trace.find->searching = false` (pl-trace.c:2199)
# is `ld.trace_find.searching = false` (the field TRACE1B added; `nothing` is upstream's NULL).
"Set the trace mode of the engine `ld` to `doit` (which also sets the debug mode), writing the old mode to `old` (pl-trace.c)."
function tracemode(
    ld::PL_local_data{T}, doit::Bool, old::Union{Nothing, Base.RefValue{Bool}}
)::Bool where {T}
    if doit
        debugmode(ld, true, nothing, UInt32(0))             # (the answer is not used upstream either)
        doit = true
    end

    old === nothing || (old[] = ld.debugstatus_tracing)

    if ld.debugstatus_tracing != doit
        ld.debugstatus_tracing = doit
        return validUserStreams(ld) && Base.invokelatest(  # printMessage(ATOM_silent, PL_FUNCTOR_CHARS, "trace_mode", 1, PL_BOOL, doit)
            printMessagev, ld, :silent, (PL_FUNCTOR_CHARS, b"trace_mode", 1, PL_BOOL, doit)
        )::Bool
    end
    if doit                                                 # make sure trace works inside skip
        ld.debugstatus_skiplevel = SKIP_VERY_DEEP
        find = ld.trace_find                                # if ( LD->trace.find )
        find === nothing || (find.searching = false)        #   LD->trace.find->searching = false
    end

    return true
end

# PORT: pl-trace.c suspendTrace
# (swipl-devel 18168e629eab, src/pl-trace.c:2122-2130, under O_DEBUGGER)
# DIVERGES: the local data is an argument (upstream's `GET_LD`).
"Raise (`suspend`) or lower the count of open PL_Q_NODEBUG queries, `debugstatus.suspendTrace` (pl-trace.c)."
function suspendTrace(ld::PL_local_data, suspend::Bool)::Nothing
    if suspend
        ld.debugstatus_suspendTrace += 1        # debugstatus.suspendTrace++
    else
        ld.debugstatus_suspendTrace -= 1        # debugstatus.suspendTrace--
    end
    return nothing
end

# PORT: pl-trace.c resetTracer
# DIVERGES: the local data is an argument (upstream's `LD`). `debugstatus.retryFrame` is a frame index, 0 = none
# (`debugstatus_retryFrame`, TRACE1C); all five fields and the run mode are reset as upstream.
"Reset the debugger: tracing and debugging off, no skipping, the normal run mode (pl-trace.c)."
function resetTracer(ld::PL_local_data)::Nothing
    ld.debugstatus_tracing = false              # debugstatus.tracing      = false
    ld.debugstatus_debugging = false            # debugstatus.debugging    = false
    ld.debugstatus_suspendTrace = 0             # debugstatus.suspendTrace = 0
    ld.debugstatus_skiplevel = UInt(0)          # debugstatus.skiplevel    = 0
    ld.debugstatus_retryFrame = 0               # debugstatus.retryFrame   = 0
    setPrologRunMode!(ld, RUN_MODE_NORMAL)      # setPrologRunMode(RUN_MODE_NORMAL)
    return nothing
end

# PORT: pl-trace.c enable_debug_on_interrupt
# DIVERGES: the local data is an argument; `PL_signal(SIGINT, PL_interrupt)` and `terminate_on_signal(SIGINT)` record the handler token in the database's
# handler table (`_signal_install!`, `terminate_on_signal!`, src/pl-setup.jl), which installs no OS handler (`prepareSignal!`); SIGINT is 2 (Linux).
"Switch the flag `debug_on_interrupt` on or off: false where it cannot be switched on (the flag `signals` is off) (pl-trace.c)."
function enable_debug_on_interrupt(ld::PL_local_data, enable::Bool)::Bool
    if enable
        truePrologFlag(ld, PLFLAG_SIGNALS) || return false
        gd = ld.GD                              # PL_signal(SIGINT, PL_interrupt)
        gd === nothing || _signal_install!(gd.signals_handlers, 2, SIGH_INTERRUPT, 0)
        setPrologFlagMask!(ld, PLFLAG_DEBUG_ON_INTERRUPT)
    else
        gd = ld.GD                              # terminate_on_signal(SIGINT)
        gd === nothing || terminate_on_signal!(gd.signals_handlers, 2)
        clearPrologFlagMask!(ld, PLFLAG_DEBUG_ON_INTERRUPT)
    end
    return true
end

# Not in pl-trace.c: pl-incl.h's port masks (the `int port` of the tracer's functions). They are `Int` like the `WFG_*` flags below (the call, exit and unify
# ports are in pl-incl.jl):
# a bare hex literal of three digits is a UInt16, which the `::Int` parameters of portPrompt, clear_skip and put_frame_message refuse.
"The empty port mask (pl-incl.h)."
const NO_PORT = Int(0x000)
"The fail port (pl-incl.h)."
const FAIL_PORT = Int(0x004)
"The redo port (pl-incl.h)."
const REDO_PORT = Int(0x008)
"The cut-call port (pl-incl.h)."
const CUT_CALL_PORT = Int(0x040)
"The cut-exit port (pl-incl.h)."
const CUT_EXIT_PORT = Int(0x080)
"The exception port (pl-incl.h)."
const EXCEPTION_PORT = Int(0x100)
"Both cut ports (pl-incl.h)."
const CUT_PORT = CUT_CALL_PORT | CUT_EXIT_PORT
"The mask of every port bit (pl-incl.h `PORT_MASK`)."
const PORT_MASK = Int(0x1ff)

# PORT: pl-trace.c WFG_TRACING
"`writeFrameGoal`'s flag: we are tracing (pl-trace.c:62)."
const WFG_TRACING = Int(0x02000)
# PORT: pl-trace.c WFG_BACKTRACE
"`writeFrameGoal`'s flag: a backtrace line (pl-trace.c:63)."
const WFG_BACKTRACE = Int(0x04000)
# PORT: pl-trace.c WFG_CHOICE
"`writeFrameGoal`'s flag: a choice point line (pl-trace.c:64)."
const WFG_CHOICE = Int(0x08000)

# PORT: pl-trace.c pl_trace
# DIVERGES: the local data is an argument; the result is the `foreign_t` of the bool.
"`trace/0` (pl-trace.c): switch the tracer on."
function pl_trace(ld::PL_local_data{T})::foreign_t where {T}
    return tracemode(ld, true, nothing) ? FTRUE : FFALSE
end

# PORT: pl-trace.c pl_notrace
"`notrace/0`'s worker (pl-trace.c): switch the tracer off."
function pl_notrace(ld::PL_local_data{T})::foreign_t where {T}
    return tracemode(ld, false, nothing) ? FTRUE : FFALSE
end

# PORT: pl-trace.c pl_tracing
"`tracing/0` (pl-trace.c): whether the tracer is on."
function pl_tracing(ld::PL_local_data{T})::foreign_t where {T}
    return ld.debugstatus_tracing ? FTRUE : FFALSE
end

# PORT: pl-trace.c pl_leash
# (FRG("$leash", 2, pl_leash, NOTRACE), pl-ext.c:145)
# DIVERGES: `&debugstatus.leashing` is a `Ref` around the local data's field, stored back after `setInteger`.
"`'\$leash'(-Old, +New)` (pl-trace.c): unify `old` with the mask of the leashed ports and set it to `new`."
function pl_leash(ld::PL_local_data{T}, old::term_t, new::term_t)::foreign_t where {T}
    flag = Ref(ld.debugstatus_leashing)
    rc = setInteger(ld, flag, old, new)
    ld.debugstatus_leashing = flag[]
    return rc
end

# PORT: pl-trace.c pl_visible
# (FRG("$visible", 2, pl_visible, NOTRACE), pl-ext.c:146)
# DIVERGES: as `pl_leash`.
"`'\$visible'(-Old, +New)` (pl-trace.c): unify `old` with the mask of the visible ports and set it to `new`."
function pl_visible(ld::PL_local_data{T}, old::term_t, new::term_t)::foreign_t where {T}
    flag = Ref(ld.debugstatus_visible)
    rc = setInteger(ld, flag, old, new)
    ld.debugstatus_visible = flag[]
    return rc
end

# PORT: pl-trace.c pl_debuglevel
# (FRG("$debuglevel", 2, pl_debuglevel, 0), pl-ext.c:147)
# DIVERGES: `GD->debug_level` is the field of the database of the running query, through a `Ref` as in `pl_leash`. No
# message of the kernel reads the level (upstream's `DEBUG()` output is left to the debug-message step); the tracer does: above 0 it
# asks no `prolog_trace_interception/4` and writes the goal line itself.
"`'\$debuglevel'(-Old, +New)` (pl-trace.c): unify `old` with the debug level of the database and set it to `new`."
function pl_debuglevel(ld::PL_local_data{T}, old::term_t, new::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    flag = Ref(gd.debug_level)
    rc = setInteger(ld, flag, old, new)
    gd.debug_level = flag[]
    return rc
end

# PORT: pl-trace.c portPrompt
"The text the tracer prints before a goal at port `port` (pl-trace.c); the empty text for a mask that is no single port."
function portPrompt(port::Int)::String
    port == CALL_PORT && return " Call:  "
    port == REDO_PORT && return " Redo:  "
    port == FAIL_PORT && return " Fail:  "
    port == EXIT_PORT && return " Exit:  "
    port == UNIFY_PORT && return " Unify: "
    port == EXCEPTION_PORT && return " Exception: "
    port == CUT_CALL_PORT && return " Cut call: "
    port == CUT_EXIT_PORT && return " Cut exit: "
    return ""
end

# PORT: pl-trace.c set_max_len
# (pl-trace.c:893 at the pin 18168e62: `static void set_max_len(int *i, const char *s)`, the column-width helper of `helpTrace`)
# DIVERGES: the `int *i` out-parameter is a `Ref{Cint}`; the `const char *s` is a Julia string whose C length is `strlen`'s: the number of
# bytes before the first NUL (the whole string without one). TYPE: the comparison `len > (int)*i` is C's `size_t > int` (the int is converted to
# size_t, so a negative width counts as huge and is never replaced), kept here by comparing as unsigned. Under a second thread: the width is
# the caller's own `Ref`, nothing shared. Under GC: no term or stack is touched. Its only C caller, `helpTrace` (pl-trace.c:900), reaches it through `_grow_width` (THR-A9).
"Raise the width `i[]` to `strlen(s)` where `s` is longer than it (pl-trace.c): the column width of the trace command help table."
function set_max_len(i::Base.RefValue{Cint}, s::AbstractString)::Nothing
    bytes = codeunits(s)
    nul = findfirst(==(0x00), bytes)
    len = UInt(nul === nothing ? length(bytes) : nul - 1)        # size_t len = strlen(s)
    if len > reinterpret(UInt, Int(i[]))                         # len > (int)*i
        i[] = len % Cint                                         # *i = (int)len
    end
    return nothing
end

# PORT: pl-trace.c initTracer
# DIVERGES: the local data is an argument (upstream's `DECL_LD`).
"Initialise the debugger: every port but unify and cut-exit visible and leashed, no context shown, reset; arm the interrupt flag (pl-trace.c)."
function initTracer(ld::PL_local_data)::Nothing
    ld.debugstatus_visible =
        ld.debugstatus_leashing =
            CALL_PORT | FAIL_PORT | REDO_PORT | EXIT_PORT | CUT_CALL_PORT | EXCEPTION_PORT
    ld.debugstatus_showContext = false
    resetTracer(ld)

    if truePrologFlag(ld, PLFLAG_DEBUG_ON_INTERRUPT)
        enable_debug_on_interrupt(ld, true)
    end
    return nothing
end

# PORT: pl-trace.c prolog_skip_level as pl_prolog_skip_level2_va
# (PRED_IMPL("prolog_skip_level", 2, prolog_skip_level, PL_FA_NOTRACE), pl-trace.c:2305-2339 at the pin 18168e62)
# DIVERGES: `debugstatus` is the local data's `debugstatus_*` fields. `PL_unify_integer(old, size_t)` takes an `intptr_t` in C, so
# a level above `INT64_MAX` (other than the two sentinels) wraps there; here it is the same two's-complement reinterpretation.
"""
    prolog_skip_level(-Old, +New)

Unify `Old` with the debugger's skip level (`very_deep`, `redo_in_skip` or a count) and set it to `New` (`very_deep`,
`redo_in_skip` or a size) unless `Old` and `New` are the same term (pl-trace.c).
"""
function pl_prolog_skip_level2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    old = A1
    new = A2

    if ld.debugstatus_skiplevel == SKIP_VERY_DEEP
        PL_unify_atom(ld, old, mk_sym(T, :very_deep)) || return FFALSE     # TRY(PL_unify_atom(old, ATOM_very_deep))
    elseif ld.debugstatus_skiplevel == SKIP_REDO_IN_SKIP
        PL_unify_atom(ld, old, mk_sym(T, :redo_in_skip)) || return FFALSE
    else
        PL_unify_int64(ld, old, reinterpret(Int64, UInt64(ld.debugstatus_skiplevel))) ||
            return FFALSE                                                   # TRY(PL_unify_integer(old, skiplevel))
    end

    PL_compare(ld, A1, A2) == 0 && return FTRUE

    a = PL_get_atom(ld, new)
    if a !== nothing
        if sym_key(a) == sym_key(mk_sym(T, :very_deep))
            ld.debugstatus_skiplevel = SKIP_VERY_DEEP
            return FTRUE
        elseif sym_key(a) == sym_key(mk_sym(T, :redo_in_skip))
            ld.debugstatus_skiplevel = SKIP_REDO_IN_SKIP
            return FTRUE
        end
    end

    sl = PL_get_size_ex(ld, new, UInt64)
    sl === nothing && return FFALSE
    ld.debugstatus_skiplevel = UInt(sl)
    return FTRUE
end

# PORT: pl-trace.c clear_skip
# DIVERGES: the frame is a pool index; `clear(frame, FR_SKIPPED)` is the flag word's clearing.
"End a skip when the frame at the skip level reaches a non-call port: clear `FR_SKIPPED`, no more skipping; `action` is the result (pl-trace.c)."
function clear_skip(ld::PL_local_data{T}, port::Int, frame::Int, action::Int)::Int where {T}
    if (port & (CALL_PORT | CUT_PORT | UNIFY_PORT)) == 0 &&
        ld.debugstatus_skiplevel == levelFrame(ld.frames[frame])
        ld.frames[frame].flags &= ~FR_SKIPPED               # skip finished
        ld.debugstatus_skiplevel = SKIP_VERY_DEEP
    end
    return action
end

# PORT: pl-trace.c put_frame_port
# DIVERGES: `PL_unify_term(t, PL_FUNCTOR, F, ...)` is `PL_unify_functor` and `PL_unify_arg`; `PC` is a `Code` or `nothing` (NULL), and
# `PC - frame->clause->value.clause->codes` is `PC.pc - 1` (a `Code` indexes from 1). An unknown port is the C assertion.
"""
    put_frame_port(ld, t, frame, flags, PC) -> Bool

Put the term for the port in `flags` on `t`: an atom (`none`, `call`, `exit`, `fail`, `unify`, `backtrace`, `choice`), `exception(Ball)`,
or `redo(PC)`, `cut_call(PC)`, `cut_exit(PC)` with the offset of `PC` in the frame's clause (0 for a foreign frame or no clause) (pl-trace.c).
"""
function put_frame_port(
    ld::PL_local_data{T}, t::term_t, frame::Int, flags::Int, PC::Union{Nothing, Code{T}}
)::Bool where {T}
    port = flags & (PORT_MASK | WFG_BACKTRACE | WFG_CHOICE)
    portname = nothing
    portfunc = nothing

    if port == NO_PORT
        portname = :none
    elseif port == CALL_PORT
        portname = :call
    elseif port == REDO_PORT
        portfunc = :redo
    elseif port == EXIT_PORT
        portname = :exit
    elseif port == FAIL_PORT
        portname = :fail
    elseif port == UNIFY_PORT
        portname = :unify
    elseif port == WFG_BACKTRACE
        portname = :backtrace
    elseif port == WFG_CHOICE
        portname = :choice
    elseif port == EXCEPTION_PORT
        return PL_unify_functor(ld, t, mk_sym(T, :exception), 1) &&
               PL_unify_arg(ld, 1, t, ld.exception_pending)        # PL_TERM, LD->exception.pending
    elseif port == CUT_CALL_PORT
        portfunc = :cut_call
    elseif port == CUT_EXIT_PORT
        portfunc = :cut_exit
    else
        @assert false "put_frame_port: the flags are no port"   # assert(0): live in the pin's released binary (cmake/BuildType.cmake: no build type defines NDEBUG)
        return false
    end

    if portname !== nothing
        return PL_put_atom(ld, t, mk_sym(T, portname))
    end

    f = ld.frames[frame]
    pcn = 0
    if PC !== nothing && PC.pc != 0 && f.clause !== nothing
        if ((f.predicate::Definition{T}).flags & P_FOREIGN) == 0
            pcn = PC.pc - 1
        end
    end
    a = PL_new_term_ref(ld)
    PL_put_intptr(ld, a, pcn)
    PL_unify_functor(ld, t, mk_sym(T, portfunc::Symbol), 1) || return false
    return PL_unify_arg(ld, 1, t, a)
end

# PORT: pl-trace.c put_frame_message
# DIVERGES: as `put_frame_port`; `frame` and `bfr` are pool indices (`bfr` 0 = `none`).
"""
    put_frame_message(ld, t, frame, bfr, PC, flags) -> Bool

Make `t` the term `frame(Frame, Choice, Port, PC)` of a frame: its position, the choice point's, `put_frame_port`'s term and the PC
(`foreign` for a foreign frame, the offset in the clause, else `[]`) (pl-trace.c).
"""
function put_frame_message(
    ld::PL_local_data{T},
    t::term_t,
    frame::Int,
    bfr::Int,
    PC::Union{Nothing, Code{T}},
    flags::Int
)::Bool where {T}
    av = PL_new_term_refs(ld, 4)
    av == 0 && return false

    PL_put_frame(ld, av, frame) || return false
    PL_put_choice(ld, av + 1, bfr) || return false
    put_frame_port(ld, av + 2, frame, flags, PC) || return false

    f = ld.frames[frame]
    rc = if ((f.predicate::Definition{T}).flags & P_FOREIGN) != 0
        PL_put_atom(ld, av + 3, mk_sym(T, :foreign))
    elseif PC !== nothing && PC.pc != 0 && f.clause !== nothing
        PL_put_intptr(ld, av + 3, PC.pc - 1)
    else
        PL_put_nil(ld, av + 3)
    end

    frame4 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :frame)), 4)   # FUNCTOR_frame4
    return rc && PL_cons_functor_v(ld, t, frame4, av)
end

# PORT: pl-trace.c helpTrace as _TRACE_COMMANDS
# DIVERGES: the table of commands is `_TRACE_COMMANDS` (without the `[level] D` row, which is `#if O_DEBUG`, off in the kernel's
# build); the text is built by `_help_trace_text` (ORIGINAL) and written to `Sdout`, which is `Suser_error`.
"The tracer's commands, as (keys, comment) rows (pl-trace.c `helpTrace`)."
const _TRACE_COMMANDS = (
    ("+", "set spy point"),
    ("-", "clear spy point"),
    ("/c|e|r|f|u|a goal", "find goal at port"),
    (".", "repeat find"),
    ("a", "abort to toplevel"),
    ("A", "alternatives"),
    ("b", "break (new toplevel)"),
    ("c (ret, space)", "creep to next port"),
    ("[depth] d", "depth for printing"),
    ("e", "exit Prolog"),
    ("f", "make goal fail"),
    ("[depth] g", "backtrace (-N from top)"),
    ("h (?)", "help"),
    ("i", "ignore current goal"),
    ("l", "leap to spy point"),
    ("L", "list current goal"),
    ("[level] r", "retry goal [at level]"),
    ("s", "skip over"),
    ("[level] S", "save goal [at level]"),
    ("u", "up (complete goal)"),
    ("p", "print goals"),
    ("w", "(quoted) write goals"),
    ("m", "exception details"),
    ("C", "toggle show context")
)

# ORIGINAL: `set_max_len` takes a `Ref{Cint}` (the C's `int *`); the help text keeps its widths as plain Ints.
"The width `w` raised to the byte length of `s` (pl-trace.c `set_max_len` over a local Ref)."
function _grow_width(w::Int, s::AbstractString)::Int
    r = Ref{Cint}(w % Cint)
    set_max_len(r, s)
    return Int(r[])
end

# ORIGINAL: the text `helpTrace` prints, as a String (the C formats with `Sfprintf` straight to the stream).
"The text of the tracer's help: the commands in two columns, key and comment widths set by the longest (pl-trace.c `helpTrace`)."
function _help_trace_text()::String
    cmds = _TRACE_COMMANDS
    n = length(cmds)
    lkw = 0
    lcw = 0
    rkw = 0
    rcw = 0
    i = 1
    while i <= n
        lkw = _grow_width(lkw, cmds[i][1])
        lcw = _grow_width(lcw, cmds[i][2])
        if i + 1 <= n
            rkw = _grow_width(rkw, cmds[i + 1][1])
            rcw = _grow_width(rcw, cmds[i + 1][2])
        else
            break
        end
        i += 2
    end

    io = IOBuffer()
    print(io, "Trace commands:\n")
    i = 1
    while i <= n
        if i + 1 <= n
            print(
                io, rpad(cmds[i][1], lkw), " ", rpad(cmds[i][2], lcw), " | ",
                rpad(cmds[i + 1][1], rkw), " ", cmds[i + 1][2], "\n"
            )
        else
            print(io, rpad(cmds[i][1], lkw), " ", cmds[i][2], "\n")
            break
        end
        i += 2
    end
    return String(take!(io))
end

"Print the tracer's help to `user_error` (pl-trace.c `helpTrace`)."
function helpTrace(ld::PL_local_data{T})::Nothing where {T}
    PutString(_help_trace_text(), Suser_error(ld)::IOSTREAM)    # Sfprintf(Sdout, ...)
    return nothing
end

# PORT: pl-trace.c helpInterrupt as _HELP_INTERRUPT_TEXT
"The text of the interrupt handler's help (pl-trace.c `helpInterrupt`)."
const _HELP_INTERRUPT_TEXT = string(
    "Options:\n",
    "a:           abort         b:           break\n",
    "c:           continue      e:           exit\n",
    "g:           goals         s:           C-backtrace\n",
    "t:           trace         p:\t\t  Show PID\n",
    "h (?):       help\n"
)

"Print the interrupt handler's help to `user_error` (pl-trace.c)."
function helpInterrupt(ld::PL_local_data{T})::Nothing where {T}
    PutString(_HELP_INTERRUPT_TEXT, Suser_error(ld)::IOSTREAM)  # Sfprintf(Sdout, ...)
    return nothing
end

# PORT: pl-trace.c restoreStandardStreams
# DIVERGES: the local data is an argument; `PL_thread_self()` is `PL_thread_self(ld)`. The flag `epilog` is off in the kernel (no Epilog window), so the body is
# reached only where a host sets it.
"Put `user_error` and `user_output` back when the Epilog window of the main thread closed them (pl-trace.c)."
function restoreStandardStreams(ld::PL_local_data{T})::Nothing where {T}
    if PL_thread_self(ld) == 1 && truePrologFlag(ld, PLFLAG_EPILOG)
        restoreStandardStream(ld, SNO_USER_ERROR)
        restoreStandardStream(ld, SNO_USER_OUTPUT)
    end
    return nothing
end

# PORT: pl-trace.c interruptHandler
# DIVERGES: the engine is the argument (`GET_LD`); the `__unix__` arm decides `safe`. The kernel installs no OS handler (`enable_debug_on_interrupt`).
# `GD->initialised` is `_system_initialised(gd)` (src/pl-init.jl); where `PL_halt` returns (the halt seam) so does the handler.
# `!LD` (a thread with no engine) has no case. `Sdout` is `Suser_error`, `Sdin` is `Suser_input`; text goes through `PutString`. `unblockSignal(sig)`
# is not called: it takes back the block the OS puts on a signal while its handler runs, and this handler runs at a call port, in no OS handler (S13SIGOS; row in test_trace1d.jl); without
# `initOSSignals!` the unblocked signal would have the OS's default action, the end of the process. `ResetTty` is src/os/pl-os.jl's, and `Sreset` takes the process's streams as arguments. `PL_rethrow()` (a `longjmp` to `LD->exception.throw_environment`)
# is not made: the exception of the unwinding call stays pending and the handler returns, as the `PL_throw` family of this kernel does. `getpid()` is `Libc.getpid()`.
# `pl_break()` is `pl_break(gd, ld)` and `pl_trace()` is `pl_trace(ld)`. `save_backtrace`/`print_backtrace_named` are the fallbacks of src/os/pl-cstack.jl.
# `#ifdef O_DEBUGGER` (the `g` and `t` keys) holds: the kernel has the debugger.
"""
    interruptHandler(ld, sig)

Read keys from `user_input` and act on them until one ends the interrupt: `a` raises the unwind exception, `b` break, `c` continue, `e` / end of file exit,
`g` the goals (`PL_backtrace(5, PL_BT_USER)`), `s` the C-stack, `p` the process id, `t` trace, `h` / `?` help (pl-trace.c). A signal that is not handled synchronously is made pending
and runs at the next safe point; when it is pending already the interrupt is forced, and only `c`, `p`,
`s` and `e` are safe: `b` and `t` refuse.
"""
function interruptHandler(ld::PL_local_data{T}, sig::Int)::Nothing where {T}
    gd = _query_gd(ld)

    if !_system_initialised(gd)                         # if ( !GD->initialised )
        _fli_stream_text(Serror(ld), "Interrupt during startup. Cannot continue\n")
        PL_halt(gd, ld, 1)
        return nothing
    end

    out = Suser_error(ld)::IOSTREAM                     # Sdout
    firsttime = true                                    # int first = true

    if ld.thread_exit_requested != 0                    # LD->thread.exit_requested
        ex = PL_new_term_ref(ld)
        if PL_unify(
            ld, ex,
            _message_term(
                ld, :unwind,
                _message_term(ld, :thread_exit, _err_atom(ld, mk_sym(T, Symbol("true"))))
            )
        )
            return nothing
        end
    end

    safe = true
    if !ld.signal_is_sync                               # if ( !LD->signal.is_sync )
        if pendingGcSignal(ld, sig)                     # if ( PL_pending(sig) )
            clearGcSignal!(ld, sig)                     # PL_clearsig(sig)
            safe = false
        else
            PL_raise(ld, sig)                           # (reposting as synchronous)
            return nothing
        end
    end

    restoreStandardStreams(ld)
    Sreset(S__getiob(ld)...)                            # Sreset()
    while true                                          # again:
        if safe
            if !printMessage(
                ld,
                :debug,
                _message_term(ld, :interrupt, _err_atom(ld, mk_sym(T, Symbol("begin"))))
            )
                PL_clear_exception(ld)
            end
        else
            if firsttime
                firsttime = false
                PutString(
                    string(
                        "\n",
                        "WARNING: By typing Control-C twice, you have forced an asynchronous\n",
                        "WARNING: interrupt.  Your only SAFE operations are: c(ontinue), p(id),\n",
                        "WARNING: s(stack) and e(xit).  Notably a(abort) often works, but\n",
                        "WARNING: leaves the system in an UNSTABLE state\n\n"
                    ), out
                )
            end
            PutString("Action (h for help) ? ", out)
        end
        ResetTty(ld)                                    # clear pending input -- atoenne --
        c = getSingleChar(ld, Suser_input(ld)::IOSTREAM, false)

        action_a = false
        if c == Int('a')
            PutString("abort\n", out)                       # the echo of the key a
            action_a = true
        elseif c == Int('b')
            PutString("break\n", out)
            if safe
                pl_break(gd, ld)                        # (unblockSignal(sig) first: see the DIVERGES above)
            else
                PutString("Cannot break from forced interrupt\n", out)
            end
            continue                                    # goto again
        elseif c == Int('c')
            if safe
                if !printMessage(
                    ld,
                    :debug,
                    _message_term(ld, :interrupt, _err_atom(ld, mk_sym(T, Symbol("end"))))
                )
                    PL_clear_exception(ld)
                end
            else
                PutString("continue\n", out)
            end
            return nothing
        elseif c == 4 || c == EOF || c == Int('e')
            c == Int('e') || PutString("EOF: ", out)    # case 04: case EOF: falls into case 'e'
            if exitFromDebugger(ld, "", 4) == PL_TRACE_ACTION_ABORT
                action_a = true
            else
                return nothing
            end
        elseif c == Int('g')
            PutString("goals\n", out)
            PL_backtrace(ld, 5, PL_BT_USER)
            continue
        elseif c == Int('s')
            save_backtrace("INT")
            print_backtrace_named(ld, "INT")
            continue
        elseif c == Int('p')
            PutString(string("PID: ", Libc.getpid(), "\n"), out)
            continue
        elseif c == Int('h') || c == Int('?')
            helpInterrupt(ld)
            continue
        elseif c == Int('t')
            if safe
                PutString("trace\n", out)
                if !printMessage(
                    ld,
                    :debug,
                    _message_term(ld, :interrupt, _err_atom(ld, mk_sym(T, :trace)))
                )
                    PL_clear_exception(ld)
                end
                pl_trace(ld)
                return nothing
            else
                PutString("Cannot start tracer from forced interrupt\n", out)
                continue
            end
        else
            PutString("Unknown option (h for help)\n", out)
            continue
        end

        if action_a                                     # action_a:
            abortProlog(ld)                             # (PL_rethrow() of an unsafe `a`: see the DIVERGES above)
            return nothing
        end
    end
end

# PORT: pl-trace.c PL_interrupt
# DIVERGES: the engine is the argument.
"The interrupt entry (pl-trace.c `PL_interrupt`): run the interrupt handler for `sig`."
function PL_interrupt(ld::PL_local_data{T}, sig::Int)::Nothing where {T}
    interruptHandler(ld, sig)
    return nothing
end

# PORT: pl-trace.c prolog_interrupt as pl_prolog_interrupt0_va
# (PRED_IMPL("prolog_interrupt", 0, prolog_interrupt, PL_FA_NOTRACE))
# DIVERGES: `PL_exception(0)` is `PL_exception(ld, 0)`. Registered in `PL_predicates_from_trace` below (pl-trace.c:2839), `PL_FA_NOTRACE`, in the `system` module.
"`prolog_interrupt/0`: run the interrupt handler for signal 2; fails when it left an exception pending (pl-trace.c)."
function pl_prolog_interrupt0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    PL_interrupt(ld, 2)
    return PL_exception(ld, 0) == 0 ? FTRUE : FFALSE
end

# (the table follows the entries it names: a `const` tuple reads the functions when it is evaluated)
# PORT: pl-trace.c BeginPredDefs as PL_predicates_from_trace
# DIVERGES: upstream's table is pl-trace.c:2834-2840; every entry takes the variable-argument convention.
# It sits after the last function it names (`pl_prolog_interrupt0_va`, since TRACE1E).
"pl-trace.c's registration table (`BeginPredDefs(trace)`): the ported entries."
const PL_predicates_from_trace = (
    PL_extension("prolog_current_choice", 1, pl_prolog_current_choice1_va, PL_FA_VARARGS),
    PL_extension(                                   # (pl-trace.c:2706 at the pin 18168e62, since DBG1's first piece)
        "prolog_frame_attribute", 3, pl_prolog_frame_attribute3_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(                                   # (pl-trace.c:2837 at the pin)
        "prolog_choice_attribute", 3, pl_prolog_choice_attribute3_va, PL_FA_VARARGS
    ),
    PL_extension(                                   # (pl-trace.c:2838 at the pin, since LEFTROWS)
        "prolog_skip_level", 2, pl_prolog_skip_level2_va, PL_FA_NOTRACE | PL_FA_VARARGS
    ),
    PL_extension(                                   # (pl-trace.c:2839 at the pin, since TRACE1E)
        "prolog_interrupt", 0, pl_prolog_interrupt0_va, PL_FA_NOTRACE | PL_FA_VARARGS
    )
)

# PORT: pl-trace.c pl_context_t
# DIVERGES: a mutable record (upstream's struct `pl_context` of the C API): `qf` and `fr` are pool indices (0 = NULL), `pc` a `Code`
# or `nothing`, `ld` the engine or `nothing`.
"The cursor of the safe stack walk, `PL_get_context` and `PL_step_context` (pl-trace.c `pl_context_t`)."
mutable struct pl_context_t{T}
    ld::Union{Nothing, PL_local_data{T}}
    qf::Int
    fr::Int
    pc::Union{Nothing, Code{T}}
end

# PORT: pl-trace.c PL_get_context
# DIVERGES: `c` is the first argument's record (the C's out parameter) and `ld` the calling engine (`GET_LD`; `HAS_LD` is always true);
# a query's `registers.pc` of position 0 is NULL.
"Start the walk at the newest query's registers, or at the environment frame (pl-trace.c); only the calling thread's (`thread_id` unused)."
function PL_get_context(
    ld::PL_local_data{T}, c::pl_context_t{T}, thread_id::Int
)::Bool where {T}
    c.ld = ld
    c.qf = ld.query                                     # c->qf = LD->query
    if c.qf != 0 && ld.queries[c.qf].registers_fr != 0
        c.fr = ld.queries[c.qf].registers_fr
    else
        c.fr = ld.environment_frame
    end
    if c.qf != 0 && ld.queries[c.qf].registers_pc.pc != 0
        c.pc = ld.queries[c.qf].registers_pc
    else
        c.pc = nothing
    end
    return true
end

# PORT: pl-trace.c PL_step_context
# DIVERGES: `onStack(local, c->fr)` is "the frame's position lies below `lTop`".
"Step the walk to the parent frame (a query's top frame: the frame that opened the query); false at the end (pl-trace.c)."
function PL_step_context(ld::PL_local_data{T}, c::pl_context_t{T})::Bool where {T}
    if c.fr != 0
        (c.fr <= ld.nframes && ld.frames[c.fr].base < ld.lTop) || return false
        f = ld.frames[c.fr]
        if f.parent != 0
            c.pc = f.programPointer
            c.fr = f.parent
        else
            c.pc = nothing
            c.qf = queryOfFrame(ld, c.fr)
            c.fr = parentFrame(ld, c.fr)
        end
    end
    return c.fr != 0
end

# PORT: pl-trace.c frameAtLevel
# DIVERGES: a frame is an index, 0 = NULL; an empty walk (no frame) is "no frame at level" (the C reads through NULL). The message goes
# to `user_error` (`Sdout`).
"The frame at recursion level `at_depth` on the stack walk, or `frame` itself for level 0; 0 (NULL) when there is none (pl-trace.c)."
function frameAtLevel(
    ld::PL_local_data{T}, frame::Int, at_depth::Int, interactive::Bool
)::Int where {T}
    if at_depth != 0
        ctx = pl_context_t{T}(nothing, 0, 0, nothing)      # pl_context_t ctx
        if PL_get_context(ld, ctx, 0)
            while true
                if ctx.fr != 0 && Int(levelFrame(ld.frames[ctx.fr])) == at_depth
                    return ctx.fr
                end
                PL_step_context(ld, ctx) || break
            end
            if interactive
                PutString("No frame at level $(at_depth)", Suser_error(ld)::IOSTREAM)
            end
            return 0
        end
        return 0
    end
    return frame
end

# PORT: pl-incl.h PL_TRACE_ACTION_NONE
"The tracer's answer to the VM, `PL_TRACE_ACTION_NONE`: no action (pl-incl.h:2903)."
const PL_TRACE_ACTION_NONE = 0
# PORT: pl-incl.h PL_TRACE_ACTION_CONTINUE
"The tracer's answer to the VM: continue (pl-incl.h:2904)."
const PL_TRACE_ACTION_CONTINUE = 1
# PORT: pl-incl.h PL_TRACE_ACTION_RETRY
"The tracer's answer to the VM: retry the frame (pl-incl.h:2905)."
const PL_TRACE_ACTION_RETRY = 2
# PORT: pl-incl.h PL_TRACE_ACTION_FAIL
"The tracer's answer to the VM: fail (pl-incl.h:2906)."
const PL_TRACE_ACTION_FAIL = 3
# PORT: pl-incl.h PL_TRACE_ACTION_IGNORE
"The tracer's answer to the VM: ignore the goal (pl-incl.h:2907)."
const PL_TRACE_ACTION_IGNORE = 4
# PORT: pl-incl.h PL_TRACE_ACTION_AGAIN
"The tracer's answer to the VM: ask again (pl-incl.h:2908)."
const PL_TRACE_ACTION_AGAIN = 5
# PORT: pl-incl.h PL_TRACE_ACTION_ABORT
"The tracer's answer to the VM: unwind the query, for the Prolog interception only (pl-incl.h:2909)."
const PL_TRACE_ACTION_ABORT = 6
# PORT: pl-incl.h PL_TRACE_ACTION_HALT
"The tracer's answer to the VM: halt (pl-incl.h:2910)."
const PL_TRACE_ACTION_HALT = 7
# PORT: pl-incl.h PL_TRACE_ACTION_YIELD
"The tracer's answer to the VM: yield (pl-incl.h:2911)."
const PL_TRACE_ACTION_YIELD = 8

# PORT: pl-thread.h EXIT_REQ_PROCESS
"`thread_exit_requested`: the whole process is asked to exit (pl-thread.h:75)."
const EXIT_REQ_PROCESS = 1
# PORT: pl-thread.h EXIT_REQ_THREAD
"`thread_exit_requested`: this thread is asked to exit (pl-thread.h:76)."
const EXIT_REQ_THREAD = 2

# PORT: pl-trace.c exitFromDebugger
# DIVERGES: the engine is the argument (`GET_LD`); `Sdout` is `Suser_error` (pl-global.h:1080) and the text goes through `PutString`;
# `LD->thread.exit_requested` is `ld.thread_exit_requested` (a field TRACE1A adds); `PL_thread_self()` is the engine's own
# `PL_thread_self(ld)`. `PL_halt` here returns where the process is not ended (a hook cancelled the halt, or the exception route), and
# the `-1` after it is upstream's.
"Leave the debugger on the user's request (`e`, end of input, `halt`): a second thread asks for its own end, else the process halts (pl-trace.c)."
function exitFromDebugger(ld::PL_local_data{T}, msg::String, status::Int)::Int where {T}
    gd = _query_gd(ld)
    if PL_thread_self(ld) > 1 && ld.thread_exit_requested == 0
        PutString(string(msg, "exit session\n"), Suser_error(ld)::IOSTREAM)
        ld.thread_exit_requested = EXIT_REQ_THREAD
        return PL_TRACE_ACTION_ABORT
    end
    PutString(string(msg, "exit (status ", status, ")\n"), Suser_error(ld)::IOSTREAM)
    PL_halt(gd, ld, status)
    return -1
end

# PORT: pl-trace.c setPrintOptions
# DIVERGES: the engine is the argument; the `word t` is what its callers pass, `consInt(n)` (an `Int`) or an atom (`ATOM_write`,
# `ATOM_print`: the `Symbol` of its name); `_PL_put_atomic` is `PL_put_integer` / `PL_put_atom`. `PL_predicate(..., "system")` is
# `lookupProcedure` in the `system` module, creating it as upstream does. Needs `system:'$set_debugger_write_options'/1` of a BOOTED
# database (boot/init.pl); without one the call raises and is dropped, its result being ignored as upstream's.
"Set the debugger's write options through `system:'\$set_debugger_write_options'/1`: an integer is the term depth, an atom `write` or `print` (pl-trace.c)."
function setPrintOptions(ld::PL_local_data{T}, t::Union{Int, Symbol})::Nothing where {T}
    gd = _query_gd(ld)
    fid = PL_open_foreign_frame(ld)
    if fid != 0
        av = PL_new_term_ref(ld)
        pred = lookupProcedure(
            mk_sym(T, Symbol("\$set_debugger_write_options")), 1, MODULE_system(gd)
        )

        if t isa Int
            PL_put_integer(ld, av, t)                   # _PL_put_atomic(av, t) of consInt(n)
        else
            PL_put_atom(ld, av, mk_sym(T, t))           # _PL_put_atomic(av, t) of an atom
        end
        PL_call_predicate(gd, ld, nothing, PL_Q_NODEBUG, pred, av)

        PL_discard_foreign_frame(ld, fid)
    end
    return nothing
end

# PORT: pl-trace.c alternatives
# DIVERGES: a choice point and its frame are indices (0 = NULL); `ch = (Choice)valTermRef(chref)` after the write (the stacks may
# shift) is not needed, but the parent is read after the write, as there. `Suser_error` is the engine's stream.
"Write the frames that have alternatives left, from choice point `ch` outwards, each as a `WFG_CHOICE` line on `user_error` (pl-trace.c)."
function alternatives(ld::PL_local_data{T}, ch::Int)::Nothing where {T}
    while ch != 0
        c = ld.choices[ch]
        if c.type != CHP_DEBUG
            if isDebugFrame(ld, c.frame, 0) || SYSTEM_MODE(ld)
                writeFrameGoal(
                    ld, Suser_error(ld)::IOSTREAM, c.frame, ch, nothing, WFG_CHOICE
                )
            end
        end
        ch = ld.choices[ch].parent
    end
    return nothing
end

# PORT: pl-trace.c messageToString
# DIVERGES: the engine is the argument; the text is a `String` (UTF-8) or `nothing` for upstream's NULL (also for a text with a code
# above 255, which `PL_get_chars` without a `REP_*` flag refuses); the `BUF_STACK` buffer of upstream outlives the foreign frame, a
# `String` is its own. `PL_predicate("message_to_string", 2, "$messages")` is `lookupProcedure` in
# the `$messages` module. Needs `$messages:message_to_string/2` of a BOOTED database (boot/messages.pl); without one the call raises
# and the answer is `nothing`.
"The text `\$messages:message_to_string/2` makes of the message term `msg`, or `nothing` when it fails (pl-trace.c)."
function messageToString(
    ld::PL_local_data{T}, msg::term_t
)::Union{Nothing, String} where {T}
    gd = _query_gd(ld)
    fid = PL_open_foreign_frame(ld)
    if fid != 0
        av = PL_new_term_refs(ld, 2)
        pred = lookupProcedure(
            mk_sym(T, :message_to_string), 2,
            lookupModule(gd, mk_sym(T, Symbol("\$messages")))
        )
        s = nothing

        PL_put_term(ld, av, msg)
        if PL_call_predicate(gd, ld, MODULE_system(gd), PL_Q_NODEBUG, pred, av)
            txt = PL_get_text(ld, av + 1, CVT_ALL)
            if txt !== nothing &&
                PL_mb_text(txt, REP_UTF8) &&
                nul_terminated_text(ld, av + 1, txt, CVT_ALL)
                s = String(copy(txt.text))
                any(>('\u00ff'), s) && (s = nothing)         # ISO Latin-1 only: PL_get_chars with no REP_* flag
            end
        end
        PL_discard_foreign_frame(ld, fid)
        return s
    end
    return nothing
end

# PORT: pl-trace.c exceptionDetails
# DIVERGES: the engine is the argument; `Sdout` is `Suser_error`, `Suser_output` the engine's stream; the `%s` of a NULL message is
# glibc's `(null)`; the result is a `Bool` (upstream's `int` 0 or 1).
"Print the pending exception's term, quoted, and its message on `user_error` (pl-trace.c): the tracer's `D` command."
function exceptionDetails(ld::PL_local_data{T})::Bool where {T}
    gd = _query_gd(ld)
    except = ld.exception_pending
    cid = PL_open_foreign_frame(ld)
    if cid != 0
        out = Suser_error(ld)::IOSTREAM

        Sflush(Suser_output(ld)::IOSTREAM)              # make sure to stay in sync
        PutString("\tException term: ", out)
        rc = PL_write_term(gd, ld, out, except, 1200, PL_WRT_QUOTED)
        s = messageToString(ld, except)
        PutString(string("\n\t       Message: ", s === nothing ? "(null)" : s, "\n"), out)

        PL_discard_foreign_frame(ld, cid)
        return rc
    end
    return false
end

# PORT: pl-trace.c listGoal
# DIVERGES: the frame is an index, so the term reference `fref` that follows it over a shift is not needed; `Scurout = Sdout` is the
# engine's current-output slot set to `Suser_error` (as `PL_write_term3` in src/pl-write.jl does it). `PL_predicate("$prolog_list_goal",
# 1, "system")` is `lookupProcedure` in `system`. Needs `system:'$prolog_list_goal'/1` of a BOOTED database (boot/init.pl).
"List the source of the goal of `frame` to `user_error` through `system:'\$prolog_list_goal'/1` (pl-trace.c): the tracer's `L` command."
function listGoal(ld::PL_local_data{T}, frame::Int)::Bool where {T}
    gd = _query_gd(ld)
    cid = PL_open_foreign_frame(ld)
    if cid != 0
        goal = PL_new_term_ref(ld)
        pred = lookupProcedure(
            mk_sym(T, Symbol("\$prolog_list_goal")), 1, MODULE_system(gd)
        )
        old = Scurout(ld)

        ld.IO_streams[SNO_CURRENT_OUTPUT + 1] = Suser_error(ld)     # Scurout = Sdout
        rc =
            put_frame_goal(ld, goal, frame) &&
            PL_call_predicate(gd, ld, MODULE_system(gd), PL_Q_NODEBUG, pred, goal)
        ld.IO_streams[SNO_CURRENT_OUTPUT + 1] = old                 # Scurout = old

        PL_discard_foreign_frame(ld, cid)
        return rc
    end
    return false
end

# PORT: pl-trace.c saveGoal
# DIVERGES: the engine is the argument; the frame is an index (0 = NULL); `ATOM_saved_goals` is the word of the atom `saved_goals`;
# `Sdout` is `Suser_error`; no term reference of `PL_new_term_ref` is NULL, but the test is kept.
"Record the goal of the frame at `at_depth` (or `frame` for 0) under the key `saved_goals`, telling the user when `interactive` (pl-trace.c)."
function saveGoal(
    ld::PL_local_data{T}, frame::Int, at_depth::Int, interactive::Bool
)::Bool where {T}
    out = Suser_error(ld)::IOSTREAM
    rc = false

    frame = frameAtLevel(ld, frame, at_depth, interactive)
    frame == 0 && return false

    fid = PL_open_foreign_frame(ld)
    if fid != 0
        goal = PL_new_term_ref(ld)
        if goal != 0 && put_frame_goal(ld, goal, frame) &&
            PL_record_az(ld, _atom_word!(ld, mk_sym(T, :saved_goals)), goal, 0, RECORDA)
            if interactive
                PutString("\nRecorded goal to key `saved_goals`\n", out)
            end
            rc = true
        end

        PL_discard_foreign_frame(ld, fid)
    end

    if !rc
        PutString("\nFailed to save goal\n", out)
    end

    return rc
end

# PORT: pl-trace.c canUnifyTermWithGoal
# DIVERGES: the engine is the argument and the frame an index into `ld.frames` (0 = NULL), so the term reference `frref` that follows
# the frame over a stack shift is not needed (`fr = valTermRef(frref)` is the same index); the argument cells are LOCATIONS
# (`-(argFrameP(base, i) + 1)` of the frame's argument, `valPtr(word) + 1 + i` of the copy's) and `can_unify` is `can_unify_cells`. The goal is
# `find.name` / `find.functor` / `find.term` (see `find_data`); a functor is `(name, arity)`, compared with the predicate's `functor_name`
# (the name's `sym_key`) and `arity`. `LD->trace.find` is read as upstream does, without a NULL test (the callers test it): a
# search without a specification is a `TypeError` here. The `assert(0)` of an unknown type is an `error`.
"Whether the goal of `fr` satisfies the `/` search: any goal, a name, or a goal whose arguments can be unified with the recorded term's (pl-trace.c)."
function canUnifyTermWithGoal(ld::PL_local_data{T}, fr::Int)::Bool where {T}
    find = ld.trace_find::find_data{T}
    def = ld.frames[fr].predicate::Definition{T}

    if find.type == TRACE_FIND_ANY
        return true
    elseif find.type == TRACE_FIND_NAME
        return sym_key(find.name::T) == def.functor_name    # find->goal.name == fr->predicate->functor->name
    elseif find.type == TRACE_FIND_TERM
        fn = find.functor::Tuple{T, Int}
        if sym_key(fn[1]) == def.functor_name && fn[2] == def.arity    # goal.term.functor == functor->functor
            base = ld.frames[fr].base
            arity = def.arity

            cid = PL_open_foreign_frame(ld)
            if cid != 0
                t = PL_new_term_ref(ld)
                rval = true

                if !copyRecordToGlobal(ld, t, find.term::record{T}, ALLOW_GC | ALLOW_SHIFT)
                    PL_discard_foreign_frame(ld, cid)
                    return false
                end
                for i in 0:(arity - 1)
                    _, w, _ = _deref_loc(ld, -(t + 1))      # a = valTermRef(t); deRef(a)
                    a = valPtr(w) + 1 + i                   # a = argTermP(*a, i)
                    b = -(argFrameP(base, i) + 1)           # b = argFrameP(fr, i)

                    if !can_unify_cells(ld, a, b, 0)
                        rval = false
                        break
                    end
                end

                PL_discard_foreign_frame(ld, cid)
                return rval
            end
        end

        return false
    end
    error("canUnifyTermWithGoal: unknown search type ", find.type)  # default: assert(0); return false
end

# PORT: pl-trace.c keep_searching
# DIVERGES: the engine is the argument and the frame an index; `DEBUG(2, ...)` (a trace of the search) is left out.
"Whether the tracer keeps running past the port of `frame`: a search is on and the goal does not satisfy it yet; it stops searching at the goal that does (pl-trace.c)."
function keep_searching(ld::PL_local_data{T}, port::Int, frame::Int)::Bool where {T}
    find = ld.trace_find
    if find !== nothing && find.searching
        if (port & find.port) != 0
            if canUnifyTermWithGoal(ld, frame)
                find.searching = false              # Got you
                return false
            end
            return true
        else
            return true
        end
    end

    return false
end

# PORT: pl-trace.c setupFind
# DIVERGES: the engine is the argument; `buf` is the command's text (a `String` read as ISO Latin-1 bytes, as `PL_chars_to_term` reads
# `const char *`); `Sdout` is `Suser_error`. The goal is read into `find.name` / `find.functor` / `find.term` (see `find_data`).
# `compileTermToHeap` makes the record without failing here, so upstream's "no memory to safe find target" branch has nothing to
# reach and is left out. The error return of a goal that is no atom and no compound discards the foreign frame first (upstream af9e2e7e
# returns with it still open). `DEBUG(2, ...)` is left out.
"Read the tracer's `/` command: the ports (`c e r f u a`) and the goal to find, and start searching; false (with a message) for a bad specification (pl-trace.c)."
function setupFind(ld::PL_local_data{T}, buf::String)::Bool where {T}
    out = Suser_error(ld)::IOSTREAM
    bytes = Vector{UInt8}(codeunits(buf))
    n = length(bytes)
    port = 0

    s = 1
    while s <= n && isBlank(Int(bytes[s]))              # Skip blanks
        s += 1
    end
    if s > n                                            # No specification: repeat
        find = ld.trace_find
        if find === nothing || find.port == 0
            PutString("[No previous search]\n", out)
            return false
        end
        find.searching = true
        return true
    end
    while s <= n && !isBlank(Int(bytes[s]))             # Parse the port specification
        c = Char(bytes[s])
        if c == 'c'
            port |= CALL_PORT
        elseif c == 'e'
            port |= EXIT_PORT
        elseif c == 'r'
            port |= REDO_PORT
        elseif c == 'f'
            port |= FAIL_PORT
        elseif c == 'u'
            port |= UNIFY_PORT
        elseif c == 'a'
            port |= CALL_PORT | REDO_PORT | FAIL_PORT | EXIT_PORT | UNIFY_PORT
        else
            PutString("[Illegal port specification]\n", out)
            return false
        end
        s += 1
    end
    while s <= n && isBlank(Int(bytes[s]))              # Skip blanks
        s += 1
    end

    text = s > n ? UInt8[UInt8('_')] : bytes[s:n]       # Nothing is a variable

    cid = PL_open_foreign_frame(ld)
    t = PL_new_term_ref(ld)

    find = ld.trace_find
    if find === nothing
        find = ld.trace_find = find_data{T}()           # find = LD->trace.find = allocHeapOrHalt(sizeof(find_data))
    end

    if !PL_chars_to_term(ld, text, t)
        PL_discard_foreign_frame(ld, cid)
        return false
    end

    if find.type == TRACE_FIND_TERM && find.term !== nothing
        freeRecord(ld, find.term::record{T})
    end

    if PL_is_variable(ld, t)
        find.type = TRACE_FIND_ANY
    elseif (name = PL_get_atom(ld, t)) !== nothing
        find.name = name
        find.type = TRACE_FIND_NAME
    elseif (functor = PL_get_functor(ld, t)) !== nothing
        find.functor = functor
        find.term = compileTermToHeap(ld, t, UInt32(0))
        find.type = TRACE_FIND_TERM
    else
        PutString("[Illegal goal specification]\n", out)
        PL_discard_foreign_frame(ld, cid)
        return false
    end

    find.port = port
    find.searching = true

    PL_discard_foreign_frame(ld, cid)
    return true
end

# Not in pl-trace.c: byte `i` (1-based) of the command's text as an `Int`, 0 (EOS) past its end.
@inline _cmd_at(bytes::Vector{UInt8}, i::Int)::Int = i <= length(bytes) ? Int(bytes[i]) : 0

# Not in pl-trace.c: libc's `strtol(bytes[s:end], &e, 10)` for a text that starts at a digit or a sign and a digit (the caller tested):
# the value (clamped at `typemin`/`typemax` of `Int` as `strtol` clamps at LONG_MIN/LONG_MAX) and the index of the first byte not read.
function _trace_strtol(bytes::Vector{UInt8}, s::Int)::Tuple{Int, Int}
    n = length(bytes)
    neg = false
    if s <= n && bytes[s] == UInt8('-')
        neg = true
        s += 1
    elseif s <= n && bytes[s] == UInt8('+')
        s += 1
    end
    v = 0
    sat = false
    while s <= n && UInt8('0') <= bytes[s] <= UInt8('9')
        d = Int(bytes[s] - UInt8('0'))
        if !sat
            if v > (typemax(Int) - d) ÷ 10
                sat = true
            else
                v = v * 10 + d
            end
        end
        s += 1
    end
    sat && return (neg ? typemin(Int) : typemax(Int), s)
    return (neg ? -v : v, s)
end

# Not in pl-trace.c: the macro `FeedBack(msg)` of traceAction: with `interactive`, `msg` for a one-key command, else a newline.
function _trace_feedback(
    out::IOSTREAM, interactive::Bool, multi::Bool, msg::String
)::Nothing
    if interactive
        PutString(multi ? "\n" : msg, out)
    end
    return nothing
end

# Not in pl-trace.c: the macro `Warn(msg)` of traceAction: `msg` on `Sdout` with `interactive`, else `warning(msg)`.
function _trace_warn(
    ld::PL_local_data{T}, out::IOSTREAM, interactive::Bool, msg::String
)::Nothing where {T}
    if interactive
        PutString(msg, out)
    else
        warning(_query_gd(ld), ld, msg)
    end
    return nothing
end

# PORT: pl-trace.c traceAction
# (swipl-devel af9e2e7e, src/pl-trace.c:724-885; at the pin 18168e629eab the same text but for the `/` case, which there has no term reference
# to the frame around `setupFind`)
# DIVERGES: the engine is the argument, `frame` and `bfr` are pool indices (`bfr` 0 = NULL) and `cmd` is a `String`, read as bytes
# (the C `const char *`; a NUL ends it as it ends the C string); `Sdout` is `Suser_error`; the macros `FeedBack`/`Warn` are
# `_trace_feedback`/`_trace_warn`, `strtol` is `_trace_strtol`. The input seam is upstream's own: `traceAction` receives the line,
# `tracePort` reads it from `Suser_input`. `debugstatus.retryFrame = consTermRef(fr)` is the frame index (`debugstatus_retryFrame`).
# The `D` command is `#ifdef O_DEBUG`, which the kernel's build leaves out (as helpTrace's table): `D` is an unknown option.
# `frame = (LocalFrame)valTermRef(fref)` after `setupFind` (the stacks may shift) is not needed. `PL_backtrace(.., (int)num_arg, ..)`
# is `num_arg % Int32`. `pl_break` returns its answer, which is not read, as upstream.
"""
    traceAction(ld, cmd, port, frame, bfr, interactive) -> Int

Run the tracer command `cmd` (a key, or a count and a key, or `/` and a search) at `port` of `frame` with choice point `bfr` and
answer the `PL_TRACE_ACTION_*` the tracer goes on with; `interactive` for a terminal that echoes the answer (pl-trace.c).
"""
function traceAction(
    ld::PL_local_data{T}, cmd::String, port::Int, frame::Int, bfr::Int, interactive::Bool
)::Int where {T}
    gd = _query_gd(ld)
    out = Suser_error(ld)::IOSTREAM
    bytes = Vector{UInt8}(codeunits(cmd))
    nul = findfirst(==(0x00), bytes)
    nul === nothing || resize!(bytes, nul - 1)          # a NUL ends the C string

    num_arg = 0                                         # numeric argument
    def_arg = true                                      # arg is default
    s = 1
    multi = _cmd_at(bytes, 2) != 0                      # cmd[1] != EOS

    if _cmd_at(bytes, 1) != 0 && multi                  # not a single key
        while _cmd_at(bytes, s) != 0 && isBlank(_cmd_at(bytes, s))
            s += 1
        end
        c0 = _cmd_at(bytes, s)
        c1 = _cmd_at(bytes, s + 1)
        if isDigit(c0) || (c0 == Int('-') && c1 != 0 && isDigit(c1))
            num_arg, s = _trace_strtol(bytes, s)
            while isBlank(_cmd_at(bytes, s))
                s += 1
            end
            def_arg = false
        else
            num_arg = 0
        end
    end

    c = _cmd_at(bytes, s)
    if c == Int('a')
        _trace_feedback(out, interactive, multi, "abort\n")
        return PL_TRACE_ACTION_ABORT
    elseif c == Int('b')
        _trace_feedback(out, interactive, multi, "break\n")
        pl_break(gd, ld)
        return PL_TRACE_ACTION_AGAIN
    elseif c == Int('/')
        _trace_feedback(out, interactive, multi, "/")
        Sflush(out)
        if setupFind(ld, String(bytes[(s + 1):end]))
            ld.frames[frame].flags &= ~FR_SKIPPED       # clear(frame, FR_SKIPPED)
            return PL_TRACE_ACTION_CONTINUE
        end
        return PL_TRACE_ACTION_AGAIN
    elseif c == Int('.')
        find = ld.trace_find
        if find !== nothing && find.type != TRACE_FIND_NONE
            _trace_feedback(out, interactive, multi, "repeat search\n")
            find.searching = true
            ld.frames[frame].flags &= ~FR_SKIPPED       # clear(frame, FR_SKIPPED)
            return PL_TRACE_ACTION_CONTINUE
        else
            _trace_warn(ld, out, interactive, "No previous search\n")
        end
        return PL_TRACE_ACTION_AGAIN
    elseif c == 0 || c == Int(' ') || c == Int('\n') || c == Int('\r') || c == Int('c')
        _trace_feedback(out, interactive, multi, "creep\n")
        if (port & EXIT_PORT) == 0
            ld.frames[frame].flags &= ~FR_SKIPPED       # clear(frame, FR_SKIPPED)
        end
        return PL_TRACE_ACTION_CONTINUE
    elseif c == 0x04 || c == Int('e')
        c == 0x04 && _trace_feedback(out, interactive, multi, "EOF: ")      # case '\04': FeedBack("EOF: "); falls into 'e'
        return exitFromDebugger(ld, "", 4)
    elseif c == Int('f')
        _trace_feedback(out, interactive, multi, "fail\n")
        return PL_TRACE_ACTION_FAIL
    elseif c == Int('i')
        if (port & (CALL_PORT | REDO_PORT | FAIL_PORT)) != 0
            _trace_feedback(out, interactive, multi, "ignore\n")
            return PL_TRACE_ACTION_IGNORE
        else
            _trace_warn(ld, out, interactive, "Can't ignore goal at this port\n")
        end
        return PL_TRACE_ACTION_CONTINUE
    elseif c == Int('r')
        if !def_arg || (port & (REDO_PORT | FAIL_PORT | EXIT_PORT | EXCEPTION_PORT)) != 0
            fr = frameAtLevel(ld, frame, def_arg ? 0 : num_arg, interactive)
            if fr != 0
                if interactive
                    f = ld.frames[fr]
                    PutString(
                        string(
                            "retry\nretry ",
                            _autoload_predicate_name(gd, f.predicate::Definition{T}),
                            " at level ", Int(levelFrame(f)), "\n"
                        ),
                        out
                    )
                end
                ld.debugstatus_retryFrame = fr          # debugstatus.retryFrame = consTermRef(fr)
                return PL_TRACE_ACTION_RETRY
            else
                return PL_TRACE_ACTION_CONTINUE
            end
        else
            _trace_warn(ld, out, interactive, "Can't retry at this port\n")
        end
        return PL_TRACE_ACTION_CONTINUE
    elseif c == Int('s')
        if (port & (CALL_PORT | REDO_PORT)) != 0
            _trace_feedback(out, interactive, multi, "skip\n")
            ld.frames[frame].flags |= FR_SKIPPED        # set(frame, FR_SKIPPED)
            ld.debugstatus_skiplevel = UInt(levelFrame(ld.frames[frame]))
        else
            _trace_feedback(out, interactive, multi, "creep\n")
        end
        return PL_TRACE_ACTION_CONTINUE
    elseif c == Int('u')
        _trace_feedback(out, interactive, multi, "up\n")
        ld.debugstatus_skiplevel = UInt(levelFrame(ld.frames[frame])) - UInt(1)
        return PL_TRACE_ACTION_CONTINUE
    elseif c == Int('d')
        _trace_feedback(out, interactive, multi, "depth\n")
        setPrintOptions(ld, def_arg ? 10 : num_arg)
        return PL_TRACE_ACTION_AGAIN
    elseif c == Int('w')
        _trace_feedback(out, interactive, multi, "write\n")
        setPrintOptions(ld, :write)
        return PL_TRACE_ACTION_AGAIN
    elseif c == Int('p')
        _trace_feedback(out, interactive, multi, "print\n")
        setPrintOptions(ld, :print)
        return PL_TRACE_ACTION_AGAIN
    elseif c == Int('l')
        _trace_feedback(out, interactive, multi, "leap\n")
        tracemode(ld, false, nothing)
        return PL_TRACE_ACTION_CONTINUE
    elseif c == Int('n')
        _trace_feedback(out, interactive, multi, "no debug\n")
        tracemode(ld, false, nothing)
        debugmode(ld, false, nothing, UInt32(0))
        return PL_TRACE_ACTION_CONTINUE
    elseif c == Int('g')
        _trace_feedback(out, interactive, multi, "goals\n")
        PL_backtrace(ld, def_arg ? 5 : Int(num_arg % Int32), PL_BT_USER)
        return PL_TRACE_ACTION_AGAIN
    elseif c == Int('A')
        _trace_feedback(out, interactive, multi, "alternatives\n")
        alternatives(ld, bfr)
        return PL_TRACE_ACTION_AGAIN
    elseif c == Int('C')
        ld.debugstatus_showContext = !ld.debugstatus_showContext    # showContext = 1 - showContext
        if ld.debugstatus_showContext
            _trace_feedback(out, interactive, multi, "Show context\n")
        else
            _trace_feedback(out, interactive, multi, "No show context\n")
        end
        return PL_TRACE_ACTION_AGAIN
    elseif c == Int('m')
        _trace_feedback(out, interactive, multi, "Exception details\n")
        if (port & EXCEPTION_PORT) != 0
            exceptionDetails(ld)
        else
            _trace_warn(ld, out, interactive, "No exception\n")
        end
        return PL_TRACE_ACTION_AGAIN
    elseif c == Int('L')
        _trace_feedback(out, interactive, multi, "Listing\n")
        listGoal(ld, frame)
        return PL_TRACE_ACTION_AGAIN
    elseif c == Int('S')
        _trace_feedback(out, interactive, multi, "Save goal")
        saveGoal(ld, frame, def_arg ? 0 : num_arg, interactive)
        return PL_TRACE_ACTION_AGAIN
    elseif c == Int('+')
        _trace_feedback(out, interactive, multi, "spy\n")
        def = ld.frames[frame].predicate::Definition{T}
        set(def, SPY_ME)
        return PL_TRACE_ACTION_AGAIN
    elseif c == Int('-')
        _trace_feedback(out, interactive, multi, "no spy\n")
        def = ld.frames[frame].predicate::Definition{T}
        clear(def, SPY_ME)
        return PL_TRACE_ACTION_AGAIN
    elseif c == Int('?') || c == Int('h')
        helpTrace(ld)
        return PL_TRACE_ACTION_AGAIN
    end
    _trace_warn(ld, out, interactive, "Unknown option (h for help)\n")
    return PL_TRACE_ACTION_AGAIN
end

# Not in pl-trace.c: whether the atom `a` is the atom named `name` (the C compares with `ATOM_continue` and the like).
# `a` may be a leaf type of the implementation (alt: AltSym): the term type comes from the engine
_trace_atom_is(ld::PL_local_data{T}, a, name::Symbol) where {T} =
    sym_key(a) == sym_key(mk_sym(T, name))

# PORT: pl-trace.c process_trace_action
# (swipl-devel af9e2e7e, src/pl-trace.c:1514-1602; the same text at the pin 18168e629eab)
# DIVERGES: the engine is the argument; `frame` is a pool index and `consTermRef(frame)` is the index itself (`debugstatus_retryFrame`);
# `nodebugp` is a `Ref{Bool}`; the result is an `Int` (upstream's `char`); `PL_warning(..)` is `PL_warningX(gd, ld, text)` with the
# text built here; `ATOM_continue` and the like are compared through `sym_key`; `PL_get_arg(1, ..)` is `_PL_get_arg`
# (the arity is 1 here). The frame term `none` (`PL_get_frame` answers frame NULL) is a bad frame.
"""
    process_trace_action(ld, frame, port, action, nodebugp) -> Int

The `PL_TRACE_ACTION_*` for the answer `action` (a term reference) of `user:prolog_trace_interception/4`: one of the atoms of the
branches below (`continue`, `creep`, `nodebug`, `leap`, `fail`, `skip`, `up`, `retry`, `ignore`, `halt`, and the one that ends the goal)
or `retry(Frame)` / `skip(Frame)`; sets `nodebugp[]` for `nodebug` (pl-trace.c).
"""
function process_trace_action(
    ld::PL_local_data{T},
    frame::Int,
    port::Int,
    action::term_t,
    nodebugp::Base.RefValue{Bool}
)::Int where {T}
    gd = _query_gd(ld)
    a = PL_get_atom(ld, action)
    if a !== nothing
        if _trace_atom_is(ld, a, :continue) || _trace_atom_is(ld, a, :creep)
            ld.debugstatus_tracing = true
            return PL_TRACE_ACTION_CONTINUE
        elseif _trace_atom_is(ld, a, :nodebug)
            nodebugp[] = true
            return PL_TRACE_ACTION_CONTINUE
        elseif _trace_atom_is(ld, a, :leap)
            tracemode(ld, false, nothing)
            return PL_TRACE_ACTION_CONTINUE
        elseif _trace_atom_is(ld, a, :fail)
            return PL_TRACE_ACTION_FAIL
        elseif _trace_atom_is(ld, a, :skip)
            if (port & (CALL_PORT | REDO_PORT)) != 0
                ld.debugstatus_skiplevel = UInt(levelFrame(ld.frames[frame]))
                ld.frames[frame].flags |= FR_SKIPPED            # set(frame, FR_SKIPPED)
            end
            return PL_TRACE_ACTION_CONTINUE
        elseif _trace_atom_is(ld, a, :up)
            ld.debugstatus_skiplevel = UInt(levelFrame(ld.frames[frame])) - UInt(1)
            parent = ld.frames[frame].parent
            if parent != 0
                ld.frames[parent].flags |= FR_SKIPPED           # set(frame->parent, FR_SKIPPED)
            end
            return PL_TRACE_ACTION_CONTINUE
        elseif _trace_atom_is(ld, a, :retry)
            ld.debugstatus_retryFrame = frame                   # debugstatus.retryFrame = consTermRef(frame)
            return PL_TRACE_ACTION_RETRY
        elseif _trace_atom_is(ld, a, :ignore)
            return PL_TRACE_ACTION_IGNORE
        elseif _trace_atom_is(ld, a, Symbol("abort"))
            if PL_exception(ld, 0) == 0
                abortProlog(ld)
            end
            return PL_TRACE_ACTION_ABORT
        elseif _trace_atom_is(ld, a, :halt)
            return PL_TRACE_ACTION_HALT
        else
            PL_warningX(gd, ld, string("Unknown trace action: ", _message_text(a)))
            return PL_TRACE_ACTION_CONTINUE
        end
    elseif (na = PL_get_name_arity(ld, action)) !== nothing && na[2] == 1
        name = na[1]
        arg = PL_new_term_ref(ld)
        fr = frame
        ok = false
        if _PL_get_arg(ld, 1, action, arg)
            ok, fr1 = PL_get_frame(ld, arg)
            ok = ok && fr1 != 0                                 # a `none` frame is a bad frame
            ok && (fr = fr1)
        end
        if !ok
            PL_warningX(gd, ld, "prolog_trace_interception/4: bad frame")
            fr = frame
        end

        if _trace_atom_is(ld, name, :retry)
            ld.debugstatus_retryFrame = fr                      # debugstatus.retryFrame = consTermRef(fr)
            return PL_TRACE_ACTION_RETRY
        elseif _trace_atom_is(ld, name, :skip)
            ld.debugstatus_skiplevel = UInt(levelFrame(ld.frames[fr]))
            ld.frames[fr].flags |= FR_SKIPPED                   # set(fr, FR_SKIPPED)
            return PL_TRACE_ACTION_CONTINUE
        else
            PL_warningX(gd, ld, "Unknown trace action")
            return PL_TRACE_ACTION_CONTINUE
        end
    end
    PL_warningX(gd, ld, "Unknown trace action")
    return PL_TRACE_ACTION_CONTINUE
end

# PORT: pl-trace.c traceInterception
# (swipl-devel af9e2e7e, src/pl-trace.c:1604-1685; the same text at the pin 18168e629eab)
# DIVERGES: the engine is the argument; `frame` and `bfr` are pool indices (`bfr` 0 = `none`), `PC` a `Code` or `nothing`;
# `_PL_predicate("prolog_trace_interception", 4, "user", &GD->procedures.prolog_trace_interception4)` is `lookupProcedure` in `user`
# at each call (no cached field; it makes the procedure as `_PL_predicate` does); `impl.any.defined` is
# `_impl_any_defined`; the stacks never shift, so
# `SAVE_PTRS()`/`RESTORE_PTRS()` are not needed; `goto out` is the nesting; the result is -1 for "use the built-in tracer".
"""
    traceInterception(ld, frame, bfr, port, PC) -> Int

Ask `user:prolog_trace_interception/4` (port, frame, choice point, action) what to do at `port` of `frame`: the `PL_TRACE_ACTION_*` of its
answer, or -1 where the predicate is undefined or the built-in tracer is to run (pl-trace.c).
"""
function traceInterception(
    ld::PL_local_data{T}, frame::Int, bfr::Int, port::Int, PC::Union{Nothing, Code{T}}
)::Int where {T}
    gd = _query_gd(ld)
    rval = -1                                           # Use built-in C debugger
    nodebug = Ref(false)

    proc = lookupProcedure(mk_sym(T, :prolog_trace_interception), 4, MODULE_user(gd))
    _impl_any_defined(getProcDefinition(gd, ld, proc)) || return -1

    if !gd.bootsession && gd.debug_level == 0
        qid = 0
        cid = PL_open_foreign_frame(ld)
        if cid != 0
            argv = PL_new_term_refs(ld, 4)

            if put_frame_port(ld, argv, frame, port, PC)
                PL_put_frame(ld, argv + 1, frame)
                PL_put_choice(ld, argv + 2, bfr)
                qid = PL_open_query(
                    gd, ld, MODULE_user(gd), PL_Q_NODEBUG | PL_Q_CATCH_EXCEPTION, proc, argv
                )
                if qid != 0
                    if PL_next_solution(gd, ld, qid) != 0
                        rval = process_trace_action(ld, frame, port, argv + 3, nodebug)
                    else
                        ex = PL_exception(ld, qid)
                        if ex != 0
                            exclass = classify_exception(ld, ex)
                            if exclass == EXCEPT_ABORT
                                rval = PL_TRACE_ACTION_ABORT
                            elseif exclass == EXCEPT_HALT
                                rval = PL_TRACE_ACTION_HALT
                            elseif printMessage(ld, :error, ex)
                                nodebug[] = true
                                rval = PL_TRACE_ACTION_CONTINUE
                            elseif classify_exception(ld, ld.exception_term) >=
                                EXCEPT_TIMEOUT
                                PL_clear_exception(ld)
                                rval = PL_TRACE_ACTION_ABORT
                            else
                                PL_clear_exception(ld)
                                nodebug[] = true
                                rval = PL_TRACE_ACTION_CONTINUE
                            end
                        end
                    end
                end
            end
        end

        if qid != 0                                     # out:
            PL_cut_query(ld, qid)
        end
        if cid != 0
            PL_close_foreign_frame(ld, cid)
        end
        if nodebug[]                                    # Is restored by PL_cut_query()
            tracemode(ld, false, nothing)
            debugmode(ld, false, nothing, UInt32(0))
        end
    end

    return rval
end

# PORT: pl-trace.c PL_set_trace_action
# (pl-trace.c:2801-2817 at the pin 18168e629eab)
# DIVERGES: the engine is the argument (`GET_LD`); `nodebug` is a `Ref{Bool}` as `process_trace_action` takes it.
"""
    PL_set_trace_action(ld, action) -> Bool

Set what the debugger does when the query that returned `PL_S_YIELD_DEBUG` is resumed: `action` is a term as
`user:prolog_trace_interception/4` answers. False if it is no action (pl-trace.c).
"""
function PL_set_trace_action(ld::PL_local_data{T}, action::term_t)::Bool where {T}
    nodebug = Ref(false)
    rc = process_trace_action(
        ld, ld.environment_frame, ld.trace_yield_port, action, nodebug
    )

    if rc >= 0
        clear_skip(ld, ld.trace_yield_port, ld.environment_frame, rc)
        ld.trace_yield_resume_action = rc
        ld.trace_yield_nodebug = nodebug[]
        return true
    end

    return false                                    # But, what to do?
end

# PORT: pl-trace.c PL_get_trace_context
# (pl-trace.c:2819-2827 at the pin 18168e629eab)
# DIVERGES: the engine is the argument (`GET_LD`).
"Make `msg` the term `frame(Frame, Choice, Port, PC)` of the port the current query yielded at for the debugger (pl-trace.c)."
function PL_get_trace_context(ld::PL_local_data{T}, msg::term_t)::Bool where {T}
    frame = ld.environment_frame                    # LocalFrame frame = LD->environment
    pc = ld.queries[ld.query].registers_pc          # Code pc = LD->query->registers.pc

    return put_frame_message(ld, msg, frame, ld.BFR, pc, ld.trace_yield_port)
end

# PORT: pl-trace.c tracePort
# (swipl-devel af9e2e7e, src/pl-trace.c:482-598)
# DIVERGES: the engine is the argument; `frame` and `bfr` are pool indices, `PC` a `Code` or `nothing`; `SAVE_PTRS()`/`RESTORE_PTRS()`
# (term references to the frame and the choice point across calls that shift) are not needed. `Sdin` is `Suser_input`, `Sdout`
# `Suser_error`; the line is read by `readLine` into a byte vector (`buf`), the single key by `getSingleChar` (their DIVERGES
# are theirs: no terminal modes). The branch "We debug using yield" (S13YLD) asks for a current query first: a caller outside every
# query has no `LD->query` here. `DEBUG(MSG_TRACE_PORT, ..)`
# is left out. `classify_exception(LD->exception.pending)` is `ld.exception_pending`.
"""
    tracePort(ld, frame, bfr, port, PC) -> Int

The tracer's decision at `port` of `frame`: `PL_TRACE_ACTION_CONTINUE` where the port is not shown (suspended, no debug frame, not tracing
and no spy point, skipping, not visible, a search goes on); else the answer of `user:prolog_trace_interception/4`, or the built-in tracer's
(it writes the goal, prompts when the port is leashed and reads the command): the `PL_TRACE_ACTION_*` it asks the VM for (pl-trace.c).
"""
function tracePort(
    ld::PL_local_data{T}, frame::Int, bfr::Int, port::Int, PC::Union{Nothing, Code{T}}
)::Int where {T}
    action = PL_TRACE_ACTION_CONTINUE
    f = ld.frames[frame]
    def = f.predicate::Definition{T}
    level = UInt(levelFrame(f))

    if ld.debugstatus_suspendTrace != 0
        return PL_TRACE_ACTION_CONTINUE
    end

    if !isDebugFrame(ld, frame, port) && !SYSTEM_MODE(ld)
        return PL_TRACE_ACTION_CONTINUE
    end

    if port == EXCEPTION_PORT                           # an unwind of the ending class is not traced
        if Int(classify_exception(ld, ld.exception_pending)) >= Int(EXCEPT_ABORT)
            return clear_skip(ld, port, frame, PL_TRACE_ACTION_CONTINUE)
        end
    end

    # not tracing and no spy-point
    if !ld.debugstatus_tracing &&
        ((def.flags & SPY_ME) == 0 || (port & (CUT_PORT | REDO_PORT)) != 0)
        return PL_TRACE_ACTION_CONTINUE
    end
    # skipping
    if ld.debugstatus_skiplevel < level
        return PL_TRACE_ACTION_CONTINUE
    end
    # redo, unify or ! in skipped pred
    if ld.debugstatus_skiplevel == level &&
        (port & (REDO_PORT | CUT_PORT | UNIFY_PORT)) != 0
        return PL_TRACE_ACTION_CONTINUE
    end
    # non-traced predicate
    if (def.flags & TRACE_ME) == 0
        return clear_skip(ld, port, frame, PL_TRACE_ACTION_CONTINUE)
    end
    # wrong port
    if (ld.debugstatus_visible & port) == 0
        return clear_skip(ld, port, frame, PL_TRACE_ACTION_CONTINUE)
    end
    # redo or ! in system predicates
    if (def.flags & HIDE_CHILDS) != 0 && !SYSTEM_MODE(ld) && (port & CUT_PORT) != 0
        return clear_skip(ld, port, frame, PL_TRACE_ACTION_CONTINUE)
    end
    # We are searching
    if keep_searching(ld, port, frame)
        return clear_skip(ld, port, frame, PL_TRACE_ACTION_CONTINUE)
    end
    # We debug using yield
    if ld.query != 0 &&
        (ld.queries[ld.query].flags & (PL_Q_TRACE_WITH_YIELD | PL_Q_ALLOW_YIELD)) ==
        (PL_Q_TRACE_WITH_YIELD | PL_Q_ALLOW_YIELD) &&
        (
            port &
            (CALL_PORT | EXIT_PORT | FAIL_PORT | REDO_PORT | EXCEPTION_PORT | UNIFY_PORT)
        ) != 0
        if ld.trace_yield_resume_action == PL_TRACE_ACTION_NONE
            return PL_TRACE_ACTION_YIELD
        else
            return clear_skip(ld, port, frame, ld.trace_yield_resume_action)
        end
    end

    wstate = saveWakeup(ld, false)
    wstate === nothing && return action

    # Do the Prolog trace interception.
    action = traceInterception(ld, frame, bfr, port, PC)
    if action < 0
        # All failed.  Things now are upto the built-in Prolog tracer.
        out = Suser_error(ld)::IOSTREAM
        inp = Suser_input(ld)::IOSTREAM
        while true                                      # again:
            action = PL_TRACE_ACTION_CONTINUE
            writeFrameGoal(ld, out, frame, bfr, PC, port | WFG_TRACING)

            if (ld.debugstatus_leashing & port) != 0
                tty = truePrologFlag(ld, PLFLAG_TTY_CONTROL)
                ld.debugstatus_skiplevel = SKIP_VERY_DEEP
                ld.debugstatus_tracing = true

                PutString(" ? ", out)
                Sflush(out)
                buf = UInt8[]
                if !tty
                    if !readLine(ld, inp, out, buf)
                        action = exitFromDebugger(ld, "EOF: ", 4)
                        break
                    end
                else
                    c = getSingleChar(ld, inp, false)
                    if c == EOF
                        action = exitFromDebugger(ld, "EOF: ", 4)
                        break
                    end
                    push!(buf, c % UInt8)
                    if isDigit(Int(buf[1])) || buf[1] == UInt8('/') || buf[1] == UInt8('-')
                        PutString(String(copy(buf)), out)
                        readLine(ld, inp, out, buf)
                    end
                end
                action = traceAction(ld, String(copy(buf)), port, frame, bfr, tty)
                action == PL_TRACE_ACTION_AGAIN && continue
            else
                PutString("\n", out)
            end
            break
        end
    end

    restoreWakeup(ld, wstate)                           # out:
    if action == PL_TRACE_ACTION_ABORT
        abortProlog(ld)
    elseif action == PL_TRACE_ACTION_HALT
        exitFromDebugger(ld, "Debugger: ", 0)
    end

    return clear_skip(ld, port, frame, action)
end

# PORT: SWI-Prolog.h PL_BT_SAFE
"`PL_backtrace`'s flag: do not try to print goals (SWI-Prolog.h:1386)."
const PL_BT_SAFE = Int(0x1)
# PORT: SWI-Prolog.h PL_BT_USER
"`PL_backtrace`'s flag: only show user goals (SWI-Prolog.h:1387)."
const PL_BT_USER = Int(0x2)

# ORIGINAL (LB7): the cut a `snprintf` into a `char[len]` makes: at most `len - 1` bytes
function _snprintf_cut(len::Int, s::String)::String
    b = codeunits(s)
    length(b) < len && return s
    return String(b[1:max(len - 1, 0)])
end

# PORT: pl-trace.c PL_describe_context
# DIVERGES: the text is the returned `String` where upstream writes into `buf` of `len` bytes and returns the number printed; each
# `snprintf` there cuts at `len`, here the whole text is cut at `len - 1` bytes (the one cut `snprintf` makes of a `char[len]`). The
# frame is an index (`onStack(local, fr)` is "its position lies below `lTop`", as `PL_step_context`), so the invalid-frame text names the
# index where upstream prints the pointer. A `pc` and the code it points into are `Code`s: "`pc` lies in the supervisor / the clause" is
# "its code vector is that vector" (a position is a 1-based index, so upstream's offset is `pc.pc - 1`); `fr->clause->value.clause` is
# `f.clause.clause`, `clause->code_size` the length of its `codes`, `PROCEDURE_dc_call_prolog->definition` the database's `procedures_dc_call_prolog0`.
"The one-line description of the frame `c` is at, `[Level] name/arity [PC=N in clause K]`, at most `len - 1` bytes (pl-trace.c)."
function PL_describe_context(
    ld::PL_local_data{T}, c::pl_context_t{T}, len::Int
)::String where {T}
    fr = c.fr
    fr == 0 && return ""
    if !(fr <= ld.nframes && ld.frames[fr].base < ld.lTop)
        return _snprintf_cut(len, "<invalid frame reference $(fr)>")
    end
    gd = _query_gd(ld)
    f = ld.frames[fr]
    level = Int(levelFrame(f))
    def = f.predicate
    def === nothing && return _snprintf_cut(len, "[$(level)] <no predicate>")
    head = string("[", level, "] ", _autoload_predicate_name(gd, def), " ")
    pc = c.pc
    if pc !== nothing && pc.codes === def.codes && 1 <= pc.pc <= length(def.codes)
        return _snprintf_cut(len, string(head, "[PC=", pc.pc - 1, " in supervisor]"))
    end
    if (def.flags & P_FOREIGN) == 0
        if f.clause !== nothing
            cl = (f.clause::ClauseRef{T}).clause::Clause{T}
            pcn = -1
            if pc !== nothing && pc.codes === cl.codes && 1 <= pc.pc <= length(cl.codes)
                pcn = pc.pc - 1
            end
            if def === gd.procedures_dc_call_prolog0.definition
                return _snprintf_cut(
                    len, string(head, "[PC=", pcn, " in top query clause]")
                )
            end
            clause_no = clauseNo(ld, cl, gen_t(0))
            return _snprintf_cut(
                len, string(head, "[PC=", pcn, " in clause ", clause_no, "]")
            )
        end
        return _snprintf_cut(len, string(head, "<no clause>"))
    else
        return _snprintf_cut(len, string(head, "<foreign>"))
    end
end

# PORT: pl-trace.c writeFrameGoal
# DIVERGES: the frame, the choice point (0 = NULL) and the PC are the pool's indices and a `Code`: nothing shifts, so upstream's
# `SAVE_PTRS3()`/`RESTORE_PTRS3()` (term references to the frame and the choice point, re-read after every call that may shift the
# stacks) are not needed. `GD->initialised` has no test of its own (outside the boot session `_system_initialised` holds,
# src/pl-init.jl). A failed `saveWakeup` returns false at once
# (it returns `nothing` and there is no state to restore, where upstream's `out:` restores one). `Suser_error = out` is the slot of
# the engine's stream table. The `Sfprintf`s write their text through `PutString`.
"""
    writeFrameGoal(ld, out, frame, bfr, PC, flags) -> Bool

Write the goal of `frame` to `out` as the tracer and the backtrace show it (pl-trace.c): during a collection one short line; when
booted by print_message/2 (`debug` severity, the user_error stream of the engine being `out` meanwhile); else `[^][*]Port(Level) goal`
written with the `debugger_write_options` flag.
"""
function writeFrameGoal(
    ld::PL_local_data{T}, out::IOSTREAM, frame::Int, bfr::Int,
    PC::Union{Nothing, Code{T}}, flags::Int
)::Bool where {T}
    gd = _query_gd(ld)
    f = ld.frames[frame]
    def = f.predicate::Definition{T}
    rc = true

    wstate = saveWakeup(ld, true)
    wstate === nothing && return false

    if ld.gc.status.active
        PutString(
            string(
                " (", Int(levelFrame(f)), "): ", _autoload_predicate_name(gd, def), "\n"
            ),
            out
        )
    elseif !gd.bootsession && gd.debug_level == 0
        msg = PL_new_term_ref(ld)
        if put_frame_message(ld, msg, frame, bfr, PC, flags)
            old = ld.IO_streams[SNO_USER_ERROR + 1]
            ld.IO_streams[SNO_USER_ERROR + 1] = out
            rc = printMessage(ld, :debug, msg)
            ld.IO_streams[SNO_USER_ERROR + 1] = old
        end
    else
        debugSave = ld.debugstatus_debugging
        goal = PL_new_term_ref(ld)
        options = PL_new_term_ref(ld)
        tmp = PL_new_term_ref(ld)
        pp = portPrompt(flags & PORT_MASK)

        put_frame_goal(ld, goal, frame)
        ld.debugstatus_debugging = false
        if !PL_get_prolog_flag(gd, ld, mk_sym(T, :debugger_write_options), options)
            PL_put_nil(ld, options)
        end
        PL_unify_stream_or_alias(ld, tmp, out)

        c0 = (def.flags & P_TRANSPARENT) != 0 ? '^' : ' '
        c1 = (def.flags & SPY_ME) != 0 ? '*' : ' '
        PutString(string(c0, c1, pp, "(", Int(levelFrame(f)), ") "), out)
        if ld.debugstatus_showContext
            PutString(
                string(
                    "[", _message_text(gd.modules[contextModule(gd, ld, frame)].atom), "] "
                ),
                out
            )
        end
        if UInt(levelFrame(f)) > ld.depth_info_limit
            PutString("[depth-limit exceeded] ", out)
        end

        pl_write_term3(ld, tmp, goal, options)
        if (flags & (WFG_BACKTRACE | WFG_CHOICE)) != 0
            PutString("\n", out)
        end

        ld.debugstatus_debugging = debugSave
    end

    restoreWakeup(ld, wstate)
    return rc
end

# PORT: pl-trace.c writeContextFrame
# DIVERGES: `LD->choicepoints` is `ld.BFR`; the engine and the stream are arguments; the safe description is `PL_describe_context`'s
# text with upstream's 256-byte buffer.
"Write the frame of the context `ctx` to `out`: its safe description when `PL_BT_SAFE` is set, else its goal (pl-trace.c)."
function writeContextFrame(
    ld::PL_local_data{T}, out::IOSTREAM, ctx::pl_context_t{T}, flags::Int
)::Nothing where {T}
    if (flags & PL_BT_SAFE) != 0
        buf = PL_describe_context(ld, ctx, 256)
        PutString(string("  ", buf, "\n"), out)
    else
        writeFrameGoal(ld, out, ctx.fr, ld.BFR, ctx.pc, WFG_BACKTRACE)
    end
    return nothing
end

# PORT: pl-trace.c context_refs
# DIVERGES: a pool index does not move, so it is its own reference: upstream's `term_t` offsets (`consTermRef`) are the indices.
"A context's frame and query saved across a call that may shift the stacks (pl-trace.c `context_refs`)."
mutable struct context_refs
    fr::Int
    qf::Int
end

# PORT: pl-trace.c save_context
# DIVERGES: see `context_refs`; 0 is NULL in both.
"Save the frame and the query of `c` in `r` (pl-trace.c)."
function save_context(
    ld::PL_local_data{T}, c::pl_context_t{T}, r::context_refs
)::Nothing where {T}
    r.fr = c.fr != 0 ? c.fr : 0
    r.qf = c.qf != 0 ? c.qf : 0
    return nothing
end

# PORT: pl-trace.c restore_context
"Set the frame and the query of `c` from `r` (pl-trace.c)."
function restore_context(
    ld::PL_local_data{T}, c::pl_context_t{T}, r::context_refs
)::Nothing where {T}
    c.fr = r.fr != 0 ? r.fr : 0
    c.qf = r.qf != 0 ? r.qf : 0
    return nothing
end

# PORT: pl-trace.c writeContextFrameSafe
"`writeContextFrame` of `ctx`, with `ctx` and `ctx2` saved before and restored after (pl-trace.c)."
function writeContextFrameSafe(
    ld::PL_local_data{T},
    out::IOSTREAM,
    ctx::pl_context_t{T},
    ctx2::pl_context_t{T},
    flags::Int
)::Nothing where {T}
    r1 = context_refs(0, 0)
    r2 = context_refs(0, 0)
    save_context(ld, ctx, r1)
    save_context(ld, ctx2, r2)
    writeContextFrame(ld, out, ctx, flags)
    restore_context(ld, ctx, r1)
    restore_context(ld, ctx2, r2)
    return nothing
end

# ORIGINAL (LB7): `#define SHOW_FRAME(fr) ( isDebugFrame(fr, 0) || !(flags&PL_BT_USER) )` (pl-trace.c:1371)
_show_frame(ld::PL_local_data, fr::Int, flags::Int)::Bool =
    isDebugFrame(ld, fr, 0) || (flags & PL_BT_USER) == 0

# ORIGINAL (LB7): the C struct copy `dst = src` of a `pl_context_t`, a mutable record here
function _copy_context!(dst::pl_context_t{T}, src::pl_context_t{T})::Nothing where {T}
    dst.ld = src.ld
    dst.qf = src.qf
    dst.fr = src.fr
    dst.pc = src.pc
    return nothing
end

# PORT: pl-trace.c _PL_backtrace
# DIVERGES: the engine is an argument and the stream `out`; `SHOW_FRAME(fr)` is `_show_frame`; a copy `a = b` of a
# `pl_context_t` is `_copy_context!` (the record is mutable); upstream's `for` with its `continue` stepping the context is a loop with
# the step at its end. `pl_context_t rctx = {0}` is a record of zeros. `startCritical`/`endCritical` take the engine.
"Write at most `depth` frames of the stack to `out` (the top `-depth` frames for a negative `depth`), as `flags` says (pl-trace.c)."
function _PL_backtrace(
    ld::PL_local_data{T}, out::IOSTREAM, depth::Int, flags::Int
)::Nothing where {T}
    ctx = pl_context_t{T}(nothing, 0, 0, nothing)
    if PL_get_context(ld, ctx, 0)
        def::Union{Nothing, Definition{T}} = nothing
        same_proc = 0
        rctx = pl_context_t{T}(nothing, 0, 0, nothing)      # recursive context

        if ld.gc.status.active
            flags |= PL_BT_SAFE
            flags &= ~PL_BT_USER
        end
        if SYSTEM_MODE(ld)
            flags &= ~PL_BT_USER
        end

        if depth < 0                                        # depth < 0: top depth frames
            from = pl_context_t{T}(nothing, 0, 0, nothing)
            _copy_context!(from, ctx)

            skip = depth = -depth
            while PL_step_context(ld, ctx)
                if _show_frame(ld, ctx.fr, flags) && (skip -= 1) <= 0
                    break
                end
            end
            while PL_step_context(ld, ctx)
                if _show_frame(ld, ctx.fr, flags)
                    while true
                        PL_step_context(ld, from)
                        _show_frame(ld, from.fr, flags) && break
                    end
                end
            end

            ctx = from
        end

        startCritical(ld)
        while depth > 0 && ctx.fr != 0
            frame = ctx.fr
            skipped = false

            if ld.frames[frame].predicate === def
                same_proc += 1
                if same_proc >= 10
                    if same_proc == 10
                        PutString("    ...\n    ...\n", out)
                    end
                    _copy_context!(rctx, ctx)
                    skipped = true
                end
            else
                if same_proc >= 10
                    if isDebugFrame(ld, rctx.fr, 0) || (flags & PL_BT_USER) == 0
                        writeContextFrameSafe(ld, out, rctx, ctx, flags)
                        frame = ctx.fr
                        depth -= 1
                    end
                    same_proc = 0
                end
                def = ld.frames[frame].predicate
            end

            if !skipped && _show_frame(ld, frame, flags)
                writeContextFrameSafe(ld, out, ctx, rctx, flags)
                depth -= 1
            end
            PL_step_context(ld, ctx)
        end
        endCritical(ld)
    else
        PutString("No stack??\n", out)
    end
    return nothing
end

# PORT: pl-trace.c PL_backtrace
"Write a backtrace of at most `depth` frames to `user_error` (pl-trace.c)."
function PL_backtrace(ld::PL_local_data{T}, depth::Int, flags::Int)::Nothing where {T}
    _PL_backtrace(ld, Suser_error(ld)::IOSTREAM, depth, flags)
    return nothing
end

# PORT: pl-trace.c PL_backtrace_string
# DIVERGES: the `char *` (malloc'ed, NULL when `Sopenmem` fails) is a `String` or `nothing`.
"The backtrace `PL_backtrace` writes, as a UTF-8 string (pl-trace.c)."
function PL_backtrace_string(
    ld::PL_local_data{T}, depth::Int, flags::Int
)::Union{Nothing, String} where {T}
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    out = Sopenmem(ld, bufp, sizep, "w")
    out === nothing && return nothing
    out.encoding = ENC_UTF8
    out.newline = SIO_NL_POSIX

    _PL_backtrace(ld, out, depth, flags)
    Sclose(out, ld)

    b = bufp[]
    return b === nothing ? "" : String(b[1:sizep[]])
end
