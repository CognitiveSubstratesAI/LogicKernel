# UPSTREAM: swipl-devel packages/xpce/swipl/interface.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# The Prolog side of xpce: new/2, send/2, get/3, object/1,2 and the other foreign predicates of library(pce), the conversion between
# terms and objects, and the functions xpce calls the host with.
#
# DIVERGES (named once here, cited by number; 1, 2 and 4 are those of pcecall.jl):
#   1. The engine is the first argument `ld` (upstream's `GET_LD`). A function xpce calls has none and takes the one the task is
#      attached to, `GLOBAL_LD()`.
#   2. A module is its index in the database, 0 for NULL.
#   4. A foreign predicate is registered by its index in a table of the kernel (src/pl-ext.jl) and called in the `PL_FA_VARARGS` form.
#   5. The static variables are fields of `S_pl2xpce`; those that hold atoms, functors, modules and predicates depend on the term type
#      and are the fields of one `prolog_constants{T}`, read with `statics(ld)`. The statics that name an xpce object the module already has
#      as a constant (NIL, DEFAULT, NAME_functor, ...) are that constant. `__thread` variables are the fields of `pl2xpce_thread()`.
#   6. C's `void *` handle of a host_data object is a `HostPointer`: `TermHandle` (C: a term reference shifted left, lowest bit set),
#      `RecordHandle` (C: the record) or `prolog_call_data`.
#   7. A term reference in the place of an object (`goal.argv[i] = (PceObject)(mav+i)`) is `argterm(t)`, read back by `termarg`.
#   8. The data of a `pce` blob are the 8 bytes of the object's address (C: the pointer itself); `S_pl2xpce.blob_objects` leads from the
#      address to the object as long as a blob exists. So the length of the blob is 8, not the size of the object, and the type has no
#      `gc_margin`, which counts these lengths.
#      The kernel finds a `PL_BLOB_NOCOPY` atom by the bytes of its data (src/pl-atom.jl same_name compares `length` bytes; in C,
#      pl-atom.c same_name, `s == a->name` compares the pointer). The bytes here are the address, so one object is one atom whatever
#      vector holds them; `S_pl2xpce.blob_data` keeps one vector for an object and hands it out at every call.
#   9. `LOCK()` and `UNLOCK()` are written out: `pceMTLock()`, `pceMTUnlock()` (ker/passing.c has functions of these names).
#  10. An atom that may be 0 is `nothing` for 0. Out parameters are `Ref`s where the other side is xpce; the kernel's `PL_get_*` return them.
#  11. No memory runs out here: the `malloc` branches that raise a resource error are left out.

using ..LogicKernel: word, Procedure, PL_blob_t, PL_BLOB_UNIQUE, PL_BLOB_NOCOPY,
    PL_BLOB_LOCAL, PL_prof_type_t, IOSTREAM, _atom_word!,
    _atom_value, nameFunctor, PL_new_atom, PL_new_atom_nchars, PL_new_atom_wchars,
    PL_atom_chars, PL_atom_nchars,
    PL_atom_wchars, PL_register_atom, PL_new_functor, PL_new_module, PL_register_blob_type,
    PL_license, PL_dispatch_hook,
    PL_cons_functor, PL_cons_functor_v, PL_unify_list, PL_unify_nil, PL_copy_term_ref,
    PL_error, ERR_SIGNALLED,
    PL_close_foreign_frame, PL_put_atom,
    PL_put_int64, PL_put_atom_chars, PL_put_atom_nchars, PL_put_variable, PL_put_term,
    PL_put_nil, PL_put_float, _PL_put_atomic, PL_put_functor,
    _PL_put_xpce_reference_a, _PL_unify_xpce_reference, PL_is_variable, PL_is_functor,
    PL_is_atomic, PL_is_integer,
    PL_get_atom, _PL_get_arg, PL_get_name_arity, PL_get_functor, PL_get_term_value,
    PL_get_arg_values, pl_value_t, PL_get_list_slice,
    PL_get_list, PL_get_nchars, PL_get_wchars, PL_get_string, PL_get_intptr, PL_get_integer,
    PL_get_integer_ex, PL_get_float,
    PL_get_float_ex, PL_get_nil, PL_get_blob, PL_blob_data, PL_put_blob, PL_unify_blob,
    PL_free_blob, PL_unify_atom_nchars,
    PL_unify_wchars, PL_unify_int64, PL_unify_float, PL_compare, PL_cons_list,
    PL_clear_exception, PL_domain_error, PL_resource_error,
    PL_new_term_refs, PL_call_predicate, PL_call, PL_pred, PL_module_name, PL_print_message,
    PL_write_term, PL_foreign_control,
    PL_foreign_context_address, PL_retry_address, FRG_FIRST_CALL, FRG_REDO, FRG_CUTTED,
    PL_Q_NODEBUG, PL_Q_PASS_EXCEPTION, PL_ATOM,
    PL_INT64, PL_INTEGER, PL_RATIONAL, PL_FLOAT, PL_BLOB, PL_TERM, PL_FUNCTOR, CVT_ALL,
    CVT_STRING, CVT_EXCEPTION,
    CVT_FLOAT, PL_prof_call, PL_prof_exit, PL_register_profile_type, PL_thread_at_exit,
    PL_abort_hook, PL_on_halt,
    PL_action, PL_ACTION_TRACE, PL_ACTION_HALT, PL_ACTION_BREAK, PL_ACTION_ABORT,
    PL_ACTION_BACKTRACE, PL_query, PL_QUERY_ENCODING,
    PL_open_resource, PL_WRT_PORTRAY, PL_wcwidth, PL_is_id_start, PL_is_id_continue,
    PL_is_uppercase, PL_is_layout, PL_is_decimal,
    PL_acquire_stream, PL_release_stream, PL_get_stream, PL_unify_stream, Suser_error,
    Suser_output, Suser_input, Soutput, Sinput, Sopenmem, Snew,
    Sfilterfunctions, AbstractSfilter, SSLOT_SEEK, Sflush, Sclose, Sputcode, Sfgets,
    Sfprintf, SfprintfX, Svfprintf, Sdprintf, SvaArg,
    ENC_WCHAR, ENC_OCTET, IOENC, SIO_LBUF, SIO_RECORDPOS, SIO_INPUT, SIO_OUTPUT, SIO_TEXT,
    SIO_FLUSHOUTPUT, SIO_SETENCODING,
    _deref_loc, _loc_atomic

# PORT: interface.c prolog_call_data
"What a method implemented in Prolog carries: the handle of its host_data object."
mutable struct prolog_call_data{T} <: HostPointer
    method_id::T                    # Identifier of the method
    functor::word                   # Functor for the arguments
    flags::Int                      # debugging, etc
    argc::Int                       # #arguments
end

"A term reference as the handle of a host_data object (6)."
struct TermHandle <: HostPointer
    t::term_t
end
"A recorded term as the handle of a host_data object (6)."
struct RecordHandle{T} <: HostPointer
    r::record{T}
end

"A term reference in the place of an object (7)."
@inline argterm(t::term_t)::PceAny = TaggedNum(UInt(t))
"The term reference `argterm` put in the place of an object (7)."
@inline termarg(x::PceAny)::term_t = Int((x::TaggedNum).u)

# ── constants ──────────────────────────────────────────────────────────────────────────────────────

"The atoms, functors, modules and predicates interface.c keeps in static variables (5)."
mutable struct prolog_constants{T} <: HostPointer
    ATOM_append::T              # "append"
    ATOM_assign::T              # ":="
    ATOM_context::T             # "context"
    ATOM_default::T             # "default"
    ATOM_dot::T                 # SWI-Prolog.h: the name of a list cell
    ATOM_domain_error::T        # "domain_error"
    ATOM_error::T               # "error"
    ATOM_existence_error::T     # "existence_error"
    ATOM_get::T                 # "get"
    ATOM_instantiation_error::T     # "instantiation_error"
    ATOM_io_mode::T             # "io_mode"
    ATOM_named_reference::T     # "named_reference"
    ATOM_new::T                 # "new"
    ATOM_object::T              # "object"
    ATOM_open::T                # "open"
    ATOM_pce::T                 # "pce"
    ATOM_permission_error::T    # "permission_error"
    ATOM_read::T                # "read"
    ATOM_ref::T                 # "@"
    ATOM_send::T                # "send"
    ATOM_spy::T                 # "spy"
    ATOM_string::T              # "string"
    ATOM_trace::T               # "trace"
    ATOM_type_error::T          # "type_error"
    ATOM_update::T              # "update"
    ATOM_user::T                # "user"
    ATOM_write::T               # "write"
    ATOM_prolog::T              # "prolog"
    ATOM_class::T               # "class"
    ATOM_unwind::T              # "unwind"
    ATOM_rgba::T                # get_mesh_colour()'s "rgba"
    ATOM_v::T                   # get_mesh_vertex()'s "v"

    MODULE_user::module_t{T}    # Handle for user-module

    FUNCTOR_pce1::word
    FUNCTOR_pce2::word
    FUNCTOR_context2::word
    FUNCTOR_ref1::word
    FUNCTOR_new1::word
    FUNCTOR_string1::word
    FUNCTOR_spy1::word
    FUNCTOR_trace1::word
    FUNCTOR_namearg::word
    FUNCTOR_error2::word
    FUNCTOR_send2::word
    FUNCTOR_get2::word
    FUNCTOR_existence_error2::word
    FUNCTOR_permission_error3::word
    FUNCTOR_type_error2::word
    FUNCTOR_domain_error2::word
    FUNCTOR_unwind1::word
    PREDICATE_send_implementation::Procedure{T}
    PREDICATE_get_implementation::Procedure{T}

    prolog_constants{T}() where {T} = new{T}()
end

"The static variables of interface.c (5)."
mutable struct pl2xpce_state
    prof_active::Bool                   # activated
    pce_initialised::Bool               # library is initialiased
    pceProfType::Union{Nothing, PL_prof_type_t}     # registration
    constants::hostHandle               # a prolog_constants
    PROLOG::PceAny                      # @prolog
    ClassBinding::PceAny                # class(:=)
    ClassProlog::PceAny                 # class(prolog_term, host_data)
    ClassType::PceAny                   # class(type)
    TypeProlog::PceAny                  # prolog_term|atomic
    TypePrologTerm::PceAny              # type representing above
    char_array_type::PceAny             # char_array_type()'s `t`
    old_dispatch_hook::Ptr{Cvoid}
    exitpce_hook::Union{Nothing, Function}
    initialised::Bool                   # pl_pce_init()'s
    const blob_objects::Dict{UInt, Tuple{instance, Int}}    # (8): the object and the number of its blobs
    const blob_data::WeakKeyDict{instance, Vector{UInt8}}   # (8): the data of the object's blob; it has its own lock
    const prof_objects::Dict{Ptr{Cvoid}, instance}          # objects the profiler has the address of
    const snapshots::Dict{Int, pce_snapshot}                 # those '$member_chain'/2 keeps between answers
    last_snapshot::Int
    const lock::ReentrantLock           # of `blob_objects`, `prof_objects` and the snapshots
    const exit_hooks::Vector{Function}  # those `swi_halt_hook` calls by their place here
end
const S_pl2xpce = pl2xpce_state(
    false, false, nothing, nothing, nothing, nothing, nothing, nothing, nothing, nothing,
    nothing, C_NULL,
    nothing, false, Dict{UInt, Tuple{instance, Int}}(),
    WeakKeyDict{instance, Vector{UInt8}}(),
    Dict{Ptr{Cvoid}, instance}(), Dict{Int, pce_snapshot}(), 0, ReentrantLock(), Function[]
)

"The atoms, functors, modules and predicates of interface.c for the engine's term type (5)."
@inline statics(ld::PL_local_data{T}) where {T} = S_pl2xpce.constants::prolog_constants{T}

# PORT: interface.c _host_stack_entry as host_stack_entry
"A host_data object made for the call that runs, and the one made before it."
mutable struct host_stack_entry
    handle::PceAny
    previous::Union{Nothing, host_stack_entry}
end

"interface.c's `__thread` variables (5)."
mutable struct pl2xpce_thread_data
    DefaultModule::Int                  # For module handling
    DefaultContext::PceAny              # Executing context
    host_handle_stack::Union{Nothing, host_stack_entry}
end
const pl2xpce_thread = OncePerTask{pl2xpce_thread_data}(
    () -> pl2xpce_thread_data(0, nothing, nothing)
)

# PORT: interface.c AtomFromString
AtomFromString(ld::PL_local_data{T}, s::String) where {T} = PL_new_atom(ld, codeunits(s))::T
# PORT: interface.c ModuleFromAtom
ModuleFromAtom(ld::PL_local_data{T}, a::T) where {T} = PL_new_module(ld, a)
# PORT: interface.c ModuleName
ModuleName(ld::PL_local_data{T}, m::Int) where {T} =
    PL_module_name(_query_gd(ld).modules[m])::T

# PORT: interface.c initPrologConstants
# SYNC: 11.1.0 xpce 5cadc24da
# DIVERGES: 5; `ATOM_dot` is SWI-Prolog.h's `_PL_atoms()[1]`.
"Fill the atoms and the module of `K`."
function initPrologConstants(
    ld::PL_local_data{T}, K::prolog_constants{T}
)::Nothing where {T}
    K.ATOM_append = AtomFromString(ld, "append")
    K.ATOM_assign = AtomFromString(ld, ":=")
    K.ATOM_context = AtomFromString(ld, "context")
    K.ATOM_default = AtomFromString(ld, "default")
    K.ATOM_dot = _atom_value(ld, nameFunctor(ld.functors, ld.functor_dot2))
    K.ATOM_domain_error = AtomFromString(ld, "domain_error")
    K.ATOM_error = AtomFromString(ld, "error")
    K.ATOM_existence_error = AtomFromString(ld, "existence_error")
    K.ATOM_get = AtomFromString(ld, "get")
    K.ATOM_instantiation_error = AtomFromString(ld, "instantiation_error")
    K.ATOM_io_mode = AtomFromString(ld, "io_mode")
    K.ATOM_named_reference = AtomFromString(ld, "named_reference")
    K.ATOM_new = AtomFromString(ld, "new")
    K.ATOM_object = AtomFromString(ld, "object")
    K.ATOM_open = AtomFromString(ld, "open")
    K.ATOM_pce = AtomFromString(ld, "pce")
    K.ATOM_permission_error = AtomFromString(ld, "permission_error")
    K.ATOM_read = AtomFromString(ld, "read")
    K.ATOM_ref = AtomFromString(ld, "@")
    K.ATOM_send = AtomFromString(ld, "send")
    K.ATOM_spy = AtomFromString(ld, "spy")
    K.ATOM_string = AtomFromString(ld, "string")
    K.ATOM_trace = AtomFromString(ld, "trace")
    K.ATOM_type_error = AtomFromString(ld, "type_error")
    K.ATOM_update = AtomFromString(ld, "update")
    K.ATOM_user = AtomFromString(ld, "user")
    K.ATOM_write = AtomFromString(ld, "write")
    K.ATOM_prolog = AtomFromString(ld, "prolog")
    K.ATOM_class = AtomFromString(ld, "class")
    K.ATOM_unwind = AtomFromString(ld, "unwind")
    K.ATOM_rgba = AtomFromString(ld, "rgba")
    K.ATOM_v = AtomFromString(ld, "v")

    K.MODULE_user = ModuleFromAtom(ld, K.ATOM_user)
    return nothing
end

# PORT: interface.c initPceConstants
# DIVERGES: 5: the names, NIL and DEFAULT are the module's constants.
"Look up the xpce objects interface.c uses and make class prolog_term."
function initPceConstants()::Nothing
    S = S_pl2xpce
    S.PROLOG = cToPceAssoc("host")

    S.ClassBinding = cToPceAssoc(":=_class")        # not so nice!
    S.ClassType = cToPceAssoc("type_class")         # not so nice!
    @assert S.ClassBinding !== nothing

    makeClassProlog()
    return nothing
end

# PORT: interface.c cToPceType
"The xpce type named `name`."
function cToPceType(name::String)::PceAny
    av = PceAny[cToPceName(name)]
    t = pceNew(NIL, S_pl2xpce.ClassType, 1, av)
    @assert t !== nothing

    return t
end

# PORT: interface.c char_array_type
"Type char_array, to convert the argument of `string(Text)` if it is not Prolog text."
function char_array_type()::PceAny
    S = S_pl2xpce
    S.char_array_type === nothing && (S.char_array_type = cToPceType("char_array"))

    return S.char_array_type
end

# ── SWI-Prolog glue ────────────────────────────────────────────────────────────────────────────────

# PORT: interface.c DebugMode
@inline DebugMode()::UInt32 = pceExecuteMode() == PCE_EXEC_USER ? PL_Q_NORMAL : PL_Q_NODEBUG

