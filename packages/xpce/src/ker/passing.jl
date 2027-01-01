# UPSTREAM: swipl-devel packages/xpce/src/ker/passing.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Message passing: the lock of xpce, resolving a message to its implementation, pushing the arguments of a goal,
# executing it, reporting its errors, and `send` / `get` with everything built on them. `sendv` and `getv` are in h/kernel.jl.

# C chooses between Windows critical sections and pthread mutexes by macros SYS_*; one Julia lock serves every system.
# A thread is a task here (the variables of h/thread.h belong to the task as well).

# PORT: passing.c SYS_LOCK_T
"C's `SYS_LOCK_T`, a plain (not recursive) mutex: `recursive_mutex_t` below counts."
mutable struct SYS_LOCK_T
    const cond::Threads.Condition
    held::Bool
end
SYS_LOCK_T() = SYS_LOCK_T(Threads.Condition(), false)

# PORT: passing.c SYS_THREAD_SELF
@inline SYS_THREAD_SELF()::Task = current_task()

# PORT: passing.c SYS_LOCK
function SYS_LOCK(l::SYS_LOCK_T)::Nothing
    lock(l.cond)
    try
        while l.held
            wait(l.cond)
        end
        l.held = true
    finally
        unlock(l.cond)
    end
    return nothing
end

# PORT: passing.c SYS_TRYLOCK
function SYS_TRYLOCK(l::SYS_LOCK_T)::Bool
    lock(l.cond)
    try
        l.held && return false
        l.held = true
        return true
    finally
        unlock(l.cond)
    end
end

# PORT: passing.c SYS_UNLOCK
function SYS_UNLOCK(l::SYS_LOCK_T)::Nothing
    lock(l.cond)
    try
        l.held = false
        notify(l.cond; all=false)
    finally
        unlock(l.cond)
    end
    return nothing
end

# PORT: passing.c _mutex_t as recursive_mutex_t
"`owner` is `nothing` (C: 0) when nobody holds the lock."
mutable struct recursive_mutex_t
    @atomic owner::Union{Nothing, Task}
    count::Int
    const lock::SYS_LOCK_T
end

# PORT: passing.c RECURSIVE_MUTEX_INIT
RECURSIVE_MUTEX_INIT()::recursive_mutex_t = recursive_mutex_t(nothing, 0, SYS_LOCK_T())

"The changing statics of passing.c: `mutex`, the lock of xpce, and `redrawing`."
mutable struct passing_state
    const mutex::recursive_mutex_t
    redrawing::Bool
end
const S_passing = passing_state(RECURSIVE_MUTEX_INIT(), false)

# PORT: passing.c setRedrawing
@pce function setRedrawing(val::Bool)::Nothing
    S_passing.redrawing = val
end

# PORT: passing.c getRedrawing
@pce function getRedrawing()::Bool
    return S_passing.redrawing
end

# PORT: passing.c pceMTinit
@pce function pceMTinit()::Bool
    GD.XPCE_mt = true
    return true
end

# PORT: passing.c pceMTdetach
"A Prolog thread has terminated."
@pce function pceMTdetach()::Nothing
    destroyPceThreadData()
end

# PORT: passing.c LOCK
function LOCK()::Nothing
    if GD.XPCE_mt
        mutex = S_passing.mutex
        self = SYS_THREAD_SELF()

        if (@atomic mutex.owner) !== self
            SYS_LOCK(mutex.lock)
            @atomic mutex.owner = self
            mutex.count = 1
        else
            mutex.count += 1
        end
    end
    return nothing
end

# PORT: passing.c UNLOCK
function UNLOCK()::Nothing
    if GD.XPCE_mt
        mutex = S_passing.mutex
        self = SYS_THREAD_SELF()

        if (@atomic mutex.owner) === self
            mutex.count -= 1
            if mutex.count == 0
                @atomic mutex.owner = nothing
                SYS_UNLOCK(mutex.lock)
            end
        else
            @pceassert false
        end
    end
    return nothing
end

# Public API
# PORT: passing.c pceMTLock
@pce function pceMTLock()::Nothing
    LOCK()
end

# PORT: passing.c pceMTUnlock
@pce function pceMTUnlock()::Nothing
    UNLOCK()
end

# PORT: passing.c pceMTOwnsLock
"""
True if this thread holds the XPCE lock. Note that a non-threaded XPCE has no owner, so we must claim ownership: there is
no other thread that could hold it.
"""
@pce function pceMTOwnsLock()::Bool
    return !GD.XPCE_mt || (@atomic S_passing.mutex.owner) === SYS_THREAD_SELF()
end

# PORT: passing.c pceMTTryLock
@pce function pceMTTryLock()::Bool
    if GD.XPCE_mt
        mutex = S_passing.mutex
        self = SYS_THREAD_SELF()

        if (@atomic mutex.owner) !== self
            SYS_TRYLOCK(mutex.lock) || return false

            @atomic mutex.owner = self
            mutex.count = 1
        else
            mutex.count += 1
        end
    end

    return true
end

