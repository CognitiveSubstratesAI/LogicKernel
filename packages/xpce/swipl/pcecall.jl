# UPSTREAM: swipl-devel packages/xpce/swipl/pcecall.c @ 5d3ebfc0075c
# UPSTREAM: swipl-devel packages/xpce/swipl/pcecall.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Prolog goals run by the thread that owns the display: in_pce_thread/1, in_pce_thread_sync2/2, set_pce_thread/1, pce_dispatch/0.
# This file and interface.jl are the only ones of XPCE that call Prolog; they need the kernel as the parent of the module XPCE.
#
# DIVERGES (named once here, cited by number):
#   1. The engine is the first argument `ld` (upstream's `GET_LD`). A function that xpce or SDL calls has none and takes the one
#      the task is attached to, `GLOBAL_LD()`.
#   2. A module is its index in the database, 0 for NULL (as `PL_strip_module` has it).
#   3. A `prolog_goal` that travels through SDL is kept in `S_pcecall.goals` under its address, which is what the event carries:
#      entering it is C's `malloc`, taking it out C's `free`.
#   4. A foreign predicate is registered by its index in a table of the kernel (src/pl-ext.jl) and called in the `PL_FA_VARARGS` form.

using ..LogicKernel: LogicKernel, PL_local_data, PL_global_data, module_t, record,
    control_t, term_t, foreign_t, FTRUE, FFALSE,
    GLOBAL_LD, _query_gd, PL_extension, PL_register_foreign, PL_FA_META, PL_FA_VARARGS,
    PL_FA_TRANSPARENT,
    PL_FA_NONDETERMINISTIC, PL_new_term_ref, PL_strip_module, PL_is_compound, PL_is_atom,
    PL_type_error, PL_record, PL_recorded,
    PL_erase, PL_unify, PL_raise_exception, PL_predicate, PL_open_foreign_frame,
    PL_discard_foreign_frame, PL_get_arg,
    PL_warning, PL_open_query, PL_next_solution, PL_cut_query, PL_exception, PL_Q_NORMAL,
    PL_Q_CATCH_EXCEPTION, PL_thread_self,
    PL_unify_term, PL_FUNCTOR_CHARS, PL_CHARS, PL_permission_error, PL_option_t, OPT_STRING,
    PL_scan_options, PL_handle_signals

"The answer of a foreign predicate for C's `bool`."
@inline foreign_bool(rc::Bool)::foreign_t = rc ? FTRUE : FFALSE

# PORT: pcecall.h CALL_MAGIC
const CALL_MAGIC = Int32(0x7832a752)

# ── types ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: pcecall.c goal_state
@enum goal_state begin
    G_WAITING
    G_RUNNING
    G_TRUE
    G_FALSE
    G_ERROR
end

# PORT: pcecall.c prolog_goal
# DIVERGES: 2; C's NULL record is `nothing`.
"A goal on its way to the thread that owns the display."
mutable struct prolog_goal{T} <: HostPointer
    module_::Int                            # module to call in
    goal::Union{Nothing, record{T}}         # the term to call
    result::Union{Nothing, record{T}}       # exception/variables
    acknowledge::Bool                       # If set, wait (
    state::goal_state                       # G_*
end
prolog_goal{T}() where {T} = prolog_goal{T}(0, nothing, nothing, false, G_WAITING)

"The static variables of pcecall.c, and the goals SDL holds the address of (3)."
mutable struct pcecall_state
    sdl_thread::Int
    const goals::Dict{Ptr{Cvoid}, HostPointer}
    const goals_lock::ReentrantLock
end
const S_pcecall = pcecall_state(0, Dict{Ptr{Cvoid}, HostPointer}(), ReentrantLock())

# ── the SDL event of a call ────────────────────────────────────────────────────────────────────────

# ORIGINAL: `SDL_Event event = {0}; event.type = ...; event.user.code = ...; event.user.data1 = ...`: SDL_Event is a union of 128
# bytes, its member `user` has `type` at 0, `code` at 20 and `data1` at 24 (SDL3/SDL_events.h, SDL_UserEvent).
"The bytes of an SDL user event of type `type` with `code` and `data1`."
function sdl_user_event(type::Integer, code::Int32, data1::Ptr{Cvoid})::Vector{UInt8}
    event = zeros(UInt8, 128)
    GC.@preserve event begin
        p = pointer(event)
        unsafe_store!(Ptr{UInt32}(p), UInt32(type))
        unsafe_store!(Ptr{Int32}(p + 20), code)
        unsafe_store!(Ptr{Ptr{Cvoid}}(p + 24), data1)
    end
    return event
end

# PORT: pcecall.c in_pce_thread
# DIVERGES: 1, 3; no `malloc` that fails.
"in_pce_thread(:Goal): have the display's thread call Goal; do not wait."
function in_pce_thread(ld::PL_local_data{T}, goal::term_t)::Bool where {T}
    g = prolog_goal{T}()

    init_prolog_goal(ld, g, goal, false) || return false

    data1 = pointer_from_objref(g)
    @lock S_pcecall.goals_lock S_pcecall.goals[data1] = g
    event = sdl_user_event(MY_EVENT_CALL, CALL_MAGIC, data1)
    GC.@preserve event @ccall libSDL3.SDL_PushEvent(pointer(event)::Ptr{Cvoid})::Bool

    return true
