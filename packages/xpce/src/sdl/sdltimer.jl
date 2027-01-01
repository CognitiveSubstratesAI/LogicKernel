# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdltimer.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2025, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: sdltimer.c tm_callback
"Runs in the timer thread of SDL."
function tm_callback(udata::Ptr{Cvoid}, id::SDL_TimerID, interval::UInt32)::UInt32
    o = object_of(udata)
    o === nothing && return 0          # C: the flags of memory that is given back
    tm = PceTimer(o)

    onFlag(tm, F_FREEING | F_FREED) && return 0

    ev = Ref(event_of(SDL_UserEvent(MY_EVENT_TIMER, 0, 0, 0, 0, udata, C_NULL)))
    addCodeReference(tm)               # released in sdl_timer_event()
    SDL_PushEvent(ev)

    tm.status == NAME_once && return 0 # <-status updated by sdl_timer_event()
    return interval
end

# PORT: sdltimer.c sdl_timer_event
function sdl_timer_event(event::SDL_Event)::Bool
    if event_type(event) == MY_EVENT_TIMER
        o = object_of(event_as(SDL_UserEvent, event).data1)
        o === nothing && return true
        tm = PceTimer(o)

        if !onFlag(tm, F_FREEING | F_FREED) &&
            instanceOfObject(tm, GD.ClassTimer) &&
            tm.status != NAME_idle # stopped after the event was queued
            pceMTLock()
            completed = tm.status == NAME_once

            if completed               # the SDL timer stopped itself
                @assign tm status NAME_idle # ->message may start it again
            end

            if tm.service == ON
                @ServiceMode PCE_EXEC_SERVICE executeTimer(tm)
            else
                executeTimer(tm)
            end

            delCodeReference(tm)       # the event reference
            if completed
                releaseTimer(tm)       # may destroy tm
            end
            pceMTUnlock()
            return true
        end
        delCodeReference(tm)
        return true
    end

    return false
end

# PORT: sdltimer.c start_timer
@pce function start_timer(tm::PceTimer)::Nothing
    ms = trunc(Int, valNum(tm.interval) * 1000.0 + 0.5) % UInt32
    callback = @cfunction(tm_callback, UInt32, (Ptr{Cvoid}, SDL_TimerID, UInt32))
    id = SDL_AddTimer(ms, callback, object_pointer(tm))
    @assign tm sdl_timer toInt(Int(id))
end

# PORT: sdltimer.c ws_status_timer
"""
Set the status of the specified timer.  This function enables or disables the timer based on the given status, one of
NAME_idle, NAME_once or NAME_repeat.
"""
@pce function ws_status_timer(tm::PceTimer, status::Name)::Nothing
    if isInteger(tm.sdl_timer)
        id = valInt(tm.sdl_timer) % UInt32
        SDL_RemoveTimer(id)
        @assign tm sdl_timer NIL
    end

    if status == NAME_repeat || status == NAME_once
        start_timer(tm)
    end
end