# PORT: passing.c pceMTUnlockAll
"""
Unlock/relock when we do a callback to Prolog. This provides similar multi-threading as using the Python GIL. The result
is the count `pceMTRelock` takes.
"""
@pce function pceMTUnlockAll()::Int
    rc = 0

    if GD.XPCE_mt && !S_passing.redrawing
        mutex = S_passing.mutex
        self = SYS_THREAD_SELF()

        if (@atomic mutex.owner) === self
            @pceassert mutex.count != 0
            rc = mutex.count
            @atomic mutex.owner = nothing
            mutex.count = 0
            SYS_UNLOCK(mutex.lock)
        end
    end

    return rc
end

# PORT: passing.c pceMTRelock
@pce function pceMTRelock(count::Int)::Nothing
    if GD.XPCE_mt && count != 0
        mutex = S_passing.mutex
        self = SYS_THREAD_SELF()

        @pceassert (@atomic mutex.owner) !== self
        SYS_LOCK(mutex.lock)
        @atomic mutex.owner = self
        mutex.count = count
    end
end

# PORT: passing.c pushGoal
function pushGoal(g::PceGoal)::Nothing
    LOCK()
    td = TheThreadData()
    g.parent = td.current_goal
    td.current_goal = g
    return nothing
end

# PORT: passing.c popGoal
function popGoal(g::PceGoal)::Nothing
    TheThreadData().current_goal = g.parent
    UNLOCK()
    return nothing
end

# PORT: passing.c pceSetErrorGoal
"""
    pceSetErrorGoal(g, err, context...)

Note the first error of a goal; always fails. The context is the value, name, index or object the error is about.
"""
Base.@constprop :none Base.@nospecializeinfer function pceSetErrorGoal(
    g::PceGoal, err::Int, @nospecialize(args...)
)::Bool
    if g.errcode != PCE_ERR_OK
        return FAIL
    end
    g.errcode = err

    if err == PCE_ERR_OK || err == PCE_ERR_NO_BEHAVIOUR || err == PCE_ERR_TOO_MANY_ARGS
        # no context
    elseif err == PCE_ERR_ARGTYPE || err == PCE_ERR_RETTYPE ||
        err == PCE_ERR_ANONARG_AFTER_NAMED
        g.errc1 = _get_result(args[1])                       # argument value
    elseif err == PCE_ERR_NO_NAMED_ARGUMENT
        g.errc1 = _get_result(args[1])                       # argument name
    elseif err == PCE_ERR_MISSING_ARGUMENT
        g.errc1 = _get_result(args[1])                       # index of missing arg
    elseif err == PCE_ERR_CODE_AS_GETMETHOD
        g.errc1 = _get_result(args[1])                       # offending code object
    elseif err == PCE_ERR_PERMISSION
        g.errc1 = _get_result(args[1])                       # offending operation
    elseif err == PCE_ERR_FUNCTION_FAILED
        g.errc1 = _get_result(args[1])                       # failing function
    elseif err == PCE_ERR_ERROR
        # no context
    end

    return FAIL
end

# PORT: passing.c getMethodMethodList
@pce function getMethodMethodList(list::PceAny, sel::Name)::Union{Nothing, PceMethod}
    if instanceOfObject(list, GD.ClassMethod)
        m::PceMethod = list

        m.name == sel && return m

        return nothing
    elseif instanceOfObject(list, GD.ClassChain)
        ch::Chain = list

        @for_cell cell ch begin
            m2 = getMethodMethodList(cell.value, sel)
            m2 === nothing || return m2
        end

        return nothing
    else
        errorPce(list, NAME_unexpectedType, CtoType("method|chain"))
        return nothing
    end
end

# PORT: passing.c getCatchAllMethodGoal
@pce function getCatchAllMethodGoal(g::PceGoal)::Union{Nothing, PceMethod}
    issend = g.flags & PCE_GF_SEND != 0
    cl0 = g.class
    cl::Class = cl0 === nothing ? classOfObject(g.receiver) : cl0

    mp = slotindex(Class, issend ? :send_catch_all : :get_catch_all)
    m::PceAny = issend ? cl.send_catch_all : cl.get_catch_all

    if isDefault(m)
        if issend
            m = getSendMethodClass(cl, NAME_catchAll)
        else
            m = getGetMethodClass(cl, NAME_catchAll)
        end

        if m !== nothing
            setDFlag(m, D_TYPENOWARN)
            assignField(cl, mp, m)
        else
            assignField(cl, mp, NIL)
        end
    end

    if notNil(m)
        return m
    end

    return nothing
end

