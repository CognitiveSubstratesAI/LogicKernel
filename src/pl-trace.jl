# UPSTREAM: swipl-devel src/pl-trace.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-trace.h @ 18168e629eab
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

# PORT: pl-trace.c PL_put_choice
# DIVERGES: `ch` is a choice-point INDEX (0 for none), its position `ld.choices[ch].base`; as `PL_put_frame`.
"Make `t` hold choice point `ch`'s position, or `none` for no choice point (pl-trace.c): `callBreakHook`'s fourth argument."
function PL_put_choice(ld::PL_local_data{T}, t::term_t, ch::Int)::Bool where {T}
    if ch != 0
        b = ld.choices[ch].base
        @assert 0 <= b < ld.lTop                        # ch >= lBase && ch < lTop
        return PL_put_intptr(ld, t, b)                  # (Word)ch - (Word)lBase
    end
    return PL_put_atom(ld, t, mk_sym(T, :none))
end

# PORT: pl-trace.c put_frame_goal
# DIVERGES: on the cells. A frame's arguments all lie on the GLOBAL stack (a caller's fresh variable
# is a global cell: `B_VOID`, `B_ARGFIRSTVAR`), below the compound laid here, so upstream's
# `a > argp` branch (a LOCAL variable, newer than the goal, bound to the goal's argument) cannot
# arise; its other branch, `Trail(&argp[i], makeRefG(a))`, binds a cell of the new compound — above
# `mark_bar`, which `Trail` does not record — so it is the store `_cell_link!` makes (`linkValI`: an
# unbound or attributed cell its reference, any other term its word). No `ensureTrailSpace` (the
# trail is a vector).
# Its tracer callers (pl-trace.c:1165, :1282, :1334, :2583) are not ported; SSU's error is the first.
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
            _cell_link!(ld, argp + i, argv + i)         # deRef2(argv+i, a); argp[i] = linked a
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
            pc = prevPC(cl, f.programPointer)           # prevPC(cl, fr->programPointer)
            if pc !== nothing
                op = decode(pc)                         # fetchop(pc)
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
# DIVERGES: the frame is an index; the `DEBUG(MSG_TRACE_FRAME, ...)` diagnostics are not ported (no debug-message channel keyed by
# topic); `ison(parent, FR_HIDE_CHILDS)` is the parent FRAME's flag, as upstream. `queryOfFrame(FR)` of a top frame is the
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
# `PL_get_arg_ex(1, what, arg)` is `_PL_get_arg`: the compound check is made already (`what` has arity 1 there). The
# `ensureGlobalSpace(0, ALLOW_GC)` retry before `PL_unify` in `argument(N)` has no counterpart (docs/g1gc_safe_points.md, row
# pl-trace.c:2534, NO-COUNTERPART): the global stack is a vector. `O_DEBUGLOCAL`'s assert and `checkData` are not ported.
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
        dv = if qi != 0 && Int(levelFrame(f)) > ld.queries[qi].saved_depth_limit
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
# `value_pc` indexes the definition's `codes` at the `I_FREDO`, and the answer is `foreign`. Upstream's `pc == SUPERVISOR(next_clause)`
# arm (`clause`) has no counterpart: a clause choice is `CHP_CLAUSE` here. Upstream's `assert(0)` is `@assert false`.
"The atom naming what choice point `ch` resumes: `jump`, `clause`, `top`, `catch`, `debug` or `foreign` (pl-trace.c)."
function choice_type_atom(ld::PL_local_data{T}, ch::Int)::T where {T}
    c = ld.choices[ch]
    if c.type == CHP_JUMP && in_clause_jump(ld, ch) == -1
        def = ld.frames[c.frame].predicate
        if def !== nothing && (def.flags & P_FOREIGN) != 0 &&
            1 <= c.value_pc <= length(def.codes) &&
            def.codes[c.value_pc] == I_FREDO            # decode(ch->value.pc[0]) == I_FREDO
            return mk_sym(T, :foreign)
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
"`prolog_choice_attribute(+Choice, +Key, -Value)` (pl-trace.c): the entry; not in `PL_predicates_from_trace`."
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

