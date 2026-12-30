# UPSTREAM: swipl-devel packages/xpce/src/ker/timer.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: timer.c initialiseTimer
@pce function initialiseTimer(tm::PceTimer, interval::Num, msg::PceAny)::status
    if isDefault(msg)
        msg = NIL
    end

    @assign tm interval toNum(0.0)
    @assign tm message msg
    @assign tm status NAME_idle
    @assign tm service OFF
    @assign tm times NIL
    @assign tm sdl_timer NIL

    intervalTimer(tm, interval)

    return SUCCEED
end

# PORT: timer.c unlinkTimer
@pce function unlinkTimer(tm::PceTimer)::status
    runningTimer(tm, OFF)

    return SUCCEED
end

# PORT: timer.c scheduleTimer
"""
A scheduled timer holds a code reference to itself. This keeps it alive while it is pending, so a timer that is not
referenced from elsewhere can simply be created and started:

    new(T, timer(0.01, message(Gr, expand_all))), send(T, start, once)

The reference is dropped when the timer becomes idle again. If it just fired and nothing else refers to it, the timer is
destroyed. If it was stopped explicitly it is left as it was, so it remains available until the goal that created it
completes.
"""
@pce function scheduleTimer(tm::PceTimer)::Nothing
    addCodeReference(tm)           # survive garbage collection
end

# PORT: timer.c unscheduleTimer
@pce function unscheduleTimer(tm::PceTimer)::Nothing
    delCodeReference(tm)
end

# PORT: timer.c releaseTimer
"""
Drop the code reference of a timer that completed and destroy the timer if nothing refers to it. Used by the window system
layer after a `once` timer fired and by `->delay`.

The timer is destroyed before dropping our reference: the message may have destroyed the timer, in which case dropping the
last reference unallocs it. Therefore `tm` may not be used after `delCodeReference`.
"""
@pce function releaseTimer(tm::PceTimer)::Nothing
    if tm.status == NAME_idle &&   # ->message did not restart us
        refsObject(tm) == 0 &&     # nothing else refers to us
        !onFlag(tm, F_LOCKED | F_PROTECTED | F_FREEING | F_FREED)
        deleteAnswerObject(tm)     # we are the last one interested
        freeObject(tm)             # unalloc deferred: we hold a ref
    end

    delCodeReference(tm)           # may unalloc tm
end

# PORT: timer.c intervalTimer
@pce function intervalTimer(tm::PceTimer, interval::Num)::status
    if interval == tm.interval
        return SUCCEED
    end

    @assign tm interval interval
    if tm.status == NAME_repeat
        statusTimer(tm, NAME_repeat)
    end

    return SUCCEED
end

# PORT: timer.c executeTimer
"""
Run the message of a timer that fired.

A timer started for a number of times counts this one off before the message runs, and stops when it was the last. The
message can thus see from `<-times == 0` that it will not be called again, and start the timer anew as it may for a `once`
timer.
"""
@pce function executeTimer(tm::PceTimer)::status
    if notNil(tm.times)
        left = toInt(valInt(tm.times) - 1)

        @assign tm times left
        if valInt(left) <= 0
            stopTimer(tm)
        end
    end

    if notNil(tm.message)
        return forwardReceiverCode(tm.message, tm)
    end

    return FAIL
end

# PORT: timer.c statusTimer
@pce function statusTimer(tm::PceTimer, stat::Name)::status
    old = tm.status

    ws_status_timer(tm, stat)
    @assign tm status stat

    if stat != old
        if old == NAME_idle
            scheduleTimer(tm)
        elseif stat == NAME_idle
            unscheduleTimer(tm)
        end
    end

    return SUCCEED
end

# PORT: timer.c delayTimer
@pce function delayTimer(tm::PceTimer)::status
    d = CurrentDisplay(NIL)

    addCodeReference(tm)           # we watch <-status below
    statusTimer(tm, NAME_once)
    while tm.status == NAME_once
        if dispatchDisplay(d)
            ws_discard_input("Timer running")
        end
    end
    releaseTimer(tm)

    return SUCCEED
end

# PORT: timer.c startTimer
@pce function startTimer(tm::PceTimer, mode::Name, times::PceInt)::status
    if isDefault(mode)
        mode = NAME_repeat
    end
    @assign tm times (isDefault(times) ? NIL : times)

    return statusTimer(tm, mode)
end

# PORT: timer.c stopTimer
@pce function stopTimer(tm::PceTimer)::status
    return statusTimer(tm, NAME_idle)
end

# PORT: timer.c runningTimer
@pce function runningTimer(tm::PceTimer, val::BoolObj)::status
    return val == ON ? startTimer(tm, NAME_repeat, DEFAULT) : stopTimer(tm)
end

# ── class declaration ───────────────────────────────────────────────────────

# Type declarations

# PORT: timer.c T_initialise as T_initialise_timer
const T_initialise_timer = String["interval=num", "message=[code]*"]
# PORT: timer.c T_start as T_start_timer
const T_start_timer = String["how=[{repeat,once}]", "times=[int]"]

# Instance variables

# PORT: timer.c var_timer
const var_timer = vardecl[
    SV(
        NAME_interval,
        "num",
        IV_GET | IV_STORE,
        intervalTimer,
        NAME_time,
        "Interval between messages in seconds"
    ),
    IV(NAME_message, "code*", IV_BOTH, NAME_action, "Code executed each time"),
    SV(
        NAME_status,
        "{idle,repeat,once}",
        IV_GET | IV_STORE,
        statusTimer,
        NAME_status,
        "Status of timer"
    ),
    IV(
        NAME_service,
        "bool",
        IV_BOTH,
        NAME_debugging,
        "If @on, execution cannot be debugged"
    ),
    IV(NAME_times, "int*", IV_GET, NAME_status, "Times left to fire (@nil: no limit)"),
    IV(
        NAME_sdlTimer,
        "int*",
        IV_GET,
        NAME_internal,
        "SDL timer handle (@nil if not scheduled)"
    )
]

# Send methods

# PORT: timer.c send_timer
const send_timer = senddecl[
    SM(
        NAME_initialise,
        2,
        T_initialise_timer,
        initialiseTimer,
        DEFAULT,
        "Create for interval and message"
    ),
    SM(NAME_unlink, 0, nothing, unlinkTimer, DEFAULT, "Stop the timer"),
    SM(NAME_execute, 0, nothing, executeTimer, NAME_action, "Fire the timer right now"),
    SM(NAME_delay, 0, nothing, delayTimer, NAME_status, "Delay for <-interval"),
    SM(
        NAME_running,
        1,
        "running=bool",
        runningTimer,
        NAME_status,
        "Start/stop the timer in `repeat' mode"
    ),
    SM(
        NAME_start,
        2,
        T_start_timer,
        startTimer,
        NAME_status,
        "Equivalent to ->status: [repeat], for [times] times"
    ),
    SM(NAME_stop, 0, nothing, stopTimer, NAME_status, "Equivalent to ->status: idle")
]

# Get methods

# PORT: timer.c get_timer
const get_timer = nothing

# Resources

# PORT: timer.c rc_timer
const rc_timer = nothing

# Class declaration

# PORT: timer.c timer_termnames
const timer_termnames = Name[NAME_interval, NAME_message]

# PORT: timer.c timer_decls
const timer_decls = @ClassDecl(
    var_timer, send_timer, get_timer, rc_timer, 2, timer_termnames
)

# PORT: timer.c makeClassTimer
@pce function makeClassTimer(class::Class)::status
    return declareClass(class, timer_decls)
end
