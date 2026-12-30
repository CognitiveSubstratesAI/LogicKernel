# UPSTREAM: swipl-devel packages/xpce/src/h/interface.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: interface.h PCE_MAX_HOSTHANDLES
const PCE_MAX_HOSTHANDLES = 10
# PORT: interface.h PCE_FAIL
const PCE_FAIL = 0
# PORT: interface.h PCE_SUCCEED
const PCE_SUCCEED = 1
# PORT: interface.h PCE_INTEGER
const PCE_INTEGER = 1
# PORT: interface.h PCE_NAME
const PCE_NAME = 2
# PORT: interface.h PCE_REFERENCE
const PCE_REFERENCE = 3
# PORT: interface.h PCE_ASSOC
const PCE_ASSOC = 4
# PORT: interface.h PCE_REAL
const PCE_REAL = 5
# PORT: interface.h PCE_HOSTDATA
const PCE_HOSTDATA = 6
# PORT: interface.h PCE_ANSWER
const PCE_ANSWER = 0x1             # CtoHostData() flags
# PORT: interface.h PCE_GOAL_DIRECT_ARGS
const PCE_GOAL_DIRECT_ARGS = 4     # # in-line optimised arguments
# PORT: interface.h PCE_ERR_OK
const PCE_ERR_OK = 0
# PORT: interface.h PCE_ERR_NO_BEHAVIOUR
const PCE_ERR_NO_BEHAVIOUR = 1
# PORT: interface.h PCE_ERR_ARGTYPE
const PCE_ERR_ARGTYPE = 2
# PORT: interface.h PCE_ERR_TOO_MANY_ARGS
const PCE_ERR_TOO_MANY_ARGS = 3
# PORT: interface.h PCE_ERR_ANONARG_AFTER_NAMED
const PCE_ERR_ANONARG_AFTER_NAMED = 4
# PORT: interface.h PCE_ERR_NO_NAMED_ARGUMENT
const PCE_ERR_NO_NAMED_ARGUMENT = 5
# PORT: interface.h PCE_ERR_MISSING_ARGUMENT
const PCE_ERR_MISSING_ARGUMENT = 6
# PORT: interface.h PCE_ERR_CODE_AS_GETMETHOD
const PCE_ERR_CODE_AS_GETMETHOD = 7
# PORT: interface.h PCE_ERR_PERMISSION
const PCE_ERR_PERMISSION = 8
# PORT: interface.h PCE_ERR_FUNCTION_FAILED
const PCE_ERR_FUNCTION_FAILED = 9
# PORT: interface.h PCE_ERR_ERROR
const PCE_ERR_ERROR = 10           # id, vector(...args...)
# PORT: interface.h PCE_ERR_RETTYPE
const PCE_ERR_RETTYPE = 11
# PORT: interface.h PCE_ERR_USER_BASE
const PCE_ERR_USER_BASE = 1000     # base for user (host) errors
# PORT: interface.h PCE_GF_CATCHALL
const PCE_GF_CATCHALL = 0x001      # <->catch_all implemeted
# PORT: interface.h PCE_GF_SEND
const PCE_GF_SEND = 0x002          # a send operation
# PORT: interface.h PCE_GF_GET
const PCE_GF_GET = 0x004           # a get operation
# PORT: interface.h PCE_GF_EXCEPTION
const PCE_GF_EXCEPTION = 0x008     # an error occurred
# PORT: interface.h PCE_GF_HOST
const PCE_GF_HOST = 0x010          # Implemented by the host
# PORT: interface.h PCE_GF_ALLOCATED
const PCE_GF_ALLOCATED = 0x020     # g->argv is allocated
# PORT: interface.h PCE_GF_VA_ALLOCATED
const PCE_GF_VA_ALLOCATED = 0x040  # g->va_argv is allocated
# PORT: interface.h PCE_GF_CATCH
const PCE_GF_CATCH = 0x080         # Catch exceptions
# PORT: interface.h PCE_GF_THROW
const PCE_GF_THROW = 0x100         # Ok, here is one :-)
# PORT: interface.h PCE_GF_HOSTARGS
const PCE_GF_HOSTARGS = 0x200      # Arguments are not in argv
# PORT: interface.h PCE_MESH_OK
const PCE_MESH_OK = 0
# PORT: interface.h PCE_MESH_NOT_A_MESH
const PCE_MESH_NOT_A_MESH = -1
# PORT: interface.h PCE_MESH_BAD_INDEX
const PCE_MESH_BAD_INDEX = -2
# PORT: interface.h PCE_MESH_NOT_TRIANGLES
const PCE_MESH_NOT_TRIANGLES = -3
# PORT: interface.h PCE_MESH_NO_MEMORY
const PCE_MESH_NO_MEMORY = -4
# PORT: interface.h HOST_QUERY
const HOST_QUERY = 0               # execute interactive query
# PORT: interface.h HOST_TRACE
const HOST_TRACE = 1               # start debugger on host
# PORT: interface.h HOST_BACKTRACE
const HOST_BACKTRACE = 2           # give stack trace on host
# PORT: interface.h HOST_HALT
const HOST_HALT = 3                # exit host
# PORT: interface.h HOST_BREAK
const HOST_BREAK = 4               # start interactive session
# PORT: interface.h HOST_ABORT
const HOST_ABORT = 6               # abort, return to toplevel
# PORT: interface.h HOST_SIGNAL
const HOST_SIGNAL = 7              # signal() replacement
# PORT: interface.h HOST_RECOVER_FROM_FATAL_ERROR
const HOST_RECOVER_FROM_FATAL_ERROR = 9 # Error: don't return
# PORT: interface.h HOST_ATEXIT
const HOST_ATEXIT = 10             # Callback on exit
# PORT: interface.h HOST_CONSOLE
const HOST_CONSOLE = 11            # Win32: query HWND of console
# PORT: interface.h HOST_CHECK_INTERRUPT
const HOST_CHECK_INTERRUPT = 12    # Win32: periodic check for ^C
# PORT: interface.h HOST_ENCODING
const HOST_ENCODING = 13           # Query default encoding of the host
# PORT: interface.h PCE_METHOD_INFO_HANDLE_ONLY
const PCE_METHOD_INFO_HANDLE_ONLY = 0x01
# PORT: interface.h PCE_METHOD_INFO_TRACE_ENTER
const PCE_METHOD_INFO_TRACE_ENTER = 0x02
# PORT: interface.h PCE_METHOD_INFO_TRACE_EXIT
const PCE_METHOD_INFO_TRACE_EXIT = 0x04
# PORT: interface.h PCE_METHOD_INFO_TRACE_FAIL
const PCE_METHOD_INFO_TRACE_FAIL = 0x08
# PORT: interface.h PCE_METHOD_INFO_TRACE
const PCE_METHOD_INFO_TRACE = 0x0E
# PORT: interface.h PCE_METHOD_INFO_BREAK_ENTER
const PCE_METHOD_INFO_BREAK_ENTER = 0x10
# PORT: interface.h PCE_METHOD_INFO_BREAK_EXIT
const PCE_METHOD_INFO_BREAK_EXIT = 0x20
# PORT: interface.h PCE_METHOD_INFO_BREAK_FAIL
const PCE_METHOD_INFO_BREAK_FAIL = 0x40
# PORT: interface.h PCE_METHOD_INFO_BREAK
const PCE_METHOD_INFO_BREAK = 0x70
# PORT: interface.h PCE_DISPATCH_INPUT
const PCE_DISPATCH_INPUT = 0
# PORT: interface.h PCE_DISPATCH_TIMEOUT
const PCE_DISPATCH_TIMEOUT = 1
# PORT: interface.h PCE_EXEC_SERVICE
const PCE_EXEC_SERVICE = 0         # `service' call-back
# PORT: interface.h PCE_EXEC_USER
const PCE_EXEC_USER = 1            # application call-back
# PORT: interface.h PCE_OPEN_MAX
const PCE_OPEN_MAX = 64            # statically allocated max open
# PORT: interface.h PCE_RDONLY
const PCE_RDONLY = 0x1
# PORT: interface.h PCE_WRONLY
const PCE_WRONLY = 0x2
# PORT: interface.h PCE_RDWR
const PCE_RDWR = 0x3               # == PCE_RDONLY|PCE_WRONLY
# PORT: interface.h PCE_APPEND
const PCE_APPEND = 0x4
# PORT: interface.h PCE_TRUNC
const PCE_TRUNC = 0x8
# PORT: interface.h PCE_SEEK_SET
const PCE_SEEK_SET = 0
# PORT: interface.h PCE_SEEK_CUR
const PCE_SEEK_CUR = 1
# PORT: interface.h PCE_SEEK_END
const PCE_SEEK_END = 2
# PORT: interface.h PCE_SETENCODING
const PCE_SETENCODING = 1          # pceControl() commands