# PORT: interface.c initHostConstants
# SYNC: 11.1.0 xpce 5cadc24da
# DIVERGES: 5.
"Fill the functors and predicates of `K`."
function initHostConstants(ld::PL_local_data{T}, K::prolog_constants{T})::Nothing where {T}
    K.FUNCTOR_error2 = PL_new_functor(ld, K.ATOM_error, 2)
    K.FUNCTOR_existence_error2 = PL_new_functor(ld, K.ATOM_existence_error, 2)
    K.FUNCTOR_get2 = PL_new_functor(ld, K.ATOM_get, 2)
    K.FUNCTOR_namearg = PL_new_functor(ld, K.ATOM_assign, 2)
    K.FUNCTOR_context2 = PL_new_functor(ld, K.ATOM_context, 2)
    K.FUNCTOR_pce1 = PL_new_functor(ld, K.ATOM_pce, 1)
    K.FUNCTOR_pce2 = PL_new_functor(ld, K.ATOM_pce, 2)
    K.FUNCTOR_permission_error3 = PL_new_functor(ld, K.ATOM_permission_error, 3)
    K.FUNCTOR_ref1 = PL_new_functor(ld, K.ATOM_ref, 1)
    K.FUNCTOR_new1 = PL_new_functor(ld, K.ATOM_new, 1)
    K.FUNCTOR_send2 = PL_new_functor(ld, K.ATOM_send, 2)
    K.FUNCTOR_spy1 = PL_new_functor(ld, K.ATOM_spy, 1)
    K.FUNCTOR_string1 = PL_new_functor(ld, K.ATOM_string, 1)
    K.FUNCTOR_trace1 = PL_new_functor(ld, K.ATOM_trace, 1)
    K.FUNCTOR_type_error2 = PL_new_functor(ld, K.ATOM_type_error, 2)
    K.FUNCTOR_domain_error2 = PL_new_functor(ld, K.ATOM_domain_error, 2)
    K.FUNCTOR_unwind1 = PL_new_functor(ld, K.ATOM_unwind, 1)

    K.PREDICATE_send_implementation = PL_predicate(
        ld, "send_implementation", 3, "pce_principal"
    )
    K.PREDICATE_get_implementation = PL_predicate(
        ld, "get_implementation", 4, "pce_principal"
    )
    return nothing
end

# ── exceptions ─────────────────────────────────────────────────────────────────────────────────────

# XPCE calls raising errors are mapped into Prolog exceptions if the error is directly related to an interface call. The error term is
# compliant with the normal Prolog error-exceptions: error(Kind, Context).
#
# Defined error Kinds:
#
#   type_error(pce(Type), Actual)
#   type_error(pce(too_many_arguments), N)
#   existence_error(object, Ref)
# + existence_error(behaviour, send(Ref, Selector))
# + existence_error(behaviour, get(Ref, Selector))
#   existence_error(named_argument,  Name)
#   existence_error(argument, ArgN)
#
# Defined context terms
#
#   send(Obj, Msg)
#   get(Obj, Msg)
#   behaviour(Impl)

# PORT: interface.c EX_GOAL
const EX_GOAL = 1                       # goal, receiver, message
# PORT: interface.c EX_BAD_INTEGER_OBJECT_REF
const EX_BAD_INTEGER_OBJECT_REF = 2     # <integer>
# PORT: interface.c EX_BAD_ATOM_OBJECT_REF
const EX_BAD_ATOM_OBJECT_REF = 3        # <atom>
# PORT: interface.c EX_BAD_OBJECT_REF
const EX_BAD_OBJECT_REF = 4             # <term>
# PORT: interface.c EX_TYPE
const EX_TYPE = 5                       # <type-name>, <term>
# PORT: interface.c EX_INSTANTIATION
const EX_INSTANTIATION = 6              # <nothing>
# PORT: interface.c EX_DOMAIN
const EX_DOMAIN = 7                     # <domain-name>, <term>
# PORT: interface.c EX_PERMISSION
const EX_PERMISSION = 8                 # op, type, obj, msg
# PORT: interface.c EX_TOO_MANY_ARGUMENTS
const EX_TOO_MANY_ARGUMENTS = 9
# PORT: interface.c EX_EXISTENCE
const EX_EXISTENCE = 10                 # <type>, <term>

# PORT: interface.c put_goal_context
"Make `ctx` hold `send(Rec, Msg)`, `get(Rec, Msg)` or `new(Descr)`; `args` are the terms."
function put_goal_context(
    ld::PL_local_data{T}, ctx::term_t, g::PceGoal, args::term_t...
)::Bool where {T}
    K = statics(ld)

    if g.flags & (PCE_GF_SEND | PCE_GF_GET) != 0
        rec = args[1]
        msg = args[2]

        if g.flags & PCE_GF_SEND != 0
            return PL_cons_functor(ld, ctx, K.FUNCTOR_send2, rec, msg)
        else
            return PL_cons_functor(ld, ctx, K.FUNCTOR_get2, rec, msg)
        end
    else                                # new/2
        descr = args[1]

        return PL_cons_functor(ld, ctx, K.FUNCTOR_new1, descr)
    end
end

"The closure of `add_list`: the engine and the three term references (C: `term_t l[3]`)."
mutable struct add_list_closure{T} <: HostPointer
    const ld::PL_local_data{T}
    const tail::term_t
    const head::term_t
    const tmp::term_t
end

# PORT: interface.c add_list
"Add `e` to the end of the open list of `closure`; called by `pceEnumElements`."
function add_list(e::PceAny, closure::add_list_closure)::Bool
    ld, tail, head, tmp = closure.ld, closure.tail, closure.head, closure.tmp

    return PL_unify_list(ld, tail, head, tail) &&
           put_object(ld, tmp, e) &&
           PL_unify(ld, head, tmp)
end

# PORT: interface.c ThrowException
# DIVERGES: 1. The arguments after `id` are C's variable ones, in C's order. The foreign frame is closed after a raise too: the exception
# term is a copy of its own, and the kernel checks that `PL_reset_term_refs` stays in the innermost frame (C: a `DEBUG` check).
"Raise the Prolog exception `id` (`EX_*`) of `args`; false."
function ThrowException(ld::PL_local_data{T}, id::Int, args...)::Bool where {T}
    K = statics(ld)

    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false

    et = PL_new_term_ref(ld)            # the error term
    err = PL_new_term_ref(ld)           # the 1-st argument
    ctx = PL_new_term_ref(ld)           # the 2-nd (context) argument

    if id == EX_GOAL                    # goal, receiver, message
        g = args[1]::PceGoal

        if g.errcode == PCE_ERR_ERROR
            a1 = PL_new_term_ref(ld)
            a2 = PL_new_term_ref(ld)
            l = add_list_closure{T}(
                ld, PL_copy_term_ref(ld, a2), PL_new_term_ref(ld), PL_new_term_ref(ld)
            )

            if !put_object(ld, a1, g.errc1) ||      # error->id
                !(pceEnumElements(g.errc2, add_list, l) != 0) ||
                !PL_unify_nil(ld, l.tail)       # the tail
                @goto error
            end

            if !PL_cons_functor(ld, err, K.FUNCTOR_pce2, a1, a2) ||
                !put_goal_context(ld, ctx, g, args[2:end]...)
                @goto error
            end
        else
            @assert false
        end
    elseif id == EX_BAD_INTEGER_OBJECT_REF          # , <integer>
        ref = args[1]::Int
        descr = pcePPReference(cToPceInteger(ref))::String
        a1 = PL_new_term_ref(ld)
        a2 = PL_new_term_ref(ld)
        na = PL_new_term_ref(ld)

        PL_put_atom(ld, a1, K.ATOM_object)
        if !PL_cons_functor(ld, a1, K.FUNCTOR_pce1, a1) ||
            !PL_put_int64(ld, a2, ref) ||
            !PL_cons_functor(ld, a2, K.FUNCTOR_ref1, a2) ||
            !PL_cons_functor(ld, err, K.FUNCTOR_existence_error2, a1, a2)
            @goto error
        end

        s = codeunits(descr)
        if !isempty(s) && s[1] == UInt8('@') &&
            !all(c -> UInt8('0') <= c <= UInt8('9'), @view s[2:end])
            if !PL_put_atom_chars(ld, ctx, s) ||    # context(_, Message)
                !PL_cons_functor(ld, ctx, K.FUNCTOR_context2, na, ctx)
                @goto error
            end
        end
    elseif id == EX_BAD_ATOM_OBJECT_REF             # , <name>
        a1 = PL_new_term_ref(ld)
        a2 = PL_new_term_ref(ld)

        PL_put_atom(ld, a1, K.ATOM_object)
        PL_put_atom(ld, a2, args[1]::T)
        if !PL_cons_functor(ld, a1, K.FUNCTOR_pce1, a1) ||
            !PL_cons_functor(ld, a2, K.FUNCTOR_ref1, a2) ||
            !PL_cons_functor(ld, err, K.FUNCTOR_existence_error2, a1, a2)
            @goto error
        end
    elseif id == EX_BAD_OBJECT_REF                  # not @<name-or-int>
        a1 = PL_new_term_ref(ld)

        PL_put_atom(ld, a1, K.ATOM_object)
        if !PL_cons_functor(ld, a1, K.FUNCTOR_pce1, a1) ||
            !PL_cons_functor(ld, err, K.FUNCTOR_type_error2, a1, args[1]::term_t)
            @goto error
        end
    elseif id == EX_TYPE                            # type-name, arg
        a1 = PL_new_term_ref(ld)
        v = args[2]::term_t

        PL_is_variable(ld, v) && @goto ex_instantiation

        PL_put_atom(ld, a1, args[1]::T)
        if !PL_cons_functor(ld, a1, K.FUNCTOR_pce1, a1) ||
            !PL_cons_functor(ld, err, K.FUNCTOR_type_error2, a1, v)
            @goto error
        end
    elseif id == EX_EXISTENCE                       # type-name, arg
        a1 = PL_new_term_ref(ld)
        v = args[2]::term_t

        PL_is_variable(ld, v) && @goto ex_instantiation

        PL_put_atom(ld, a1, args[1]::T)
        if !PL_cons_functor(ld, a1, K.FUNCTOR_pce1, a1) ||
            !PL_cons_functor(ld, err, K.FUNCTOR_existence_error2, a1, v)
            @goto error
        end
    elseif id == EX_INSTANTIATION                   # No arguments
        @label ex_instantiation
        PL_put_atom(ld, err, K.ATOM_instantiation_error)
    elseif id == EX_DOMAIN                          # domain-name, arg
        a1 = PL_new_term_ref(ld)

        PL_put_atom(ld, a1, args[1]::T)
        PL_cons_functor(ld, err, K.FUNCTOR_domain_error2, a1, args[2]::term_t) ||
            @goto error
    elseif id == EX_PERMISSION
        a1 = PL_new_term_ref(ld)
        a2 = PL_new_term_ref(ld)
        a3 = PL_new_term_ref(ld)

        PL_put_atom(ld, a1, args[1]::T)             # op
        PL_put_atom(ld, a2, args[2]::T)             # tp
        if !put_object(ld, a3, args[3]::PceAny) ||
            !PL_cons_functor(ld, err, K.FUNCTOR_permission_error3, a1, a2, a3)
            @goto error
        end

        PL_put_variable(ld, a1)
        PL_put_atom(ld, a2, args[4]::T)             # msg
        PL_cons_functor(ld, ctx, K.FUNCTOR_context2, a1, a2) || @goto error
    else
        @assert false
    end

    PL_cons_functor(ld, et, K.FUNCTOR_error2, err, ctx) || @goto error

    PL_raise_exception(ld, et)

    @label error
    PL_close_foreign_frame(ld, fid)
    return false
end

# ── primitives ─────────────────────────────────────────────────────────────────────────────────────

# PceName atomToName(atom_t a)
#   Translate a Prolog atom into an XPCE name object. This version uses the XPCE handle table to cache direct associations between XPCE
#   names and Prolog atoms.

include("table.jl")                                 # #include "table.c"

# PORT: interface.c nameToAtom
"The atom with the text of the name (or char_array) `name`; `nothing` if it is no text (10)."
function nameToAtom(
    ld::PL_local_data{T}, name::Union{PceAny, PcePtr}
)::Union{Nothing, T} where {T}
    len = Ref(0)

    if (textA = pceCharArrayToCA(name, len)) !== nothing
        return PL_new_atom_nchars(ld, len[], codeunits(textA))
    elseif (textW = pceCharArrayToCW(name, len)) !== nothing
        return PL_new_atom_wchars(ld, len[], wchar_to_charW(textW))
    else
        return nothing
    end
end

# ORIGINAL: C's `GET_LD` in a function that xpce, SDL or Prolog calls through a pointer (DIVERGES 1).
"""
`f(ld, args...)::R` for the engine the calling task is attached to. The term type of that engine is known only when the call is made, so
it goes through `Base.invokelatest`, as the kernel's own barriers for the engine of a stream do (`S__engine`, src/os/pl-stream.jl).
"""
@inline with_LD(::Type{R}, f::Function, args...) where {R} =
    Base.invokelatest(f, GLOBAL_LD(), args...)::R

# PORT: interface.c atomToAssoc
@inline atomToAssoc(ld::PL_local_data{T}, a::Union{Nothing, T}) where {T} =
    (a === nothing ? NIL : instance(atomToName(ld, a)))::instance

# ── object blobs ───────────────────────────────────────────────────────────────────────────────────

# An anonymous object reference is a blob holding the object pointer. It is written as <pce>(0xADDR,ClassName): the bracketed name must
# be the name of our blob type and the first argument the address of the blob data, as that is what allows read_term/2,3 to find the
# object back using the option blob(resolve). Named references remain the term @Name.
#
# The blob is PL_BLOB_UNIQUE, so one object maps to one atom and ==/2, compare/3 and sort/2 on references behave as they should.

"The data of the blob of `obj`, the same vector at every call (8)."
blob_bytes(obj::instance)::Vector{UInt8} =
    get!(() -> collect(reinterpret(UInt8, [obj.address])), S_pl2xpce.blob_data, obj)

"The address the data `data` of a `pce` blob hold; 0 after `PL_free_blob` (C: a NULL pointer)."
function blob_address(data::Union{Nothing, Vector{UInt8}}, len::Int)::UInt
    (data === nothing || len < sizeof(UInt)) && return UInt(0)
    return GC.@preserve data unsafe_load(Ptr{UInt}(pointer(data)))
end

"The object of the blob data `data`, `nothing` once the blob is released (8)."
function blob_object(data::Union{Nothing, Vector{UInt8}}, len::Int)::PceAny
    address = blob_address(data, len)
    address == 0 && return nothing
    e = @lock S_pl2xpce.lock get(S_pl2xpce.blob_objects, address, nothing)
    return e === nothing ? nothing : e[1]
end

"The object of the blob atom `symbol` (C: `PL_blob_data(symbol, NULL, NULL)`)."
function blob_object(ld::PL_local_data, symbol::word)::PceAny
    data, len, _ = PL_blob_data(ld.atoms, symbol)
    return blob_object(data, len)
end

# PORT: interface.c acquire_pce_object
# DIVERGES: 8; the kernel passes the object the blob is made of.
"The `acquire` hook: the new blob holds a reference on its object."
function acquire_pce_object(obj::instance, symbol::word)::Nothing
    @lock S_pl2xpce.lock begin
        _, n = get(S_pl2xpce.blob_objects, obj.address, (obj, 0))
        S_pl2xpce.blob_objects[obj.address] = (obj, n + 1)
    end
    pceAddHostReference(obj)
    return nothing
end

# PORT: interface.c release_pce_object
# DIVERGES: 8.
"""
The `release` hook. Runs in the atom garbage collector, on a thread that does not hold the XPCE lock and cannot take it, or, for a local
reference, in the sweep of its thread, at a safe point that may be deep inside XPCE. Only queue the object.
"""
function release_pce_object(ld::PL_local_data, symbol::word)::Bool
    obj = blob_object(ld, symbol)

    if obj isa instance
        pceDelHostReferenceDelayed(obj)
        @lock S_pl2xpce.lock begin
            _, n = S_pl2xpce.blob_objects[obj.address]
            if n > 1
                S_pl2xpce.blob_objects[obj.address] = (obj, n - 1)
            else
                delete!(S_pl2xpce.blob_objects, obj.address)
            end
        end
    end

    return true
end

# PORT: interface.c compare_pce_object
"The `compare` hook: by address."
function compare_pce_object(ld::PL_local_data, a::word, b::word)::Int
    d1, l1, _ = PL_blob_data(ld.atoms, a)
    d2, l2, _ = PL_blob_data(ld.atoms, b)
    o1 = blob_address(d1, l1)
    o2 = blob_address(d2, l2)

    return if o1 > o2
        1
    elseif o1 < o2
        -1
    else
        0
    end
end

# PORT: interface.c write_pce_object
"""
The `write` hook. Naming the class reads the object header and the class name, both of which are stable: the blob holds a reference, so
->free() defers the unalloc and the header stays valid, a class is permanent and a name's text is immutable. So this takes no lock. It
must not: this runs while another thread may hold XPCE, notably its event loop, and also for every live blob of our type when
read_term/2,3 resolves one from its text.
"""
function write_pce_object(ld::PL_local_data, s::IOSTREAM, symbol::word, flags::Int)::Bool
    obj = blob_object(ld, symbol)

    # ->free() destroys the object but leaves us holding the handle, which keeps its administration alive. Say so, as free/1 does:
    # whichever way the object was destroyed, the reference no longer denotes one.
    if pceExistsObject(obj) == 0
        return Sfprintf(s, "<pce>(freed)") >= 0
    end

    cname = pceClassNameOfObject(obj)
    SfprintfX(
        s,
        "<pce>(%p,%UAs)",
        UInt64((obj::instance).address),
        cname === nothing ? "?" : cname
    )

    return true
end

# PORT: interface.c save_pce_object
"The `save` hook: a reference cannot be saved."
function save_pce_object(ld::PL_local_data, symbol::word, fd::IOSTREAM)::Bool
    data, len, _ = PL_blob_data(ld.atoms, symbol)
    return PL_warning(
        _query_gd(ld), ld,
        "Cannot save reference to <pce>(0x" * string(blob_address(data, len); base=16) *
        ")"
    )
end

# PORT: interface.c load_pce_object
"The `load` hook: an atom that says what was here."
function load_pce_object(ld::PL_local_data{T}, fd::IOSTREAM)::word where {T}
    return _atom_word!(ld, AtomFromString(ld, "<saved-pce-object-reference>"))
end