end

# PORT: pcecall.c sdl_call_event
# DIVERGES: 3; `event` is C's `SDL_Event *`.
"If `event` is a call of `in_pce_thread/1`, run its goal."
function sdl_call_event(event::Union{Ptr{Cvoid}, SDL_Event})::Bool
    if event isa SDL_Event      # sdl_dispatch_event() has the event by value: hand over its address
        r = Ref(event)
        return GC.@preserve r sdl_call_event(
            Ptr{Cvoid}(Base.unsafe_convert(Ptr{SDL_Event}, r))
        )
    end
    if unsafe_load(Ptr{UInt32}(event)) == UInt32(MY_EVENT_CALL)
        @assert unsafe_load(Ptr{Int32}(event + 20)) == CALL_MAGIC
        data1 = unsafe_load(Ptr{Ptr{Cvoid}}(event + 24))
        g = @lock S_pcecall.goals_lock S_pcecall.goals[data1]

        with_LD(Any, call_prolog_goal, g)
        g.acknowledge || @lock S_pcecall.goals_lock delete!(S_pcecall.goals, data1)

        return true
    end

    return false
end

# PORT: pcecall.c sdl_in_main_sync
# DIVERGES: 1, 3.
function sdl_in_main_sync(udata::Ptr{Cvoid})::Cvoid
    g = @lock S_pcecall.goals_lock S_pcecall.goals[udata]
    with_LD(Any, call_prolog_goal, g)
    return nothing
end

# PORT: pcecall.c in_pce_thread_sync2
# DIVERGES: 1, 3. The wait is a `gc_safe` call: other tasks' collections do not wait for it.
"in_pce_thread_sync2(:Goal-Vars, -Vars): have the display's thread call Goal once and wait for its answer."
function in_pce_thread_sync2(
    ld::PL_local_data{T}, goal::term_t, vars::term_t
)::Bool where {T}
    g = prolog_goal{T}()

    init_prolog_goal(ld, g, goal, true) || return false

    udata = pointer_from_objref(g)
    @lock S_pcecall.goals_lock S_pcecall.goals[udata] = g
    f = @cfunction(sdl_in_main_sync, Cvoid, (Ptr{Cvoid},))
    ran = @ccall gc_safe = true libSDL3.SDL_RunOnMainThread(
        f::Ptr{Cvoid}, udata::Ptr{Cvoid}, true::Bool
    )::Bool
    @lock S_pcecall.goals_lock delete!(S_pcecall.goals, udata)
    if !ran
        Cprintf(
            "SDL_RunOnMainThread(): %s\n",
            unsafe_string(@ccall libSDL3.SDL_GetError()::Cstring)
        )
        return false        # TBD: exception
    end

    if g.state == G_TRUE
        v = PL_new_term_ref(ld)
        result = g.result::record{T}

        rc = PL_recorded(ld, result, v) && PL_unify(ld, vars, v)
        PL_erase(ld, result)
        return rc
    elseif g.state == G_FALSE
        return false
    elseif g.state == G_ERROR
        ex = PL_new_term_ref(ld)
        result = g.result::record{T}

        PL_recorded(ld, result, ex) && PL_raise_exception(ld, ex)
        PL_erase(ld, result)
        return false
    else
        @assert false
        return false
    end
end

# ── create/execute goal ────────────────────────────────────────────────────────────────────────────

# PORT: pcecall.c init_prolog_goal
# DIVERGES: 1, 2.
"Fill `g` with the term `goal` references, taken out of its `Module:`; false with the error raised if it is not callable."
function init_prolog_goal(
    ld::PL_local_data{T}, g::prolog_goal{T}, goal::term_t, acknowledge::Bool
)::Bool where {T}
    plain = PL_new_term_ref(ld)

    g.module_ = 0
    g.acknowledge = acknowledge
    g.state = G_WAITING
    ok, g.module_ = PL_strip_module(_query_gd(ld), ld, goal, g.module_, plain)
    ok || return false
    PL_is_compound(ld, plain) || PL_is_atom(ld, plain) ||
        return PL_type_error(ld, "callable", goal)
    g.goal = PL_record(ld, plain)

    return true
end

