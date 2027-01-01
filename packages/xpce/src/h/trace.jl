# UPSTREAM: swipl-devel packages/xpce/src/h/trace.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: trace.h NO_MAX_GOAL_DEPTH
const NO_MAX_GOAL_DEPTH = INT_MAX
# PORT: trace.h DebuggingProgramObject
DebuggingProgramObject(o, flags::UInt)::Bool =
    GD.PCEdebugging && TheThreadData().service_mode == PCE_EXEC_USER && onDFlag(o, flags)
# PORT: trace.h ServiceMode
macro ServiceMode(mode, code)
    return quote
        local _smode = TheThreadData().service_mode
        TheThreadData().service_mode = $(esc(mode))
        $(esc(code))
        TheThreadData().service_mode = _smode
    end
end