# PORT: pl-trace.c have_space_for_debugging
# DIVERGES: the three stacks' use is `_used_stack` (bytes), the limit `8 * ld.stacks_limit` (the one limit over the three, as `considerGarbageCollect`).
"Whether the stacks leave room to start the tracer: their use plus 100000 words is below the limit (pl-trace.c)."
function have_space_for_debugging(ld::PL_local_data{T})::Bool where {T}
    return _used_stack(ld, :local) + _used_stack(ld, :global) + _used_stack(ld, :trail) +
           100000 * 8 < 8 * ld.stacks_limit
end

# PORT: pl-trace.c trace_if_space
"Switch the tracer on when there is room for it (used to trace an uncaught overflow exception); true when it was switched on (pl-trace.c)."
function trace_if_space(ld::PL_local_data{T})::Bool where {T}
    if have_space_for_debugging(ld)
        tracemode(ld, true, nothing)
        return true
    end
    return false
end

# PORT: pl-trace.c enlargeMinFreeStacks
# DIVERGES: the three sizes are in BYTES as upstream's arguments (`8*1024*sizeof(word)`), the records `gd.stacks_params[1|2|3]`
# (local, global, trail) hold `min_free` in WORDS, so each size is divided by `sizeof(word)` before it is compared and stored. The
# slip of upstream is copied: the trail test compares with `l` but assigns `t`. The result is `shiftTightStacks!`'s (no collection:
# the variables are kept). `debugmode` does not call it (its comment names the call deferred: `shiftTightStacks!` ends in
# `clear_unused_stack`, which changes the stacks' state).
"Raise the minimum free space of the local, global and trail stack to `l`, `g`, `t` bytes, then shift tight stacks (pl-trace.c)."
function enlargeMinFreeStacks(
    ld::PL_local_data{T}, l::Int, g::Int, t::Int
)::boolex_t where {T}
    gd = _query_gd(ld)
    lw = l ÷ sizeof(word)
    gw = g ÷ sizeof(word)
    tw = t ÷ sizeof(word)
    if gd.stacks_params[1].min_free < lw
        gd.stacks_params[1].min_free = lw               # LD->stacks.local.min_free = l
    end
    if gd.stacks_params[2].min_free < gw
        gd.stacks_params[2].min_free = gw               # LD->stacks.global.min_free = g
    end
    if gd.stacks_params[3].min_free < lw                # if ( LD->stacks.trail.min_free < l )
        gd.stacks_params[3].min_free = tw               #   LD->stacks.trail.min_free = t
    end

    return shiftTightStacks!(ld)                        # no GC: we want to keep variables!
end

# PORT: pl-trace.c debugmode
# DIVERGES: one engine, so the local data is its argument (never NULL) and the message is always sent by the calling engine
# (`set && ld == LD`); `old` is a `Ref{Bool}` or `nothing`. The messages go through the kernel's `printMessage`
# (a `silent` `debug_mode(Bool)`, print_message/2's since LB4 b2: a test reads it through a `user:message_hook/3` collector). DBG1 (the tracer) owns what follows, each
# a deferred part of the same function: `have_space_for_debugging` and `enlargeMinFreeStacks` (pl-trace.c:2163-2204, :2236-2241:
# they only enlarge `min_free` of the stacks and the kernel's stacks grow by doubling, src/pl-gc.jl), `qf->debugSave = true` of
# every query for `DBG_ALL` (:2246-2249: the kernel's query frame has no `debugSave` slot; `PL_Q_NODEBUG` is deferred as well,
# src/pl-wam.jl PL_open_query), and `validUserStreams` (:2269; the kernel's standard streams are always open).
"Set the debug mode of the engine `ld` to `doit`, writing the old mode to `old`; the run mode and `debugstatus.skiplevel` follow (pl-trace.c)."
function debugmode(
    ld::PL_local_data{T}, doit::Bool, old::Union{Nothing, Base.RefValue{Bool}},
    flags::UInt32
)::Bool where {T}
    set = false
    old === nothing || (old[] = ld.debugstatus_debugging)

    if ld.debugstatus_debugging != doit
        if doit
            ld.debugstatus_skiplevel = SKIP_VERY_DEEP       # debugstatus.skiplevel = SKIP_VERY_DEEP
            clearPrologRunMode!(ld, RUN_MODE_NORMAL)        # clearPrologRunMode(RUN_MODE_NORMAL)
        else
            setPrologRunMode!(ld, RUN_MODE_NORMAL)          # setPrologRunMode(RUN_MODE_NORMAL)
        end
        ld.debugstatus_debugging = doit                     # debugstatus.debugging = doit
        updateAlerted(ld)
        set = true
    elseif !doit
        setPrologRunMode!(ld, RUN_MODE_NORMAL)
    end

    if set
        return printMessage(                                # PL_FUNCTOR_CHARS, "debug_mode", 1, PL_BOOL, doit
            ld, :silent,
            _message_term(
                ld, :debug_mode,
                _err_atom(ld, mk_sym(T, doit ? Symbol("true") : Symbol("false")))
            )
        )
    end
    return true