# PORT: interface.c pce_blob
# DIVERGES: 8 (no `gc_margin` of 16 Mb).
# SYNC: 11.1.0 xpce d89957e3b (its `#ifndef PL_BLOB_LOCAL`, for a kernel without local blobs, is not needed: this kernel has the flag)
# PL_BLOB_LOCAL: a reference starts as a local atom of the thread that creates it, which reclaims it in a sweep of its own as soon as it is
# no longer reachable, instead of waiting for the next global atom garbage collection. It becomes an ordinary atom when it may be reachable
# from another thread, e.g., when another thread gets a reference to the same object, or when it is recorded (see pcecall.c).
const pce_blob = PL_blob_t(
    PL_BLOB_UNIQUE | PL_BLOB_NOCOPY | PL_BLOB_LOCAL,
    "pce",
    release_pce_object,
    compare_pce_object,
    write_pce_object,
    acquire_pce_object,
    save_pce_object,
    load_pce_object
)

# PORT: interface.c unifyBlobRef
# DIVERGES: 8: the length is that of the address, where C registers the size of the object the handle keeps alive.
"Unify `t` with the blob of `obj`."
function unifyBlobRef(ld::PL_local_data, t::term_t, obj::PceAny)::Bool
    o = obj::instance
    return PL_unify_blob(ld, t, blob_bytes(o), sizeof(UInt), pce_blob, o)
end

# PORT: interface.c putBlobRef
# DIVERGES: 8.
"Make `t` hold the blob of `obj`."
function putBlobRef(ld::PL_local_data, t::term_t, obj::PceAny)::Bool
    o = obj::instance
    PL_put_blob(ld, t, blob_bytes(o), sizeof(UInt), pce_blob, o)

    return true
end

# PORT: interface.c is_pce_blob
"""
True if `t` is one of our blobs. `obj[]` is NULL if the blob has been released by free/1, which is a valid state: the reference is dead but
the handle is still there.
"""
function is_pce_blob(ld::PL_local_data, t::term_t, obj::Ref{PceAny})::Bool
    b = PL_get_blob(ld, t)

    if b !== nothing && b[3] === pce_blob
        obj[] = blob_object(b[1], b[2])
        return true
    end

    return false
end

# PORT: interface.c get_object_from_blob
"""
Get the object from a term we already know to be one of our blobs. The blob is a well formed reference, so a failure here means the object
is gone: report it the same way a stale @Integer is reported.
"""
function get_object_from_blob(
    ld::PL_local_data{T}, t::term_t, obj::Ref{PceAny}
)::Bool where {T}
    o = Ref{PceAny}(nothing)

    if is_pce_blob(ld, t, o) && o[] !== nothing && pceExistsObject(o[]) != 0
        obj[] = o[]
        return true
    end

    return ThrowException(ld, EX_EXISTENCE, statics(ld).ATOM_object, t)
end

# PORT: interface.c get_object_from_refterm
"Get an XPCE object-reference from a Prolog term we already know to be of the form @/1."
function get_object_from_refterm(
    ld::PL_local_data{T}, t::term_t, obj::Ref{PceAny}
)::Bool where {T}
    a = PL_new_term_ref(ld)

    _PL_get_arg(ld, 1, t, a)

    # @Integer is not accepted: the integer is the object's address, so after the object is freed and the memory reused it would denote
    # whatever was created in its place. An anonymous object is denoted by its handle, which cannot go stale.

    if (name = PL_get_atom(ld, a)) !== nothing
        if (o = pceObjectFromName(atomToName(ld, name))) !== nothing
            obj[] = o

            return true
        end

        return ThrowException(ld, EX_BAD_ATOM_OBJECT_REF, name)
    end

    return ThrowException(ld, EX_BAD_OBJECT_REF, t)
end

# PORT: interface.c unifyReferenceArg
"""
Unify the argument of an @/1 term with the object's reference. Only a named object has one: an anonymous object is denoted by the blob
itself, so there is nothing @Var could be bound to and the unification fails.
"""
function unifyReferenceArg(ld::PL_local_data{T}, t::term_t, obj::PceAny)::Bool where {T}
    value = PceCValue()

    pceToCReference(obj, value) != PCE_ASSOC && return false

    t2 = PL_new_term_ref(ld)
    t2 == 0 && return false
    PL_put_atom(ld, t2, CachedNameToAtom(ld, value.itf_symbol.name))

    return PL_unify(ld, t, t2)
end

# PORT: interface.c unifyReference
"""
Unify `t` with the Prolog representation of a reference to `obj`: the term @Name if the object has a name, the <pce> blob otherwise.
"""
function unifyReference(ld::PL_local_data{T}, t::term_t, obj::PceAny)::Bool where {T}
    value = PceCValue()

    pceToCReference(obj, value) != PCE_ASSOC && return unifyBlobRef(ld, t, obj)

    symbol = value.itf_symbol
    return _PL_unify_xpce_reference(ld, t, (PL_ATOM, CachedNameToAtom(ld, symbol.name)))
end

# ── term-to-object ─────────────────────────────────────────────────────────────────────────────────

# PORT: interface.c do_new
"new(Ref, Term): make the object `t` describes and unify `ref` with its reference; NULL on failure."
function do_new(ld::PL_local_data{T}, ref::term_t, t::term_t)::PceAny where {T}
    K = statics(ld)

    if PL_is_variable(ld, ref)
        if (rval = termToObject(ld, t, nothing, nothing, true)) !== nothing
            unifyReference(ld, ref, rval) && return rval
        end

        return nothing
    elseif PL_is_functor(ld, ref, K.ATOM_ref, 1)
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, ref, a)

        assoc = PL_get_atom(ld, a)
        assoc === nothing && @goto error            # new(@X, ...): @ needs a name

        if (rval = termToObject(ld, t, nothing, assoc, true)) !== nothing
            unifyReferenceArg(ld, a, rval) && return rval
        end

        return nothing
    end

    @label error
    ThrowException(ld, EX_TYPE, K.ATOM_named_reference, ref)
    return nothing
end

# ── host data handles ──────────────────────────────────────────────────────────────────────────────

# PORT: interface.c pushHostHandle
"Remember the host_data object `h` until `rewindHostHandles`."
@inline function pushHostHandle(h::PceAny)::PceAny
    th = pl2xpce_thread()

    th.host_handle_stack = host_stack_entry(h, th.host_handle_stack)

    return h
end

# PORT: interface.c rewindHostHandles
"Drop the host_data objects made since the stack was `top`; one that is still referenced gets its term recorded."
function rewindHostHandles(
    ld::PL_local_data{T}, top::Union{Nothing, host_stack_entry}
)::Nothing where {T}
    th = pl2xpce_thread()

    if top !== th.host_handle_stack
        e = th.host_handle_stack

        while e !== nothing && e !== top
            if freeHostData(e.handle) == 0
                t = getTermHandle(ld, e.handle)
                r = PL_record(ld, t)

                setHostDataHandle(e.handle, RecordHandle{T}(r))
            end

            e = e.previous
        end

        th.host_handle_stack = top
    end
    return nothing
end

# term_t handles appear in two formats: as direct handles to Prolog terms and as handles to the Prolog recorded database.

# PORT: interface.c makeTermHandle
# DIVERGES: 6.
"A prolog_term object for the term `t` references, valid while the call runs."
function makeTermHandle(ld::PL_local_data, t::term_t)::PceAny
    copy = PL_copy_term_ref(ld, t)

    return pushHostHandle(instance(CtoHostData(S_pl2xpce.ClassProlog, TermHandle(copy), 0)))
end

# PORT: interface.c makeRecordedTermHandle
# DIVERGES: 6.
"A prolog_term object for a record of the term `t` references."
function makeRecordedTermHandle(ld::PL_local_data{T}, t::term_t)::PceAny where {T}
    r = PL_record(ld, t)

    return instance(CtoHostData(S_pl2xpce.ClassProlog, RecordHandle{T}(r), PCE_ANSWER))
end

# PORT: interface.c getTermHandle
# DIVERGES: 6.
"A term reference to the term of the prolog_term object `hd`; 0 if it has none."
function getTermHandle(ld::PL_local_data{T}, hd::PceAny)::term_t where {T}
    h = getHostDataHandle(hd)

    if h isa TermHandle
        return h.t
    elseif h isa RecordHandle{T}
        t = PL_new_term_ref(ld)

        PL_recorded(ld, h.r, t)
        return t
    end

    return 0
end

"The number object of an integer `PL_get_term_value` returned: xpce's integers have 51 bits, a larger one is a real."
integer_object(i::Int)::PceAny =
    PCE_MIN_INT <= i <= PCE_MAX_INT ? cToPceInteger(i) : cToPceReal(Float64(i))

# PORT: interface.c get_object_arg
"""
Translate a message argument into an XPCE object. Returns `false` and raises an exception if the argument is @<bad-reference>.
"""
function get_object_arg(ld::PL_local_data{T}, t::term_t, obj::Ref{PceAny})::Bool where {T}
    K = statics(ld)
    tv = PL_get_term_value(ld, t)
    tv === nothing && return false
    rv, val = tv

    if rv == PL_ATOM
        obj[] = instance(atomToName(ld, val::T))
        return true
    elseif rv == PL_INT64
        obj[] = integer_object(val::Int)
        return true
    elseif rv == PL_FLOAT || rv == PL_INTEGER || rv == PL_RATIONAL      # true float, large integer, rational number
        obj[] = cToPceReal(val::Float64)
        return true
    elseif rv == PL_BLOB                            # <pce>(Addr,Class)
        o = Ref{PceAny}(nothing)

        is_pce_blob(ld, t, o) && return get_object_from_blob(ld, t, obj)

        obj[] = makeTermHandle(ld, t)               # other blobs are Prolog terms
        return true
    elseif rv == PL_TERM                            # @reference
        name, arity = val::Tuple{T, Int}
        name == K.ATOM_ref && arity == 1 && return get_object_from_refterm(ld, t, obj)

        if name == K.ATOM_assign && arity == 2
            a = PL_new_term_ref(ld)

            _PL_get_arg(ld, 1, t, a)
            if (an = PL_get_atom(ld, a)) !== nothing
                av = PceAny[atomToName(ld, an), nothing]
                _PL_get_arg(ld, 2, t, a)
                av1 = Ref{PceAny}(nothing)
                get_object_arg(ld, a, av1) || return false
                av[2] = av1[]

                obj[] = pceNew(NIL, S_pl2xpce.ClassBinding, 2, av)

                return true
            end
        end
    end

    obj[] = makeTermHandle(ld, t)
    return true
end

"""
The object of the atomic term, blob or @reference `t` holds, `obj[]` NULL for any other term: the `switch` that starts both
`get_typed_object` and `get_answer_object`. False with the exception raised where these return false.
"""
function simple_object(ld::PL_local_data{T}, t::term_t, obj::Ref{PceAny})::Bool where {T}
    K = statics(ld)
    tv = PL_get_term_value(ld, t)
    tv === nothing && return false
    rv, val = tv

    if rv == PL_ATOM
        obj[] = instance(atomToName(ld, val::T))
    elseif rv == PL_INT64
        obj[] = integer_object(val::Int)
    elseif rv == PL_FLOAT || rv == PL_INTEGER || rv == PL_RATIONAL
        obj[] = cToPceReal(val::Float64)
    elseif rv == PL_BLOB                            # <pce>(Addr,Class)
        is_pce_blob(ld, t, obj) && !get_object_from_blob(ld, t, obj) && return false
    elseif rv == PL_TERM                            # @reference
        name, arity = val::Tuple{T, Int}
        name == K.ATOM_ref && arity == 1 && get_object_from_refterm(ld, t, obj)
    end
    return true
end

# PORT: interface.c get_typed_object
# DIVERGES: the `switch` is `simple_object`.
"Translate the argument `t` of the goal `g` into an object of type `type`."
function get_typed_object(
    ld::PL_local_data{T}, g::PceGoal, t::term_t, type::PceAny, rval::Ref{PceAny}
)::Bool where {T}
    r = Ref{PceAny}(nothing)

    simple_object(ld, t, r) || return false
    obj = r[]

    if obj === nothing
        if pceIncludesHostDataType(type, S_pl2xpce.ClassProlog) != 0
            rval[] = makeTermHandle(ld, t)
            return true
        end

        obj = termToObject(ld, t, type, nothing, false)
        obj === nothing &&
            return pceSetErrorGoal(g, PCE_ERR_ARGTYPE, makeTermHandle(ld, t)) != 0
    end

    if (obj2 = pceCheckType(g, type, obj)) !== nothing
        rval[] = obj2
        return true
    end

    return pceSetErrorGoal(g, PCE_ERR_ARGTYPE, makeTermHandle(ld, t)) != 0
end

# PORT: interface.c termToReceiver
@inline termToReceiver(ld::PL_local_data, t::term_t)::PceAny =
    termToObject(ld, t, nothing, nothing, false)

# PORT: interface.c get_answer_object
# DIVERGES: the `switch` is `simple_object`.
"Translate the answer `t` of a get-method written in Prolog into an object of type `type`."
function get_answer_object(
    ld::PL_local_data{T}, g::PceGoal, t::term_t, type::PceAny, rval::Ref{PceAny}
)::Bool where {T}
    r = Ref{PceAny}(nothing)

    simple_object(ld, t, r) || return false
    obj = r[]

    if obj === nothing
        if pceIncludesHostDataType(type, S_pl2xpce.ClassProlog) != 0
            rval[] = makeRecordedTermHandle(ld, t)
            return true
        end

        obj = termToObject(ld, t, type, nothing, false)
        obj === nothing &&
            return pceSetErrorGoal(g, PCE_ERR_RETTYPE, makeRecordedTermHandle(ld, t)) != 0
    end

    if (obj2 = pceCheckType(g, type, obj)) !== nothing
        rval[] = obj2
        return true
    end

    return pceSetErrorGoal(g, PCE_ERR_RETTYPE, makeRecordedTermHandle(ld, t)) != 0
end

# ── class prolog ───────────────────────────────────────────────────────────────────────────────────

# PORT: interface.c unlinkProlog
# DIVERGES: 1, 6.
"prolog_term ->unlink: erase the record; a term reference, or NULL if ->initialise failed, needs nothing."
@pce function unlinkProlog(hd::PceAny)::status
    h = getHostDataHandle(hd)

    h isa RecordHandle && with_LD(Any, _erase_record, h)

    return SUCCEED
end
_erase_record(ld::PL_local_data{T}, h::RecordHandle{T}) where {T} = PL_erase(ld, h.r)

# PORT: interface.c getPrintNameProlog
# DIVERGES: 1.
"prolog_term <-print_name: the term as write/1 writes it."
@pce function getPrintNameProlog(hd::PceAny)::PceAny
    return with_LD(PceAny, print_name_of_prolog, hd)
end
function print_name_of_prolog(ld::PL_local_data, hd::PceAny)::PceAny
    buffer = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    size = Ref(0)

    s = Sopenmem(ld, buffer, size, "w")::IOSTREAM
    s.encoding = ENC_WCHAR
    PL_write_term(_query_gd(ld), ld, s, getTermHandle(ld, hd), 1200, 0)
    Sflush(s)
    n = size[] ÷ sizeof(Cwchar_t)
    b = buffer[]
    text = if b === nothing
        Cwchar_t[]
    else
        collect(reinterpret(Cwchar_t, b[1:(n * sizeof(Cwchar_t))]))
    end
    rval = cToPceStringW(NIL, text, n, false)
    Sclose(s)

    return rval
end

# PORT: interface.c equalProlog
# DIVERGES: 1.
"prolog_term ->equal: ==/2 on the two terms; a name counts as the atom."
@pce function equalProlog(p1::PceAny, p2::PceAny)::status
    return with_LD(status, equal_prolog, p1, p2)
end
function equal_prolog(ld::PL_local_data, p1::PceAny, p2::PceAny)::status
    t1 = getTermHandle(ld, p1)
    t2 = getTermHandle(ld, p2)

    if t2 == 0
        a = nameToAtom(ld, p2)

        if a !== nothing
            t2 = PL_new_term_ref(ld)
            PL_put_atom(ld, t2, a)
        else
            return FAIL
        end
    end

    PL_compare(ld, t1, t2) == 0 && return SUCCEED

    return FAIL
end

# PORT: interface.c makeClassProlog
"Make class prolog_term, a subclass of host_data, and the type `prolog`."
function makeClassProlog()::Nothing
    S = S_pl2xpce

    av = PceAny[cToPceName("prolog_term"), cToPceName("host_data")]
    S.ClassProlog = pceNew(NIL, cToPceName("class"), 2, av)

    av[1] = cToPceName("none")
    pceSend(S.ClassProlog, nothing, cToPceName("clone_style"), 1, av)
    pceSendMethod(
        S.ClassProlog,                          # The class
        "unlink",                               # Name of the method
        nothing,                                # Group
        0,                                      # # arguments
        "Discard associated term",              # Summary
        unlinkProlog                            # Function
    )
    pceGetMethod(
        S.ClassProlog,                          # The class
        "print_name",                           # Name of the method
        nothing,                                # Group
        "string",                               # Return type
        0,                                      # # arguments
        "Discard associated term",              # Summary
        getPrintNameProlog                      # Function
    )

    # type(prolog, atomic, @default, chain(type(prolog_term)))

    av = PceAny[cToPceName("prolog_term"), cToPceName("type")]
    S.TypePrologTerm = pceGet(cToPceAssoc("pce"), nothing, cToPceName("convert"), 2, av)
    av = PceAny[S.TypePrologTerm]
    supers = pceNew(NIL, cToPceName("chain"), 1, av)

    av = PceAny[cToPceName("prolog"), cToPceName("atomic"), DEFAULT, supers]
    S.TypeProlog = pceNew(NIL, cToPceName("type"), 4, av)

    @assert S.TypeProlog !== nothing

    pceSendMethod(
        S.ClassProlog,                          # The class
        "equal",                                # Name of the method
        nothing,                                # Group
        1,                                      # # arguments
        "prolog",                               # Type arg1
        "Test equality (==)",                   # Summary
        equalProlog                             # Function
    )
    return nothing
