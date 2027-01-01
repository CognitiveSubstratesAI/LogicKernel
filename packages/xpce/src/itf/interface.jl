# UPSTREAM: swipl-devel packages/xpce/src/itf/interface.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# The `void *` of the host is a `hostHandle`, a `va_list` the tuple of the arguments. A C function here that returns `int` and
# means true or false returns `status`.

# PORT: interface.c pce_delayed
"An object whose host reference is to be dropped; `next` is the rest of the list."
mutable struct pce_delayed
    object::PceAny
    next::Union{Nothing, pce_delayed}
end

"The variables of interface.c."
mutable struct interface_state
    @atomic delayed_host_refs::Union{Nothing, pce_delayed}
    draining::Bool                 # pceDrainHostReferences
    dm::Union{Nothing, DisplayManager}         # pceRedraw
end
const S_interface = interface_state(nothing, false, nothing)

# ── C --> PCE ───────────────────────────────────────────────────────────────

# PORT: interface.c cToPceInteger
@pce function cToPceInteger(i::Int)::PceAny
    n = toInt(i)

    if valInt(n) != i
        errorPce(GD.PCE, NAME_intRange)
        return nothing
    end

    return n
end

# PORT: interface.c cToPceReal
@pce function cToPceReal(f::Float64)::PceAny
    return toNum(f)
end

# PORT: interface.c cToPceStringA
@pce function cToPceStringA(
    assoc::Name, s::String, len::Int, translate::Bool
)::PceAny
    ss = PceString()

    str_set_n_ascii(ss, len, s)
    c = StringToScratchCharArray(ss)

    if translate
        str = pceNew(assoc, GD.ClassString, 1, PceAny[c])
    else
        av = PceAny[GD.name_procent_s, c]
        str = pceNew(assoc, GD.ClassString, 2, av)
    end
    doneScratchCharArray(c)

    return str
end

# PORT: interface.c cToPceStringW
@pce function cToPceStringW(
    assoc::Name, s::AbstractVector{Cwchar_t}, len::Int, translate::Bool
)::PceAny
    ss = PceString()

    str_set_n_wchar(ss, len, s)
    c = StringToScratchCharArray(ss)

    if translate
        str = pceNew(assoc, GD.ClassString, 1, PceAny[c])
    else
        av = PceAny[GD.name_procent_s, c]
        str = pceNew(assoc, GD.ClassString, 2, av)
    end
    doneScratchCharArray(c)

    return str
end

# PORT: interface.c cToPceName
@pce function cToPceName(text::Union{Nothing, String})::PceAny
    if text !== nothing
        s = PceString()

        str_set_n_ascii(s, sizeof(text), text)
        return StringToName(s)
    else
        return nothing
    end
end

# PORT: interface.c cToPceName_nA
@pce function cToPceName_nA(text::Union{Nothing, String}, len::Int)::PceAny
    if text !== nothing
        s = PceString()

        str_set_n_ascii(s, len, text)
        return StringToName(s)
    else
        return nothing
    end
end

# PORT: interface.c cToPceName_nW
@pce function cToPceName_nW(
    text::Union{Nothing, AbstractVector{Cwchar_t}}, len::Int
)::PceAny
    return WCToName(text, len)
end

# PORT: interface.c cToPceHostData
@pce function cToPceHostData(ptr::hostHandle)::PceAny
    if GD.ClassHostMethod.realised != ON
        realiseClass(GD.ClassHostMethod)
    end

    return CtoHostData(GD.ClassHostMethod, ptr, PCE_ANSWER)
end

# PORT: interface.c cToPceAssoc
@pce function cToPceAssoc(s::String)::PceAny
    return getObjectFromReferencePce(GD.PCE, CtoName(s))
end

# PORT: interface.c pceObjectFromName
@pce function pceObjectFromName(name::Name)::PceAny
    return findGlobal(name)
end

# PORT: interface.c cToPceReference
@pce function cToPceReference(val::Int)::PceAny
    rval = longToPointer(val)      # NULL where no object is (C: validAddress)

    if rval !== nothing && rval.flags & (OBJ_MAGIC_MASK | F_FREED) == OBJ_MAGIC
        return rval
    end

    return nothing
end

# PORT: interface.c pceExistsReference
@pce function pceExistsReference(ref::Int)::status
    addr = longToPointer(ref)

    if !isProperObject(addr) || isFreedObj(addr)
        return PCE_FAIL
    end

    return PCE_SUCCEED