"""
What a host's handle of an object points to (Prolog: a term reference, a recorded term, a method's data); its types are in
swipl/interface.jl. (`HostObject` is a function of itf/host.c.)
"""
abstract type HostPointer <: AlienWord end
# PORT: interface.h hostHandle
const hostHandle = Union{Nothing, HostPointer}
# a handle is the key of `HandleToITFTables`: C casts it to an `Any`
Base.convert(::Type{PceAny}, h::HostPointer) = pointer_record(h)
# PORT: interface.h pceITFSymbol as PceITFSymbol
"A view as an object's, because the hash tables hold it as an `Any`; its record has no object magic."
@NewClass struct PceITFSymbol
    object::PceAny
    name::Union{Nothing, Name}     # Pce name associated
    handle::Vector{hostHandle}     # Alien handles to operate on
end
function PceITFSymbol(obj, name, handle::Vector{hostHandle})::PceITFSymbol
    symbol = PceITFSymbol(alloc(structsize(PceITFSymbol)))
    symbol.object = obj
    symbol.name = name
    symbol.handle = handle
    return symbol
end
# PORT: interface.h PceCValue
"C's union of a value handed to the host: the field that holds depends on the call, as in C."
mutable struct PceCValue
    character::Int                 # Value is a C char
    integer::Int                   # Value of PCE int or reference
    real::Float64                  # Value of PCE real
    string::Union{Nothing, String}
    pointer::hostHandle
    itf_symbol::Union{Nothing, PceITFSymbol}