end

# ── Prolog --> XPCE ────────────────────────────────────────────────────────────────────────────────

# PORT: interface.c type2vectorClassName
"The class a Prolog list becomes where an object of `type` is wanted: chain, vector, else code_vector."
function type2vectorClassName(type::PceAny)::Name
    classname = NAME_codeVector

    if type !== nothing
        if pceSend(type, nothing, NAME_includes, 1, PceAny[NAME_chain])
            classname = NAME_chain
        elseif pceSend(type, nothing, NAME_includes, 1, PceAny[NAME_vector])
            classname = NAME_vector
        end
    end

    return classname
end

# PORT: interface.c LIST_OBJECTS_LOCAL
const LIST_OBJECTS_LOCAL = 16

# PORT: interface.c list_objects
"The objects of a Prolog list for `termToObject`; the array doubles when the list is long."
mutable struct list_objects
    argv::Vector{PceAny}
    size::Int
end
list_objects() =
    list_objects(Vector{PceAny}(nothing, LIST_OBJECTS_LOCAL), LIST_OBJECTS_LOCAL)

# PORT: interface.c list_object
# DIVERGES: 11.
"Store the object of the element `head`, the `index`-th from 0; called by `PL_get_list_slice`."
function list_object(ld::PL_local_data, head::term_t, index::Int, lo::list_objects)::Bool
    if index >= lo.size
        size = lo.size * 2

        new = Vector{PceAny}(nothing, size)
        copyto!(new, 1, lo.argv, 1, lo.size)
        lo.argv = new
        lo.size = size
    end

    obj = Ref{PceAny}(nothing)
    rc = get_object_arg(ld, head, obj)
    lo.argv[index + 1] = obj[]
    return rc
end

# PORT: interface.c termToObject
# DIVERGES: 1, 10.
"""
The object the term `t` describes, NULL with an exception if there is none. `type` is the type wanted or NULL, `assoc` the name of the
new object or `nothing`, `new` says that an object must be made (`new/2`).
"""
function termToObject(
    ld::PL_local_data{T}, t::term_t, type::PceAny, assoc::Union{Nothing, T}, new::Bool
)::PceAny where {T}
    K = statics(ld)

    # <pce>(Addr,Class): must precede PL_get_name_arity(), which fails on a blob and would land us in the "not a term" branch below; as
    # for @Ref below, `new` does not apply: this *is* an object
    if is_pce_blob(ld, t, Ref{PceAny}(nothing))
        rval = Ref{PceAny}(nothing)

        get_object_from_blob(ld, t, rval) && return rval[]

        return nothing
    end

    na = PL_get_name_arity(ld, t)
    if na !== nothing
        functor, arity = na

        if arity == 0                                       # Just an atom
            name = atomToName(ld, functor)

            return new ? pceNew(atomToAssoc(ld, assoc), name, 0, PceAny[]) : instance(name)
        end

        if functor == K.ATOM_ref && arity == 1              # @Ref
            rval = Ref{PceAny}(nothing)

            get_object_from_refterm(ld, t, rval) && return rval[]

            return nothing
        end

        if functor == K.ATOM_new                            # new/[1,2]
            if arity == 1                                   # new(chain)
                a = PL_new_term_ref(ld)

                _PL_get_arg(ld, 1, t, a)
                return termToObject(ld, a, nothing, nothing, true)
            end
            if arity == 2                                   # new(B, box)
                r = PL_new_term_ref(ld)
                n = PL_new_term_ref(ld)

                _PL_get_arg(ld, 1, t, r)
                _PL_get_arg(ld, 2, t, n)
                return do_new(ld, r, n)
            end
        end

        if functor == K.ATOM_string && arity == 1           # string(hello)
            a = PL_new_term_ref(ld)
            pceassoc = atomToAssoc(ld, assoc)

            _PL_get_arg(ld, 1, t, a)
            if (sA = PL_get_nchars(ld, a, CVT_ALL)) !== nothing
                return cToPceStringA(pceassoc, String(copy(sA[2])), sA[1], false)
            elseif (sW = PL_get_wchars(ld, a, CVT_ALL)) !== nothing
                return cToPceStringW(pceassoc, charW_to_wchar(sW), length(sW), false)
            end

            # string(@ref), string(string(x)): a copy of a char_array's text
            obj = Ref{PceAny}(nothing)
            if get_object_arg(ld, a, obj) &&
                (
                ca = pceGet(
                    char_array_type(), nothing, cToPceName("check"), 1, PceAny[obj[]]
                )
            ) !== nothing
                len = Ref(0)

                if (s = pceCharArrayToCA(ca, len)) !== nothing
                    return cToPceStringA(pceassoc, s, len[], false)
                end
                if (w = pceCharArrayToCW(ca, len)) !== nothing
                    return cToPceStringW(pceassoc, w, len[], false)
                end
            end

            ThrowException(ld, EX_TYPE, K.ATOM_string, t)
            return nothing
        end

        if functor == K.ATOM_prolog && arity == 1           # prolog(term_t)
            a = PL_new_term_ref(ld)

            _PL_get_arg(ld, 1, t, a)

            # pass atoms, ints and floats as xpce objects anyhow
            if (i = PL_get_intptr(ld, a)) !== nothing
                return cToPceInteger(i)
            end
            if (f = PL_get_float(ld, a)) !== nothing
                return cToPceReal(f)
            end

            h = makeTermHandle(ld, a)                       # real terms
            makeAnyHostData(h)                              # make acceptable to any/object

            return h
        end

        if functor == K.ATOM_dot && arity == 2              # A list
            lo = list_objects()

            rc, argc = PL_get_list_slice(
                ld, t, 0, -1, (head, index) -> list_object(ld, head, index, lo),
                CVT_EXCEPTION
            )
            return rc ? pceNew(NIL, type2vectorClassName(type), argc, lo.argv) : nothing
        end

        # Class(...Args...)
        name = atomToName(ld, functor)
        argv = Vector{PceAny}(nothing, arity)
        a = PL_new_term_ref(ld)

        for n in 0:(arity - 1)
            arg = Ref{PceAny}(nothing)

            _PL_get_arg(ld, n + 1, t, a)
            get_object_arg(ld, a, arg) || return nothing
            argv[n + 1] = arg[]
        end

        return pceNew(atomToAssoc(ld, assoc), name, arity, argv)
    else                                                    # not a term
        # PL_get_integer() translates `whole' floats to integers
        if PL_is_integer(ld, t) && (i = PL_get_intptr(ld, t)) !== nothing
            new && @goto type_error

            return cToPceInteger(i)
        end

        # string object (if supported)
        if (sb = PL_get_string(ld, t)) !== nothing
            return cToPceStringA(
                atomToAssoc(ld, assoc), String(copy(sb)), length(sb), false
            )
        end
        if (sW = PL_get_wchars(ld, t, CVT_STRING)) !== nothing
            return cToPceStringW(
                atomToAssoc(ld, assoc), charW_to_wchar(sW), length(sW), false
            )
        end

        if (f = PL_get_float(ld, t)) !== nothing            # floating point number
            new && @goto type_error                         # not an object: new(X, 3.5)

            return cToPceReal(f)
        end

        if PL_get_nil(ld, t)
            return pceNew(NIL, type2vectorClassName(type), 0, PceAny[])
        end

        # anything else
        @label type_error
        ThrowException(ld, EX_TYPE, K.ATOM_object, t)
        return nothing
    end
end

# ── object-to-term ─────────────────────────────────────────────────────────────────────────────────

# PORT: interface.c unifyObject
# DIVERGES: 1.
"Unify `t` with the object `obj`: a value, a reference, or with `top` (object/2) the term that describes the object."
function unifyObject(
    ld::PL_local_data{T}, t::term_t, obj::PceAny, top::Bool
)::Bool where {T}
    K = statics(ld)
    value = PceCValue()
    len = Ref(0)

    pcetype = pceToC(obj, value)
    if pcetype == PCE_INTEGER                               # integer
        return PL_unify_int64(ld, t, value.integer)
    elseif pcetype == PCE_REAL                              # float (real object)
        return PL_unify_float(ld, t, value.real)
    elseif pcetype == PCE_NAME                              # name
        if (textA = pceCharArrayToCA(obj, len)) !== nothing
            return PL_unify_atom_nchars(ld, t, len[], codeunits(textA))
        elseif (textW = pceCharArrayToCW(obj, len)) !== nothing
            return PL_unify_wchars(ld, t, PL_ATOM, len[], wchar_to_charW(textW))
        else
            @assert false
            return false
        end
    elseif pcetype == PCE_HOSTDATA
        # TBD: avoid redoing this
        pceInstanceOf(obj, S_pl2xpce.ClassProlog) &&
            return PL_unify(ld, t, getTermHandle(ld, obj))
        # Other host_data subclasses (e.g. host method handles) behave like regular object references, so reclassify and fall through.
        pcetype = pceToCReference(obj, value)
    end

    if (pcetype == PCE_REFERENCE || pcetype == PCE_ASSOC) && !top
        PL_is_variable(ld, t) && return unifyReference(ld, t, obj)          # get(R, S, Var)

        is_pce_blob(ld, t, Ref{PceAny}(nothing)) && return unifyBlobRef(ld, t, obj)     # get(R, S, <pce>(...))

        na = PL_get_name_arity(ld, t)                       # get(R, S, @something)
        if na !== nothing && na[1] == K.ATOM_ref && na[2] == 1
            tmpt = PL_new_term_ref(ld)

            _PL_get_arg(ld, 1, t, tmpt)
            return unifyReferenceArg(ld, tmpt, obj)
        end
    end

    if pceIsString(obj)                                     # string: handle special
        a = PL_new_term_ref(ld)

        if (textA = pceCharArrayToCA(obj, len)) !== nothing
            PL_put_atom_nchars(ld, a, len[], codeunits(textA))
        elseif (textW = pceCharArrayToCW(obj, len)) !== nothing
            PL_unify_wchars(ld, a, PL_ATOM, len[], wchar_to_charW(textW)) || return false
        else
            return false
        end

        return PL_unify_term(
            _query_gd(ld), ld, t, PL_FUNCTOR, K.FUNCTOR_string1, PL_TERM, a
        )
    end

    at = PL_new_term_ref(ld)

    got = pceGet(obj, nothing, NAME_functor, 0, PceAny[])
    got === nothing && return false
    pname = nameToAtom(ld, got)                             # name of Pce object
    pname === nothing && return false
    got = pceGet(obj, nothing, NAME_Arity, 0, PceAny[])
    (got === nothing || pceToC(got, value) != PCE_INTEGER) && return false
    parity = value.integer                                  # its `arity'

    if (na = PL_get_name_arity(ld, t)) !== nothing
        name, arity = na

        (name != pname || arity != parity) && return false
        for n in 1:arity
            got = pceGet(obj, nothing, NAME_Arg, 1, PceAny[cToPceInteger(n)])
            got === nothing && return false
            _PL_get_arg(ld, n, t, at)

            unifyObject(ld, at, got, false) || return false
        end

        return true
    elseif PL_is_variable(ld, t)
        t2 = PL_new_term_ref(ld)

        PL_put_functor(ld, t2, PL_new_functor(ld, pname, parity)) || return false
        for n in 1:parity
            got = pceGet(obj, nothing, NAME_Arg, 1, PceAny[cToPceInteger(n)])
            got === nothing && return false
            _PL_get_arg(ld, n, t2, at)

            unifyObject(ld, at, got, false) || return false
        end
        return PL_unify(ld, t, t2)
    else
        return false
    end
end

# ── VMI functions ──────────────────────────────────────────────────────────────────────────────────

# PORT: interface.c PushDefaultModule
# DIVERGES: 2.
"Forget the module of the call that runs and return it, for `PopDefaultModule`."
@inline function PushDefaultModule()::Int
    th = pl2xpce_thread()
    odm = th.DefaultModule

    th.DefaultModule = 0
    return odm
end

# PORT: interface.c PopDefaultModule
@inline PopDefaultModule(o::Int)::Nothing = (pl2xpce_thread().DefaultModule=o; nothing)

# PORT: interface.c StripModuleTag
# DIVERGES: 2: the only module it is asked to set is `DefaultModule`.
"Put the term `t` references without its `Module:` into `p` and make that module the default one."
function StripModuleTag(ld::PL_local_data, t::term_t, p::term_t)::Bool
    th = pl2xpce_thread()

    ok, th.DefaultModule = PL_strip_module(_query_gd(ld), ld, t, th.DefaultModule, p)
    return ok
end

# PORT: interface.c pl_new
# DIVERGES: 1, 9.
"new(?Object, :Description): make an object."
function pl_new(ld::PL_local_data{T}, assoc::term_t, descr::term_t)::Bool where {T}
    d = PL_new_term_ref(ld)
    goal = pce_goal()

    pceMTLock()
    pceDrainHostReferences()                    # before pcePushGoal(): no goal yet
    odm = PushDefaultModule()
    hmark = pl2xpce_thread().host_handle_stack
    goal.flags = PCE_GF_CATCH
    goal.errcode = PCE_ERR_OK
    goal.argc = 0
    goal.receiver = NIL
    goal.implementation = NIL
    pcePushGoal(goal)

    if !StripModuleTag(ld, descr, d)
        pceMTUnlock()
        return false
    end
    mark = markAnswerStack()
    obj = do_new(ld, assoc, d)
    rewindAnswerStack(mark, NIL)                # do_new() gave Prolog a reference
    rewindHostHandles(ld, hmark)
    PopDefaultModule(odm)

    if obj === nothing && goal.flags & PCE_GF_THROW != 0
        ThrowException(ld, EX_GOAL, goal, descr)
    end

    pceFreeGoal(goal)
    pceMTUnlock()

    return obj !== nothing
end

# PORT: interface.c get_pce_class
"The existing class the atom `t` names in `cl[]`, NULL if `t` is 0; false if there is none."
@inline function get_pce_class(
    ld::PL_local_data, t::term_t, cl::Ref{Union{Nothing, Class}}
)::Bool
    if t != 0
        a = PL_get_atom(ld, t)

        if a !== nothing
            class = nameToExistingClass(atomToName(ld, a))

            if class !== nothing
                cl[] = class
                return true
            end
        end

        return false
    end

    cl[] = nothing
    return true
end

# PORT: interface.c put_default
"Put @default into the argument term `t`, the `n`-th from 0 of the goal."
function put_default(ld::PL_local_data, g::PceGoal, n::Int, t::term_t)::Bool
    K = statics(ld)
    v = pceCheckType(g, g.types[n + 1], DEFAULT)

    if v == DEFAULT                             # pass @default
        PL_put_atom(ld, t, K.ATOM_default)
        return PL_cons_functor(ld, t, K.FUNCTOR_ref1, t)
    elseif v !== nothing
        return put_object(ld, t, v)             # some converted object
    else
        return pceSetErrorGoal(g, PCE_ERR_MISSING_ARGUMENT, cToPceInteger(n))
    end
end

# PORT: interface.c put_prolog_argument
# DIVERGES: 1.
"""
Does Prolog-to-Prolog conversion of arguments. If the type has a natural Prolog counterpart, the reference is passed directly. Otherwise
it is translated to XPCE for conversion. Atoms, Names and floats have these natural counterparts. See also `get_object_arg`.
"""
function put_prolog_argument(
    ld::PL_local_data{T}, g::PceGoal, t::term_t, type::PceType, f::term_t
)::Bool where {T}
    K = statics(ld)

    # --> :prolog
    pceIncludesHostDataType(type, S_pl2xpce.ClassProlog) && return PL_put_term(ld, t, f)

    tv = PL_get_term_value(ld, f)
    if tv === nothing                           # rational or out-of-range bignum
        PL_clear_exception(ld)                  # fall through to termToObject
    else
        rv, val = tv

        if rv == PL_ATOM
            if pceCheckNameType(type, String(copy(PL_atom_chars(ld, val::T))))
                PL_put_atom(ld, t, val::T)
                return true
            end
        elseif rv == PL_INTEGER
            i = reinterpret(Int, val::Float64)  # C: `val.i`, the word of the union PL_get_term_value() stored `val.f` in

            pceCheckIntType(type, i) && return PL_put_int64(ld, t, i)
        elseif rv == PL_FLOAT
            pceCheckFloatType(type, val::Float64) && return PL_put_term(ld, t, f)
        elseif rv == PL_TERM
            name, arity = val::Tuple{T, Int}

            if name == K.ATOM_ref && arity == 1
                r = Ref{PceAny}(nothing)

                if !get_object_from_refterm(ld, f, r)
                    g.errcode = PCE_ERR_OK      # TBD: Should be something else
                    return false
                end

                obj2 = pceCheckType(g, type, r[])
                if obj2 !== nothing
                    if obj2 == r[]
                        PL_put_term(ld, t, f) || return false
                    else
                        put_object(ld, t, obj2)
                    end

                    return true
                end
            end
        end
    end

    # anything else
    if (obj = termToObject(ld, f, instance(type), nothing, false)) !== nothing
        if (obj2 = pceCheckType(g, type, obj)) !== nothing
            put_object(ld, t, obj2)
            return true
        end

        return pceSetErrorGoal(g, PCE_ERR_ARGTYPE, obj)
    end

    return pceSetErrorGoal(g, PCE_ERR_ARGTYPE, NIL)