# PORT: passing.c resolveImplementationGoal
@pce function resolveImplementationGoal(g::PceGoal)::status
    m::PceAny = nothing
    obj::PceAny = g.receiver
    issend = g.flags & PCE_GF_SEND != 0

    if isInteger(obj)
        g.receiver = obj = answerObject(GD.ClassNumber, obj)
    end

    if g.class === nothing
        if onFlag(obj, F_ACTIVE | F_ATTRIBUTE | F_SENDMETHOD | F_GETMETHOD)
            while isFunction(obj)
                m = if issend
                    getSendMethodFunction(obj, g.selector)
                else
                    getGetMethodFunction(obj, g.selector)
                end

                if m !== nothing
                    g.implementation = m
                    return SUCCEED
                end

                obj = getExecuteFunction(obj)
                if obj !== nothing
                    if isInteger(obj)
                        obj = answerObject(GD.ClassNumber, obj)
                    end
                    g.receiver = obj
                else
                    return pceSetErrorGoal(g, PCE_ERR_FUNCTION_FAILED, obj)
                end
            end

            if onFlag(obj, F_SENDMETHOD | F_GETMETHOD)
                ch = if issend
                    getAllSendMethodsObject(obj, OFF)
                else
                    getAllGetMethodsObject(obj, OFF)
                end

                if ch !== nothing
                    m = getMethodMethodList(ch, g.selector)
                    if m !== nothing
                        g.implementation = m
                        return SUCCEED
                    end
                end
            end

            if onFlag(obj, F_ATTRIBUTE)
                atts::Chain = getAllAttributesObject(obj, ON)

                @for_cell cell atts begin
                    att = Attribute(cell.value)

                    if att.name == g.selector
                        g.implementation = att
                        return SUCCEED
                    end
                end
            end
        end

        g.class = classOfObject(obj)
    end

    if issend
        m = getSendMethodClass(g.class, g.selector)
    else
        m = getGetMethodClass(g.class, g.selector)
    end

    if m !== nothing
        g.implementation = m
        return SUCCEED
    else
        old::Class = g.class
        delegate = old.delegate

        @for_cell cell delegate begin
            var = Variable(cell.value)

            val = getGetVariable(var, obj)
            if val !== nothing
                g.receiver = val
                g.class = nothing

                if resolveImplementationGoal(g) && g.flags & PCE_GF_CATCHALL == 0
                    return SUCCEED
                end
                g.flags &= ~PCE_GF_CATCHALL
                g.errcode = PCE_ERR_OK
            end
        end

        g.class = old
        g.receiver = obj
    end

    m = getCatchAllMethodGoal(g)
    if m !== nothing
        g.flags |= PCE_GF_CATCHALL
        g.implementation = m

        return SUCCEED
    end

    g.implementation = NIL                      # so isProperGoal() succeeds
    g.errcode = PCE_ERR_NO_BEHAVIOUR            # cause this need not be fatal
    return FAIL
end

"C's `(Type *)v->elements`: the types of a method."
function goalTypes(v::PceVector)::Vector{PceType}
    n = valInt(v.size)
    types = Vector{PceType}(undef, n)
    if n > 0
        elements = v.elements::Vector{PceAny}
        for i in 1:n
            types[i] = PceType(elements[i])
        end
    end
    return types
end

# PORT: passing.c pceResolveImplementation
@pce function pceResolveImplementation(g::PceGoal)::status
    g.va_allocated = 0
    g.va_type = nothing
    g.argn = 0

    resolveImplementationGoal(g) || return FAIL

    pushGoal(g)

    if objectIsInstanceOf(g.implementation, GD.ClassMethod)
        m = PceMethod(g.implementation)

        g.types = goalTypes(m.types)
        g.argc = length(g.types)
        if g.argc > 0 && g.types[g.argc].vector == ON
            g.va_type = g.types[g.argc]
            g.argc -= 1
            g.va_argc = 0
        end

        if g.flags & PCE_GF_GET != 0
            gm = GetMethod(m)
            g.return_type = gm.return_type
        end

        if onDFlag(m, D_HOSTMETHOD)
            g.flags |= PCE_GF_HOST
        end
    else                                        # TBD: reorganise hierarchy!
        if g.flags & PCE_GF_SEND != 0
            g.argc = 1
            if objectIsInstanceOf(g.implementation, GD.ClassObjOfVariable)
                v = Variable(g.implementation)

                g.types = PceType[v.type]
            elseif objectIsInstanceOf(g.implementation, GD.ClassClassVariable)
                cv = ClassVariable(g.implementation)

                g.types = PceType[cv.type]
            else                                # Attribute
                g.types = PceType[GD.TypeAny]
            end
        else
            g.argc = 0
        end
    end

    return SUCCEED
end

# PORT: passing.c pceInitArgumentsGoal
@pce function pceInitArgumentsGoal(g::PceGoal)::Nothing
    an = g.argc

    if an > PCE_GOAL_DIRECT_ARGS
        g.flags |= PCE_GF_ALLOCATED
    end

    g.argv = fill!(Vector{PceAny}(undef, an), nothing)

    if g.flags & PCE_GF_CATCHALL != 0 && g.flags & PCE_GF_HOSTARGS == 0
        pcePushArgument(g, g.selector)
    end
end

