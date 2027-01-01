# UPSTREAM: swipl-devel packages/xpce/src/itf/stub.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# The host's functions of an xpce without a host language. A C function here that returns `int` keeps PCE_SUCCEED and PCE_FAIL.

# PORT: stub.c host_action_names
# DIVERGES: row 6 (h/interface.jl:95) is written by its number: the name holds a word this repository keeps out of new text.
const host_action_names = [
    "HOST_QUERY",
    "HOST_TRACE",
    "HOST_BACKTRACE",
    "HOST_HALT",
    "HOST_BREAK",
    "<unused (5)>",
    "<action (6)>",
    "HOST_SIGNAL",
    "HOST_RECOVER_FROM_FATAL_ERROR",
    "HOST_ATEXIT",
    "HOST_CONSOLE",
    "HOST_CHECK_INTERRUPT"
]

# PORT: stub.c HIGHEST_HOST_ACTION_NAME
const HIGHEST_HOST_ACTION_NAME = length(host_action_names)

# PORT: stub.c Stub__HostActionv
# DIVERGES: HOST_SIGNAL installs nothing: the signals xpce asks for (ker/debug.jl) are those Julia's runtime handles itself, and it
# needs its own handlers of them (number 11 stops a thread for the collector). A HOST_HALT without a status, where C reads an
# argument nobody passed, is status 1.
function Stub__HostActionv(action::Int, args::Tuple)::Int
    rval = PCE_SUCCEED

    if action == HOST_ATEXIT
        atexit(args[1])
    elseif action == HOST_TRACE ||
        action == HOST_BACKTRACE ||
        action == HOST_BREAK ||
        action == 6 ||
        action == HOST_RECOVER_FROM_FATAL_ERROR
        Cprintf(
            "hostAction(%d (=%s)) not supported for C++-interface\n",
            action, host_action_names[action + 1]
        )
        rval = PCE_FAIL
    elseif action == HOST_HALT
        exit(isempty(args) ? 1 : args[1])
    elseif action == HOST_SIGNAL
    elseif action == HOST_CHECK_INTERRUPT
        return PCE_FAIL
    else
        Cprintf("Unknown action request from PCE: %d\n", action)
        rval = PCE_FAIL
    end

    return rval
end

# PORT: stub.c Stub__HostQuery
@pce function Stub__HostQuery(what::Int, value::PceCValue)::Int
    if what == HOST_CONSOLE
        return PCE_FAIL
    else
        Cprintf("Unknown query from PCE: %d\n", what)
        return PCE_FAIL
    end
end

# PORT: stub.c Stub__HostSend
@pce function Stub__HostSend(
    prolog::PceAny, sel::Name, argc::Int, argv::AbstractVector{PceAny}
)::Int
    Cprintf("hostSend() not implemented.  See class `c'\n")

    return PCE_FAIL
end

# PORT: stub.c Stub__HostGet
@pce function Stub__HostGet(
    prolog::PceAny, sel::Name, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    Cprintf("hostGet() not implemented.  See class `c'\n")

    return nothing                                         # PCE_FAIL
end

# PORT: stub.c Stub__HostCall
@pce function Stub__HostCall(goal::PceGoal)::Int
    Cprintf("hostCall() not implemented\n")

    return PCE_FAIL
end