end

# PORT: interface.c stripArgName
# DIVERGES: returns the name (C: an out parameter that keeps its NULL).
"If `t` is `Name := Value`, put Value into `t` and return Name as an XPCE name object, else `nothing`."
@inline function stripArgName(ld::PL_local_data, t::term_t)::Union{Nothing, Name}
    K = statics(ld)

    if PL_is_functor(ld, t, K.ATOM_assign, 2)   # Name := Value
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, t, a)
        an = PL_get_atom(ld, a)
        if an !== nothing
            name = atomToName(ld, an)
            _PL_get_arg(ld, 2, t, t)
            return name
        end
    end
    return nothing
end

"Enter a call of the method `implementation` in the profiler's tree; the pointer it keeps is the object's address (C: the object)."
function prof_call(ld::PL_local_data, implementation::PceAny)::Int
    return PL_prof_call(
        ld, prof_pointer(implementation), S_pl2xpce.pceProfType::PL_prof_type_t
    )
end

# PORT: interface.c invoke
# DIVERGES: 1, 2, 6, 7, 9.
"""
The central code for invoking both XPCE send- and get-methods. `cl` and `ret` may be 0 to indicate these arguments don't care.
"""
function invoke(
    ld::PL_local_data{T}, rec::term_t, cl::term_t, msg::term_t, ret::term_t
)::Bool where {T}
    K = statics(ld)
    S = S_pl2xpce
    gd = _query_gd(ld)
    rval = false
    goal = pce_goal()
    fid = 0

    pceMTLock()
    pceDrainHostReferences()                    # no goal in progress at this point
    odm = PushDefaultModule()
    hmark = pl2xpce_thread().host_handle_stack

    goal.flags = (ret != 0 ? PCE_GF_GET : PCE_GF_SEND) | PCE_GF_CATCH
    goal.errcode = PCE_ERR_OK
    goal.rval = NIL                             # for rewindAnswerStack()

    mark = markAnswerStack()
    receiver = termToReceiver(ld, rec)

    if receiver !== nothing
        class = Ref{Union{Nothing, Class}}(nothing)

        if !get_pce_class(ld, cl, class)
            rval = ThrowException(ld, EX_EXISTENCE, K.ATOM_class, cl)
            @goto out
        end
        StripModuleTag(ld, msg, msg) || @goto out
        na = PL_get_name_arity(ld, msg)
        if na !== nothing
            selector = atomToName(ld, na[1])
            arity = na[2]
            arg = arity > 0 ? PL_new_term_ref(ld) : 0

            goal.receiver = receiver
            goal.class = class[]
            goal.selector = selector

            # calls pushGoal(), doing a recursive lock
            if pceResolveImplementation(goal)
                type = Ref{Union{Nothing, PceType}}(nothing)
                ir = Ref(0)

                if goal.flags & PCE_GF_HOST != 0        # Implemented in Prolog
                    pcd = get_pcd(ld, goal.implementation)
                    tmp = tmp2 = tail = 0

                    fid = PL_open_foreign_frame(ld)
                    av = PL_new_term_refs(ld, 4)
                    mav = PL_new_term_refs(ld, pcd.argc)

                    goal.flags |= PCE_GF_HOSTARGS
                    pceInitArgumentsGoal(goal)

                    if goal.va_type !== nothing         # used by PrologWriteGoalArgs()
                        goal.host_closure = TermHandle(mav + pcd.argc - 1)
                        tail = PL_copy_term_ref(ld, mav + pcd.argc - 1)
                        tmp = PL_new_term_ref(ld)
                        tmp2 = PL_new_term_ref(ld)
                    end

                    # push method identifier
                    if pcd.flags & (PCE_METHOD_INFO_TRACE | PCE_METHOD_INFO_BREAK) != 0
                        put_trace_info(ld, av + 0, pcd) || @goto plerror
                    else
                        _PL_put_atomic(ld, av + 0, pcd.method_id)
                    end

                    if goal.flags & PCE_GF_CATCHALL != 0
                        goal.argn += 1
                        PL_put_atom(ld, mav, CachedNameToAtom(ld, Name(goal.selector)))
                        goal.argv[1] = argterm(mav)
                    end

                    for n in 0:(arity - 1)
                        _PL_get_arg(ld, n + 1, msg, arg)
                        name = stripArgName(ld, arg)
                        pceGetArgumentTypeGoal(goal, name, type, ir) || @goto plerror
                        i = ir[]
                        if !put_prolog_argument(
                            ld, goal, i < 0 ? tmp : mav + i, type[]::PceType, arg
                        )
                            if goal.errcode == PCE_ERR_ARGTYPE
                                goal.argn = i < 0 ? goal.argc : i
                                goal.errc1 = makeTermHandle(ld, arg)
                            end

                            @goto plerror
                        end
                        if i < 0
                            if !PL_unify_list(ld, tail, tmp2, tail) ||
                                !PL_unify(ld, tmp2, tmp)
                                rval = false
                                @goto out
                            end
                        else
                            goal.argv[i + 1] = argterm(mav + i)
                        end
                    end
                    if tail != 0
                        if !PL_unify_nil(ld, tail)
                            rval = false
                            @goto out
                        end
                    end

                    for n in 0:(goal.argc - 1)
                        goal.argv[n + 1] === nothing &&
                            !put_default(ld, goal, n, mav + n) && @goto plerror
                    end

                    if !PL_cons_functor_v(ld, av + 1, pcd.functor, mav) ||
                        !put_object(ld, av + 2, goal.receiver)
                        rval = false
                        @goto out
                    end

                    prof_node = S.prof_active ? prof_call(ld, goal.implementation) : 0
                    if ret != 0
                        locks = pceMTUnlockAll()
                        rval = PL_call_predicate(
                            gd, ld, K.MODULE_user, DebugMode() | PL_Q_PASS_EXCEPTION,
                            K.PREDICATE_get_implementation, av
                        )
                        pceMTRelock(locks)
                        if rval
                            obj = Ref{PceAny}(nothing)

                            if is_pce_blob(ld, av + 3, obj)     # <pce>(Addr,Class)
                                if !get_object_from_blob(ld, av + 3, obj)
                                    rval = false
                                    @goto out
                                end
                            elseif PL_is_functor(ld, av + 3, K.ATOM_ref, 1)
                                if !get_object_from_refterm(ld, av + 3, obj)
                                    rval = false
                                    @goto out
                                end
                            end

                            if obj[] !== nothing
                                goal.rval = obj[]

                                # get(R, S, size(W,H))
                                if !PL_unify(ld, ret, av + 3)
                                    rval = unifyObject(ld, ret, obj[], false)
                                end
                            else
                                rval = PL_unify(ld, ret, av + 3)
                            end
                        end
                    else
                        locks = pceMTUnlockAll()
                        rval = PL_call_predicate(
                            gd, ld, K.MODULE_user, DebugMode() | PL_Q_PASS_EXCEPTION,
                            K.PREDICATE_send_implementation, av
                        )
                        pceMTRelock(locks)
                    end
                    prof_node != 0 && PL_prof_exit(ld, prof_node)

                    @goto out
                    @label plerror
                    pceReportErrorGoal(goal)
                    @goto out
                else                                    # Implemented in XPCE itself
                    pceInitArgumentsGoal(goal)
                    for n in 0:(arity - 1)
                        value = Ref{PceAny}(nothing)

                        _PL_get_arg(ld, n + 1, msg, arg)
                        name = stripArgName(ld, arg)
                        pceGetArgumentTypeGoal(goal, name, type, ir) || @goto error
                        i = ir[]
                        if !get_typed_object(
                            ld, goal, arg, instance(type[]::PceType), value
                        )
                            if goal.errcode == PCE_ERR_ARGTYPE
                                goal.argn = i < 0 ? goal.argc : i
                            end
                            @goto error
                        end
                        if i >= 0
                            goal.argv[i + 1] = value[]
                        else
                            pceVaAddArgGoal(goal, value[])
                        end
                    end
                    rval = pceExecuteGoal(goal)

                    if ret != 0 && rval
                        rval = unifyObject(ld, ret, goal.rval, false)
                    end

                    @goto out
                    @label error
                    pceReportErrorGoal(goal)
                    @goto out
                end
            else                                        # no implementation
                pceReportErrorGoal(goal)
            end
        end
    end
    @label out
    if goal.flags & PCE_GF_THROW != 0
        rval = ThrowException(ld, EX_GOAL, goal, rec, msg)
    end
    rewindHostHandles(ld, hmark)
    rewindAnswerStack(mark, NIL)                # the result was unified above, so Prolog holds a reference on it
    PopDefaultModule(odm)
    # calls popGoal() releasing recursive lock
    pceFreeGoal(goal)
    fid != 0 && PL_close_foreign_frame(ld, fid)
    pceMTUnlock()

    if rval && PL_exception(ld, 0) != 0
        rval = false                            # make sure to propagate Prolog exceptions
    end

    return rval
end

# ORIGINAL (S13XROWS3): C's integer division by zero in a method is `SIGFPE`, which the system raises as `error(signal(fpe,8), _)`
# (pl-setup.c, `PLSIG_THROW`); Julia throws a `DivideError` instead, answered here the same way. As after C's `longjmp`, nothing of the
# interrupted `invoke` is put back.
function invoke_trapping_fpe(
    ld::PL_local_data, rec::term_t, cl::term_t, msg::term_t, ret::term_t, pred::String,
    arity::Int
)::Bool
    try
        return invoke(ld, rec, cl, msg, ret)
    catch e
        e isa DivideError || rethrow()
        return PL_error(ld, pred, arity, "", ERR_SIGNALLED, 8, "fpe")
    end
end

# PORT: interface.c pl_send
"send(+Receiver, :Message)"
pl_send(ld::PL_local_data, rec::term_t, msg::term_t)::Bool =
    invoke_trapping_fpe(ld, rec, 0, msg, 0, "send", 2)

# PORT: interface.c pl_send_class
"send_class(+Receiver, +Class, :Message)"
pl_send_class(ld::PL_local_data, rec::term_t, cl::term_t, msg::term_t)::Bool =
    invoke_trapping_fpe(ld, rec, cl, msg, 0, "send_class", 3)

# PORT: interface.c pl_get
"get(+Receiver, :Message, -Value)"
pl_get(ld::PL_local_data, rec::term_t, msg::term_t, ret::term_t)::Bool =
    invoke_trapping_fpe(ld, rec, 0, msg, ret, "get", 3)

# PORT: interface.c pl_get_class
"get_class(+Receiver, +Class, :Message, -Value)"
pl_get_class(ld::PL_local_data, rec::term_t, cl::term_t, msg::term_t, ret::term_t)::Bool =
    invoke_trapping_fpe(ld, rec, cl, msg, ret, "get_class", 4)

# ── object/[1,2] ───────────────────────────────────────────────────────────────────────────────────

# PORT: interface.c pl_object1
"object(+Reference): true if `ref` denotes an existing object."
function pl_object1(ld::PL_local_data{T}, ref::term_t)::Bool where {T}
    K = statics(ld)
    obj = Ref{PceAny}(nothing)

    if is_pce_blob(ld, ref, obj)                # fails silently on a dead handle
        return obj[] !== nothing && pceExistsObject(obj[]) != 0
    end

    na = PL_get_name_arity(ld, ref)
    if na !== nothing && na[1] == K.ATOM_ref && na[2] == 1
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, ref, a)
        refname = PL_get_atom(ld, a)            # @Integer: see get_object_from_refterm()
        refname !== nothing && return pceExistsAssoc(atomToName(ld, refname))
    end

    return false
end

# PORT: interface.c pl_pce_free
# DIVERGES: 1, 9.
"""
`'\$pce_free'(+Ref)` is det. Free the object and, if the reference is one of our blobs, release the blob as well. The handle then reports
as <pce>(freed) and any attempt to use it raises an existence error, rather than denoting an object that is on its way out.
"""
function pl_pce_free(ld::PL_local_data{T}, ref::term_t)::Bool where {T}
    obj = Ref{PceAny}(nothing)
    blob::Union{Nothing, T} = nothing

    if is_pce_blob(ld, ref, obj)
        obj[] === nothing && return true        # already released
        blob = PL_get_atom(ld, ref)
        blob === nothing && return false
    end

    pceMTLock()
    if (o = termToObject(ld, ref, nothing, nothing, false)) !== nothing
        rval = pceSend(o, nothing, cToPceName("free"), 0, PceAny[])
        if blob !== nothing
            PL_free_blob(ld, _atom_word!(ld, blob))
            pceDrainHostReferences()
        end
    else
        PL_clear_exception(ld)                  # no such object: nothing to free
        rval = true
    end
    pceMTUnlock()

    return rval
end

# PORT: interface.c pl_pce_object_blob
# DIVERGES: 1, 9.
"""
`'\$pce_object_blob'(+Spec, -Blob)` is semidet. Blob is the <pce> blob for the object denoted by Spec. Only used to test the blob
representation before it is used to pass references.
"""
function pl_pce_object_blob(ld::PL_local_data, ref::term_t, blob::term_t)::Bool
    pceMTLock()
    pceDrainHostReferences()
    obj = termToObject(ld, ref, nothing, nothing, false)
    rval = obj !== nothing ? unifyBlobRef(ld, blob, obj) : false
    pceMTUnlock()

    return rval
end

# ── chains ─────────────────────────────────────────────────────────────────────────────────────────

# PORT: interface.c get_chain_snapshot
"""
Take a snapshot of the chain denoted by `t`. Must be called with the XPCE lock. Fails silently if `t` is not a chain, as chain_list/2
always did.
"""
function get_chain_snapshot(ld::PL_local_data, t::term_t)::Union{Nothing, PceSnapshot}
    pceDrainHostReferences()
    obj = termToObject(ld, t, nothing, nothing, false)
    obj === nothing && return nothing

    return pceSnapshotChain(obj)
end

# PORT: interface.c pl_chain_list
# DIVERGES: 1, 9.
"""
`'\$chain_list'(+Chain, -List)` is det. List holds the elements of Chain. The list is built from a snapshot taken under the XPCE lock, so it
is consistent if other threads use the chain.
"""
function pl_chain_list(ld::PL_local_data, chain::term_t, list::term_t)::Bool
    tail = PL_copy_term_ref(ld, list)
    head = PL_new_term_ref(ld)
    tmp = PL_new_term_ref(ld)
    e = Ref{PceAny}(nothing)
    rc = true

    pceMTLock()
    snap = get_chain_snapshot(ld, chain)
    if snap === nothing
        pceMTUnlock()
        return false
    end
    while rc && pceSnapshotNext(snap, e)
        rc =
            PL_unify_list(ld, tail, head, tail) &&
            put_object(ld, tmp, e[]) &&
            PL_unify(ld, head, tmp)
    end
    pceFreeSnapshot(snap)
    pceMTUnlock()

    return rc && PL_unify_nil(ld, tail)
end

# ── SDL meshes ─────────────────────────────────────────────────────────────────────────────────────

# PORT: interface.c is_number_value
"Is a value of `PL_get_arg_values` a number?"
is_number_value(v::pl_value_t)::Bool =
    v[1] == PL_INT64 || v[1] == PL_INTEGER || v[1] == PL_RATIONAL || v[1] == PL_FLOAT

# PORT: interface.c get_mesh_colour
# DIVERGES: 5; `f` is written from its index `o` on, where C passes `&f[2]`.
"Get the four components of the term rgba(R,G,B,A) `c` holds, each from 0 to 255, as floats; `a` is a scratch reference."
function get_mesh_colour(
    ld::PL_local_data{T}, c::term_t, f::Vector{Float32}, o::Int, a::term_t
)::Bool where {T}
    PL_is_functor(ld, c, statics(ld).ATOM_rgba, 4) || return PL_type_error(ld, "rgba", c)
    v = PL_get_arg_values(ld, c, 1, 4, CVT_EXCEPTION)
    v === nothing && return false
    for i in 0:3
        type, value, _ = v[i + 1]

        if type != PL_INT64 || value::Int < 0 || value::Int > 255
            _PL_get_arg(ld, i + 1, c, a)
            type != PL_INT64 && return PL_get_integer_ex(ld, a) !== nothing     # raises the error
            return PL_domain_error(ld, "colour_component", a)
        end
        f[o + i] = Float32(value::Int) / 255.0f0
    end

    return true
end

# PORT: interface.c get_mesh_vertex
# DIVERGES: 5; `f` is written from its index `o` on.
"""
Get v(X,Y), v(X,Y,Colour), v(X,Y,U,V) or v(X,Y,U,V,Colour) into the 8 floats of a vertex for `pceSdlMeshSet`: x, y, r, g, b, a, u, v.
Colour is rgba(R,G,B,A) or an integer 0xRRGGBBAA. `a` and `c` are scratch term references. `PL_get_arg_values` reads all arguments in one
call; we only create term references to report errors.
"""
function get_mesh_vertex(
    ld::PL_local_data{T}, t::term_t, f::Vector{Float32}, o::Int, a::term_t, c::term_t
)::Bool where {T}
    at = (0, 1, 6, 7)

    fd = PL_get_functor(ld, t)
    if fd === nothing || fd[1] != statics(ld).ATOM_v || !(2 <= fd[2] <= 5)
        return PL_type_error(ld, "mesh_vertex", t)
    end
    arity = fd[2]
    ncoords = if arity == 3
        2
    elseif arity == 5
        4
    else
        arity
    end
    v = PL_get_arg_values(ld, t, 1, arity, CVT_FLOAT | CVT_EXCEPTION)   # C: PL_AS_FLOAT, the same flag
    v === nothing && return false

    f[o + 2] = f[o + 3] = f[o + 4] = f[o + 5] = 1.0f0
    f[o + 6] = f[o + 7] = 0.0f0
    for i in 0:(ncoords - 1)
        if !is_number_value(v[i + 1])
            _PL_get_arg(ld, i + 1, t, a)        # raises the error
            return PL_get_float_ex(ld, a) !== nothing
        end
        f[o + at[i + 1]] = Float32(v[i + 1][2]::Float64)
    end
    if ncoords < arity                          # the colour is last
        type, value, _ = v[arity]

        if type == PL_INT64 || type == PL_INTEGER
            d = value::Float64

            if d < 0 || d > Float64(0xffffffff)
                _PL_get_arg(ld, arity, t, a)
                return PL_domain_error(ld, "rgba", a)
            end
            rgba = unsafe_trunc(UInt32, d)

            f[o + 2] = Float32(rgba >> 24) / 255.0f0
            f[o + 3] = Float32((rgba >> 16) & 0xff) / 255.0f0
            f[o + 4] = Float32((rgba >> 8) & 0xff) / 255.0f0
            f[o + 5] = Float32(rgba & 0xff) / 255.0f0
        else
            _PL_get_arg(ld, arity, t, c)
            get_mesh_colour(ld, c, f, o + 2, a) || return false
        end
    end

    return true