# PORT: passing.c pceVaAddArgGoal
@pce function pceVaAddArgGoal(g::PceGoal, value::PceAny)::Nothing
    if g.va_argc >= g.va_allocated
        if g.va_allocated != 0
            nsize = g.va_allocated * 2

            resize!(g.va_argv, nsize)
            g.va_allocated = nsize
        else
            g.va_allocated = 8
            g.va_argv = Vector{PceAny}(undef, g.va_allocated)
            g.flags |= PCE_GF_VA_ALLOCATED
        end
    end

    g.va_argc += 1
    g.va_argv[g.va_argc] = value
end

# PORT: passing.c pcePushGoal
@pce function pcePushGoal(g::PceGoal)::Nothing
    pushGoal(g)
end

# PORT: passing.c pceFreeGoal
"C frees the argument vectors here too (PCE_GF_ALLOCATED, PCE_GF_VA_ALLOCATED); they are Julia's."
@pce function pceFreeGoal(g::PceGoal)::Nothing
    if g === TheThreadData().current_goal
        popGoal(g)
    end
end

# PORT: passing.c pcePushArgument
"Push anonymous argument."
@pce function pcePushArgument(g::PceGoal, arg::PceAny)::Bool
    if g.argn >= 0
        if g.argn < g.argc
            t = g.types[g.argn + 1]
            v = checkType(arg, t, g.receiver)

            if v !== nothing
                g.argv[g.argn + 1] = v
                g.argn += 1
                return SUCCEED
            else
                @goto err_argtype
            end
        else
            va_type = g.va_type
            if va_type !== nothing
                v = checkType(arg, va_type, g.receiver)

                if v !== nothing
                    pceVaAddArgGoal(g, v)
                    return SUCCEED
                else
                    @goto err_argtype
                end
            else
                if offDFlag(g.implementation, D_TYPENOWARN)
                    pceSetErrorGoal(g, PCE_ERR_TOO_MANY_ARGS)
                end

                return FAIL
            end
        end
    else
        return pceSetErrorGoal(g, PCE_ERR_ANONARG_AFTER_NAMED, arg)
    end

    @label err_argtype
    if offDFlag(g.implementation, D_TYPENOWARN)
        pceSetErrorGoal(g, PCE_ERR_ARGTYPE, arg)
    end

    return FAIL
end

# PORT: passing.c pcePushNamedArgument
@pce function pcePushNamedArgument(
    g::PceGoal, name::Union{Nothing, Name}, arg::PceAny
)::Bool
    if name === nothing
        return pcePushArgument(g, arg)
    end

    if g.argn >= g.argc && g.va_type !== nothing
        return pcePushArgument(g, answerObject(GD.ClassBinding, name, arg))
    end

    for i in 0:(g.argc - 1)
        if g.types[i + 1].argument_name == name
            v = checkType(arg, g.types[i + 1], g.receiver)

            g.argn = -1

            if v !== nothing
                g.argv[i + 1] = v
                return SUCCEED
            else
                if offDFlag(g.implementation, D_TYPENOWARN)
                    g.argn = i
                    pceSetErrorGoal(g, PCE_ERR_ARGTYPE, arg)
                end
                return FAIL
            end
        end
    end

    pceSetErrorGoal(g, PCE_ERR_NO_NAMED_ARGUMENT, name)

    return false
end

# PORT: passing.c fillDefaultsGoal
@pce function fillDefaultsGoal(g::PceGoal)::Bool
    n = g.argc

    for i in 0:(n - 1)
        if g.argv[i + 1] === nothing
            val = checkType(DEFAULT, g.types[i + 1], g.receiver)
            if val !== nothing
                g.argv[i + 1] = val
            else
                if offDFlag(g.implementation, D_TYPENOWARN)
                    pceSetErrorGoal(g, PCE_ERR_MISSING_ARGUMENT, toInt(i))
                end

                return FAIL
            end
        end
    end

    return SUCCEED
end

# PORT: passing.c DEBUGGER
"`@DEBUGGER g`: evaluate `g` when debugging is on."
macro DEBUGGER(g)
    return quote
        if GD.PCEdebugging
            $(esc(g))
        end
        nothing
    end
end

# C casts a function pointer to one type per number of arguments (VAGetFunc0 to VAGetFunc10, GetFunc0 to GetFunc11,
# VASendFunc0 to VASendFunc10, SendFunc0 to SendFunc13) and has one `case` for each; a Julia call takes the arguments as
# they are. What stays is the largest number of each kind: more is an assertion failure, and the goal fails.

"The most arguments of a get or send method, with (`va`) and without a vector of further arguments."
const MAX_GETFUNC_ARGS = (va=10, fixed=11)
const MAX_SENDFUNC_ARGS = (va=10, fixed=13)

"The `switch(g->argc)` of `pceExecuteGoal` for get-methods."
function callGetGoal(g::PceGoal, f::GetFunc)::PceAny
    r = g.receiver
    a = view(g.argv, 1:(g.argc))

    if g.va_type !== nothing
        if g.argc <= MAX_GETFUNC_ARGS.va
            return callGet(f, r, a..., g.va_argc, g.va_argv)
        end
    elseif g.argc <= MAX_GETFUNC_ARGS.fixed
        return callGet(f, r, a...)
    end

    @pceassert false
    return nothing
