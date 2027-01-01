# UPSTREAM: swipl-devel packages/xpce/src/ker/trace.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# The tracer: printing goals, the back trace, the enter and return ports and the prompt at a break point.

# PORT: trace.c resetDebugger
@pce function resetDebugger()::Nothing
    TheThreadData().current_goal = nothing
    TheThreadData().service_mode = PCE_EXEC_USER
end

# PORT: trace.c initDebugger
@pce function initDebugger()::Nothing
    resetDebugger()
end

# PORT: trace.c isProperGoal
# DIVERGES: C also refuses a goal whose address is below the top of the C stack, the frame of a function that has returned.
# A goal is a record on the heap here and stays valid as long as something refers to it, so there is no such test.
@pce function isProperGoal(g::Union{Nothing, PceGoal})::Bool
    g === nothing && return FAIL

    return isProperObject(g.implementation) && isProperObject(g.receiver)
end

# PORT: trace.c levelGoal
@pce function levelGoal(g::Union{Nothing, PceGoal})::Int
    i = 0

    while isProperGoal(g)
        i += 1
        g = g.parent
    end

    return i
end

# PORT: trace.c actionHelp
@pce function actionHelp()::Nothing
    writef("\nXPCE Tracer options:\n")
    writef(" a\t\tabort\t\tAbort to host-language toplevel\n")
    writef(" b\t\tbreak\t\tStart interactive toplevel\n")
    writef(" e[iwef] [id]\terror kind\tSet kind to [ignored/warning/error/fatal]\n")
    writef(" g[h] [depth]\tgoals\t\tPrint stack [host]\n")
    writef(" q\t\tquit\t\tQuit XPCE\n")
    writef(" c\t\tcontinue\tContinue execution\n")
    writef(" ? (h)\t\thelp\t\tPrint this text\n\n")
end

"C's `atoi` of a word that starts with a digit."
function wordNumber(s::AbstractString)::Int
    n = 0
    for c in s
        isdigit(c) || break
        n = 10n + (c - '0')
    end
    return n
end

# PORT: trace.c breakGoal
@pce function breakGoal(g::PceGoal)::Nothing
    buf = zeros(charA, LINESIZE)

    @label start
    writef(" ? ")
    Cflush()

    if Cgetline(buf, sizeof(buf)) !== nothing
        numarg::PceInt = DEFAULT
        len = something(findfirst(==(0x00), buf), length(buf) + 1) - 1
        argv = split(String(buf[1:len]))
        argc = length(argv)

        if argc >= 2 && isdigit(argv[2][1])
            numarg = toInt(wordNumber(argv[2]))
        end

        argc == 0 && return nothing

        cmd = argv[1][1]
        sub = ncodeunits(argv[1]) > 1 ? argv[1][nextind(argv[1], 1)] : '\0'
        if cmd == 'g'
            depth = isDefault(numarg) ? 5 : valInt(numarg)
            @ServiceMode PCE_EXEC_SERVICE begin
                if sub == 'h'
                    hostAction(HOST_BACKTRACE, depth)
                else
                    pceBackTrace(g, depth)
                end
            end
            @goto again
        elseif cmd == 'b'
            if hostAction(HOST_BREAK) == 0
                sendPCE(HostObject(), NAME_break)
            end
            @goto again
        elseif cmd == 'a'
            if hostAction(HOST_ABORT) == 0
                sendPCE(HostObject(), NAME_abort)
            end
            @goto again                         # should not happen
        elseif cmd == 'e'
            if argc == 2
                e = getConvertError(GD.ClassError, CtoName(String(argv[2])))
                if e === nothing
                    writef("No such error: %s\n", CtoName(String(argv[2])))
                    @goto again
                end
            else
                e = getConvertError(GD.ClassError, GD.PCE.last_error)
                if e === nothing
                    writef("No current error\n")
                    @goto again
                end
            end

            err::Error = e
            if sub == 'i'
                @assign err kind NAME_ignored
            elseif sub == 'e'
                @assign err kind NAME_error
            elseif sub == 'f'
                @assign err kind NAME_fatal
            else                                # 'w' and all others
                @assign err kind NAME_warning
            end

            writef("Switched error \"%s\" to ->kind \"%s\"\n", err.id, err.kind)

            @goto again
        elseif cmd == 'q'
            debuggingPce(GD.PCE, OFF)
            sendPCE(GD.PCE, NAME_die)
            exit(1)                             # should not happen
        elseif cmd == 'c'
            return nothing
        elseif cmd == '?' || cmd == 'h'
            actionHelp()
            @goto again
        else
            writef("Unknown option. (? for help)\n")
            @goto again
        end
    else
        hostAction(HOST_HALT)
        exit(1)
    end

    @label again
    writef("[%d] ", toInt(levelGoal(g)))
    writeGoal(g)
    @goto start