end

# PORT: interface.c mesh_buffer
"""
Buffers for `pce_sdl_mesh_set/3`, filled by `PL_get_list_slice` and grown as needed, so we walk each list only once.
"""
mutable struct mesh_buffer{E}
    data::Vector{E}
    size::Int                           # allocated elements
    const unit::Int                     # size of an element, in numbers of type E
    const a::term_t                     # scratch for get_mesh_vertex()
    const c::term_t
end

# PORT: interface.c mesh_buffer_room
# DIVERGES: 11.
"Make room for the element `index`, counted from 0."
function mesh_buffer_room(b::mesh_buffer, index::Int)::Bool
    index < b.size && return true

    size = b.size != 0 ? b.size * 2 : 1024

    resize!(b.data, size * b.unit)
    b.size = size

    return true
end

# PORT: interface.c mesh_vertex
"Store the vertex `t`, the `index`-th from 0; called by `PL_get_list_slice`."
mesh_vertex(ld::PL_local_data, t::term_t, index::Int, b::mesh_buffer{Float32})::Bool =
    mesh_buffer_room(b, index) && get_mesh_vertex(ld, t, b.data, index * 8 + 1, b.a, b.c)

# PORT: interface.c mesh_index
"Store the vertex index `t`, the `index`-th from 0; called by `PL_get_list_slice`."
function mesh_index(ld::PL_local_data, t::term_t, index::Int, b::mesh_buffer{Cint})::Bool
    mesh_buffer_room(b, index) || return false
    i = PL_get_integer_ex(ld, t)
    i === nothing && return false
    b.data[index + 1] = Cint(i)
    return true
end

# PORT: interface.c pl_pce_sdl_mesh_set
# DIVERGES: 1, 9.
"""
`pce_sdl_mesh_set(+Mesh, +Vertices, +Indices)` is det. Replace the vertices and triangles of an sdl_mesh in one call. See
`pceSdlMeshSet` and the documentation of class sdl_mesh.
"""
function pl_pce_sdl_mesh_set(
    ld::PL_local_data, mesh::term_t, vertices::term_t, indices::term_t
)::Bool
    vb = mesh_buffer{Float32}(Float32[], 0, 8, PL_new_term_ref(ld), PL_new_term_ref(ld))
    ib = mesh_buffer{Cint}(Cint[], 0, 1, 0, 0)

    rc, nv = PL_get_list_slice(
        ld, vertices, 0, -1, (t, i) -> mesh_vertex(ld, t, i, vb), CVT_EXCEPTION
    )
    rc || return false
    rc, ni = PL_get_list_slice(
        ld, indices, 0, -1, (t, i) -> mesh_index(ld, t, i, ib), CVT_EXCEPTION
    )
    rc || return false

    pceMTLock()
    pceDrainHostReferences()
    obj = termToObject(ld, mesh, nothing, nothing, false)
    status =
        obj !== nothing ? pceSdlMeshSet(obj, vb.data, nv, ib.data, ni) : PCE_MESH_NOT_A_MESH
    pceMTUnlock()

    if status == PCE_MESH_OK
        return true
    elseif status == PCE_MESH_NOT_A_MESH
        return PL_type_error(ld, "sdl_mesh", mesh)
    elseif status == PCE_MESH_BAD_INDEX
        return PL_domain_error(ld, "vertex_indices", indices)
    elseif status == PCE_MESH_NOT_TRIANGLES
        return PL_domain_error(ld, "triangles", ni != 0 ? indices : vertices)
    else
        return PL_resource_error(ld, "memory")
    end
end

# PORT: interface.c free_snapshot
# DIVERGES: 9; a snapshot kept between two answers is an entry `id` of `S_pl2xpce.snapshots` (C: its address), 0 if it has none.
"Free the snapshot and forget its entry."
function free_snapshot(snap::PceSnapshot, id::Int)::Nothing
    S = S_pl2xpce

    id != 0 && @lock S.lock delete!(S.snapshots, id)
    pceMTLock()
    pceFreeSnapshot(snap)
    pceMTUnlock()
    return nothing
end

"The entry of the snapshot in `S_pl2xpce.snapshots`, made if it has none (`id` 0)."
function keep_snapshot(snap::PceSnapshot, id::Int)::Int
    S = S_pl2xpce

    id != 0 && return id
    return @lock S.lock begin
        S.last_snapshot += 1
        S.snapshots[S.last_snapshot] = snap
        S.last_snapshot
    end
end

# PORT: interface.c pl_member_chain
# DIVERGES: 1, 9, and the entry of `free_snapshot`.
"""
`'\$member_chain'(?Elem, +Chain)` is nondet. Enumerate the elements of a snapshot of Chain, as for_chain() does: changes to Chain do not
affect the enumeration and elements freed before they are reached are skipped. The snapshot lives across backtracking; we take the XPCE
lock only while accessing it.
"""
function pl_member_chain(
    ld::PL_local_data{T}, elem::term_t, chain::term_t, h::control_t{T}
)::foreign_t where {T}
    S = S_pl2xpce
    id = 0

    ctl = PL_foreign_control(h)
    if ctl == FRG_FIRST_CALL
        pceMTLock()
        s = get_chain_snapshot(ld, chain)
        pceMTUnlock()
        s === nothing && return FFALSE
        snap = s
    elseif ctl == FRG_REDO
        id = PL_foreign_context_address(h)
        snap = @lock S.lock S.snapshots[id]
    elseif ctl == FRG_CUTTED
        id = PL_foreign_context_address(h)
        free_snapshot((@lock S.lock S.snapshots[id]), id)
        return FTRUE
    else
        @assert false
        return FFALSE
    end

    tmp = PL_new_term_ref(ld)
    if tmp == 0
        free_snapshot(snap, id)
        return FFALSE
    end

    e = Ref{PceAny}(nothing)
    while true
        ok = false

        pceMTLock()
        found = pceSnapshotNext(snap, e)
        found && (ok = put_object(ld, tmp, e[]))
        at_end = pceSnapshotEnd(snap)
        pceMTUnlock()

        if !found || !ok                        # end or resource error
            free_snapshot(snap, id)
            return FFALSE
        end
        if PL_unify(ld, elem, tmp)
            if at_end
                free_snapshot(snap, id)
                return FTRUE
            end
            return PL_retry_address(keep_snapshot(snap, id))
        end
        if PL_exception(ld, 0) != 0
            free_snapshot(snap, id)
            return FFALSE
        end
    end
end

# PORT: interface.c pl_object2
# DIVERGES: 1, 9.
"object(+Reference, ?Description): unify the description of the object, a term `Class(Arg, ...)`."
function pl_object2(ld::PL_local_data, ref::term_t, description::term_t)::Bool
    pceMTLock()
    obj = termToObject(ld, ref, nothing, nothing, false)
    rval = obj !== nothing ? unifyObject(ld, description, obj, true) : false
    pceMTUnlock()

    return rval
end

# ── Prolog send/get ────────────────────────────────────────────────────────────────────────────────

# PORT: interface.c save_pending_exception
"""
XPCE may call Prolog while a Prolog exception is pending. For example, converting a term to an object raises an exception if it holds an
unknown @Ref, after which XPCE reports the conversion error, which may call Prolog. Prolog may not be called with a pending exception, so
we put it aside while calling Prolog. If the call did not raise a new exception, the pending one is restored.
"""
function save_pending_exception(ld::PL_local_data)::term_t
    ex = PL_exception(ld, 0)

    if ex != 0
        saved = PL_new_term_ref(ld)

        if saved != 0 && PL_put_term(ld, saved, ex)
            PL_clear_exception(ld)
            return saved
        end
    end

    return 0
end

# PORT: interface.c restore_pending_exception
function restore_pending_exception(ld::PL_local_data, saved::term_t)::Nothing
    saved != 0 && PL_exception(ld, 0) == 0 && PL_raise_exception(ld, saved)
    return nothing
end

# PORT: interface.c do_PrologSend
# DIVERGES: 1.
"Call the predicate `sel` names, or the goal it holds, with the `argc` arguments of `argv`."
Base.@nospecializeinfer function do_PrologSend(
    ld::PL_local_data{T}, @nospecialize(prolog::PceAny), @nospecialize(sel::PceAny),
    argc::Int,
    argv::AbstractVector{PceAny}
)::Bool where {T}
    gd = _query_gd(ld)
    value = PceCValue()
    pred::Union{Nothing, Procedure{T}} = nothing
    goal = 0

    S_pl2xpce.pce_initialised || return false

    fid = PL_open_foreign_frame(ld)
    m = pceContextModule(ld)

    type = pceToC(sel, value)
    if type == PCE_NAME
        name = nameToAtom(ld, value.itf_symbol.name)::T
        pred = PL_pred(ld, PL_new_functor(ld, name, argc), m)
    elseif type == PCE_HOSTDATA
        goal = getTermHandle(ld, sel)
    else
        @assert false                           # should not be passed
    end

    if pred !== nothing
        terms = PL_new_term_refs(ld, argc)

        for i in 0:(argc - 1)
            put_object(ld, terms + i, argv[i + 1])
        end

        locks = pceMTUnlockAll()
        qid = PL_open_query(gd, ld, m, DebugMode() | PL_Q_PASS_EXCEPTION, pred, terms)
        rval = PL_next_solution(gd, ld, qid) != 0
        PL_cut_query(ld, qid)
        pceMTRelock(locks)
    else
        # TBD: argc > 0 (C sets `rval` to false and then calls the goal all the same)
        rval = PL_call(gd, ld, goal, m.index)
    end

    PL_close_foreign_frame(ld, fid)
    return rval
end

# (C calls SP_next_solution() here through prolog_exception(), a macro for its argument. The function of that name belongs to the branch
# without SWI, for SICStus Prolog, and is not here)

# PORT: interface.c PrologSend
# DIVERGES: 1.
"The host's send function: `send(@prolog, Predicate, Arg ...)`."
@pce function PrologSend(
    prolog::PceAny, sel::PceAny, argc::Int, argv::AbstractVector{PceAny}
)::status
    return with_LD(status, prolog_send, prolog, sel, argc, argv)
end
function prolog_send(
    ld::PL_local_data, prolog::PceAny, sel::PceAny, argc::Int, argv::AbstractVector{PceAny}
)::status
    saved = save_pending_exception(ld)
    rc = do_PrologSend(ld, prolog, sel, argc, argv)

    restore_pending_exception(ld, saved)
    return rc
end

# PORT: interface.c do_PrologGet
# DIVERGES: 1.
"Call the predicate `sel` names with the `argc` arguments of `argv` and one more, whose value is the answer; NULL on failure."
Base.@nospecializeinfer function do_PrologGet(
    ld::PL_local_data{T}, @nospecialize(prolog::PceAny), @nospecialize(sel::PceAny),
    argc::Int,
    argv::AbstractVector{PceAny}
)::PceAny where {T}
    gd = _query_gd(ld)
    obj::PceAny = nothing

    S_pl2xpce.pce_initialised || return nothing

    fid = PL_open_foreign_frame(ld)
    m = pceContextModule(ld)
    name = nameToAtom(ld, sel)::T
    pred = PL_pred(ld, PL_new_functor(ld, name, argc + 1), m)
    terms = PL_new_term_refs(ld, argc + 1)

    for i in 0:(argc - 1)
        unifyObject(ld, terms + i, argv[i + 1], false) || @goto out
    end

    locks = pceMTUnlockAll()
    qid = PL_open_query(gd, ld, m, DebugMode(), pred, terms)
    rval = PL_next_solution(gd, ld, qid) != 0
    PL_cut_query(ld, qid)
    pceMTRelock(locks)
    if rval
        obj = termToObject(ld, terms + argc, nothing, nothing, false)
    end

    @label out
    PL_close_foreign_frame(ld, fid)
    return obj
end