end
PceCValue() = PceCValue(0, 0, 0.0, nothing, nothing, nothing)
# PORT: interface.h _pce_goal as pce_goal
mutable struct pce_goal
    implementation::PceAny
    receiver::PceAny               # Receiver
    class::Union{Nothing, Class}   # Class used for resolve action
    parent::Union{Nothing, pce_goal}   # Parent goal (if any)
    argc::Int
    argv::Vector{PceAny}
    va_argc::Int                   # Vararg # arguments (-1: none)
    va_argv::Vector{PceAny}        # Vararg argument vector
    argn::Int                      # Current argument
    selector::PceAny
    types::Vector{PceType}
    flags::Int
    errcode::Int                   # Error code
    host_closure::hostHandle       # Arbitrary host-handle
    errc1::PceAny                  # Error context #1
    errc2::PceAny                  # Error context #2
    rval::PceAny
    va_type::Union{Nothing, PceType}
    return_type::Union{Nothing, PceType}
    va_allocated::Int
end
"A goal in fresh memory; the fields C leaves unset are 0 (`_av` is not needed: `argv` is a vector)."
pce_goal() = pce_goal(
    nothing, nothing, nothing, nothing, 0, PceAny[], 0, PceAny[], 0, nothing, PceType[],
    0, 0,
    nothing, nothing, nothing, nothing, nothing, nothing, 0
)
const PceGoal = pce_goal
# PORT: interface.h pce_method_info
mutable struct pce_method_info
    handle::hostHandle
    name::Union{Nothing, Name}
    context::Union{Nothing, Name}  # Name of the context-class
    flags::Int                     # Additional info
    argc::Int                      # Argument-count
    types::Vector{PceType}         # Type-vector
end
const _callback = Union{Nothing, Function}
"C's `int` as the result of a host's function: a truth value is a Bool here."
const hostInt = Union{Bool, Int}
# PORT: interface.h pce_callback_functions
"The host's functions, by C's names (malloc, realloc and free have no use here)."
@kwdef mutable struct pce_callback_functions
    hostSend::_callback = nothing
    hostGet::_callback = nothing
    hostCall::_callback = nothing
    hostQuery::_callback = nothing
    hostActionv::_callback = nothing
    vCprintf::_callback = nothing
    Cputchar::_callback = nothing
    Cflush::_callback = nothing
    Cgetline::_callback = nothing
    rc_open::_callback = nothing
    getHostContext::_callback = nothing
    setHostContext::_callback = nothing
    translate::_callback = nothing
    writeGoalArgs::_callback = nothing
    wcwidth::_callback = nothing
    is_letter::_callback = nothing
    is_word_char::_callback = nothing
    is_layout::_callback = nothing
    is_digit::_callback = nothing
    is_endsline::_callback = nothing
end
# PORT: interface.h pce_profile_hooks
@kwdef mutable struct pce_profile_hooks
    call::_callback = nothing
    exit::_callback = nothing
    handle::hostHandle = nothing
end
# PORT: interface.h hostCall
hostCall(info::PceGoal)::Int =
    callField(hostInt, GD.TheCallbackFunctions.hostCall::Function, info)