end

# PORT: interface.c pcePPReference
@pce function pcePPReference(ref::PceAny)::String
    if isInteger(ref)
        addr = longToPointer(valInt(ref))
        rval = pp(addr)

        if !startswith(rval, '@')
            return save_string(string("@", valInt(ref)))
        else
            return rval
        end
    elseif isName(ref)
        addr = getObjectAssoc(ref)

        if addr === nothing
            return save_string(string("@", strName(ref)))
        else
            return pp(addr)
        end
    else
        return save_string("invalid reference")
    end
end

# PORT: interface.c pceExistsAssoc
@pce function pceExistsAssoc(assoc::Name)::status
    addr = getObjectAssoc(assoc)

    if addr === nothing
        return PCE_FAIL
    end

    if !isProperObject(addr) || isFreedObj(addr)
        return PCE_FAIL
    end

    return PCE_SUCCEED
end

# PORT: interface.c cToPceTmpCharArray
@pce function cToPceTmpCharArray(s::String)::PceAny
    return CtoScratchCharArray(s)
end

# PORT: interface.c donePceTmpCharArray
@pce function donePceTmpCharArray(ca::PceAny)::Nothing
    doneScratchCharArray(ca)
end

# ── GC ──────────────────────────────────────────────────────────────────────

# PORT: interface.c _markAnswerStack
@pce function _markAnswerStack(mark::Ref{AnswerMark})::Nothing
    mark[] = TheThreadData().answer_stack.index
end

# ── host references ─────────────────────────────────────────────────────────

# A host reference is an ordinary object reference held on behalf of the host language. It makes the object non-virgin, so it
# survives the rewind of the answer stack and every freeableObj(), and it makes noRefsObj() false, so ->free() only marks the
# object F_FREED and defers the unalloc: the header stays valid as long as the host points at it and a host reference can
# therefore never dangle.
#
# Dropping the reference is the hard part. The host reclaims its handles in a garbage collector that runs in its own thread at an
# arbitrary moment. Taking the XPCE lock there deadlocks against a thread that holds it and is writing to a stream; and if the
# collector happens to run inline (single threaded host, or an explicit collect from a callback) we may already be arbitrarily
# deep inside XPCE. So the host only pushes the object onto a lock-free list and pceDrainHostReferences() empties it at a point
# where XPCE is known to be idle. library(janus) solves the same problem the same way for the Python GIL.

# PORT: interface.c pceAddHostReference
@pce function pceAddHostReference(obj::PceAny)::Nothing
    if isObject(obj)
        addRefObj(obj)
    end
end

# PORT: interface.c pceDelHostReferenceDelayed
@pce function pceDelHostReferenceDelayed(obj::PceAny)::Nothing
    if !isObject(obj)
        return nothing
    end

    while true
        old = @atomic S_interface.delayed_host_refs
        d = pce_delayed(obj, old)
        (@atomicreplace S_interface.delayed_host_refs old => d).success && break
    end
end

# PORT: interface.c pceDrainHostReferences
"""
CurrentGoal: a goal holds no code reference on its receiver or on its arguments, so running `freeObject` from a nested
invocation could free an object the C stack above us is still holding in a local. Draining only when no goal is in progress
removes that whole class of problem.
"""
@pce function pceDrainHostReferences()::Nothing
    td = TheThreadData()

    if S_interface.draining ||     # freeObject() ->unlink can re-enter us
        getRedrawing() ||          # not ->unlink on a graphical in the middle of its redraw
        td.current_goal !== nothing                # only at the host boundary
        return nothing
    end

    if td.answer_stack !== td.answer_stack_base_cell
        S_interface.draining = true                # see rewindAnswerStackToBase()
        rewindAnswerStackToBase()
        S_interface.draining = false
    end

    d = @atomic S_interface.delayed_host_refs
    if d === nothing ||
        !(@atomicreplace S_interface.delayed_host_refs d => nothing).success
        return nothing
    end

    S_interface.draining = true
    while d !== nothing
        o = d.object

        @pceassert refsObject(o) > 0
        delRefObj(o)
        if isFreedObj(o)
            checkDeferredUnalloc(o)
        else
            freeableObj(o)
        end
        d = d.next
    end
    S_interface.draining = false
end