# PORT: interface.c PrologGet
# DIVERGES: 1.
"The host's get function: `get(@prolog, Predicate, Arg ..., Value)`."
@pce function PrologGet(
    prolog::PceAny, sel::PceAny, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    return with_LD(PceAny, prolog_get, prolog, sel, argc, argv)
end
function prolog_get(
    ld::PL_local_data, prolog::PceAny, sel::PceAny, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    saved = save_pending_exception(ld)
    rc = do_PrologGet(ld, prolog, sel, argc, argv)

    restore_pending_exception(ld, saved)
    return rc
end

# PORT: interface.c put_object
# DIVERGES: 1.
"Make `t` hold the Prolog representation of `obj`: a number, an atom, the term of a prolog_term object or a reference."
function put_object(ld::PL_local_data{T}, t::term_t, obj::PceAny)::Bool where {T}
    value = PceCValue()

    pcetype = pceToC(obj, value)
    if pcetype == PCE_HOSTDATA                                  # SYNC: 11.1.0 xpce 31285e1e0
        pceInstanceOf(obj, S_pl2xpce.ClassProlog) &&
            return PL_put_term(ld, t, getTermHandle(ld, obj))  # TBD: Use saved handle
        # Other host_data subclasses (e.g. host method handles) are passed as object references, as in unifyObject()
        pceToCReference(obj, value) == PCE_REFERENCE && return putBlobRef(ld, t, obj)
        pcetype = PCE_ASSOC
    end
    if pcetype == PCE_REFERENCE
        return putBlobRef(ld, t, obj)
    elseif pcetype == PCE_ASSOC
        return _PL_put_xpce_reference_a(ld, t, CachedNameToAtom(ld, value.itf_symbol.name))
    elseif pcetype == PCE_INTEGER
        return PL_put_int64(ld, t, value.integer)
    elseif pcetype == PCE_NAME
        PL_put_atom(ld, t, nameToAtom(ld, value.itf_symbol.name)::T)
        return true
    elseif pcetype == PCE_REAL
        return PL_put_float(ld, t, value.real)
    else
        @assert false
        return false
    end
end

# PORT: interface.c pl_pce_method_implementation
# DIVERGES: 1, 6; `method_id` is the atomic term (C: its word).
"pce_method_implementation(+Id, -Message): unify `msg` with a host_data object that runs the Prolog method `id`."
function pl_pce_method_implementation(
    ld::PL_local_data{T}, id::term_t, msg::term_t
)::Bool where {T}
    if !PL_is_atomic(ld, id)
        return PL_warning(_query_gd(ld), ld, "pce_method_implementation/2: type error")
    end

    k, w, _ = _deref_loc(ld, -(id + 1))
    pcd = prolog_call_data{T}(_loc_atomic(ld, k, w), word(0), 0, 0)

    return unifyObject(ld, msg, cToPceHostData(pcd), false)
end

# PORT: interface.c get_pcd
# DIVERGES: 1.
"The `prolog_call_data` of a method written in Prolog; its functor and number of arguments are filled at the first call."
function get_pcd(
    ld::PL_local_data{T}, method::PceAny
)::Union{Nothing, prolog_call_data{T}} where {T}
    m = pce_method_info(nothing, nothing, nothing, 0, 0, PceType[])

    m.flags = PCE_METHOD_INFO_HANDLE_ONLY
    if pceGetMethodInfo(method, m)
        pcd = m.handle::prolog_call_data{T}

        if pcd.functor == 0
            m.flags = 0

            pceGetMethodInfo(method, m)

            pcd.functor = PL_new_functor(ld, nameToAtom(ld, m.name)::T, m.argc)
            pcd.argc = m.argc
        end

        pcd.flags = m.flags

        return pcd
    end

    return nothing
end

# PORT: interface.c put_trace_info
"Make `id` hold spy(Id) or trace(Id) for a method with a break or trace point."
function put_trace_info(ld::PL_local_data, id::term_t, pm::prolog_call_data)::Bool
    K = statics(ld)
    a = PL_new_term_ref(ld)

    _PL_put_atomic(ld, a, pm.method_id)
    f = pm.flags & PCE_METHOD_INFO_BREAK != 0 ? K.FUNCTOR_spy1 : K.FUNCTOR_trace1

    return PL_cons_functor(ld, id, f, a)
end

# PORT: interface.c do_PrologCall
# DIVERGES: 1.
"""
Call a Prolog-defined implementation from XPCE. Note that send/2 and get/3 route methods defined in Prolog directly back to Prolog. This
definition only comes into action if something in XPCE calls a method defined in Prolog.

NOTE: if the return-type accepts prolog, we return a term-reference. Is this ok? Who is ensuring the consistency? Should we throw it out of
the context immediately? It is returned to C-code from inside XPCE. Who says me what happens to it?
"""
function do_PrologCall(ld::PL_local_data{T}, goal::PceGoal)::Bool where {T}
    K = statics(ld)
    gd = _query_gd(ld)

    S_pl2xpce.pce_initialised || return false

    pcd = get_pcd(ld, goal.implementation)
    pcd === nothing && return false

    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false

    av = PL_new_term_refs(ld, 4)
    mav = PL_new_term_refs(ld, pcd.argc)
    rval = false

    # push method identifier
    if pcd.flags & (PCE_METHOD_INFO_TRACE | PCE_METHOD_INFO_BREAK) != 0
        put_trace_info(ld, av + 0, pcd) || @goto error
    else
        _PL_put_atomic(ld, av + 0, pcd.method_id)
    end

    for n in 0:(goal.argc - 1)                  # push normal arguments
        put_object(ld, mav + n, goal.argv[n + 1]) || @goto error
    end
    if goal.va_argc >= 0                        # push varargs excess args in list
        l = mav + goal.argc
        tmp = PL_new_term_ref(ld)

        PL_put_nil(ld, l)
        for n in (goal.va_argc - 1):-1:0
            if !put_object(ld, tmp, goal.va_argv[n + 1]) || !PL_cons_list(ld, l, tmp, l)
                @goto error
            end
        end
    end
    # push @receiver
    if !PL_cons_functor_v(ld, av + 1, pcd.functor, mav) ||
        !put_object(ld, av + 2, goal.receiver)
        @goto error
    end

    locks = pceMTUnlockAll()
    if goal.flags & PCE_GF_SEND != 0
        rval = PL_call_predicate(
            gd, ld, K.MODULE_user, DebugMode() | PL_Q_PASS_EXCEPTION,
            K.PREDICATE_send_implementation, av
        )
    else
        rval = PL_call_predicate(
            gd, ld, K.MODULE_user, DebugMode() | PL_Q_PASS_EXCEPTION,
            K.PREDICATE_get_implementation, av
        )
        if rval
            answer = Ref{PceAny}(goal.rval)

            if get_answer_object(
                ld, goal, av + 3, convert(PceAny, goal.return_type), answer
            )
                goal.rval = answer[]
            else
                pceReportErrorGoal(goal)
                rval = false
            end
        end
    end
    pceMTRelock(locks)

    if !rval && (ex = PL_exception(ld, 0)) != 0
        if PL_is_functor(ld, ex, K.ATOM_unwind, 1)
            PL_close_foreign_frame(ld, fid)
            return false
        end

        PL_print_message(ld, K.ATOM_error, ex)
        PL_clear_exception(ld)
    end

    @label error
    PL_discard_foreign_frame(ld, fid)
    return rval
end

# PORT: interface.c PrologCall
# DIVERGES: 1.
"The host's call function: xpce runs a method written in Prolog."
PrologCall(goal::PceGoal)::Bool = with_LD(Bool, prolog_call, goal)
function prolog_call(ld::PL_local_data, goal::PceGoal)::Bool
    saved = save_pending_exception(ld)
    rc = do_PrologCall(ld, goal)

    restore_pending_exception(ld, saved)
    return rc
end

"`atomToName(ModuleName(m))`."
module_to_name(ld::PL_local_data, m::Int)::Name = atomToName(ld, ModuleName(ld, m))

# PORT: interface.c getPrologContext
# DIVERGES: 1, 2.
"The name of the module of the call that runs, for @prolog; NIL for another receiver."
@pce function getPrologContext(receiver::PceAny)::PceAny
    if receiver == S_pl2xpce.PROLOG
        m = pl2xpce_thread().DefaultModule

        m != 0 && return with_LD(Name, module_to_name, m)

        return NAME_user
    end

    return NIL
end

# PORT: interface.c setPrologContext
"Make `context` the name of the module @prolog is called in; the one before."
@pce function setPrologContext(context::PceAny)::PceAny
    th = pl2xpce_thread()
    old = th.DefaultContext

    th.DefaultContext = context

    return old
end

# PORT: interface.c pceContextModule
# DIVERGES: 1; the module itself, as `PL_pred` and `PL_open_query` take it.
"The module @prolog is called in."
function pceContextModule(ld::PL_local_data{T})::module_t{T} where {T}
    context = pl2xpce_thread().DefaultContext

    if context !== nothing
        mname = nameToAtom(ld, context)

        mname !== nothing && return ModuleFromAtom(ld, mname)
    end

    return statics(ld).MODULE_user
end

# ── stream connection ──────────────────────────────────────────────────────────────────────────────

"The handle of a stream over an object: the number `pceOpen` gave (C: that number as a `void *`)."
struct pce_stream <: AbstractSfilter
    handle::Int
end

# PORT: interface.c fdFromHandle
@inline fdFromHandle(h::pce_stream)::Int = h.handle

# PORT: interface.c Swrite_pce
Swrite_pce(handle::pce_stream, buf::AbstractVector{UInt8}, size::Int)::Int =
    pceWrite(fdFromHandle(handle), buf, size)

# PORT: interface.c Sread_pce
Sread_pce(handle::pce_stream, buf::AbstractVector{UInt8}, size::Int)::Int =
    pceRead(fdFromHandle(handle), buf, size)

# PORT: interface.c Sseek_pce
Sseek_pce(handle::pce_stream, offset::Int, whence::Int)::Int =
    pceSeek(fdFromHandle(handle), offset, whence)

# PORT: interface.c Sclose_pce
Sclose_pce(handle::pce_stream)::Int = pceClose(fdFromHandle(handle))

# PORT: interface.c Scontrol_pce
function Scontrol_pce(handle::pce_stream, cmd::Int, closure)::Int
    if cmd == SIO_FLUSHOUTPUT
        return 0
    elseif cmd == SIO_SETENCODING
        return pceControl(fdFromHandle(handle), PCE_SETENCODING, closure)
    end

    return -1
end

# PORT: interface.c pceFunctions as Sfilter_read
# (the five entries of the table are the methods of `pce_stream`: C's `seek`, no `seek64`)
Sfilter_read(h::pce_stream, mem::Vector{UInt8}, from::Int, size::Int)::Int =
    Sread_pce(h, view(mem, from:(from + size - 1)), size)
Sfilter_write(h::pce_stream, mem::Vector{UInt8}, from::Int, size::Int)::Int =
    Swrite_pce(h, view(mem, from:(from + size - 1)), size)
Sfilter_seek_slots(::pce_stream)::Int = SSLOT_SEEK
function Sfilter_seek64(h::pce_stream, pos::Int64, whence::Int)::Tuple{Int64, Int}
    r = Sseek_pce(h, pos, whence)
    return (r, r < 0 ? Libc.errno() : 0)
end
Sfilter_close(h::pce_stream)::Int = Sclose_pce(h)
Sfilter_control(h::pce_stream, op::Int, arg)::Int = Scontrol_pce(h, op, arg)

# PORT: interface.c pl_pce_open
# DIVERGES: 1. (`PL_open_stream` is SWI-Prolog.h's other name of `PL_unify_stream`.)
"pce_open(+Object, +Mode, -Stream): a stream over the text of an object."
function pl_pce_open(
    ld::PL_local_data{T}, t::term_t, mode::term_t, plhandle::term_t
)::Bool where {T}
    K = statics(ld)

    obj = termToReceiver(ld, t)
    obj === nothing && return false

    enc = Ref{IOENC}(ENC_OCTET)
    sflags = SIO_LBUF | SIO_RECORDPOS
    m = PL_get_atom(ld, mode)

    if m === nothing
        return ThrowException(ld, EX_DOMAIN, K.ATOM_io_mode, mode)
    elseif m == K.ATOM_read
        flags = PCE_RDONLY
        sflags |= SIO_INPUT
    elseif m == K.ATOM_write
        flags = PCE_WRONLY | PCE_TRUNC
        sflags |= SIO_OUTPUT
    elseif m == K.ATOM_append
        flags = PCE_WRONLY | PCE_APPEND
        sflags |= SIO_OUTPUT
    elseif m == K.ATOM_update
        flags = PCE_WRONLY
        sflags |= SIO_OUTPUT
    else
        return ThrowException(ld, EX_DOMAIN, K.ATOM_io_mode, mode)
    end

    handle = pceOpen(obj, flags, enc)
    if handle >= 0
        s = Snew(pce_stream(handle), sflags, Sfilterfunctions)
        s.encoding = enc[]
        if enc[] != ENC_OCTET
            s.flags |= SIO_TEXT
        end

        return PL_unify_stream(ld, plhandle, s)
    else
        a = AtomFromString(ld, pceOsError())

        return ThrowException(ld, EX_PERMISSION, K.ATOM_open, K.ATOM_object, obj, a)
    end
end

# PORT: interface.c pl_pce_dispatch_event
# DIVERGES: 1.
"pce_dispatch(+Stream, +Timeout): handle events until there is input on Stream (-1: none) or Timeout seconds went by."
function pl_pce_dispatch_event(ld::PL_local_data, Fd::term_t, timeout::term_t)::Bool
    fd::Union{Nothing, IOSTREAM} = nothing

    tmo = PL_get_float_ex(ld, timeout)
    tmo === nothing && return false
    if PL_get_integer(ld, Fd) != -1
        fd = PL_get_stream(ld, Fd, SIO_INPUT)
        fd === nothing && return false
    end

    pceDispatch(fd, unsafe_trunc(Int, tmo * 1000.0))
    return PL_exception(ld, 0) == 0
end

# PORT: interface.c pl_pce_open_terminal_image
# DIVERGES: 1.
"pce_open_terminal_image(+TerminalImage, -In, -Out, -Error): the streams of a terminal_image."
function pl_pce_open_terminal_image(
    ld::PL_local_data, ti::term_t, in_::term_t, out::term_t, err::term_t
)::Bool
    obj = termToReceiver(ld, ti)

    if obj !== nothing
        i = Ref{Union{Nothing, IOSTREAM}}(nothing)
        o = Ref{Union{Nothing, IOSTREAM}}(nothing)
        e = Ref{Union{Nothing, IOSTREAM}}(nothing)

        if getPrologStreamTerminalImage(obj, i, o, e)
            if PL_unify_stream(ld, in_, i[]::IOSTREAM) &&
                PL_unify_stream(ld, out, o[]::IOSTREAM) &&
                PL_unify_stream(ld, err, e[]::IOSTREAM)
                return true
            end

            Sclose(i[]::IOSTREAM)
            Sclose(o[]::IOSTREAM)
            Sclose(e[]::IOSTREAM)
        end
    end

    return false
end

# ── event-dispatch ─────────────────────────────────────────────────────────────────────────────────

# PORT: interface.c PROLOG_DISPATCH_INPUT
const PROLOG_DISPATCH_INPUT = 0         # SWI-Prolog.h: PL_DISPATCH_INPUT
# PORT: interface.c PROLOG_DISPATCH_TIMEOUT
const PROLOG_DISPATCH_TIMEOUT = 1       # SWI-Prolog.h: PL_DISPATCH_TIMEOUT

# PORT: interface.c TIMEOUT
"""
The number of milliseconds to wait for something to happen in PCE. If this value is 0, PCE will wait indefinitely for an event or input.

For linux this value is currently set to 250 because linux's select call appears not to be broken when a signal (notably SIGCHLD in
unx-process.c) arrives. This way pce will anyway see the signal. A better solution for signal handling is to be searched for (also
avoiding the possibility of reentrance at moments this is not allowed in PCE).
"""
const TIMEOUT = 250                     # just wait

# PORT: interface.c pce_dispatch
"What `PL_dispatch` calls while Prolog waits for input."
function pce_dispatch(fd::IOSTREAM)::Cint
    pceDispatch(fd, TIMEOUT) == PCE_DISPATCH_INPUT && return PROLOG_DISPATCH_INPUT

    return PROLOG_DISPATCH_TIMEOUT
end

# ── console I/O ────────────────────────────────────────────────────────────────────────────────────

# PORT: interface.c XPCE_OUTPUT
# DIVERGES: 1; a thread without an engine has no stream, as one whose streams are gone.
"The stream xpce prints to, acquired, or `nothing`."
function XPCE_OUTPUT()::Union{Nothing, IOSTREAM}
    ld = GLOBAL_LD()
    ld === nothing && return nothing
    s = Suser_output(ld)
    s === nothing && (s = Soutput(ld))
    return PL_acquire_stream(s)
end

# PORT: interface.c XPCE_INPUT
# DIVERGES: 1, as `XPCE_OUTPUT`.
"The stream xpce reads from."
function XPCE_INPUT()::Union{Nothing, IOSTREAM}
    ld = GLOBAL_LD()
    ld === nothing && return nothing
    s = Suser_input(ld)
    s === nothing && (s = Sinput(ld))
    return s
end

"An argument of `Cprintf` as `Svfprintf` takes it."
va_value(x::Union{Nothing, Int64, UInt64, Float64, String})::SvaArg = x
va_value(x::Signed)::SvaArg = Int64(x)
va_value(x::Union{Unsigned, Bool})::SvaArg = UInt64(x)
va_value(x::AbstractFloat)::SvaArg = Float64(x)
va_value(x::AbstractChar)::SvaArg = Int64(codepoint(x))
va_value(x::Ptr)::SvaArg = UInt64(x)

# PORT: interface.c pl_Cvprintf
"""
During halt, Prolog's output streams may be gone while xpce still prints, e.g., debug messages from destroying windows. Fall back to C
stderr then.
"""
function pl_Cvprintf(fmt::String, args::Tuple)::Nothing
    s = XPCE_OUTPUT()

    if s !== nothing
        if !isUpdatingConsoleStream(s)  # do not trace the console painting this output; SYNC 11.0.4: d4049f59b
            Svfprintf(s, fmt, SvaArg[va_value(a) for a in args])
        end
        with_LD(Any, PL_release_stream, s)
    else
        Base.invokelatest(print, stderr, cformat(fmt, args))      # a call through C's `FILE *`
    end
    return nothing
end

# PORT: interface.c pl_Cputchar
@pce function pl_Cputchar(c::Int)::Int
    s = XPCE_OUTPUT()

    if s !== nothing
        rc = isUpdatingConsoleStream(s) ? c : Sputcode(c, s) # SYNC 11.0.4: d4049f59b
        with_LD(Any, PL_release_stream, s)
    else
        Base.invokelatest(write, stderr, c % UInt8)
        rc = Int(c % UInt8)
    end

    return rc
end

# PORT: interface.c pl_Cflush
function pl_Cflush()::Nothing
    s = XPCE_OUTPUT()

    if s !== nothing
        Sflush(s)
        with_LD(Any, PL_release_stream, s)
    else
        Base.invokelatest(flush, stderr)
    end
    return nothing
end

# PORT: interface.c pl_Cgetline
@pce function pl_Cgetline(buf::Vector{charA}, size::Int)::Union{Nothing, Vector{charA}}
    s = XPCE_INPUT()

    return s === nothing ? nothing : Sfgets(buf, size, s)
end

# ── host action/query ──────────────────────────────────────────────────────────────────────────────

# PORT: interface.c swi_halt_hook
# DIVERGES: `closure` is the place of the function in `S_pl2xpce.exit_hooks` (C: the function).
"What Prolog calls when it halts: xpce's own exit function."
function swi_halt_hook(rc::Cint, closure::Ptr{Cvoid})::Cint
    f = S_pl2xpce.exit_hooks[Int(UInt(closure))]

    callField(Int, f, Int(rc))
    return 0
end

# PORT: interface.c PrologAction
# DIVERGES: 1. HOST_SIGNAL installs nothing: the signals xpce asks for (ker/debug.jl) are those Julia's runtime handles itself, as in
# itf/stub.jl. The action 6 (h/interface.jl:95) is written by its number, as there. PL_ACTION_HALT gets the status 0, which is what C's
# NULL is when it is read as an `int`.
"The host's action function: `args` are the arguments after the action (C: a `va_list`)."
PrologAction(action::Int, @nospecialize(args::Tuple))::Int =
    with_LD(Int, prolog_action, action, args)
function prolog_action(ld::PL_local_data, action::Int, @nospecialize(args::Tuple))::Int
    gd = _query_gd(ld)

    if action == HOST_TRACE
        PL_action(gd, ld, PL_ACTION_TRACE)
        return PCE_SUCCEED
    elseif action == HOST_HALT
        PL_action(gd, ld, PL_ACTION_HALT, 0)
        return PCE_FAIL                         # should not get here
    elseif action == HOST_BREAK
        PL_action(gd, ld, PL_ACTION_BREAK)
        return PCE_SUCCEED
    elseif action == 6
        PL_action(gd, ld, PL_ACTION_ABORT)
        return PCE_SUCCEED
    elseif action == HOST_SIGNAL
        return PCE_SUCCEED
    elseif action == HOST_RECOVER_FROM_FATAL_ERROR
        PL_action(gd, ld, PL_ACTION_ABORT)
        return PCE_FAIL                         # not possible: failure
    elseif action == HOST_CHECK_INTERRUPT
        PL_handle_signals(ld)
        return PCE_SUCCEED
    elseif action == HOST_BACKTRACE
        PL_action(gd, ld, PL_ACTION_BACKTRACE, args[1]::Int)
        return PCE_SUCCEED
    elseif action == HOST_ATEXIT
        hooks = S_pl2xpce.exit_hooks

        push!(hooks, args[1]::Function)
        PL_on_halt(
            gd,
            @cfunction(swi_halt_hook, Cint, (Cint, Ptr{Cvoid})),
            Ptr{Cvoid}(UInt(length(hooks)))
        )

        return PCE_SUCCEED
    else
        return PCE_FAIL
    end
end

"`PL_query(PL_QUERY_ENCODING)`."
query_encoding(ld::PL_local_data)::Int = PL_query(_query_gd(ld), ld, PL_QUERY_ENCODING)::Int

# PORT: interface.c PrologQuery
# DIVERGES: 1.
"The host's query function; HOST_CONSOLE is for Windows only."
@pce function PrologQuery(what::Int, value::PceCValue)::status
    if what == HOST_ENCODING
        value.integer = with_LD(Int, query_encoding)

        return SUCCEED
    else
        return FAIL
    end
end

# ── resource ───────────────────────────────────────────────────────────────────────────────────────

# PORT: interface.c PrologOpenResource
# DIVERGES: 1; the kernel's function takes the empty string for no class, which it does not read.
PrologOpenResource(
    name::String, rc_class::Union{Nothing, String}, mode::String
)::Union{Nothing, IOSTREAM} =
    with_LD(
        Union{Nothing, IOSTREAM}, open_resource, name, something(rc_class, ""), mode
    )
open_resource(ld::PL_local_data, name::String, rc_class::String, mode::String) =
    PL_open_resource(_query_gd(ld), ld, pceContextModule(ld), name, rc_class, mode)

# ── profiling ──────────────────────────────────────────────────────────────────────────────────────

# PORT: interface.c unify_prof_node
# DIVERGES: 1, 9; `impl` is the address of an object of `S_pl2xpce.prof_objects`.
"""
Unify `t` with the object of a node of the profiler. The profiler calls us from pl-prof.c, outside any XPCE goal, so unlike every other
place that creates a reference we must take the lock here: creating the blob takes a reference on the object.
"""
function unify_prof_node(t::term_t, impl::Ptr{Cvoid})::Bool
    S = S_pl2xpce
    obj = @lock S.lock S.prof_objects[impl]

    pceMTLock()
    rc = with_LD(Bool, unifyObject, t, obj, false)
    pceMTUnlock()

    return rc
end

"The pointer the profiler keeps for the object `obj`: its address, entered in `S_pl2xpce.prof_objects`."
function prof_pointer(obj::PceAny)::Ptr{Cvoid}
    S = S_pl2xpce

    obj === nothing && return C_NULL
    o = obj::instance
    p = Ptr{Cvoid}(o.address)
    @lock S.lock S.prof_objects[p] = o
    return p
end

# PORT: interface.c get_prof_node
# DIVERGES: 1, 9.
"Store the pointer of the object `ref` denotes in `impl`; false if `ref` is no reference."
get_prof_node(ref::term_t, impl::Ptr{Ptr{Cvoid}})::Bool =
    with_LD(Bool, get_prof_node, ref, impl)
function get_prof_node(ld::PL_local_data, ref::term_t, impl::Ptr{Ptr{Cvoid}})::Bool
    obj = Ref{PceAny}(nothing)

    if is_pce_blob(ld, ref, obj)
        unsafe_store!(impl, prof_pointer(obj[]))
        return true
    end

    na = PL_get_name_arity(ld, ref)
    if na !== nothing && na[1] == statics(ld).ATOM_ref && na[2] == 1
        pceMTLock()
        o = termToObject(ld, ref, nothing, nothing, false)
        unsafe_store!(impl, prof_pointer(o))
        pceMTUnlock()

        return true
    end

    return false
end

"`PL_prof_call` as xpce's `hooks.call`: the node, or `nothing` for NULL."
function prof_call_hook(implementation::PceAny, handle::hostHandle)::Union{Nothing, Int}
    node = with_LD(Int, prof_call, implementation)
    return node == 0 ? nothing : node
end
"`PL_prof_exit` as xpce's `hooks.exit`."
prof_exit_hook(node::Int)::Nothing = with_LD(Nothing, PL_prof_exit, node)

# PORT: interface.c prof_activate
# DIVERGES: `hooks.handle` stays NULL: `prof_call` reads the type itself.
"Called when the profiler starts and stops: xpce reports its goals only while it runs."
function prof_activate(active::Bool)::Cvoid
    hooks = pce_profile_hooks()

    if active
        hooks.call = prof_call_hook
        hooks.exit = prof_exit_hook
    end

    pceSetProfileHooks(hooks)
    S_pl2xpce.prof_active = active
    return nothing
end

# PORT: interface.c registerProfiler
# DIVERGES: 1, 5.
function registerProfiler(ld::PL_local_data)::Nothing
    type = PL_prof_type_t(
        @cfunction(unify_prof_node, Bool, (term_t, Ptr{Cvoid})),
        @cfunction(get_prof_node, Bool, (term_t, Ptr{Ptr{Cvoid}})),
        @cfunction(prof_activate, Cvoid, (Bool,)),
        C_NULL
    )

    S_pl2xpce.pceProfType = type
    PL_register_profile_type(ld, type)
    return nothing
end

# ── translate ──────────────────────────────────────────────────────────────────────────────────────

# PORT: interface.c PrologTranslate
# DIVERGES: 1.
"""
Translate a Prolog term. This can be any term that is not handled by `get_object_arg`: a compound, string or variable. If it is a compound,
it may be new(class) or new(Ref, Class), as well as a list.
"""
@pce function PrologTranslate(hd::PceAny, type::PceAny)::PceAny
    # e.g. host method handles: no translation
    pceInstanceOf(hd, S_pl2xpce.ClassProlog) || return hd

    return with_LD(PceAny, translate_handle, hd, type)
end
function translate_handle(ld::PL_local_data, hd::PceAny, type::PceAny)::PceAny
    t = getTermHandle(ld, hd)
    t != 0 && return termToObject(ld, t, type, nothing, false)

    @assert false
    return nothing
end

# PORT: interface.c PrologWriteGoalArgs
# DIVERGES: 1, 6, 7.
"""
Called by writeGoal() to print the arguments of the goal handled by the host-language. The non-vararg arguments are in `g.argv`,
represented as Prolog terms.
"""
function PrologWriteGoalArgs(g::PceGoal)::Bool
    s = XPCE_OUTPUT()                           # where Cprintf() writes the rest

    return s === nothing ? false : with_LD(Bool, write_goal_args, s, g)
end
function write_goal_args(ld::PL_local_data, s::IOSTREAM, g::PceGoal)::Bool
    gd = _query_gd(ld)
    argn = 0

    for i in 1:g.argc
        argn != 0 && Sfprintf(s, ", ")
        argn += 1
        if g.argv[i] !== nothing
            PL_write_term(gd, ld, s, termarg(g.argv[i]), 999, PL_WRT_PORTRAY)
        else
            Sfprintf(s, "(nil)")
        end
    end

    l = g.host_closure
    if g.va_type !== nothing && l isa TermHandle
        tail = PL_copy_term_ref(ld, l.t)
        head = PL_new_term_ref(ld)

        while PL_get_list(ld, tail, head, tail)
            argn != 0 && Sfprintf(s, ", ")
            argn += 1
            PL_write_term(gd, ld, s, head, 999, PL_WRT_PORTRAY)
        end
    end

    return PL_release_stream(ld, s)
end

# PORT: interface.c pl_wcwidth
pl_wcwidth(chr::Int)::Int = PL_wcwidth(chr)

# Map xpce's syntax-table categories to one or more PL_is_* shims. The xpce side speaks its own vocabulary (letter, word_char, layout, digit,
# endsline); the mapping decisions live here so xpce stays portable to non-Prolog hosts and the C call sites don't need to know about U_*
# flags. is_endsline is hard-coded: small, stable set, no Prolog consumer beyond xpce, so no need for a PL_* shim.

# PORT: interface.c pl_is_letter
pl_is_letter(chr::Int)::Bool = PL_is_id_start(chr) || PL_is_uppercase(chr)

# PORT: interface.c pl_is_word_char
pl_is_word_char(chr::Int)::Bool = PL_is_id_continue(chr)

# PORT: interface.c pl_is_layout
pl_is_layout(chr::Int)::Bool = PL_is_layout(chr)

# PORT: interface.c pl_is_digit
pl_is_digit(chr::Int)::Bool = PL_is_decimal(chr)

# PORT: interface.c pl_is_endsline
# (LF, VT, FF, CR, NEL, LINE SEPARATOR, PARAGRAPH SEPARATOR)
pl_is_endsline(chr::Int)::Bool =
    chr in (0x000A, 0x000B, 0x000C, 0x000D, 0x0085, 0x2028, 0x2029)

# ── setup callback ─────────────────────────────────────────────────────────────────────────────────

# PORT: interface.c callbackfunction
const callbackfunction = pce_callback_functions(;
    hostSend=PrologSend,
    hostGet=PrologGet,
    hostCall=PrologCall,
    hostQuery=PrologQuery,
    hostActionv=PrologAction,
    vCprintf=pl_Cvprintf,                       # Console output
    Cputchar=pl_Cputchar,
    Cflush=pl_Cflush,
    Cgetline=pl_Cgetline,
    rc_open=PrologOpenResource,                 # resource handling
    getHostContext=getPrologContext,            # (Module) context
    setHostContext=setPrologContext,
    translate=PrologTranslate,
    writeGoalArgs=PrologWriteGoalArgs,
    wcwidth=pl_wcwidth,
    is_letter=pl_is_letter,
    is_word_char=pl_is_word_char,
    is_layout=pl_is_layout,
    is_digit=pl_is_digit,
    is_endsline=pl_is_endsline
)

# PORT: interface.c do_reset
# DIVERGES: 1.
"What Prolog calls when it returns to its toplevel by an exception."
function do_reset()::Nothing
    pceReset()                                  # reset XPCE itself
    with_LD(Any, rewindHostHandles, nothing)    # invalidate them all
    return nothing
end

# PORT: interface.c hasThreadsProlog
# DIVERGES: 1.
"Is this Prolog one with threads?"
function hasThreadsProlog(ld::PL_local_data)::Bool
    pred = PL_predicate(ld, "current_prolog_flag", 2, "user")
    av = PL_new_term_refs(ld, 2)

    PL_put_atom_chars(ld, av + 0, codeunits("threads"))
    PL_put_atom_chars(ld, av + 1, codeunits("true"))
    return PL_call_predicate(_query_gd(ld), ld, nothing, PL_Q_NORMAL, pred, av)
end

# PORT: interface.c detach_thread
# DIVERGES: the arguments are those `PL_thread_at_exit` calls a function with.
"Call this function as Prolog is about to detach this thread, so XPCE can delete all windows operating in this thread."
detach_thread(gd::PL_global_data, ld::PL_local_data, closure)::Nothing = pceMTdetach()

"The text of the atom `t` holds, `nothing` (C: NULL) if it holds none."
function atom_text(ld::PL_local_data, t::term_t)::Union{Nothing, String}
    a = PL_get_atom(ld, t)
    return a === nothing ? nothing : String(copy(PL_atom_chars(ld, a)))
end

# PORT: interface.c pl_pce_init
# DIVERGES: 1, 5. PROLOG_ARGC() is 0 and PROLOG_ARGV() NULL, as in C.
"pce_init(+Home, +AppDir, +UserDefaults): start xpce; done once."
function pl_pce_init(
    ld::PL_local_data{T}, Home::term_t, AppDir::term_t, UserDefaults::term_t
)::Bool where {T}
    S = S_pl2xpce
    gd = _query_gd(ld)

    home = atom_text(ld, Home)
    appdata = atom_text(ld, AppDir)
    # The file of defaults belonging to whoever is running us, or the empty atom to read none. See the `xpce_defaults' flag.
    userdefaults = atom_text(ld, UserDefaults)

    if !S.initialised
        S.initialised = true

        if hasThreadsProlog(ld)
            if pceMTinit()
                PL_thread_at_exit(gd, ld, detach_thread, nothing, true)
            else
                Sdprintf(
                    Suser_error(ld)::IOSTREAM,
                    "Warning: this version of XPCE is not compiled to support\nWarning: multiple threads.\n"
                )
            end
        end

        pceRegisterCallbacks(callbackfunction)
        initNameAtomTable()
        pceInitialise(0, home, appdata, 0, String[]) || return false

        initPceConstants()                      # get code used PCE constants
        K = prolog_constants{T}()
        S.constants = K
        initPrologConstants(ld, K)              # Public prolog constants
        initHostConstants(ld, K)                # Host-specific Prolog constants
        registerProfiler(ld)                    # hook the profilers

        if userdefaults !== nothing
            ud = if isempty(userdefaults)
                NIL
            else
                cToPceStringA(NIL, userdefaults, sizeof(userdefaults), false)
            end

            pceSend(cToPceAssoc("pce"), nothing, cToPceName("user_defaults"), 1, PceAny[ud])
        end

        plname = cToPceName("prolog")
        pceSend(S.PROLOG, nothing, cToPceName("name_reference"), 1, PceAny[plname])
        S.old_dispatch_hook = PL_dispatch_hook(
            gd, @cfunction(pce_dispatch, Cint, (Ref{IOSTREAM},))
        )
        PL_abort_hook(ld, do_reset)
    end

    return true
end

# ── install ────────────────────────────────────────────────────────────────────────────────────────

"The predicate `f` as the kernel calls it: its `N` arguments are the term references from `t0` on (4)."
struct va_det{F, N} <: Function
    f::F
end
va_det(f::F, N::Int) where {F} = va_det{F, N}(f)
(p::va_det{F, N})(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
) where {F, N, T} =
    foreign_bool(p.f(ld, ntuple(i -> t0 + i - 1, Val(N))...))
"`'\$member_chain'/2` as the kernel calls it."
member_chain_2_va(ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}) where {T} =
    pl_member_chain(ld, t0, t0 + 1, ctx)

# ORIGINAL: the rows of `install_pl2xpce`'s `PL_register_foreign` calls, for the kernel's table of foreign functions (4).
const pl2xpce_extension = (
    PL_extension("pce_init", 3, va_det(pl_pce_init, 3), PL_FA_TRANSPARENT | PL_FA_VARARGS),
    PL_extension("send", 2, va_det(pl_send, 2), PL_FA_TRANSPARENT | PL_FA_VARARGS),
    PL_extension("get", 3, va_det(pl_get, 3), PL_FA_TRANSPARENT | PL_FA_VARARGS),
    PL_extension(
        "send_class", 3, va_det(pl_send_class, 3), PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(
        "get_class", 4, va_det(pl_get_class, 4), PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension("object", 1, va_det(pl_object1, 1), PL_FA_VARARGS),
    PL_extension("object", 2, va_det(pl_object2, 2), PL_FA_VARARGS),
    PL_extension("\$pce_object_blob", 2, va_det(pl_pce_object_blob, 2), PL_FA_VARARGS),
    PL_extension("\$pce_free", 1, va_det(pl_pce_free, 1), PL_FA_VARARGS),
    PL_extension("\$chain_list", 2, va_det(pl_chain_list, 2), PL_FA_VARARGS),
    PL_extension(
        "\$member_chain", 2, member_chain_2_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("new", 2, va_det(pl_new, 2), PL_FA_TRANSPARENT | PL_FA_VARARGS),
    PL_extension(
        "pce_method_implementation",
        2,
        va_det(pl_pce_method_implementation, 2),
        PL_FA_VARARGS
    ),
    PL_extension("pce_open", 3, va_det(pl_pce_open, 3), PL_FA_VARARGS),
    PL_extension("pce_dispatch", 2, va_det(pl_pce_dispatch_event, 2), PL_FA_VARARGS),
    PL_extension(
        "pce_open_terminal_image", 4, va_det(pl_pce_open_terminal_image, 4), PL_FA_VARARGS
    ),
    PL_extension("pce_sdl_mesh_set", 3, va_det(pl_pce_sdl_mesh_set, 3), PL_FA_VARARGS)
)

# ORIGINAL: the look for the libraries upstream's shared object `pl2xpce` is linked with (CMakeLists.txt: SDL3, SDL3_image, cairo and pango are
# required), without which it cannot be opened. Here the module is part of the kernel, so they are looked for when it is installed.
"Whether the libraries xpce needs load; if not, raise `error(shared_object(open, Msg), _)`, `Msg` naming the first that does not."
function pl2xpce_libraries(ld::PL_local_data)::Bool
    for name in (libSDL3, libSDL3_image, libcairo, libpango, libpangocairo)
        LogicKernel.PL_dlopen(name, LogicKernel.RTLD_NOW) == C_NULL || continue
        LogicKernel.PL_shared_object_op_error(
            ld, :open,
            "library(pce) needs the system library $name: $(LogicKernel.PL_dlerror())"
        )
        return false
    end
    return true
end

# PORT: interface.c install_pl2xpce
# DIVERGES: 1, 4. The kernel calls it as every install function, with the context module `m`, which PL_register_foreign() finds itself.
# Nothing is registered when a system library is missing (`pl2xpce_libraries`).
"Register the predicates of xpce in the context module; done once."
function install_pl2xpce(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    S = S_pl2xpce

    S.pce_initialised && return nothing
    pl2xpce_libraries(ld) || return nothing
    S.pce_initialised = true

    PL_register_blob_type(ld.atoms, pce_blob)   # so that the type exists as soon as the library is loaded
    for (k, e) in enumerate(pl2xpce_extension)
        PL_register_foreign(
            gd, ld, e.predicate_name, e.arity, LogicKernel._EXT_PL2XPCE_FIRST + k, e.flags
        )
    end

    PL_license(gd, ld, "lgplv2+", "xpce (pango library)")

    install_pcecall(gd, ld)
    return nothing
end

# PORT: interface.c uninstall_pl2xpce
# DIVERGES: 1.
function uninstall_pl2xpce(gd::PL_global_data)::Nothing
    S = S_pl2xpce

    S.pce_initialised || return nothing
    S.pce_initialised = false

    PL_dispatch_hook(gd, S.old_dispatch_hook)
    f = S.exitpce_hook
    f === nothing || callField(Int, f, 0)
    return nothing
end