end

"The `switch(g->argc)` of `pceExecuteGoal` for send-methods."
function callSendGoal(g::PceGoal, f::SendFunc)::Bool
    r = g.receiver
    a = view(g.argv, 1:(g.argc))

    if g.va_type !== nothing
        if g.argc <= MAX_SENDFUNC_ARGS.va
            return callSend(f, r, a..., g.va_argc, g.va_argv)
        end
    elseif g.argc <= MAX_SENDFUNC_ARGS.fixed
        return callSend(f, r, a...)
    end

    @pceassert false
    return FAIL
end

"The arguments of a goal for a code object: the fixed ones and `cv`, the code vector of the others."
function codeArguments(g::PceGoal, cv::PceAny)::Vector{PceAny}
    av = Vector{PceAny}(undef, g.argc + 1)
    for i in 1:(g.argc)
        av[i] = g.argv[i]
    end
    av[g.argc + 1] = cv
    return av
end

# PORT: passing.c pceExecuteGoal
"""
Execute the goal. For get-goals, the return-value is stored in `g.rval`. Success/failure of the goal is indicated using the
return value of this function.
"""
@pce function pceExecuteGoal(g::PceGoal)::status
    if !fillDefaultsGoal(g)
        pceReportErrorGoal(g)
        return FAIL
    end

    if objectIsInstanceOf(g.implementation, GD.ClassMethod)
        rval::Bool = FAIL
        fval::PceAny = nothing
        m = PceMethod(g.implementation)
        isget = g.flags & PCE_GF_GET != 0
        receiver = g.receiver
        protect = isObject(receiver)

        if protect                              # the method may drop the last
            addCodeReference(receiver)          # reference to its receiver
        end

        @DEBUGGER pcePrintEnterGoal(g)
        prof_node = if GD.PceProfile.call !== nothing
            callField(
                Union{Nothing, Int},
                GD.PceProfile.call::Function,
                g.implementation,
                GD.PceProfile.handle
            )
        else
            nothing
        end

        # `m->function`: a GetFunc or a SendFunc, by the kind of the goal
        getf = isget ? GetMethod(m).function : nothing
        sendf = isget ? nothing : SendMethod(m).function

        if getf !== nothing                     # C-function implemented, get method
            fval = callGetGoal(g, getf)
            g.rval = fval
            rval = fval !== nothing
        elseif sendf !== nothing                # C-function implemented, send method
            rval = callSendGoal(g, sendf)
        else                                    # not a C-function
            if objectIsInstanceOf(m.message, GD.ClassCode)
                if objectIsInstanceOf(m.message, GD.ClassFunction)
                    # A function object
                    f = PceFunction(m.message)

                    if g.va_type !== nothing
                        cv = createCodeVectorv(g.va_argc, g.va_argv)
                        av = codeArguments(g, rawptr(cv))
                        addCodeReference(cv)

                        @withReceiver g.receiver m.context begin
                            fval = getForwardFunctionv(f, g.argc, av)
                        end

                        delCodeReference(cv)
                        doneCodeVector(cv)
                    else
                        @withReceiver g.receiver m.context begin
                            fval = getForwardFunctionv(f, g.argc, g.argv)
                        end
                    end

                    if fval !== nothing
                        if isget
                            g.rval = fval
                        end
                        rval = SUCCEED
                    else
                        rval = FAIL
                    end
                else                            # a procedure (code) object
                    if isget
                        pceSetErrorGoal(g, PCE_ERR_CODE_AS_GETMETHOD, m.message)
                        rval = FAIL
                        @goto out
                    end

                    if g.va_type !== nothing
                        cv = createCodeVectorv(g.va_argc, g.va_argv)
                        av = codeArguments(g, rawptr(cv))
                        addCodeReference(cv)

                        @withReceiver g.receiver m.context begin
                            rval = forwardCodev(m.message, g.argc, av)
                        end

                        delCodeReference(cv)
                        doneCodeVector(cv)
                    else
                        @withReceiver g.receiver m.context begin
                            rval = forwardCodev(m.message, g.argc, g.argv)
                        end
                    end
                end
            else
                rval = hostCall(g) != 0
            end
        end

        @label out
        if prof_node !== nothing && GD.PceProfile.exit !== nothing
            callField(Nothing, GD.PceProfile.exit::Function, prof_node)
        end
        @DEBUGGER pcePrintReturnGoal(g, rval)
        if protect
            delCodeReference(receiver)
        end
        return rval
        # end of method-implementation

    elseif objectIsInstanceOf(g.implementation, GD.ClassObjOfVariable)
        var = Variable(g.implementation)
        field = valInt(var.offset)

        if g.flags & PCE_GF_SEND != 0
            assignField(g.receiver, field, g.argv[1])
        else
            value = Instance(g.receiver).slots[field + 1]::PceAny
            if isClassDefault(value)
                v = getGetVariable(var, g.receiver)

                if v !== nothing
                    g.rval = v
                else
                    @DEBUGGER pcePrintReturnGoal(g, FAIL)
                    return FAIL
                end
            else
                g.rval = value
            end

            @DEBUGGER pcePrintReturnGoal(g, SUCCEED)
        end

        return SUCCEED
    elseif objectIsInstanceOf(g.implementation, GD.ClassClassVariable)
        cvar = ClassVariable(g.implementation)

        if g.flags & PCE_GF_SEND != 0
            return pceSetErrorGoal(g, PCE_ERR_PERMISSION, NAME_write)
        else
            g.rval = getValueClassVariable(cvar)

            @DEBUGGER pcePrintReturnGoal(g, SUCCEED)
            return SUCCEED
        end
    elseif objectIsInstanceOf(g.implementation, GD.ClassAttribute)
        a = Attribute(g.implementation)

        @DEBUGGER pcePrintReturnGoal(g, SUCCEED)
        if g.flags & PCE_GF_SEND != 0
            @assign a value g.argv[1]
        else
            g.rval = a.value
        end

        return SUCCEED
    end

    @pceassert false
    return FAIL