# PORT: interface.c pceExistsObject
@pce function pceExistsObject(obj::PceAny)::status
    if !isProperObject(obj) || isFreedObj(obj)
        return PCE_FAIL
    end
    return PCE_SUCCEED
end

# PORT: interface.c pceClassNameOfObject
@pce function pceClassNameOfObject(obj::PceAny)::Union{Nothing, String}
    if isObject(obj)
        class = classOfObject(obj)

        if isName(class.name) && isstrA(class.name.data)
            return strName(class.name)
        end
    end

    return nothing
end

# PORT: interface.c pceSizeOfObject
"""
How much this object keeps alive. XPCE has no general notion of the memory an object is responsible for, so this is an
approximation: the instance, plus the text of a char_array, which is what actually gets large. It is used by the host to
decide when reclaiming is worth a collection, where an approximation is good enough.
"""
@pce function pceSizeOfObject(obj::PceAny)::Int
    if isObject(obj)
        class = classOfObject(obj)
        size = isInteger(class.instance_size) ? valInt(class.instance_size) : sizeof(UInt)

        if instanceOfObject(obj, GD.ClassCharArray)
            size += str_datasize(CharArray(obj).data)
        end

        return size
    end

    return sizeof(UInt)
end

# ── type test ───────────────────────────────────────────────────────────────

# PORT: interface.c pceInstanceOf
@pce function pceInstanceOf(obj::PceAny, classspec::PceAny)::status
    class = checkType(classspec, GD.TypeClass, NIL)
    if class !== nothing
        return instanceOfObject(obj, class)
    end

    errorPce(CtoName(pp(classspec)), NAME_unexpectedType, GD.TypeClass)
    return FAIL
end

# PORT: interface.c nameToExistingClass
@pce function nameToExistingClass(name::Name)::Union{Nothing, Class}
    return getMemberHashTable(GD.classTable, name)
end

# PORT: interface.c pceClassOfObject
@pce function pceClassOfObject(obj::PceAny)::Union{Nothing, Class}
    if isObject(obj)
        return classOfObject(obj)
    end

    return nothing
end

# PORT: interface.c pceReferencesOfObject
@pce function pceReferencesOfObject(obj::PceAny)::Int
    if isObject(obj)
        return refsObject(obj)
    end

    return -1
end

# PORT: interface.c pceFreeObject
@pce function pceFreeObject(obj::PceAny)::status
    if isObject(obj)
        return freeObject(obj)
    end

    return FAIL
end

# PORT: interface.c pceSendMethod
function pceSendMethod(
    class, name::String, group::Union{Nothing, String}, argc::Int, args...
)::Nothing
    n = cToPceName(name)
    g = group !== nothing ? cToPceName(group) : DEFAULT
    sendMethodv(class, n, g, argc, args)
    return nothing
end

# PORT: interface.c pceGetMethod
function pceGetMethod(
    class, name::String, group::Union{Nothing, String}, rtype::Union{Nothing, String},
    argc::Int, args...
)::Nothing
    n = cToPceName(name)
    g = group !== nothing ? cToPceName(group) : DEFAULT
    getMethodv(class, n, g, rtype, argc, args)
    return nothing
end

# ── PCE --> C ───────────────────────────────────────────────────────────────

# PORT: interface.c pceToCReference
@pce function pceToCReference(obj::PceAny, rval::PceCValue)::Int
    @pceassert isObject(obj)

    if onFlag(obj, F_ASSOC)
        rval.itf_symbol = PceITFSymbol(getMemberHashTable(GD.ObjectToITFTable, obj))
        return PCE_ASSOC
    else
        rval.integer = valInt(PointerToInt(obj))
        return PCE_REFERENCE
    end
end

# PORT: interface.c pceToC
@pce function pceToC(obj::PceAny, rval::PceCValue)::Int
    if isInteger(obj)
        v = valNumShortest(obj)    # 0.6, not 0.5999999999999999

        rval.integer = unsafe_trunc(Int, v)
        if Float64(rval.integer) == v
            return PCE_INTEGER
        else
            rval.real = v
            return PCE_REAL
        end
    end

    @pceassert obj !== nothing

    if onFlag(obj, F_ASSOC | F_ISNAME | F_ISREAL | F_ISHOSTDATA)
        if onFlag(obj, F_ASSOC)
            rval.itf_symbol = PceITFSymbol(getMemberHashTable(GD.ObjectToITFTable, obj))
            return PCE_ASSOC
        end
        if onFlag(obj, F_ISNAME)
            rval.itf_symbol = getITFSymbolName(obj)
            return PCE_NAME
        end
        if onFlag(obj, F_ISHOSTDATA)
            rval.pointer = HostData(obj).handle
            return PCE_HOSTDATA
        end
        rval.real = valReal(obj)
        return PCE_REAL
    else
        rval.integer = PointerToCInt(obj)
        return PCE_REFERENCE
    end