# PORT: pcecall.c call_prolog_goal
# DIVERGES: 1, 2; `pred` is looked up at each call (upstream: a static).
"Call the goal of `g` once in a frame of its own; its state and result tell the thread that waits how it went."
function call_prolog_goal(ld::PL_local_data{T}, g::prolog_goal{T})::Nothing where {T}
    gd = _query_gd(ld)
    pred = PL_predicate(ld, "call", 1, "user")

    fid = PL_open_foreign_frame(ld)
    if fid != 0
        t = PL_new_term_ref(ld)
        vars = 0
        goal = g.goal::record{T}
        rc = PL_recorded(ld, goal, t)
        PL_erase(ld, goal)
        g.goal = nothing
        g.state = G_RUNNING
        if rc
            flags = PL_Q_NORMAL

            if g.acknowledge
                flags |= PL_Q_CATCH_EXCEPTION
                vars = PL_new_term_ref(ld)
                if !PL_get_arg(ld, 2, t, vars) ||       # Goal-Vars
                    !PL_get_arg(ld, 1, t, t)
                    PL_warning(gd, ld, "ERROR: in_pce_thread: bad goal-vars term")
                end
            end

            qid = PL_open_query(
                gd, ld, g.module_ == 0 ? nothing : gd.modules[g.module_], flags, pred, t
            )
            if qid != 0
                if PL_next_solution(gd, ld, qid) != 0
                    g.state = G_TRUE
                    vars != 0 && (g.result = PL_record(ld, vars))
                else
                    ex = g.acknowledge ? PL_exception(ld, qid) : 0
                    if ex != 0
                        g.result = PL_record(ld, ex)
                        g.state = G_ERROR
                    else
                        g.state = G_FALSE
                    end
                end

                PL_cut_query(ld, qid)
            else
                PL_warning(gd, ld, "ERROR: pce: out of global stack")
            end
        end
        PL_discard_foreign_frame(ld, fid)
    else
        PL_warning(gd, ld, "ERROR: pce: out of global stack")
    end
    return nothing
end

# PORT: pcecall.c set_pce_thread_options
const set_pce_thread_options = (PL_option_t(:app_name, OPT_STRING),)

# PORT: pcecall.c set_pce_thread
# DIVERGES: 1.
"set_pce_thread(+Options): make the calling thread the one that owns the display."
function set_pce_thread(ld::PL_local_data{T}, options::term_t)::Bool where {T}
    tid = PL_thread_self(ld)
    app_name = "swipl"

    if S_pcecall.sdl_thread != 0 && tid != S_pcecall.sdl_thread
        culprit = PL_new_term_ref(ld)
        return PL_unify_term(
            _query_gd(ld), ld, culprit, PL_FUNCTOR_CHARS, "@", 1, PL_CHARS, "pce"
        ) &&
               PL_permission_error(ld, "modify", "pce_thread", culprit)
    end

    values = PL_scan_options(
        ld, options, 0, "set_pce_thread_options", set_pce_thread_options
    )
    values === nothing && return false
    name = values[1]
    name isa Vector{UInt8} && (app_name = String(copy(name)))

    return setPceThread(app_name)
end

# PORT: pcecall.c pl_pce_dispatch
# DIVERGES: 1.
"pce_dispatch: handle events for at most a quarter of a second."
function pl_pce_dispatch(ld::PL_local_data)::Bool
    pceMTLock()                             # reclaim objects the atom GC
    pceDrainHostReferences()                # handed back to us
    pceMTUnlock()

    pceDispatch(nothing, 250)

    return !(PL_handle_signals(ld) == -1 || PL_exception(ld, 0) != 0)
end

# ── install ────────────────────────────────────────────────────────────────────────────────────────

"`in_pce_thread/1` as the kernel calls it."
in_pce_thread_1_va(ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}) where {T} =
    foreign_bool(in_pce_thread(ld, t0))
"`in_pce_thread_sync2/2` as the kernel calls it."
in_pce_thread_sync2_2_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
) where {T} =
    foreign_bool(in_pce_thread_sync2(ld, t0, t0 + 1))
"`set_pce_thread/1` as the kernel calls it."
set_pce_thread_1_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
) where {T} =
    foreign_bool(set_pce_thread(ld, t0))
"`pce_dispatch/0` as the kernel calls it."
pce_dispatch_0_va(ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}) where {T} =
    foreign_bool(pl_pce_dispatch(ld))

# ORIGINAL: the rows of `install_pcecall`'s `PL_register_foreign` calls, for the kernel's table of foreign functions (4).
const pcecall_extension = (
    PL_extension("in_pce_thread", 1, in_pce_thread_1_va, PL_FA_META | PL_FA_VARARGS),
    PL_extension("in_pce_thread_sync2", 2, in_pce_thread_sync2_2_va, PL_FA_VARARGS),
    PL_extension("set_pce_thread", 1, set_pce_thread_1_va, PL_FA_VARARGS),
    PL_extension("pce_dispatch", 0, pce_dispatch_0_va, PL_FA_VARARGS)
)

# PORT: pcecall.c install_pcecall
# DIVERGES: 4.
"Register the predicates of pcecall.c in the context module."
function install_pcecall(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    for (k, e) in enumerate(pcecall_extension)
        meta = e.flags & PL_FA_META != 0 ? "0" : nothing
        PL_register_foreign(
            gd, ld, e.predicate_name, e.arity, LogicKernel._EXT_PCECALL_FIRST + k, e.flags,
            meta
        )
    end
    return nothing
end