end

# PORT: passing.c getNamedArgument
function getNamedArgument(obj::PceAny, an::Ref{PceAny}, av::Ref{PceAny})::Bool
    if isObject(obj) && onFlag(obj, F_ISBINDING)
        b = Binding(obj)

        an[] = b.name
        av[] = b.value

        return SUCCEED
    end

    return FAIL
end

# PORT: passing.c pceReportErrorGoal
@pce function pceReportErrorGoal(g::PceGoal)::Nothing
    if g.flags & PCE_GF_THROW != 0              # already an exception pending!
        return nothing
    end

    if TheThreadData().current_goal !== g       # if there is no implementation
        pushGoal(g)
        pushed = true
    else
        pushed = false
    end

    err = g.errcode
    if err == PCE_ERR_OK
        # nothing to report
    elseif err == PCE_ERR_NO_BEHAVIOUR
        arrow = g.flags & PCE_GF_SEND != 0 ? CtoName("->") : CtoName("<-")

        g.argc = 0                              # make the goal argument sane
        g.va_type = nothing
        errorPce(g.receiver, NAME_noBehaviour, arrow, g.selector)
    elseif err == PCE_ERR_ARGTYPE
        an = g.argn
        t = g.types[an + 1]

        errorTypeMismatch(g.receiver, g.implementation, an + 1, t, g.errc1)
    elseif err == PCE_ERR_RETTYPE
        errorPce(g.implementation, NAME_badReturnValue, g.errc1, g.return_type)
    elseif err == PCE_ERR_TOO_MANY_ARGS
        errorPce(g.implementation, NAME_argumentCount, toInt(g.argc))
    elseif err == PCE_ERR_ANONARG_AFTER_NAMED
        errorPce(g.implementation, NAME_unboundAfterBoundArgument)
    elseif err == PCE_ERR_NO_NAMED_ARGUMENT
        errorPce(g.implementation, NAME_noNamedArgument, g.errc1)
    elseif err == PCE_ERR_MISSING_ARGUMENT
        an = valInt(g.errc1)
        t = g.types[an + 1]

        if instanceOfObject(g.implementation, GD.ClassObjOfVariable)
            argname = Variable(g.implementation).name
        else
            argname = t.argument_name
            if isNil(argname)
                argname = CtoName("?")
            end
        end

        errorPce(
            g.implementation, NAME_missingArgument, toInt(an + 1), argname, getNameType(t)
        )
    elseif err == PCE_ERR_FUNCTION_FAILED       # this is not (yet) reported
    # nothing
    elseif err == PCE_ERR_ERROR
        # nothing
    else
        Cprintf("Unknown error: %d\n", g.errcode)
    end

    if pushed
        popGoal(g)
    end
end

# PORT: passing.c vm_send
@pce function vm_send(
    receiver::PceAny, selector::Name, class::Union{Nothing, Class}, argc::Int,
    argv::AbstractVector{PceAny}
)::status
    g = pce_goal()

    g.va_argc = 0
    g.flags = PCE_GF_SEND
    g.receiver = receiver
    g.class = class
    g.selector = selector
    g.errcode = PCE_ERR_OK

    if pceResolveImplementation(g)
        an = Ref{PceAny}(nothing)
        av = Ref{PceAny}(nothing)

        pceInitArgumentsGoal(g)
        for i in 1:argc
            if getNamedArgument(argv[i], an, av)
                if !pcePushNamedArgument(g, an[], av[])
                    if g.errcode == PCE_ERR_NO_NAMED_ARGUMENT
                        if pcePushArgument(g, argv[i])
                            g.errcode = PCE_ERR_OK
                            continue
                        end
                        pceSetErrorGoal(g, PCE_ERR_NO_NAMED_ARGUMENT, an[])
                    end
                    @goto error
                end
            else
                pcePushArgument(g, argv[i]) || @goto error
            end
        end
        rval = pceExecuteGoal(g)
        pceFreeGoal(g)
        return rval
    end

    @label error
    pceReportErrorGoal(g)
    pceFreeGoal(g)

    return FAIL