end

# PORT: interface.c pceIsString
@pce function pceIsString(val::PceAny)::status
    return instanceOfObject(val, GD.ClassString) ? true : false
end

# PORT: interface.c pceCharArrayToCA
"The narrow text of a char_array, one byte per character, or `nothing`; `len` gets its length when it is given."
@pce function pceCharArrayToCA(
    val::PceAny, len::Union{Nothing, Ref{Int}}
)::Union{Nothing, String}
    if instanceOfObject(val, GD.ClassCharArray)
        d = CharArray(val).data

        if isstrA(d)
            if len !== nothing
                len[] = d.s_size
            end
            return String(d.s_textA[(d.offset + 1):(d.offset + d.s_size)])
        end
    end

    return nothing
end

# PORT: interface.c pceCharArrayToCW
@pce function pceCharArrayToCW(
    val::PceAny, len::Union{Nothing, Ref{Int}}
)::Union{Nothing, Vector{Cwchar_t}}
    if instanceOfObject(val, GD.ClassCharArray)
        ca = CharArray(val)

        if isstrW(ca.data)
            return charArrayToWC(ca, len)
        end
    end

    return nothing
end

# ── method ──────────────────────────────────────────────────────────────────

# PORT: interface.c dflagmap
const dflagmap = (
    (D_TRACE_ENTER, PCE_METHOD_INFO_TRACE_ENTER),
    (D_TRACE_EXIT, PCE_METHOD_INFO_TRACE_EXIT),
    (D_TRACE_FAIL, PCE_METHOD_INFO_TRACE_FAIL),
    (D_BREAK_ENTER, PCE_METHOD_INFO_BREAK_ENTER),
    (D_BREAK_EXIT, PCE_METHOD_INFO_BREAK_EXIT),
    (D_BREAK_FAIL, PCE_METHOD_INFO_BREAK_FAIL)
)

# PORT: interface.c convert_trace_flags
"C adds to `*flags`; here the new flags are the result."
function convert_trace_flags(m::PceMethod, flags::Int)::Int
    for (internal, external) in dflagmap
        if onDFlag(m, internal)
            flags |= external
        end
    end
    return flags
end

# PORT: interface.c pceGetMethodInfo
@pce function pceGetMethodInfo(m::PceMethod, info::pce_method_info)::status
    if onDFlag(m, D_HOSTMETHOD)
        hd = HostData(m.message)
        info.handle = hd.handle

        if DebuggingProgramObject(m, D_TRACE | D_BREAK)
            info.flags = convert_trace_flags(m, info.flags)
        end

        if m.flags & PCE_METHOD_INFO_HANDLE_ONLY == 0
            info.name = m.name
            info.context = Class(m.context).name
            info.argc = valInt(m.types.size)
            info.types = PceType[
                PceType((m.types.elements::Vector{PceAny})[i]) for i in 1:(info.argc)
            ]
        end

        return SUCCEED
    end

    return FAIL
end

# ── symbol table ────────────────────────────────────────────────────────────

# PORT: interface.c getITFSymbolName
@pce function getITFSymbolName(name::Name)::PceITFSymbol
    if onFlag(name, F_ITFNAME)
        return PceITFSymbol(getMemberHashTable(GD.NameToITFTable, name))
    else
        symbol = newSymbol(nothing, name)

        setFlag(name, F_ITFNAME)
        appendHashTable(GD.NameToITFTable, name, symbol)

        return symbol
    end
end

# PORT: interface.c pceLookupHandle
@pce function pceLookupHandle(n::Int, handle::hostHandle)::Union{Nothing, PceITFSymbol}
    symbol = getMemberHashTable(GD.HandleToITFTables[n + 1], handle)
    return symbol === nothing ? nothing : PceITFSymbol(symbol)
end

