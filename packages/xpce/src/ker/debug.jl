# UPSTREAM: swipl-devel packages/xpce/src/ker/debug.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# <signal.h>: the numbers of this system, `nothing` where C has no such signal.
const SIGQUIT = Sys.iswindows() ? nothing : 3
const SIGILL = 4
const SIGEMT = Sys.isapple() ? 7 : nothing
const SIGBUS = if Sys.iswindows()
    nothing
elseif Sys.isapple()
    10
else
    7
end
const SIGSYS = if Sys.iswindows()
    nothing
elseif Sys.isapple()
    12
else
    31
end
const SIGPIPE = Sys.iswindows() ? nothing : 13
const SIGFPE = 8
const SIGSEGV = 11
"<signal.h>: the default action (C: a function pointer of value 0)."
const SIG_DFL = nothing

# PORT: debug.c errorSignal
@pce function errorSignal(sig::Int)::Nothing
    if sig === SIGQUIT
        msg = "Quit"
    elseif sig === SIGILL
        msg = "Illegal instruction"
    elseif sig === SIGEMT
        msg = "EMT trap"
    elseif sig === SIGBUS
        msg = "Bus error"
    elseif sig === SIGSEGV
        msg = "Segmentation violation"
    elseif sig === SIGSYS
        msg = "Bad system call"
    elseif sig === SIGPIPE
        msg = "Pipe error"
    elseif sig === SIGFPE
        msg = "Floating point exception"
    else
        msg = string(sig)
    end

    errorPce(GD.PCE, NAME_signal, CtoName(msg))
end

# PORT: debug.c catchErrorSignals
@pce function catchErrorSignals(yes::BoolObj)::Nothing
    handler = yes == ON ? errorSignal : SIG_DFL

    if SIGQUIT !== nothing
        hostAction(HOST_SIGNAL, SIGQUIT, handler)
    end
    hostAction(HOST_SIGNAL, SIGILL, handler)
    if SIGEMT !== nothing
        hostAction(HOST_SIGNAL, SIGEMT, handler)
    end
    if SIGBUS !== nothing
        hostAction(HOST_SIGNAL, SIGBUS, handler)
    end
    hostAction(HOST_SIGNAL, SIGSEGV, handler)
    if SIGSYS !== nothing
        hostAction(HOST_SIGNAL, SIGSYS, handler)
    end
    hostAction(HOST_SIGNAL, SIGFPE, handler)
end

# PORT: debug.c confirmTerminal
@pce function confirmTerminal(question::String, def::String)::status
    line = zeros(charA, 256)

    Cprintf("%s [%s] ? ", question, startswith(def, 'n') ? "ny" : "yn")
    if Cgetline(line, sizeof(line)) === nothing
        return startswith(def, 'y')
    end
    c = Char(line[1])
    if c == 'n' || c == 'N'
        return false
    elseif c == 'y' || c == 'Y'
        return true
    elseif c == '\0'
        return startswith(def, 'y')
    else
        Cprintf("Please answer 'yes' or 'no'\n")
        return confirmTerminal(question, def)
    end
end