end

# PORT: passing.c vm_get
@pce function vm_get(
    receiver::PceAny, selector::Name, class::Union{Nothing, Class}, argc::Int,
    argv::AbstractVector{PceAny}
)::PceAny
    g = pce_goal()

    g.va_argc = 0
    g.flags = PCE_GF_GET
    g.receiver = receiver
    g.class = class
    g.selector = selector
    g.errcode = PCE_ERR_OK

    if pceResolveImplementation(g)
        an = Ref{PceAny}(nothing)
        av = Ref{PceAny}(nothing)

        pceInitArgumentsGoal(g)
        for i in 1:argc
            if getNamedArgument(argv[i], an, av)
                pcePushNamedArgument(g, an[], av[]) || @goto error
            else
                pcePushArgument(g, argv[i]) || @goto error
            end
        end
        rval = pceExecuteGoal(g)
        pceFreeGoal(g)
        if rval
            return g.rval
        end
        return nothing

        @label error
        pceFreeGoal(g)
    end

    pceReportErrorGoal(g)

    return nothing
end

"The lines `sendSendMethod` and `getGetGetMethod` share: the types of `types` and what they say of the number of arguments."
function initTypesGoal(g::PceGoal, types::PceVector)::Nothing
    g.types = goalTypes(types)
    g.argc = length(g.types)
    if g.argc > 0 && g.types[g.argc].vector == ON
        g.va_type = g.types[g.argc]
        g.argc -= 1
        g.va_argc = 0
    else
        g.va_type = nothing
    end
    return nothing
end

# PORT: passing.c sendSendMethod
@pce function sendSendMethod(
    sm::SendMethod, receiver::PceAny, argc::Int, argv::AbstractVector{PceAny}
)::status
    g = pce_goal()

    # this is pceResolveImplementation()
    g.selector = sm.name
    g.va_allocated = 0
    g.va_argc = 0
    g.argn = 0
    g.flags = PCE_GF_SEND
    g.receiver = receiver
    g.implementation = sm
    g.errcode = PCE_ERR_OK

    if onDFlag(sm, D_HOSTMETHOD)
        g.flags |= PCE_GF_HOST
    end

    pushGoal(g)

    initTypesGoal(g, sm.types)

    # and this is as vm_send()
    an = Ref{PceAny}(nothing)
    av = Ref{PceAny}(nothing)
    pceInitArgumentsGoal(g)
    for i in 1:argc
        if getNamedArgument(argv[i], an, av)
            pcePushNamedArgument(g, an[], av[]) || @goto error
        else
            pcePushArgument(g, argv[i]) || @goto error
        end
    end
    rval = pceExecuteGoal(g)
    pceFreeGoal(g)
    return rval

    @label error
    popGoal(g)
    pceReportErrorGoal(g)

    return FAIL
end