end

# PORT: pl-trace.c pl_spy
# (FRG("$spy", 1, pl_spy, META), pl-ext.c:143)
# DIVERGES: UNREGISTERED: the entry of the `foreigns` table (src/pl-ext.jl) is the boot-image pin step's, as `pl_can_yield0_va`'s (a
# new entry changes the system predicate count). The procedure is `get_procedure`'s return (`nothing`: false); `printMessage` sends
# `spy(Spec)` as `informational`; `debugmode(ld, true, nothing, DBG_ALL)` is the kernel's (its `DBG_ALL` part is deferred there).
"`\$spy(:Spec)`: set the spy point on the predicate `Spec` and switch debug mode on (pl-trace.c)."
function pl_spy(ld::PL_local_data{T}, p::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    proc = get_procedure(gd, ld, p, GP_FIND)
    if proc !== nothing
        def = proc.definition                           # getProcDefinition(proc)
        if (def.flags & SPY_ME) == 0
            def.flags |= SPY_ME                         # set(def, SPY_ME)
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
# DIVERGES: as `pl_spy` (UNREGISTERED; the procedure is returned; `GP_EXISTENCE_ERROR` raises the error in `ld`).
"`\$nospy(:Spec)`: clear the spy point on the predicate `Spec` (pl-trace.c)."
function pl_nospy(ld::PL_local_data{T}, p::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    proc = get_procedure(gd, ld, p, GP_FIND | GP_EXISTENCE_ERROR)
    if proc !== nothing
        def = proc.definition                           # getProcDefinition(proc)
        if (def.flags & SPY_ME) != 0
            def.flags &= ~SPY_ME                        # clear(def, SPY_ME)
            return printMessage(ld, :informational, _message_term(ld, :nospy, p)) ?
                   FTRUE : FFALSE
        end
        return FTRUE
    end

    return FFALSE
end

# PORT: pl-trace.c tracemode
# DIVERGES: as `debugmode`; `LD->trace.find->searching = false` (the tracer's find state) is deferred (DBG1: the kernel has no `LD->trace`).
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
        return printMessage(                                # PL_FUNCTOR_CHARS, "trace_mode", 1, PL_BOOL, doit
            ld, :silent,
            _message_term(
                ld,
                :trace_mode,
                _err_atom(ld, mk_sym(T, doit ? Symbol("true") : Symbol("false")))
            )
        )
    end
    if doit                                                 # make sure trace works inside skip
        ld.debugstatus_skiplevel = SKIP_VERY_DEEP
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
# DIVERGES: the local data is an argument (upstream's `LD`). `debugstatus.retryFrame` is the tracer's (DBG1) and the local data
# holds no field for it; the other four fields (`suspendTrace` since LEFTROWS) and the run mode are reset as upstream.
"Reset the debugger: tracing and debugging off, no skipping, the normal run mode (pl-trace.c)."
function resetTracer(ld::PL_local_data)::Nothing
    ld.debugstatus_tracing = false              # debugstatus.tracing      = false
    ld.debugstatus_debugging = false            # debugstatus.debugging    = false
    ld.debugstatus_suspendTrace = 0             # debugstatus.suspendTrace = 0
    ld.debugstatus_skiplevel = UInt(0)          # debugstatus.skiplevel    = 0
    # debugstatus.retryFrame   = 0 (DBG1)
    setPrologRunMode!(ld, RUN_MODE_NORMAL)      # setPrologRunMode(RUN_MODE_NORMAL)
    return nothing
end

# PORT: pl-trace.c enable_debug_on_interrupt
# DIVERGES: the local data is an argument. The signal half is the signal step's: `PL_signal(SIGINT, PL_interrupt)` (enable) and
# `terminate_on_signal(SIGINT)` (disable) are left to the signal step (owner: the signal step), so the flag `debug_on_interrupt` is set
# and cleared as upstream does, and an interrupt does not reach the debugger until that step lands.
"Switch the flag `debug_on_interrupt` on or off: false where it cannot be switched on (the flag `signals` is off) (pl-trace.c)."
function enable_debug_on_interrupt(ld::PL_local_data, enable::Bool)::Bool
    if enable
        truePrologFlag(ld, PLFLAG_SIGNALS) || return false
        # PL_signal(SIGINT, PL_interrupt)
        setPrologFlagMask!(ld, PLFLAG_DEBUG_ON_INTERRUPT)
    else
        # terminate_on_signal(SIGINT)
        clearPrologFlagMask!(ld, PLFLAG_DEBUG_ON_INTERRUPT)
    end
    return true
end

# Not in pl-trace.c: pl-incl.h's port masks (the `int port` of the tracer's functions). They are `Int` like the `WFG_*` flags below:
# a bare hex literal of three digits is a UInt16, which the `::Int` parameters of portPrompt, clear_skip and put_frame_message refuse.
"The empty port mask (pl-incl.h)."
const NO_PORT = Int(0x000)
"The call port (pl-incl.h)."
const CALL_PORT = Int(0x001)
"The exit port (pl-incl.h)."
const EXIT_PORT = Int(0x002)
"The fail port (pl-incl.h)."
const FAIL_PORT = Int(0x004)
"The redo port (pl-incl.h)."
const REDO_PORT = Int(0x008)
"The unify port (pl-incl.h)."
const UNIFY_PORT = Int(0x010)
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

# LEFTROWS18: the tracer's frame-message and skip helpers, over the pools.
# Not in pl-trace.c: pl-trace.c's own `WFG_*` flags (pl-trace.c:63-64) and pl-incl.h's `PORT_MASK`.
"The mask of the port bits of a flag word (pl-incl.h)."
const PORT_MASK = 0x1ff
"`writeFrameGoal`/`put_frame_port` flag: the frame is part of a backtrace (pl-trace.c:63)."
const WFG_BACKTRACE = 0x04000
"`writeFrameGoal`/`put_frame_port` flag: the frame has a choice point left (pl-trace.c:64)."
const WFG_CHOICE = 0x08000

# Not in pl-trace.c: pl-funct.ih's `FUNCTOR_redo1` etc. (generated from src/ATOMS).
"The functor word of `redo/1` (pl-funct.ih)."
const FUNCTOR_redo1 = builtin_functor("redo", 1)
"The functor word of `cut_call/1` (pl-funct.ih)."
const FUNCTOR_cut_call1 = builtin_functor("cut_call", 1)
"The functor word of `cut_exit/1` (pl-funct.ih)."
const FUNCTOR_cut_exit1 = builtin_functor("cut_exit", 1)
"The functor word of `exception/1` (pl-funct.ih)."
const FUNCTOR_exception1 = builtin_functor("exception", 1)
"The functor word of `frame/4` (pl-funct.ih)."
const FUNCTOR_frame4 = builtin_functor("frame", 4)

# PORT: pl-trace.c valid_choice
# DIVERGES: `ch` is the pool index of the choice point (as `PL_unify_choice` hands out its position). `(int)ch->type >= 0 &&
# <= CHP_DEBUG` is the enum's range test (a record holds a `choice_type`, so it is always in range, kept as upstream writes it);
# `onStack(local, ch->frame)` is "the frame index names a live frame record whose `base` lies below `lTop`", as `existingChoice`
# (src/pl-wam.jl) tests it. A `ch` that names no live record is false (upstream's `PL_get_choice` range-checks the address first).
"True if choice point `ch` has a type in range and a frame on the local stack (pl-trace.c)."
function valid_choice(ld::PL_local_data{T}, ch::Int)::Bool where {T}
    1 <= ch <= ld.nchoices || return false
    c = ld.choices[ch]
    if Int(c.type) >= 0 && Int(c.type) <= Int(CHP_DEBUG)
        fr = c.frame
        return 1 <= fr <= ld.nframes && 0 <= ld.frames[fr].base < ld.lTop   # onStack(local, ch->frame)
    end
    return false
end

# PORT: pl-trace.c clear_skip
# DIVERGES: `frame` is the pool index of the frame. Its tracer callers (`tracePort`, `PL_set_trace_action`) are not ported (DBG1).
"End a skip: where `port` is none of call, cut or unify and the debugger skips at `frame`'s level, clear `FR_SKIPPED` and the skip level; returns `action` (pl-trace.c)."
function clear_skip(ld::PL_local_data{T}, port::Int, frame::Int, action::Int)::Int where {T}
    f = ld.frames[frame]
    if (port & (CALL_PORT | CUT_PORT | UNIFY_PORT)) == 0 &&
        ld.debugstatus_skiplevel == UInt(levelFrame(f))
        f.flags &= ~FR_SKIPPED                          # clear(frame, FR_SKIPPED): skip finished
        ld.debugstatus_skiplevel = SKIP_VERY_DEEP
    end
    return action
end

# PORT: pl-trace.c put_frame_port
# DIVERGES: `frame` is a pool index; `PC` is a `Code` (or `nothing` for NULL, also a `Code` whose `pc` is 0): the code offset upstream
# computes as `PC - frame->clause->value.clause->codes` is `PC.pc - 1` (a 0-based offset in the kernel's code words, as
# `prolog_frame_attribute`'s `pc`). Upstream's SAVE_PTRS2/RESTORE_PTRS2 guard against a stack shift in `PL_unify_term`: the pools do not
# move. The `default:` branch is `assert(0)` upstream (a release build returns false): false here. `PL_unify_term` of
# `PL_FUNCTOR` + `PL_INTPTR` is `PL_unify_compound` + `PL_unify_arg` of a fresh integer reference. Its callers
# (`put_frame_message`, `traceInterception`) are not run by the kernel (DBG1).
"Put the name of port `flags & PORT_MASK` into `t`: an atom, `redo(PC)`, `cut_call(PC)`, `cut_exit(PC)` or `exception(Ball)` (pl-trace.c)."
function put_frame_port(
    ld::PL_local_data{T}, t::term_t, frame::Int, flags::Int, PC::Union{Nothing, Code{T}}
)::Bool where {T}
    portname = nothing
    portfunc = UInt64(0)
    port = flags & (PORT_MASK | WFG_BACKTRACE | WFG_CHOICE)

    if port == NO_PORT
        portname = :none
    elseif port == CALL_PORT
        portname = :call
    elseif port == REDO_PORT
        portfunc = FUNCTOR_redo1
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
        return PL_unify_compound(ld, t, FUNCTOR_exception1) &&
               PL_unify_arg(ld, 1, t, ld.exception_pending)     # PL_TERM, LD->exception.pending
    elseif port == CUT_CALL_PORT
        portfunc = FUNCTOR_cut_call1
    elseif port == CUT_EXIT_PORT
        portfunc = FUNCTOR_cut_exit1
    else
        return false                                    # assert(0)
    end

    if portname !== nothing
        return PL_put_atom(ld, t, mk_sym(T, portname))
    end

    f = ld.frames[frame]
    pcn = 0
    if PC !== nothing && PC.pc != 0 && ((f.predicate::Definition{T}).flags & P_FOREIGN) == 0 && f.clause !== nothing
        pcn = PC.pc - 1                                 # PC - frame->clause->value.clause->codes
    end
    a = PL_new_term_ref(ld)
    a == 0 && return false
    PL_put_intptr(ld, a, pcn)
    return PL_unify_compound(ld, t, portfunc) && PL_unify_arg(ld, 1, t, a)
end

# PORT: pl-trace.c put_frame_message
# DIVERGES: `frame` and `bfr` are pool indexes (`bfr` 0 for NULL), `PC` as `put_frame_port`'s; no SAVE_PTRS3/RESTORE_PTRS3 (the pools
# do not move). The fourth argument is `foreign` for a foreign predicate, the code offset `PC.pc - 1` where a clause runs, else `[]`.
# Its callers (`writeFrameGoal`, `PL_get_trace_context`) are not ported (DBG1; the latter needs `LD->trace.yield`).
"Put `frame(Frame, Choice, Port, PC)` into `t`: the message the tracer sends to `message_hook` (pl-trace.c)."
function put_frame_message(
    ld::PL_local_data{T}, t::term_t, frame::Int, bfr::Int, PC::Union{Nothing, Code{T}}, flags::Int
)::Bool where {T}
    av = PL_new_term_refs(ld, 4)
    av == 0 && return false

    PL_put_frame(ld, av + 0, frame) || return false
    PL_put_choice(ld, av + 1, bfr) || return false
    put_frame_port(ld, av + 2, frame, flags, PC) || return false

    f = ld.frames[frame]
    rc = true
    if ((f.predicate::Definition{T}).flags & P_FOREIGN) != 0
        rc = PL_put_atom(ld, av + 3, mk_sym(T, :foreign))
    elseif PC !== nothing && PC.pc != 0 && f.clause !== nothing
        rc = PL_put_intptr(ld, av + 3, PC.pc - 1)       # PC - frame->clause->value.clause->codes
    else
        rc = PL_put_nil(ld, av + 3)
    end

    return rc && PL_cons_functor_v(ld, t, FUNCTOR_frame4, av)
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

# PORT: pl-trace.c suspendTrace
# DIVERGES: the local data is an argument (upstream's `GET_LD`); `suspend` is a `Bool` (`int suspend`, only its truth is read).
"Suspend (`true`) or resume (`false`) the tracer: a counter, so the calls nest (pl-trace.c)."
function suspendTrace(ld::PL_local_data, suspend::Bool)::Nothing
    if suspend
        ld.debugstatus_suspendTrace += 1
    else
        ld.debugstatus_suspendTrace -= 1
    end
    return nothing
end

# PORT: pl-trace.c prolog_skip_level as pl_prolog_skip_level2_va
# (PRED_IMPL("prolog_skip_level", 2, prolog_skip_level, PL_FA_NOTRACE), pl-trace.c:2305-2339 at the pin 18168e62)
# DIVERGES: `debugstatus` is the local data's `debugstatus_*` fields (one engine). `PL_unify_integer(old, size_t)` takes an `intptr_t` in C, so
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

# (the table follows the entries it names: a `const` tuple reads the functions when it is evaluated)
# PORT: pl-trace.c BeginPredDefs as PL_predicates_from_trace
# DIVERGES: the ported entries only (upstream's table also has the other debugger predicates, pl-trace.c:2830-2840).
"pl-trace.c's registration table (`BeginPredDefs(trace)`): the ported entries."
const PL_predicates_from_trace = (
    PL_extension("prolog_current_choice", 1, pl_prolog_current_choice1_va, PL_FA_VARARGS),
    PL_extension(                                   # (pl-trace.c:2706 at the pin 18168e62, since DBG1's first piece)
        "prolog_frame_attribute", 3, pl_prolog_frame_attribute3_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(                                   # (pl-trace.c:2838 at the pin, since LEFTROWS)
        "prolog_skip_level", 2, pl_prolog_skip_level2_va, PL_FA_NOTRACE | PL_FA_VARARGS
    )
)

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
        @assert false                                           # assert(0)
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
    ("a", "ab" * "ort to toplevel"),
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
    "a:           ab" * "ort         b:           break\n",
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