# PORT: interface.c pceRegisterName
@pce function pceRegisterName(n::Int, handle::hostHandle, name::Name)::Nothing
    symbol = getITFSymbolName(name)

    symbol.handle[n + 1] = handle
    appendHashTable(GD.HandleToITFTables[n + 1], handle, symbol)
end

# PORT: interface.c pceRegisterAssoc
@pce function pceRegisterAssoc(n::Int, handle::hostHandle, obj::PceAny)::Nothing
    if isObject(obj) && onFlag(obj, F_ASSOC)
        symbol = PceITFSymbol(getMemberHashTable(GD.ObjectToITFTable, obj))
        symbol.handle[n + 1] = handle
        appendHashTable(GD.HandleToITFTables[n + 1], handle, symbol)
    else
        symbol = newSymbol(obj, nothing)
        symbol.handle[n + 1] = handle

        if isObject(obj)
            setFlag(obj, F_ASSOC)
        end

        appendHashTable(GD.HandleToITFTables[n + 1], handle, symbol)
        appendHashTable(GD.ObjectToITFTable, obj, symbol)
    end
end

# ── virtual machine instructions ────────────────────────────────────────────

# PORT: interface.c pceNew
@pce function pceNew(
    assoc::Name, class::PceAny, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    rval = createObjectv(assoc, class, argc, argv)
    if rval !== nothing
        pushAnswerObject(rval)
    end

    return rval
end

# PORT: interface.c pceSend
@pce function pceSend(
    receiver::PceAny,
    classname::Union{Nothing, Name},
    selector::Name,
    argc::Int,
    argv::AbstractVector{PceAny}
)::status
    if classname !== nothing
        cl = getMemberHashTable(GD.classTable, classname)
        if cl === nothing
            return errorPce(receiver, NAME_noClass, classname)
        end
        if !instanceOfObject(receiver, cl)
            return errorPce(receiver, NAME_noSuperClassOf, classname)
        end
    else
        cl = nothing
    end

    return vm_send(receiver, selector, cl, argc, argv)
end

# PORT: interface.c pceGet
@pce function pceGet(
    receiver::PceAny,
    classname::Union{Nothing, Name},
    selector::Name,
    argc::Int,
    argv::AbstractVector{PceAny}
)::PceAny
    if classname !== nothing
        cl = getMemberHashTable(GD.classTable, classname)
        if cl === nothing
            errorPce(receiver, NAME_noClass, classname)
            return nothing
        end
        if !instanceOfObject(receiver, cl)
            errorPce(receiver, NAME_noSuperClassOf, classname)
            return nothing
        end
    else
        cl = nothing
    end

    return vm_get(receiver, selector, cl, argc, argv)
end

# ── event dispatching ───────────────────────────────────────────────────────

# PORT: interface.c pceDispatch
@pce function pceDispatch(input::Union{Nothing, IOSTREAM}, time::Int)::Int
    dispatch = GD.DispatchEvents
    if dispatch !== nothing
        rval = callField(status, dispatch, input, time)
        return rval == SUCCEED ? PCE_DISPATCH_INPUT : PCE_DISPATCH_TIMEOUT
    else
        @static if Sys.iswindows()                 # no HAVE_SELECT
            ws_dispatch(input, toNum(time / 1000.0))
            return PCE_DISPATCH_TIMEOUT
        else
            fd = Sfileno(input)

            if fd >= 0
                if time > 0
                    timeout = Int[div(time, 1000), rem(time, 1000) * 1000]     # struct timeval

                    if select_read(fd, timeout) > 0
                        return PCE_DISPATCH_INPUT
                    else
                        return PCE_DISPATCH_TIMEOUT
                    end
                else
                    select_read(fd, nothing)
                    return PCE_DISPATCH_INPUT
                end
            else
                return PCE_DISPATCH_INPUT
            end
        end
    end
end

"C's `FD_ZERO(&readfds); FD_SET(fd, &readfds); select(fd+1, &readfds, NULL, NULL, timeout)`."
function select_read(fd::Int, timeout::Union{Nothing, Vector{Int}})::Int
    readfds = zeros(UInt8, 128)    # sizeof(fd_set)
    readfds[(fd >> 3) + 1] |= 0x01 << (fd & 7)
    tv = timeout === nothing ? Int[] : timeout
    p = timeout === nothing ? Ptr{Int}(C_NULL) : pointer(tv)
    GC.@preserve tv begin
        return @ccall gc_safe = true select(
            (fd + 1)::Cint,
            readfds::Ptr{UInt8},
            C_NULL::Ptr{UInt8},
            C_NULL::Ptr{UInt8},
            p::Ptr{Int}
        )::Cint
    end
end

# PORT: interface.c pceRedraw
@pce function pceRedraw()::Nothing
    if S_interface.dm === nothing
        S_interface.dm = getObjectAssoc(NAME_displayManager)
        if S_interface.dm === nothing
            return nothing
        end
    end

    RedrawDisplayManager(S_interface.dm)
end

# ── debugging ───────────────────────────────────────────────────────────────

# PORT: interface.c pceExecuteMode
"""
Returns `PCE_EXEC_USER` if the goal is to be processed in `user` space, and `PCE_EXEC_SERVICE` otherwise. Goals of the latter
type are not supposed to be visible in the host tracer.
"""
@pce function pceExecuteMode()::Int
    return TheThreadData().service_mode
end

# PORT: interface.c pceReset
@pce function pceReset()::Nothing
    resetPce(GD.PCE)
end

# PORT: interface.c pceWriteCurrentGoal
@pce function pceWriteCurrentGoal()::Nothing
    writeGoal(TheThreadData().current_goal)
end

# PORT: interface.c pceWriteErrorGoal
@pce function pceWriteErrorGoal()::Nothing
    writeErrorGoal()
end

# ── DLL callback ────────────────────────────────────────────────────────────

# C's outOfMemory, pce_malloc and pce_realloc have no use here: Julia allocates, and throws OutOfMemoryError itself.

# C's `pce_callback_functions TheCallbackFunctions = { Stub__HostSend, … }`: what serves until a host registers its own.
GD.TheCallbackFunctions = pce_callback_functions(;
    hostSend=@later(Stub__HostSend),
    hostGet=@later(Stub__HostGet),
    hostCall=@later(Stub__HostCall),
    hostQuery=@later(Stub__HostQuery),
    hostActionv=@later(Stub__HostActionv),
    vCprintf=@later(Stub__vCprintf),
    Cputchar=@later(Stub__Cputchar),
    Cflush=@later(Stub__Cflush),
    Cgetline=@later(Stub__Cgetline)
)

# PORT: interface.c pceRegisterCallbacks
@pce function pceRegisterCallbacks(fs::pce_callback_functions)::Nothing
    for f in fieldnames(pce_callback_functions)
        new = getfield(fs, f)
        if new !== nothing
            setfield!(GD.TheCallbackFunctions, f, new)
        end
    end
end

# PORT: interface.c hostSend
@pce function hostSend(
    host::PceAny, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    f = GD.TheCallbackFunctions.hostSend
    if f !== nothing
        return callField(hostInt, f, host, selector, argc, argv)
    end

    return FAIL
end

# PORT: interface.c hostGet
@pce function hostGet(
    host::PceAny, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    f = GD.TheCallbackFunctions.hostGet
    if f !== nothing
        return callField(PceAny, f, host, selector, argc, argv)
    end

    return nothing
end

# PORT: interface.c hostQuery
@pce function hostQuery(what::Int, value::PceCValue)::status
    f = GD.TheCallbackFunctions.hostQuery
    if f !== nothing
        return callField(hostInt, f, what, value)
    end

    return FAIL
end

# PORT: interface.c hostAction
"The host's function gets the arguments after `what` as one tuple (C: a `va_list`)."
Base.@constprop :none Base.@nospecializeinfer function hostAction(
    what::Int, @nospecialize(args...)
)::Int
    f = GD.TheCallbackFunctions.hostActionv
    if f !== nothing
        return callField(Int, f, what, args)
    end

    return FAIL
end

# PORT: interface.c hostWcWidth
"""
Display width of a Unicode code point. Routed through the host so xpce uses the same wcwidth implementation as the rest of
SWI-Prolog (and is independent of the process locale). Returns -1 when no host has registered a callback; callers (see
h/charwidth.jl) fall back to width 1 in that case.
"""
@pce function hostWcWidth(chr::Int)::Int
    f = GD.TheCallbackFunctions.wcwidth
    if f !== nothing
        return callField(Int, f, chr)
    end
    return -1
end

# Syntax-table fallbacks for chars > 0xFF. THasSyntaxEx (h/syntax.jl) filters the ASCII/Latin-1 range through the syntax_table
# itself, so the hostIs* functions are only consulted for code points > 0xFF. Each routes to the host (via the callback block);
# when no host is registered, decay to the POSIX wide-character classifier so xpce standalone still does something sensible in
# UTF-8 locales.

# PORT: interface.c hostIsLetter
@pce function hostIsLetter(chr::Int)::Bool
    f = GD.TheCallbackFunctions.is_letter
    if f !== nothing
        return callField(Bool, f, chr)
    end
    return @ccall(iswalpha((chr % Cuint)::Cuint)::Cint) != 0
end

# PORT: interface.c hostIsWordChar
@pce function hostIsWordChar(chr::Int)::Bool
    f = GD.TheCallbackFunctions.is_word_char
    if f !== nothing
        return callField(Bool, f, chr)
    end
    return @ccall(iswalnum((chr % Cuint)::Cuint)::Cint) != 0
end

# PORT: interface.c hostIsLayout
@pce function hostIsLayout(chr::Int)::Bool
    f = GD.TheCallbackFunctions.is_layout
    if f !== nothing
        return callField(Bool, f, chr)
    end
    return @ccall(iswspace((chr % Cuint)::Cuint)::Cint) != 0
end

# PORT: interface.c hostIsDigit
@pce function hostIsDigit(chr::Int)::Bool
    f = GD.TheCallbackFunctions.is_digit
    if f !== nothing
        return callField(Bool, f, chr)
    end
    return @ccall(iswdigit((chr % Cuint)::Cuint)::Cint) != 0
end

# PORT: interface.c hostIsEndsline
@pce function hostIsEndsline(chr::Int)::Bool
    f = GD.TheCallbackFunctions.is_endsline
    if f !== nothing
        return callField(Bool, f, chr)
    end
    # Only the > 0xFF Unicode line terminators can land here; the ASCII and Latin-1 ones (LF/VT/FF/CR, NEL) are handled via the
    # syntax table's EL flag.
    return chr == 0x2028 || chr == 0x2029
end

# PORT: interface.c Cprintf
Base.@constprop :none Base.@nospecializeinfer function Cprintf(
    fmt::String, @nospecialize(args...)
)::Nothing
    f = GD.TheCallbackFunctions.vCprintf
    if f !== nothing
        locks = pceMTUnlockAll()
        callField(Nothing, f, fmt, args)
        pceMTRelock(locks)
    end
    return nothing
end

# PORT: interface.c Cvprintf
function Cvprintf(fmt::String, @nospecialize(args::Tuple))::Nothing
    locks = pceMTUnlockAll()

    f = GD.TheCallbackFunctions.vCprintf
    if f !== nothing
        callField(Nothing, f, fmt, args)
    end
    pceMTRelock(locks)
    return nothing
end

# PORT: interface.c Cputchar
@pce function Cputchar(chr::Int)::Int
    f = GD.TheCallbackFunctions.Cputchar
    if f !== nothing
        locks = pceMTUnlockAll()
        rc = callField(Int, f, chr)
        pceMTRelock(locks)
        return rc
    else
        Cprintf("%c", chr)
        return chr
    end
end

# PORT: interface.c Cputstr
@pce function Cputstr(s::PceString)::Int
    f = GD.TheCallbackFunctions.Cputchar
    if f !== nothing
        locks = pceMTUnlockAll()

        for i in 0:(s.s_size - 1)
            callField(Int, f, Int(str_fetch(s, i)))
        end

        pceMTRelock(locks)
        return s.s_size
    elseif isstrA(s)
        Cprintf("%s", String(s.s_textA[(s.offset + 1):(s.offset + s.s_size)]))
        return s.s_size
    else
        return 0
    end
end

# PORT: interface.c Cflush
@pce function Cflush()::Nothing
    locks = pceMTUnlockAll()

    f = GD.TheCallbackFunctions.Cflush
    if f !== nothing
        callField(Nothing, f)
    end
    pceMTRelock(locks)
end

# PORT: interface.c Cgetline
"Read a line into `line`, ended by a 0 byte; at the end of the input the result is `nothing`."
@pce function Cgetline(line::Vector{charA}, size::Int)::Union{Nothing, Vector{charA}}
    f = GD.TheCallbackFunctions.Cgetline
    if f !== nothing
        locks = pceMTUnlockAll()
        rc = callField(Union{Nothing, Vector{charA}}, f, line, size)
        pceMTRelock(locks)
        return rc
    else
        line[1] = 0                # signal end-of-file
        return nothing
    end
end

# PORT: interface.c pceSetProfileHooks
@pce function pceSetProfileHooks(hooks::pce_profile_hooks)::status
    GD.PceProfile = pce_profile_hooks(hooks.call, hooks.exit, hooks.handle)    # structure copy

    return true
end

# ── memory allocation ───────────────────────────────────────────────────────

# Memory of the host's side is a byte vector; what C frees is left to Julia's collector.

# PORT: interface.c pceMalloc
@pce function pceMalloc(size::Int)::Vector{UInt8}
    return Vector{UInt8}(undef, size)
end

# PORT: interface.c pceRealloc
@pce function pceRealloc(ptr::Union{Nothing, Vector{UInt8}}, size::Int)::Vector{UInt8}
    return ptr === nothing ? pceMalloc(size) : resize!(ptr, size)
end

# PORT: interface.c pceFree
@pce function pceFree(ptr::Union{Nothing, Vector{UInt8}})::Nothing
end

# PORT: interface.c pceAlloc
@pce function pceAlloc(bytes::Int)::Vector{UInt8}
    return Vector{UInt8}(undef, bytes)
end

# PORT: interface.c pceUnAlloc
@pce function pceUnAlloc(bytes::Int, p::Union{Nothing, Vector{UInt8}})::Nothing
end

# ── collections ─────────────────────────────────────────────────────────────

# PORT: interface.c pceEnumElements
"""
Function to help foreign code enumerating the elements of XPCE chains and vectors: `enumfunc(element, closure)` for each,
until one fails.
"""
function pceEnumElements(collection, enumfunc::F, closure::C)::status where {F, C}
    if instanceOfObject(collection, GD.ClassChain)
        ch = Chain(collection)

        @for_chain ch e begin
            if !enumfunc(e, closure)
                return FAIL
            end
        end
        return SUCCEED
    end

    if instanceOfObject(collection, GD.ClassVector)
        v = PceVector(collection)

        @for_vector v e begin
            if !enumfunc(e, closure)
                return FAIL
            end
        end
        return SUCCEED
    end

    @pceassert false
    return FAIL
end

# PORT: interface.c pce_snapshot
"A snapshot of a chain: `size` elements, of which `index` were returned."
mutable struct pce_snapshot
    size::Int
    index::Int                     # next element to return
    elements::Vector{PceAny}
end
const PceSnapshot = pce_snapshot

# PORT: interface.c pceSnapshotChain
"""
Take a snapshot of the elements of `chain`. If `chain` is a function (e.g., `?(Obj, members)`), it is evaluated first.
Returns `nothing` if the function fails or the result is not a chain.
"""
@pce function pceSnapshotChain(chain::PceAny)::Union{Nothing, PceSnapshot}
    chain = expandFunction(chain)
    if chain === nothing || !instanceOfObject(chain, GD.ClassChain)
        return nothing
    end

    ch = Chain(chain)
    elements = PceAny[]
    sizehint!(elements, valInt(ch.size))

    @for_cell cell ch begin
        e = cell.value

        if isObject(e)
            addCodeReference(e)
        end
        push!(elements, e)
    end

    return pce_snapshot(length(elements), 0, elements)
end

# PORT: interface.c pceSnapshotNext
"Get the next element that has not been freed. Returns false at the end of the snapshot."
@pce function pceSnapshotNext(s::PceSnapshot, e::Ref{PceAny})::Bool
    while s.index < s.size
        e0 = s.elements[s.index + 1]
        s.index += 1

        if nonObject(e0) || !isFreedObj(e0)
            e[] = e0
            return true
        end
    end

    return false
end

# PORT: interface.c pceSnapshotEnd
"""
True if no elements are left. `pceSnapshotNext` may still return false if it is not, as the remaining elements may be freed.
"""
@pce function pceSnapshotEnd(s::PceSnapshot)::Bool
    return s.index >= s.size
end

# PORT: interface.c pceFreeSnapshot
@pce function pceFreeSnapshot(s::PceSnapshot)::Nothing
    for e in s.elements
        if isObject(e)
            delCodeReference(e)
        end
    end
end