# PORT: passing.c getGetGetMethod
@pce function getGetGetMethod(
    gm::GetMethod, receiver::PceAny, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    g = pce_goal()

    # this is pceResolveSend()
    g.selector = gm.name
    g.va_allocated = 0
    g.va_argc = 0
    g.argn = 0
    g.flags = PCE_GF_GET
    g.receiver = receiver
    g.implementation = gm
    g.errcode = PCE_ERR_OK
    g.return_type = gm.return_type

    if onDFlag(gm, D_HOSTMETHOD)
        g.flags |= PCE_GF_HOST
    end

    initTypesGoal(g, gm.types)

    # and this is as vm_get()
    an = Ref{PceAny}(nothing)
    av = Ref{PceAny}(nothing)
    pceInitArgumentsGoal(g)
    for i in 1:argc
        if getNamedArgument(argv[i], an, av)
            pcePushNamedArgument(g, an[], av[]) || @goto error
        else
            pcePushArgument(g, argv[i]) || @goto error
        end
    end
    rval = pceExecuteGoal(g)
    pceFreeGoal(g)
    if rval
        return g.rval
    end
    return nothing

    @label error
    pceReportErrorGoal(g)

    return nothing
end

#		 /*******************************
#		 *     HOST-CALLING SUPPORT	*
#		 *******************************/

# PORT: passing.c pceGetArgumentTypeGoal
"""
Determines type and argument location for the next argument. Location -1 indicates the argument must be placed in the
variable-argument list.
"""
@pce function pceGetArgumentTypeGoal(
    g::PceGoal, name::Union{Nothing, Name}, type::Ref{Union{Nothing, PceType}},
    ai::Ref{Int}
)::Bool
    if name !== nothing
        if g.argn >= g.argc && g.va_type !== nothing
            type[] = g.va_type
            ai[] = -1                           # Means use vararg list
            return SUCCEED
        end

        g.argn = -1

        for i in 0:(g.argc - 1)
            if g.types[i + 1].argument_name == name
                type[] = g.types[i + 1]
                ai[] = i

                return SUCCEED
            end
        end

        return pceSetErrorGoal(g, PCE_ERR_NO_NAMED_ARGUMENT, name)
    end

    if g.argn >= 0
        if g.argn < g.argc
            type[] = g.types[g.argn + 1]
            ai[] = g.argn
            g.argn += 1

            return SUCCEED
        else
            if g.va_type !== nothing
                type[] = g.types[g.argn + 1]
                ai[] = -1

                return SUCCEED
            else
                if offDFlag(g.implementation, D_TYPENOWARN)
                    pceSetErrorGoal(g, PCE_ERR_TOO_MANY_ARGS)
                end

                return FAIL
            end
        end
    else
        return pceSetErrorGoal(g, PCE_ERR_ANONARG_AFTER_NAMED, NIL)
    end
end

# C defines `sendv` and `getv` here as functions for the host, and in h/kernel.h as macros that do the same: the macros'
# port (h/kernel.jl) is both.

# PORT: passing.c qadSendv
"QuickAndDirtySend"
@pce function qadSendv(
    r::PceAny, selector::Name, ac::Int, av::AbstractVector{PceAny}
)::status
    implementation = getSendMethodClass(classOfObject(r), selector)

    if instanceOfObject(implementation, GD.ClassSendMethod)
        f = SendMethod(implementation).function
        if f !== nothing && offDFlag(implementation, D_CXX | D_TRACE | D_BREAK) && ac <= 6
            obj = isObject(r)

            if obj
                addCodeReference(r)             # the method may drop the last
            end                                 # reference to its receiver
            rval = callSend(f, r, view(av, 1:ac)...)
            if obj
                delCodeReference(r)
            end

            return rval
        end
    end

    return vm_send(r, selector, classOfObject(r), ac, av)
end

# PORT: passing.c qadGetv
"QuickAndDirtyGet"
@pce function qadGetv(
    r::PceAny, selector::Name, ac::Int, av::AbstractVector{PceAny}
)::PceAny
    implementation = getGetMethodClass(classOfObject(r), selector)

    if instanceOfObject(implementation, GD.ClassGetMethod)
        f = GetMethod(implementation).function
        if f !== nothing && offDFlag(implementation, D_CXX | D_TRACE | D_BREAK) && ac <= 6
            return callGet(f, r, view(av, 1:ac)...)
        end
    end

    return vm_get(r, selector, classOfObject(r), ac, av)
end

#		/********************************
#		*        VARARG VERSIONS	*
#		********************************/

"C's loop over `va_list`: the arguments up to the first NULL. Compiled once for all lists, as `eav_args` is (ker/object.jl)."
Base.@constprop :none Base.@nospecializeinfer function vaArguments(
    @nospecialize(args::Tuple)
)::Vector{PceAny}
    argv = eav_args(args)
    @pceassert length(argv) <= VA_PCE_MAX_ARGS
    return argv
end

# PORT: passing.c send as sendPCE
"""
    sendPCE(receiver, selector, args...)

C's `send(receiver, selector, args..., EAV)`. An argument that is NULL ends the arguments, as in C.
"""
Base.@constprop :none Base.@nospecializeinfer function sendPCE(
    @nospecialize(receiver), @nospecialize(selector), @nospecialize(args...)
)::Bool
    argv = vaArguments(args)

    return vm_send(receiver, selector, nothing, length(argv), argv)
end

# PORT: passing.c get as getPCE
"""
    getPCE(receiver, selector, args...)

C's `get(receiver, selector, args..., EAV)`. An argument that is NULL ends the arguments, as in C.
"""
Base.@constprop :none Base.@nospecializeinfer function getPCE(
    @nospecialize(receiver), @nospecialize(selector), @nospecialize(args...)
)::PceAny
    argv = vaArguments(args)

    return vm_get(receiver, selector, nothing, length(argv), argv)
end

#		 /*******************************
#		 *     PUBLIC RESOLVE SUPPORT   *
#		 *******************************/

# PORT: passing.c resolveSendMethodObject
@pce function resolveSendMethodObject(
    obj::PceAny, class::Union{Nothing, Class}, sel::Name, receiver::Ref{PceAny}
)::PceAny
    g = pce_goal()

    g.receiver = obj
    g.class = class
    g.selector = sel
    g.flags = PCE_GF_SEND
    g.errcode = PCE_ERR_OK

    if resolveImplementationGoal(g) && g.flags & PCE_GF_CATCHALL == 0
        receiver[] = g.receiver
        return g.implementation
    end

    return nothing
end

# PORT: passing.c resolveGetMethodObject
@pce function resolveGetMethodObject(
    obj::PceAny, class::Union{Nothing, Class}, sel::Name, receiver::Ref{PceAny}
)::PceAny
    g = pce_goal()

    g.receiver = obj
    g.class = class
    g.selector = sel
    g.flags = PCE_GF_GET
    g.errcode = PCE_ERR_OK

    if resolveImplementationGoal(g) && g.flags & PCE_GF_CATCHALL == 0
        receiver[] = g.receiver
        return g.implementation
    end

    return nothing
end