end

# PORT: trace.c writeGoal
"""
NOTES:

  * not-yet-filled aguments are NULL
  * Foreign-arguments are non-NULL, but otherwise only know to the foreign-language. This must be handled using a
    call-back.
"""
@pce function writeGoal(g::Union{Nothing, PceGoal})::Nothing
    if !isProperGoal(g)
        writef("<bad goal-frame>")
        return nothing
    end

    if g.flags & PCE_GF_SEND != 0
        arrow = CtoName("->")
    elseif g.flags & PCE_GF_GET != 0
        arrow = CtoName("<-")
    else
        return nothing                          # unknown goal
    end

    id::PceAny = if notNil(g.implementation)
        qadGetv(g.implementation, NAME_manIndicator, 0, PceAny[])
    else
        CtoName("?")
    end

    writef("%s %O %s%s(", id, g.receiver, arrow, g.selector)

    if g.flags & PCE_GF_HOSTARGS != 0
        if GD.TheCallbackFunctions.writeGoalArgs !== nothing
            callField(Bool, GD.TheCallbackFunctions.writeGoalArgs::Function, g)
        else
            writef("<host goal-frame>")
        end
    else
        argn = 0

        for i in 1:(g.argc)
            argn > 0 && writef(", ")
            argn += 1
            if g.argv[i] !== nothing
                writef("%O", g.argv[i])
            else
                writef("(nil)")
            end
        end
        if g.va_type !== nothing
            for i in 1:(g.va_argc)
                argn > 0 && writef(", ")
                argn += 1
                writef("%O", g.va_argv[i])
            end
        end
    end

    writef(")")
end

# PORT: trace.c pceBackTrace
@pce function pceBackTrace(g::Union{Nothing, PceGoal}, depth::Int)::Nothing
    if g === nothing
        g = TheThreadData().current_goal
        if g === nothing
            writef("\t<No goal>\n")
        end
    end
    level = levelGoal(g)

    if depth == 0
        depth = 5
    end

    while depth > 0 && isProperGoal(g)
        writef("\t[%2d] ", toInt(level))
        writeGoal(g)
        writef("\n")
        depth -= 1
        g = g.parent
        level -= 1
    end
end

# PORT: trace.c writeErrorGoal
@pce function writeErrorGoal()::Nothing
    g = TheThreadData().current_goal

    while isProperGoal(g) && g.flags & PCE_GF_EXCEPTION == 0
        g = g.parent
    end

    if isProperGoal(g)
        writeGoal(g)
    else
        writef("\t<No exception goal>\n")
    end
end

# PORT: trace.c pceDebugging
@pce function pceDebugging(subject::Name)::Bool
    if TheThreadData().service_mode == PCE_EXEC_SERVICE
        return FAIL
    end

    return memberChain(GD.PCEdebugSubjects, subject)
end

# PORT: trace.c pcePrintEnterGoal
@pce function pcePrintEnterGoal(g::PceGoal)::Nothing
    if DebuggingProgramObject(g.implementation, D_TRACE_ENTER | D_BREAK_ENTER) &&
        g.flags & PCE_GF_HOST == 0
        writef("[%d] enter ", toInt(levelGoal(g)))
        writeGoal(g)
        if DebuggingProgramObject(g.implementation, D_BREAK_ENTER)
            breakGoal(g)
        else
            writef("\n")
        end
    end
end

# PORT: trace.c pcePrintReturnGoal
@pce function pcePrintReturnGoal(g::PceGoal, rval::status)::Nothing
    if g.flags & PCE_GF_HOST != 0
        return nothing
    end

    if rval
        if !DebuggingProgramObject(g.implementation, D_TRACE_EXIT | D_BREAK_EXIT)
            return nothing
        end
        do_break = DebuggingProgramObject(g.implementation, D_BREAK_EXIT)
        port = NAME_exit
    else
        if !DebuggingProgramObject(g.implementation, D_TRACE_FAIL | D_BREAK_FAIL)
            return nothing
        end
        port = NAME_fail
        do_break = DebuggingProgramObject(g.implementation, D_BREAK_FAIL)
    end

    writef("[%d] %s ", toInt(levelGoal(g)), port)
    writeGoal(g)

    if rval && g.flags & PCE_GF_GET != 0
        writef(" --> %O", g.rval)
    end

    if do_break
        breakGoal(g)
    else
        writef("\n")
    end
end
