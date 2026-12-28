# UPSTREAM: swipl-devel packages/cpp/SWI-cpp2.h @ 264f8d3b74d5
# UPSTREAM: swipl-devel packages/cpp/SWI-cpp2.cpp @ 264f8d3b74d5
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# The C++ interface to the foreign language interface, as far as its logic is more than a call of the `PL_*` function
# of the same name: return codes turned into exceptions, the scoped frames, queries and streams, terms and lists built
# from C++ values, blobs. packages/cpp/test_cpp.jl and likes.jl are written against it, as test_cpp.cpp and likes.cpp are.
#
# DIVERGES (naming and values, once for the file):
#   (1) A member function `C::m` is the function `C_m`, with the local data and the object first.
#   (2) A class that wraps one C handle (`WrappedC`: `PlTerm`, `PlAtom`, `PlFunctor`, `PlModule`, `PlPredicate`,
#       `PlRecord`) is the handle itself: a `term_t` (0 = null), a symbol of `T` (`nothing` = null), a `word`, ...
#   (3) `std::string` is a `Vector{UInt8}` (any byte vector as an argument), `std::wstring` a `Vector{UInt32}`.
#   (4) A destructor (`~PlFrame`, `~PlQuery`, `~PlStream`) is the `finally` of the `C_scope` function; that of a blob's
#       class is `PlBlob_destructor`.
#   (5) `Plx_f(...)`, "call `PL_f` and check its return code", is `PlWrap(ld, PL_f(...))` for the functions
#       SWI-cpp2-plx.h lists under `PLX_WRAP` and `PlEx(ld, PL_f(...))` for those under `PLX_EXCE`; the ones under
#       `PLX_ASIS` and `PLX_VOID` are called directly. `PlStringBuffers` has no counterpart: a text is a vector.

# Not here: `PlWrapDebug` (`#ifdef O_DEBUG`; its body is two comments); SWI-cpp.h (its functions outside a class: `PlCall`, `PlPutTerm`),
# version 1 of this interface, obsolete by its own `#warning`, which no file of the packages includes.
# Not ported: `PlEngine` and its two exceptions (an embedding program calls `PL_initialise!` and `PL_cleanup`,
# src/pl-init.jl), `PlRegister` (each plugin has a table; `PL_register_foreign_in_module` is in src/pl-fli.jl),
# `PlException::string_term`, and the members marked deprecated that no plugin here uses.

# ── values ────────────────────────────────────────

# ORIGINAL (S13CPPX2): `std::string` or a `const char *` literal, `(3)` above.
"A text argument of the interface: bytes, or a Julia string for its UTF-8 bytes."
const Cpp_text = Union{String, AbstractVector{UInt8}}
_cpp_bytes(s::String) = codeunits(s)
_cpp_bytes(s::AbstractVector{UInt8}) = s

# PORT: SWI-cpp2.h ENC_INPUT
"The encoding of a text argument without one, ISO Latin-1 (SWI-cpp2.h)."
const ENC_INPUT = REP_ISO_LATIN_1

# PORT: SWI-cpp2.h ENC_OUTPUT
"The encoding of a text result without one, the locale's (SWI-cpp2.h)."
const ENC_OUTPUT = REP_MB

# PORT: SWI-cpp2.h PlTermv
"A vector of `size_` consecutive term references, the first `a0_` (SWI-cpp2.h)."
struct PlTermv
    size_::Int
    a0_::term_t
end

# PORT: SWI-cpp2.h PlQuery
"An open query, `qid` 0 once it is closed, and its flags (SWI-cpp2.h)."
mutable struct PlQuery
    qid::Int
    const flags_::UInt32
end

# PORT: SWI-cpp2.h PlFrame
"An open foreign frame, 0 once it is closed (SWI-cpp2.h)."
mutable struct PlFrame
    fid::Int
end

# PORT: SWI-cpp2.h PlStream
"An acquired stream, `nothing` once it is released (SWI-cpp2.h)."
mutable struct PlStream
    s_::Union{Nothing, IOSTREAM}
end

# ── exceptions ────────────────────────────────────────

# SWI-cpp2.h `PlExceptionBase`
"The exceptions of the C++ interface, without the language's own (SWI-cpp2.h)."
abstract type PlExceptionBase <: Exception end

# SWI-cpp2.h `PlExceptionFailBase`
"The control-flow exceptions `PlFail` and `PlExceptionFail` (SWI-cpp2.h)."
abstract type PlExceptionFailBase <: PlExceptionBase end

# PORT: SWI-cpp2.h PlFail
"The predicate fails: a quick exit, no Prolog exception (SWI-cpp2.h)."
struct PlFail <: PlExceptionFailBase end

# PORT: SWI-cpp2.h PlExceptionFail
"A resource error is pending in Prolog and no term may be made for it (SWI-cpp2.h)."
struct PlExceptionFail <: PlExceptionFailBase end

# PORT: SWI-cpp2.h PlOpenForeignFrameFailed
"No foreign frame could be opened (SWI-cpp2.h)."
struct PlOpenForeignFrameFailed <: PlExceptionBase end

# PORT: SWI-cpp2.h PlException
"A Prolog exception on its way through foreign code: the recorded term and the text made of it (SWI-cpp2.h)."
mutable struct PlException{T} <: PlExceptionBase
    term_rec_::Union{Nothing, record{T}}
    const what_str_::Vector{UInt8}          # keeps what `as_string` made
end

# PORT: SWI-cpp2.h PlExceptionFromTerm
"The exception of the term `t` (SWI-cpp2.h)."
PlExceptionFromTerm(ld::PL_local_data{T}, t::term_t) where {T} =
    PlException{T}(PlTerm_record(ld, t), UInt8[])

# PORT: SWI-cpp2.h PlExceptionFromQid
# DIVERGES: without a pending exception the record is null, where upstream records the term reference 0.
"The exception of the query `qid`, or the pending one (SWI-cpp2.h)."
function PlExceptionFromQid(ld::PL_local_data{T}, qid::Int=0)::PlException{T} where {T}
    ex = PL_exception(ld, qid)
    ex == 0 && return PlException{T}(nothing, UInt8[])
    return PlExceptionFromTerm(ld, ex)
end

# PORT: SWI-cpp2.h is_null as PlException_is_null
"Whether `ex` holds no term (SWI-cpp2.h)."
PlException_is_null(ex::PlException)::Bool = ex.term_rec_ === nothing

# PORT: SWI-cpp2.h term as PlException_term
"The term of the exception, in a new reference (SWI-cpp2.h)."
PlException_term(ld::PL_local_data{T}, ex::PlException{T}) where {T} =
    PlRecord_term(ld, ex.term_rec_)

# PORT: SWI-cpp2.h plThrow as PlException_plThrow
"Raise the exception in Prolog (SWI-cpp2.h)."
PlException_plThrow(ld::PL_local_data{T}, ex::PlException{T}) where {T} =
    PL_raise_exception(ld, PlException_term(ld, ex))

# PORT: SWI-cpp2.cpp PlException::as_string as PlException_as_string
# (also `PlException::set_what_str`, SWI-cpp2.cpp)
"The text of the exception's term, made once (SWI-cpp2.cpp)."
function PlException_as_string(
    ld::PL_local_data{T}, ex::PlException{T}, enc::UInt32=ENC_OUTPUT
)::Vector{UInt8} where {T}
    isempty(ex.what_str_) &&
        append!(ex.what_str_, PlTerm_as_string(ld, PlException_term(ld, ex), enc))
    return ex.what_str_
end

# PORT: SWI-cpp2.cpp PlException::erase as PlException_erase
"Free the recorded term (SWI-cpp2.cpp; `~PlException`)."
function PlException_erase(ld::PL_local_data{T}, ex::PlException{T})::Nothing where {T}
    r = ex.term_rec_
    r === nothing || PL_erase(ld, r)
    ex.term_rec_ = nothing
    return nothing
end

# PORT: SWI-cpp2.cpp ex_is_resource_error
"Whether the term `ex` is `error(resource_error(_), _)` (SWI-cpp2.cpp)."
function ex_is_resource_error(ld::PL_local_data{T}, ex::term_t)::Bool where {T}
    PL_is_functor(ld, ex, mk_sym(T, :error), 2) || return false
    a = PL_new_term_ref(ld)
    return PL_get_arg(ld, 1, ex, a) && PL_is_functor(ld, a, mk_sym(T, :resource_error), 1)
end

# PORT: SWI-cpp2.cpp PlWrap_fail
"Throw the exception that is pending for `qid`, if there is one (SWI-cpp2.cpp)."
function PlWrap_fail(ld::PL_local_data{T}, qid::Int=0)::Nothing where {T}
    ex = PL_exception(ld, qid)
    if ex != 0
        ex_is_resource_error(ld, ex) && throw(PlExceptionFail())
        ex2 = PlExceptionFromTerm(ld, ex)                   # PL_clear_exception() clears ex
        PL_clear_exception(ld)
        throw(ex2)
    end
    return nothing
end

# PORT: SWI-cpp2.cpp PlEx_fail
"Throw the exception that is pending for `qid`, or an `unknown_error` (SWI-cpp2.cpp)."
function PlEx_fail(ld::PL_local_data{T}, qid::Int=0)::Union{} where {T}
    PlWrap_fail(ld, qid)
    throw(PlUnknownError(ld, "False return code without exception"))
end

# PORT: SWI-cpp2.h PlWrap
"The return code `rc`; a false one with a pending exception throws it (SWI-cpp2.h)."
function PlWrap(ld::PL_local_data{T}, rc::C, qid::Int=0)::C where {T, C <: Union{Bool, Int}}
    rc == false && PlWrap_fail(ld, qid)
    return rc
end

# PORT: SWI-cpp2.h PlEx
"Throw for the false return code `rc` (SWI-cpp2.h)."
function PlEx(ld::PL_local_data{T}, rc::Union{Bool, Int}, qid::Int=0)::Nothing where {T}
    rc == false && PlEx_fail(ld, qid)
    return nothing
end

# PORT: SWI-cpp2.h PlEx as PlEx_value
"The value of a `PL_get_*_ex` call, whose `nothing` is C's false (SWI-cpp2.h)."
PlEx_value(ld::PL_local_data{T}, v) where {T} = v === nothing ? PlEx_fail(ld) : v

# PORT: SWI-cpp2.h PlCheckFail
"Throw `PlFail` for a false `rc` (SWI-cpp2.h)."
PlCheckFail(rc::Bool)::Nothing = rc ? nothing : throw(PlFail())
PlCheckFail(rc::Int)::Nothing = PlCheckFail(rc != 0)

# ── errors ────────────────────────────────────────

# PORT: SWI-cpp2.cpp PlGeneralError
"The exception `error(Inside, _)` (SWI-cpp2.cpp)."
PlGeneralError(ld::PL_local_data{T}, inside::term_t) where {T} = PlExceptionFromTerm(
    ld, PlCompound(ld, "error", PlTermv(ld, (inside, PlTerm_var(ld))))
)

# PORT: SWI-cpp2.cpp PlTypeError
"The exception `error(type_error(Expected, Actual), _)` (SWI-cpp2.cpp)."
PlTypeError(ld::PL_local_data{T}, expected::Cpp_text, actual::term_t) where {T} =
    PlGeneralError(
        ld, PlCompound(ld, "type_error", PlTermv(ld, (PlTerm_atom(ld, expected), actual)))
    )

# PORT: SWI-cpp2.cpp PlDomainError
"The exception `error(domain_error(Expected, Actual), _)` (SWI-cpp2.cpp)."
PlDomainError(ld::PL_local_data{T}, expected::term_t, actual::term_t) where {T} =
    PlGeneralError(ld, PlCompound(ld, "domain_error", PlTermv(ld, (expected, actual))))
PlDomainError(ld::PL_local_data{T}, expected::Cpp_text, actual::term_t) where {T} =
    PlDomainError(ld, PlTerm_atom(ld, expected), actual)

# PORT: SWI-cpp2.cpp PlInstantiationError
"The exception `error(instantiation_error(T), _)` (SWI-cpp2.cpp)."
PlInstantiationError(ld::PL_local_data{T}, t::term_t) where {T} =
    PlGeneralError(ld, PlCompound(ld, "instantiation_error", PlTermv(ld, (t,))))

# PORT: SWI-cpp2.cpp PlUninstantiationError
"The exception `error(uninstantiation_error(T), _)` (SWI-cpp2.cpp)."
PlUninstantiationError(ld::PL_local_data{T}, t::term_t) where {T} =
    PlGeneralError(ld, PlCompound(ld, "uninstantiation_error", PlTermv(ld, (t,))))

# PORT: SWI-cpp2.cpp PlRepresentationError
"The exception `error(representation_error(Resource), _)` (SWI-cpp2.cpp)."
PlRepresentationError(ld::PL_local_data{T}, resource::Cpp_text) where {T} = PlGeneralError(
    ld,
    PlCompound(ld, "representation_error", PlTermv(ld, (PlTerm_atom(ld, resource),)))
)
# SYNC: 10.1.21 (packages-cpp 264f8d3): the overload with a culprit, as pl-error.c PL_representation_error_culprit
"The exception `error(representation_error(Resource(Culprit)), _)` (SWI-cpp2.cpp)."
PlRepresentationError(ld::PL_local_data{T}, resource::Cpp_text, culprit::term_t) where {T} =
    PlGeneralError(
        ld,
        PlCompound(
            ld, "representation_error",
            PlTermv(ld, (PlCompound(ld, resource, PlTermv(ld, (culprit,))),))
        )
    )

# PORT: SWI-cpp2.cpp PlExistenceError
"The exception `error(existence_error(Type, Actual), _)` (SWI-cpp2.cpp)."
PlExistenceError(ld::PL_local_data{T}, type::Cpp_text, actual::term_t) where {T} =
    PlGeneralError(
        ld, PlCompound(ld, "existence_error", PlTermv(ld, (PlTerm_atom(ld, type), actual)))
    )

# PORT: SWI-cpp2.cpp PlPermissionError
"The exception `error(permission_error(Op, Type, Obj), _)` (SWI-cpp2.cpp)."
PlPermissionError(
    ld::PL_local_data{T}, op::Cpp_text, type::Cpp_text, obj::term_t
) where {T} =
    PlGeneralError(
        ld,
        PlCompound(
            ld, "permission_error",
            PlTermv(ld, (PlTerm_atom(ld, op), PlTerm_atom(ld, type), obj))
        )
    )

# PORT: SWI-cpp2.cpp PlResourceError
"The exception `error(resource_error(Resource), _)` (SWI-cpp2.cpp)."
PlResourceError(ld::PL_local_data{T}, resource::Cpp_text) where {T} = PlGeneralError(
    ld, PlCompound(ld, "resource_error", PlTermv(ld, (PlTerm_atom(ld, resource),)))
)

# PORT: SWI-cpp2.cpp PlUnknownError
"The exception `error(unknown_error(Description), _)` (SWI-cpp2.cpp)."
PlUnknownError(ld::PL_local_data{T}, description::term_t) where {T} =
    PlGeneralError(ld, PlCompound(ld, "unknown_error", PlTermv(ld, (description,))))
PlUnknownError(ld::PL_local_data{T}, description::Cpp_text) where {T} =
    PlUnknownError(ld, PlTerm_atom(ld, description))

# ── terms from values ────────────────────────────────────────

# PORT: SWI-cpp2.h PlTerm_var
"A new term reference, unbound (SWI-cpp2.h)."
PlTerm_var(ld::PL_local_data{T}) where {T} = PL_new_term_ref(ld)

# PORT: SWI-cpp2.h PlTerm_atom
"A new term reference with the atom of the text `text` in `rep`, or of wide characters (SWI-cpp2.h)."
function PlTerm_atom(
    ld::PL_local_data{T}, text::Cpp_text, rep::UInt32=ENC_INPUT
)::term_t where {T}
    t = PL_new_term_ref(ld)
    b = _cpp_bytes(text)
    PlEx(ld, PL_put_chars(ld, t, PL_ATOM | Int(rep), length(b), b))
    return t
end
function PlTerm_atom(ld::PL_local_data{T}, text::AbstractVector{UInt32})::term_t where {T}
    t = PL_new_term_ref(ld)
    PlEx(ld, PL_unify_wchars(ld, t, PL_ATOM, length(text), text))
    return t
end

# PORT: SWI-cpp2.h PlTerm_atom as PlTerm_atom_t
"A new term reference with the atom `a` (SWI-cpp2.h)."
function PlTerm_atom_t(ld::PL_local_data{T}, a::T)::term_t where {T}
    t = PL_new_term_ref(ld)
    PL_put_atom(ld, t, a)
    return t
end

# PORT: SWI-cpp2.h PlTerm_string
"A new term reference with the string `text` in `rep`, or of wide characters (SWI-cpp2.h)."
function PlTerm_string(
    ld::PL_local_data{T}, text::Cpp_text, rep::UInt32=ENC_INPUT
)::term_t where {T}
    t = PL_new_term_ref(ld)
    b = _cpp_bytes(text)
    PlEx(ld, PL_put_chars(ld, t, PL_STRING | Int(rep), length(b), b))
    return t
end
function PlTerm_string(ld::PL_local_data{T}, text::AbstractVector{UInt32})::term_t where {T}
    t = PL_new_term_ref(ld)
    PlEx(ld, PL_unify_wchars(ld, t, PL_STRING, length(text), text))
    return t
end

# PORT: SWI-cpp2.h PlTerm_list_codes
"A new term reference with the code list of `text` (SWI-cpp2.h)."
function PlTerm_list_codes(ld::PL_local_data{T}, text::Cpp_text)::term_t where {T}
    t = PL_new_term_ref(ld)
    PL_put_list_codes(ld, t, _cpp_bytes(text))
    return t
end

# PORT: SWI-cpp2.h PlTerm_list_chars
"A new term reference with the character list of `text` (SWI-cpp2.h)."
function PlTerm_list_chars(ld::PL_local_data{T}, text::Cpp_text)::term_t where {T}
    t = PL_new_term_ref(ld)
    PL_put_list_chars(ld, t, _cpp_bytes(text))
    return t
end

# PORT: SWI-cpp2.h PlTerm_integer
"A new term reference with the integer `v`: signed types by `PL_put_int64`, unsigned ones by `PL_put_uint64` (SWI-cpp2.h)."
function PlTerm_integer(ld::PL_local_data{T}, v::Signed)::term_t where {T}
    t = PL_new_term_ref(ld)
    PL_put_int64(ld, t, Int(v))
    return t
end
function PlTerm_integer(ld::PL_local_data{T}, v::Unsigned)::term_t where {T}
    t = PL_new_term_ref(ld)
    PL_put_uint64(ld, t, UInt64(v))
    return t
end

# PORT: SWI-cpp2.h PlTerm_float
"A new term reference with the float `v` (SWI-cpp2.h)."
function PlTerm_float(ld::PL_local_data{T}, v::Float64)::term_t where {T}
    t = PL_new_term_ref(ld)
    PL_put_float(ld, t, v)
    return t
end

# PORT: SWI-cpp2.h PlTerm_pointer
"A new term reference with the address `ptr` (SWI-cpp2.h)."
function PlTerm_pointer(ld::PL_local_data{T}, ptr::Int)::term_t where {T}
    t = PL_new_term_ref(ld)
    PL_put_pointer(ld, t, ptr)
    return t
end

# PORT: SWI-cpp2.h PlAtom
"The atom of `text` in `rep`, or of wide characters, with a reference for the caller (SWI-cpp2.h)."
function PlAtom(ld::PL_local_data{T}, text::Cpp_text, rep::UInt32=ENC_INPUT)::T where {T}
    b = _cpp_bytes(text)
    return PlEx_value(ld, PL_new_atom_mbchars(ld, Int(rep), length(b), b))
end
function PlAtom(ld::PL_local_data{T}, text::AbstractVector{UInt32})::T where {T}
    a = PlEx_value(ld, PL_new_atom_wchars(ld, length(text), text))
    PL_register_atom(ld, a)                                 # PL_new_atom_wchars' reference; PL_new_atom_mbchars leaves its own
    return a
end

# PORT: SWI-cpp2.h PlFunctor
"The functor `name/arity`; the name's bytes are UTF-8 (SWI-cpp2.h)."
function PlFunctor(
    ld::PL_local_data{T}, name::Union{Cpp_text, AbstractVector{UInt32}}, arity::Int
)::word where {T}
    a = name isa Cpp_text ? PlAtom(ld, name, REP_UTF8) : PlAtom(ld, name)
    f = PL_new_functor(ld, a, arity)
    PL_unregister_atom(ld, a)
    return f
end

# PORT: SWI-cpp2.cpp PlTermv::PlTermv as PlTermv
"`n` new term references, or a vector of the given terms: one is used itself, more are copied (SWI-cpp2.cpp)."
PlTermv(ld::PL_local_data{T}, n::Int) where {T} =
    PlTermv(n, n == 0 ? 0 : PL_new_term_refs(ld, n))
function PlTermv(ld::PL_local_data{T}, m::NTuple{N, term_t})::PlTermv where {T, N}
    N == 1 && return PlTermv(1, m[1])
    av = PlTermv(ld, N)
    for i in 1:N
        PlEx(ld, PL_put_term(ld, av.a0_ + i - 1, m[i]))
    end
    return av
end

# PORT: SWI-cpp2.cpp PlTermv::operator as PlTermv_at
"The term `n` (from 0) of `av` (SWI-cpp2.cpp)."
function PlTermv_at(ld::PL_local_data{T}, av::PlTermv, n::Int)::term_t where {T}
    0 <= n < av.size_ && return av.a0_ + n
    size = PlCompound(ld, "argv", PlTermv(ld, (PlTerm_integer(ld, av.size_),)))
    throw(PlDomainError(ld, size, PlTerm_integer(ld, n)))
end

# PORT: SWI-cpp2.cpp PlCompound::PlCompound as PlCompound
"A new term reference with the term the text `text` in `enc` denotes, or with `functor(args...)`, the name in UTF-8 (SWI-cpp2.cpp)."
function PlCompound(
    ld::PL_local_data{T}, text::Cpp_text, enc::UInt32=ENC_INPUT
)::term_t where {T}
    t = PL_new_term_ref(ld)
    b = _cpp_bytes(text)
    PlEx(ld, PL_put_term_from_chars(ld, t, enc | CVT_EXCEPTION, length(b), b))
    return t
end
function PlCompound(
    ld::PL_local_data{T}, functor::Union{Cpp_text, AbstractVector{UInt32}}, args::PlTermv
)::term_t where {T}
    a = functor isa Cpp_text ? PlAtom(ld, functor, REP_UTF8) : PlAtom(ld, functor)
    t = PL_new_term_ref(ld)
    PlEx(ld, PL_cons_functor_v(ld, t, PL_new_functor(ld, a, args.size_), args.a0_))
    return t
end

# ── records ────────────────────────────────────────

# PORT: SWI-cpp2.cpp PlTerm::record as PlTerm_record
"The term `t`, recorded (SWI-cpp2.cpp)."
PlTerm_record(ld::PL_local_data{T}, t::term_t) where {T} =
    PlEx_value(ld, PL_record(ld, t))::record{T}

# PORT: SWI-cpp2.h PlRecord as PlRecord_term
"A new term reference with the recorded term (SWI-cpp2.h `PlRecord::term`)."
function PlRecord_term(ld::PL_local_data{T}, r::Union{Nothing, record{T}})::term_t where {T}
    t = PL_new_term_ref(ld)
    r === nothing && return t
    PlEx(ld, PL_recorded(ld, r, t))
    return t
end

# PORT: SWI-cpp2.h PlRecordExternalCopy
"The term `t` in the external form of a record (SWI-cpp2.h)."
PlRecordExternalCopy(ld::PL_local_data{T}, t::term_t) where {T} =
    PlEx_value(ld, PL_record_external(ld, t))

# PORT: SWI-cpp2.h PlRecordExternalCopy as PlRecordExternalCopy_term
"A new term reference with the term of the external record `data` (SWI-cpp2.h `PlRecordExternalCopy::term`)."
function PlRecordExternalCopy_term(
    ld::PL_local_data{T}, data::Vector{UInt8}
)::term_t where {T}
    t = PL_new_term_ref(ld)
    PlEx(ld, PL_recorded_external(ld, data, t))
    return t
end

# ── terms to values ────────────────────────────────────────

# PORT: SWI-cpp2.cpp PlTerm::get_nchars as PlTerm_get_nchars
"The text of `t` by the `CVT_*`, `REP_*` flags; what is no such text throws (SWI-cpp2.cpp)."
function PlTerm_get_nchars(
    ld::PL_local_data{T}, t::term_t, flags::UInt32
)::Vector{UInt8} where {T}
    len, s = PlEx_value(ld, PL_get_nchars(ld, t, flags | CVT_EXCEPTION))
    return s[1:len]
end

# PORT: SWI-cpp2.cpp PlTerm::get_wchars as PlTerm_get_wchars
"As `PlTerm_get_nchars`, the wide characters (SWI-cpp2.cpp)."
PlTerm_get_wchars(ld::PL_local_data{T}, t::term_t, flags::UInt32) where {T} =
    PlEx_value(ld, PL_get_wchars(ld, t, flags | CVT_EXCEPTION))

# PORT: SWI-cpp2.h as_string as PlTerm_as_string
"The text of `t`, a term that is no text as `writeq/1` writes it, in `enc` (SWI-cpp2.h)."
PlTerm_as_string(ld::PL_local_data{T}, t::term_t, enc::UInt32=ENC_OUTPUT) where {T} =
    PlTerm_get_nchars(ld, t, CVT_ALL | CVT_WRITEQ | enc)

# PORT: SWI-cpp2.h as_wstring as PlTerm_as_wstring
"As `PlTerm_as_string`, the wide characters (SWI-cpp2.h)."
PlTerm_as_wstring(ld::PL_local_data{T}, t::term_t) where {T} =
    PlTerm_get_wchars(ld, t, CVT_ALL | CVT_WRITEQ)

# PORT: SWI-cpp2.cpp PlAtom::mbchars as PlAtom_as_string
# (also SWI-cpp2.h's `as_string`)
"The text of the atom `a` in `enc` (SWI-cpp2.cpp)."
function PlAtom_as_string(
    ld::PL_local_data{T}, a::T, enc::UInt32=ENC_OUTPUT
)::Vector{UInt8} where {T}
    len, s = PlEx_value(ld, PL_atom_mbchars(ld, a, CVT_EXCEPTION | enc))
    return s[1:len]
end

# PORT: SWI-cpp2.cpp PlAtom::wchars as PlAtom_as_wstring
"The wide characters of the atom `a` (SWI-cpp2.cpp)."
function PlAtom_as_wstring(ld::PL_local_data{T}, a::T)::Vector{UInt32} where {T}
    len, s = PlEx_value(ld, PL_atom_wchars(ld, a))
    return s[1:len]
end

# PORT: SWI-cpp2.h integer as PlTerm_integer_as
"The integer of `t` as the C type `C`; no integer, or one out of its range, throws (SWI-cpp2.h `PlTerm::integer`)."
PlTerm_integer_as(ld::PL_local_data{T}, t::term_t, ::Type{Bool}) where {T} =
    PlEx_value(ld, PL_cvt_i_bool(ld, t)) != 0
PlTerm_integer_as(ld::PL_local_data{T}, t::term_t, ::Type{Int8}) where {T} =
    PlEx_value(ld, PL_cvt_i_schar(ld, t))
PlTerm_integer_as(ld::PL_local_data{T}, t::term_t, ::Type{UInt8}) where {T} =
    PlEx_value(ld, PL_cvt_i_uchar(ld, t))
PlTerm_integer_as(ld::PL_local_data{T}, t::term_t, ::Type{Int16}) where {T} =
    PlEx_value(ld, PL_cvt_i_short(ld, t))
PlTerm_integer_as(ld::PL_local_data{T}, t::term_t, ::Type{UInt16}) where {T} =
    PlEx_value(ld, PL_cvt_i_ushort(ld, t))
PlTerm_integer_as(ld::PL_local_data{T}, t::term_t, ::Type{Int32}) where {T} =
    Int32(PlEx_value(ld, PL_cvt_i_int(ld, t)))
PlTerm_integer_as(ld::PL_local_data{T}, t::term_t, ::Type{UInt32}) where {T} =
    UInt32(PlEx_value(ld, PL_cvt_i_uint(ld, t)))
PlTerm_integer_as(ld::PL_local_data{T}, t::term_t, ::Type{Int64}) where {T} =
    PlEx_value(ld, PL_cvt_i_long(ld, t))
PlTerm_integer_as(ld::PL_local_data{T}, t::term_t, ::Type{UInt64}) where {T} =
    PlEx_value(ld, PL_cvt_i_ulong(ld, t))

# PORT: SWI-cpp2.cpp PlTerm::as_float as PlTerm_as_float
"The float of `t` (SWI-cpp2.cpp)."
PlTerm_as_float(ld::PL_local_data{T}, t::term_t) where {T} =
    PlEx_value(ld, PL_get_float_ex(ld, t))

# PORT: SWI-cpp2.cpp PlTerm::as_atom as PlTerm_as_atom
"The atom of `t` (SWI-cpp2.cpp)."
PlTerm_as_atom(ld::PL_local_data{T}, t::term_t) where {T} =
    PlEx_value(ld, PL_get_atom_ex(ld, t))

# PORT: SWI-cpp2.cpp PlTerm::as_pointer as PlTerm_as_pointer
"The address `t` holds (SWI-cpp2.cpp)."
PlTerm_as_pointer(ld::PL_local_data{T}, t::term_t) where {T} =
    PlEx_value(ld, PL_get_pointer_ex(ld, t))

# PORT: SWI-cpp2.h get_int64_ex as PlTerm_get_int64_ex
"The integer of `t`, 64 bits (SWI-cpp2.h)."
PlTerm_get_int64_ex(ld::PL_local_data{T}, t::term_t) where {T} =
    PlEx_value(ld, PL_get_int64_ex(ld, t))

# PORT: SWI-cpp2.cpp PlTerm::operator as PlTerm_eq_int64
"Whether the integer of `t` is `v` (SWI-cpp2.cpp)."
PlTerm_eq_int64(ld::PL_local_data{T}, t::term_t, v::Int64) where {T} =
    PlTerm_get_int64_ex(ld, t) == v

# PORT: SWI-cpp2.cpp PlTerm::operator as PlTerm_lt_int64
"Whether the integer of `t` is less than `v` (SWI-cpp2.cpp)."
PlTerm_lt_int64(ld::PL_local_data{T}, t::term_t, v::Int64) where {T} =
    PlTerm_get_int64_ex(ld, t) < v

# PORT: SWI-cpp2.cpp PlTerm::get_file_name as PlTerm_get_file_name
"The file name `t` stands for by the `PL_FILE_*` flags, or `PlFail` (SWI-cpp2.cpp)."
function PlTerm_get_file_name(
    ld::PL_local_data{T}, t::term_t, flags::Int
)::Vector{UInt8} where {T}
    name = PL_get_file_name(ld, t, flags)
    name === nothing && throw(PlFail())
    return Vector{UInt8}(codeunits(name))
end

# PORT: SWI-cpp2.cpp PlTerm::as_nil as PlTerm_as_nil
"Throw where `t` is not `[]` (SWI-cpp2.cpp)."
PlTerm_as_nil(ld::PL_local_data{T}, t::term_t) where {T} = PlEx(ld, PL_get_nil_ex(ld, t))

# PORT: SWI-cpp2.cpp PlTerm::eq_if_atom as PlTerm_eq_if_atom
"Whether `t` is the atom `a` (SWI-cpp2.cpp)."
function PlTerm_eq_if_atom(ld::PL_local_data{T}, t::term_t, a::T)::Bool where {T}
    b = PL_get_atom(ld, t)
    return b !== nothing && _atom_word!(ld, b) == _atom_word!(ld, a)
end

# PORT: SWI-cpp2.cpp PlTerm::operator as PlTerm_at
"The argument `index` (from 1) of the compound `t` (SWI-cpp2.cpp)."
function PlTerm_at(
    ld::PL_local_data{T}, t::term_t, index::Union{Int, UInt64}
)::term_t where {T}
    a = PL_new_term_ref(ld)
    index <= typemax(Int) && PL_get_arg(ld, Int(index), t, a) && return a
    PL_is_compound(ld, t) || throw(PlTypeError(ld, "compound", t))
    PlEx(ld, PL_put_uint64(ld, a, index % UInt64))
    throw(PlDomainError(ld, index < 1 ? "not_less_than_zero" : "arity", a))
end

# PORT: SWI-cpp2.cpp PlTerm::name_arity as PlTerm_name_arity
"The name and arity of the compound or atom `t`, or `nothing` (SWI-cpp2.cpp)."
PlTerm_name_arity(ld::PL_local_data{T}, t::term_t) where {T} = PL_get_name_arity(ld, t)

# PORT: SWI-cpp2.cpp PlTerm::arity as PlTerm_arity
"The arity of the compound or atom `t` (SWI-cpp2.cpp)."
function PlTerm_arity(ld::PL_local_data{T}, t::term_t)::Int where {T}
    na = PL_get_name_arity(ld, t)
    na === nothing && throw(PlTypeError(ld, "compound", t))
    return na[2]
end

# PORT: SWI-cpp2.cpp PlTerm::name as PlTerm_name
"The name of the compound or atom `t` (SWI-cpp2.cpp)."
function PlTerm_name(ld::PL_local_data{T}, t::term_t)::T where {T}
    na = PL_get_name_arity(ld, t)
    na === nothing && throw(PlTypeError(ld, "compound", t))
    return na[1]
end

# PORT: SWI-cpp2.h is_atom_or_string as PlTerm_is_atom_or_string
"Whether `t` is a text atom or a string (SWI-cpp2.h)."
function PlTerm_is_atom_or_string(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    k = PL_term_type(ld, t)
    return k == PL_ATOM || k == PL_STRING
end

# PORT: SWI-cpp2.cpp _MUST_BE_TYPE as PlTerm_must_be
"Throw a `type_error(type_name, t)` where the test `is_test` fails on `t` (SWI-cpp2.cpp)."
function PlTerm_must_be(
    is_test::F, ld::PL_local_data{T}, t::term_t, type_name::String
)::Nothing where {F <: Function, T}
    is_test(ld, t) || throw(PlTypeError(ld, type_name, t))
    return nothing
end

# PORT: SWI-cpp2.cpp must_be_atomic as PlTerm_must_be_atomic
"Throw where `t` is not atomic (SWI-cpp2.cpp)."
PlTerm_must_be_atomic(ld::PL_local_data{T}, t::term_t) where {T} =
    PlTerm_must_be(PL_is_atomic, ld, t, "atomic")

# PORT: SWI-cpp2.cpp must_be_atom_or_string as PlTerm_must_be_atom_or_string
"Throw where `t` is no text atom and no string (SWI-cpp2.cpp)."
PlTerm_must_be_atom_or_string(ld::PL_local_data{T}, t::term_t) where {T} =
    PlTerm_must_be(PlTerm_is_atom_or_string, ld, t, "atom or string")

# ── unify ────────────────────────────────────────

# PORT: SWI-cpp2.h unify_term as PlTerm_unify_term
"Unify two terms (SWI-cpp2.h)."
PlTerm_unify_term(ld::PL_local_data{T}, t::term_t, t2::term_t) where {T} =
    PlWrap(ld, PL_unify(ld, t, t2))

# PORT: SWI-cpp2.h unify_chars as PlTerm_unify_chars
"Unify `t` with the text `s` as the type and in the encoding `flags` give (SWI-cpp2.h)."
function PlTerm_unify_chars(
    ld::PL_local_data{T}, t::term_t, flags::Int, s::Cpp_text
)::Bool where {T}
    b = _cpp_bytes(s)
    return PlWrap(ld, PL_unify_chars(ld, t, flags, length(b), b))
end

# PORT: SWI-cpp2.h unify_atom as PlTerm_unify_atom
"Unify `t` with the atom of a text (SWI-cpp2.h)."
PlTerm_unify_atom(
    ld::PL_local_data{T}, t::term_t, s::Cpp_text, rep::UInt32=ENC_INPUT
) where {T} =
    PlTerm_unify_chars(ld, t, PL_ATOM | Int(rep), s)
PlTerm_unify_atom(ld::PL_local_data{T}, t::term_t, s::AbstractVector{UInt32}) where {T} =
    PlWrap(ld, PL_unify_wchars(ld, t, PL_ATOM, length(s), s))

# PORT: SWI-cpp2.h unify_atom as PlTerm_unify_atom_t
"Unify `t` with the atom `a` (SWI-cpp2.h)."
PlTerm_unify_atom_t(ld::PL_local_data{T}, t::term_t, a::T) where {T} =
    PlWrap(ld, PL_unify_atom(ld, t, a))

# PORT: SWI-cpp2.h unify_string as PlTerm_unify_string
"Unify `t` with the string `s` in `rep` (SWI-cpp2.h)."
PlTerm_unify_string(
    ld::PL_local_data{T}, t::term_t, s::Cpp_text, rep::UInt32=ENC_INPUT
) where {T} =
    PlTerm_unify_chars(ld, t, PL_STRING | Int(rep), s)

# PORT: SWI-cpp2.h unify_wstring as PlTerm_unify_wstring
"Unify `t` with the string of the wide characters `s` (SWI-cpp2.h)."
PlTerm_unify_wstring(ld::PL_local_data{T}, t::term_t, s::AbstractVector{UInt32}) where {T} =
    PlWrap(ld, PL_unify_wchars(ld, t, PL_STRING, length(s), s))

# PORT: SWI-cpp2.h unify_integer as PlTerm_unify_integer
"Unify `t` with the integer `v`, by the signedness of its type (SWI-cpp2.h)."
PlTerm_unify_integer(ld::PL_local_data{T}, t::term_t, v::Union{Bool, Signed}) where {T} =
    PlWrap(ld, PL_unify_int64(ld, t, Int(v)))
PlTerm_unify_integer(ld::PL_local_data{T}, t::term_t, v::Unsigned) where {T} =
    PlWrap(ld, PL_unify_uint64(ld, t, UInt64(v)))

# PORT: SWI-cpp2.h unify_float as PlTerm_unify_float
"Unify `t` with the float `v` (SWI-cpp2.h)."
PlTerm_unify_float(ld::PL_local_data{T}, t::term_t, v::Float64) where {T} =
    PlWrap(ld, PL_unify_float(ld, t, v))

# PORT: SWI-cpp2.h unify_nil as PlTerm_unify_nil
"Unify `t` with `[]` (SWI-cpp2.h)."
PlTerm_unify_nil(ld::PL_local_data{T}, t::term_t) where {T} =
    PlWrap(ld, PL_unify_nil(ld, t))

# PORT: SWI-cpp2.h unify_pointer as PlTerm_unify_pointer
"Unify `t` with the address `ptr` (SWI-cpp2.h)."
PlTerm_unify_pointer(ld::PL_local_data{T}, t::term_t, ptr::Int) where {T} =
    PlWrap(ld, PL_unify_pointer(ld, t, ptr))

# ── lists ────────────────────────────────────────

# PORT: SWI-cpp2.cpp PlTerm_tail::PlTerm_tail as PlTerm_tail
"A copy of the reference `l`, a list or unbound, to walk or to build the list with (SWI-cpp2.cpp)."
function PlTerm_tail(ld::PL_local_data{T}, l::term_t)::term_t where {T}
    PL_is_variable(ld, l) || PL_is_list(ld, l) || throw(PlTypeError(ld, "list", l))
    return PL_copy_term_ref(ld, l)
end

# PORT: SWI-cpp2.cpp PlTerm_tail::append as PlTerm_tail_append
"Unify the list `tail` with `[e|Tail]` and go on with its tail (SWI-cpp2.cpp)."
function PlTerm_tail_append(ld::PL_local_data{T}, tail::term_t, e::term_t)::Bool where {T}
    tmp = PL_new_term_ref(ld)
    if PlWrap(ld, PL_unify_list(ld, tail, tmp, tail)) && PlTerm_unify_term(ld, tmp, e)
        PL_reset_term_refs(ld, tmp)
        return true
    end
    return false
end

# PORT: SWI-cpp2.cpp PlTerm_tail::next as PlTerm_tail_next
"Put the next element of the list `tail` in `t`; false at its end (SWI-cpp2.cpp)."
function PlTerm_tail_next(ld::PL_local_data{T}, tail::term_t, t::term_t)::Bool where {T}
    PL_get_list(ld, tail, t, tail) && return true
    PL_get_nil(ld, tail) && return false
    throw(PlTypeError(ld, "list", tail))
end

# ── frames and queries ────────────────────────────────────────

# PORT: SWI-cpp2.h PlFrame as PlFrame_scope
# DIVERGES: (4) of the file header: the constructor and the destructor around the body `f(fr)`.
"Run `f(fr)` in a foreign frame, closed at its end unless `f` discarded it (SWI-cpp2.h)."
function PlFrame_scope(f::F, ld::PL_local_data{T}) where {F <: Function, T}
    fr = PlFrame(PlWrap(ld, PL_open_foreign_frame(ld)))
    try
        return f(fr)
    finally
        if fr.fid != 0
            PL_close_foreign_frame(ld, fr.fid)
            fr.fid = 0
        end
    end
end

# PORT: SWI-cpp2.h discard as PlFrame_discard
"Undo the frame's bindings and close it (SWI-cpp2.h)."
function PlFrame_discard(ld::PL_local_data{T}, fr::PlFrame)::Nothing where {T}
    fr.fid == 0 && return nothing
    PL_discard_foreign_frame(ld, fr.fid)
    fr.fid = 0
    return nothing
end

# PORT: SWI-cpp2.h rewind as PlFrame_rewind
"Undo the frame's bindings; it stays open (SWI-cpp2.h)."
PlFrame_rewind(ld::PL_local_data{T}, fr::PlFrame) where {T} =
    PL_rewind_foreign_frame(ld, fr.fid)

# PORT: SWI-cpp2.cpp PlRewindOnFail
"The result of `f()`; its bindings are undone where that is false (SWI-cpp2.cpp)."
function PlRewindOnFail(f::F, ld::PL_local_data{T})::Bool where {F <: Function, T}
    return PlFrame_scope(ld) do fr
        rc = f()::Bool
        rc || PlFrame_discard(ld, fr)
        return rc
    end
end

# PORT: SWI-cpp2.h PlQuery as PlQuery_open
"Open a query of the predicate `name` with the arguments `av`, in `module_` where one is given (SWI-cpp2.h)."
function PlQuery_open(
    ld::PL_local_data{T}, name::Cpp_text, av::PlTermv, flags::UInt32=PL_Q_PASS_EXCEPTION;
    module_::Union{Nothing, String}=nothing
)::PlQuery where {T}
    m = module_ === nothing ? nothing : PL_new_module(ld, PlAtom(ld, module_, REP_UTF8))
    pred = PL_pred(ld, PlFunctor(ld, name, av.size_), m)
    return PlQuery(
        PlWrap(ld, PL_open_query(_query_gd(ld), ld, m, flags, pred, av.a0_)), flags
    )
end

# PORT: SWI-cpp2.h PlQuery as PlQuery_scope
# DIVERGES: (4) of the file header: `~PlQuery` after the body `f(q)`.
"Run `f(q)` and cut the query at its end (SWI-cpp2.h)."
function PlQuery_scope(f::F, ld::PL_local_data{T}, q::PlQuery) where {F <: Function, T}
    try
        return f(q)
    finally
        PlQuery_cut(ld, q)
    end
end

# PORT: SWI-cpp2.h cut as PlQuery_cut
"End the query and keep its bindings (SWI-cpp2.h)."
function PlQuery_cut(ld::PL_local_data{T}, q::PlQuery)::Nothing where {T}
    qid = q.qid
    q.qid = 0
    qid == 0 || PlEx(ld, PL_cut_query(ld, qid))
    return nothing
end

# PORT: SWI-cpp2.h close_destroy as PlQuery_close_destroy
"End the query and undo its bindings (SWI-cpp2.h)."
function PlQuery_close_destroy(ld::PL_local_data{T}, q::PlQuery)::Nothing where {T}
    qid = q.qid
    q.qid = 0
    qid == 0 || PlEx(ld, PL_close_query(ld, qid))
    return nothing
end

# PORT: SWI-cpp2.h exception_qid as PlQuery_exception_qid
"The query `PL_exception` is asked for: this one where it catches, else 0 (SWI-cpp2.h)."
PlQuery_exception_qid(q::PlQuery)::Int = (q.flags_ & PL_Q_CATCH_EXCEPTION) != 0 ? q.qid : 0

# PORT: SWI-cpp2.cpp PlQuery::next_solution as PlQuery_next_solution
"The next solution: `PL_next_solution`'s return code, a caught exception thrown (SWI-cpp2.cpp)."
function PlQuery_next_solution(ld::PL_local_data{T}, q::PlQuery)::Int where {T}
    rval = PL_next_solution(_query_gd(ld), ld, q.qid)
    ((q.flags_ & PL_Q_EXT_STATUS) != 0 || rval != 0) && return rval
    (q.flags_ & PL_Q_CATCH_EXCEPTION) != 0 && PlEx_fail(ld, PlQuery_exception_qid(q))
    PlQuery_close_destroy(ld, q)
    return rval
end

# PORT: SWI-cpp2.cpp PlCall
"The first solution of `goal`, or of the predicate `name` with the arguments `av` (SWI-cpp2.cpp)."
PlCall(
    ld::PL_local_data{T}, name::Cpp_text, av::PlTermv, flags::UInt32=PL_Q_PASS_EXCEPTION
) where {T} =
    PlQuery_scope(q -> PlQuery_next_solution(ld, q), ld, PlQuery_open(ld, name, av, flags))
PlCall(ld::PL_local_data{T}, goal::term_t, flags::UInt32=PL_Q_PASS_EXCEPTION) where {T} =
    PlCall(ld, "call", PlTermv(ld, (goal,)), flags)

# PORT: SWI-cpp2.h call as PlTerm_call
"Call the goal `t` once (SWI-cpp2.h)."
PlTerm_call(ld::PL_local_data{T}, t::term_t) where {T} =
    PlWrap(ld, PL_call(_query_gd(ld), ld, t, 0))

# ── streams ────────────────────────────────────────

# PORT: SWI-cpp2.cpp PlStream::check_stream as PlStream_check_stream
"The stream, which must be set (SWI-cpp2.cpp)."
function PlStream_check_stream(ld::PL_local_data{T}, strm::PlStream)::IOSTREAM where {T}
    s = strm.s_
    s === nothing && throw(PlUnknownError(ld, "Stream not set"))
    return s
end

# PORT: SWI-cpp2.cpp PlStream::release as PlStream_release
"Release the stream (SWI-cpp2.cpp)."
function PlStream_release(ld::PL_local_data{T}, strm::PlStream)::Nothing where {T}
    s = strm.s_
    strm.s_ = nothing
    s === nothing || PlEx(ld, PL_release_stream(ld, s))
    return nothing
end

# PORT: SWI-cpp2.cpp PlStream::PlStream as PlStream_scope
# DIVERGES: (4) of the file header: the constructor and `~PlStream` around the body `f(strm)`.
"Run `f(strm)` with the stream of the term `stream`, or with the stream itself, acquired (SWI-cpp2.cpp)."
function PlStream_scope(
    f::F, ld::PL_local_data{T}, s::Union{Nothing, IOSTREAM}
) where {F <: Function, T}
    strm = PlStream(PL_acquire_stream(s))
    try
        PlStream_check_stream(ld, strm)
        return f(strm)
    finally
        PlStream_release(ld, strm)
    end
end
function PlStream_scope(
    f::F, ld::PL_local_data{T}, stream::term_t, flags::UInt32
) where {F <: Function, T}
    strm = PlStream(PlEx_value(ld, PL_get_stream(ld, stream, flags)))
    try
        return f(strm)
    finally
        PlStream_release(ld, strm)
    end
end

# PORT: SWI-cpp2.h printf as PlStream_printf
"`Sfprintf` on the stream; an error releases it and throws (SWI-cpp2.h)."
function PlStream_printf(
    ld::PL_local_data{T}, strm::PlStream, fm::String, args::SvaArg...
)::Int where {T}
    rc = Sfprintf(PlStream_check_stream(ld, strm), fm, args...)
    if rc < 0
        PlStream_release(ld, strm)
        throw(PlUnknownError(ld, "Stream error"))
    end
    return rc
end

# ── predicates ────────────────────────────────────────

# PORT: SWI-cpp2.h PREDICATE_CATCH
# DIVERGES: a Julia error that is no exception of this interface (an error of the kernel itself) goes on; upstream's
# `catch (...)` makes an `unknown_error` of every C++ exception, which no other built-in does with a fault of its own.
"The end of a predicate left by the exception `ex`: raise it in Prolog and fail (SWI-cpp2.h)."
function PREDICATE_CATCH(ld::PL_local_data{T}, @nospecialize(ex))::foreign_t where {T}
    if ex isa OutOfMemoryError
        PL_resource_error(ld, "memory")
    elseif ex isa PlExceptionFailBase
        # PlFail: failure; PlExceptionFail: the resource error is pending
    elseif ex isa PlException{T}
        PlException_plThrow(ld, ex)
        PlException_erase(ld, ex)
    elseif ex isa PlExceptionBase
        PlException_plThrow(ld, PlUnknownError(ld, "C++ exception"))
    else
        rethrow()
    end
    return FFALSE
end

# ORIGINAL (S13CPPX2): the conversion of a body's `bool` or `foreign_t` to the `foreign_t` the wrapper returns.
_cpp_rc(rc::Bool)::foreign_t = rc ? FTRUE : FFALSE
_cpp_rc(rc::foreign_t)::foreign_t = rc

# PORT: SWI-cpp2.h NAMED_PREDICATE
"The function of the predicate table around the body `f(ld, av)` (SWI-cpp2.h; the macro's `_pl_name__arity`)."
struct NAMED_PREDICATE{F <: Function} <: Function
    f::F
end
function (p::NAMED_PREDICATE{F})(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {F, T}
    try
        return _cpp_rc(p.f(ld, PlTermv(ac, t0)))
    catch ex
        return PREDICATE_CATCH(ld, ex)
    end
end

# PORT: SWI-cpp2.h NAMED_PREDICATE_NONDET
"As `NAMED_PREDICATE`, the body `f(ld, av, handle)` of a non-deterministic predicate (SWI-cpp2.h)."
struct NAMED_PREDICATE_NONDET{F <: Function} <: Function
    f::F
end
function (p::NAMED_PREDICATE_NONDET{F})(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {F, T}
    try
        return _cpp_rc(p.f(ld, PlTermv(ac, t0), ctx))
    catch ex
        return PREDICATE_CATCH(ld, ex)
    end
end

# PORT: SWI-cpp2.h context_unique_ptr as cpp_unique_ptr
# DIVERGES: for a context of plain data (`isbitstype(C)`), which has an address outside Julia's memory; (4) of the file
# header: `~unique_ptr` after the body `f(ptr)`.
"A context of a non-deterministic predicate in C-allocated memory, null (`C_NULL`) once it is released (SWI-cpp2.h)."
mutable struct cpp_unique_ptr{C}
    ptr::Ptr{C}
end

# PORT: SWI-cpp2.h context_unique_ptr as PlControl_context_unique_ptr
"Run `f(ctxt)` with the context the last answer released, null on the first call; freed at the end unless released again (SWI-cpp2.h)."
function PlControl_context_unique_ptr(
    f::F, handle::control_t, ::Type{C}
) where {F <: Function, C}
    first_call = PL_foreign_control(handle) == FRG_FIRST_CALL
    ctxt = cpp_unique_ptr{C}(
        first_call ? Ptr{C}(C_NULL) : Ptr{C}(PL_foreign_context_address(handle) % UInt)
    )
    try
        return f(ctxt)
    finally
        ctxt.ptr == C_NULL || Libc.free(ctxt.ptr)
    end
end

# ORIGINAL (S13CPPX3): `ctxt.reset(new C(...))` and `ctxt.release()` of `std::unique_ptr`.
"Put `v` in new memory of `ctxt`; without memory an `OutOfMemoryError`, C++'s `std::bad_alloc`."
function cpp_reset_new!(ctxt::cpp_unique_ptr{C}, v::C)::Nothing where {C}
    ptr = Ptr{C}(Libc.malloc(sizeof(C)))
    ptr == C_NULL && throw(OutOfMemoryError())
    unsafe_store!(ptr, v)
    ctxt.ptr == C_NULL || Libc.free(ctxt.ptr)
    ctxt.ptr = ptr
    return nothing
end
function cpp_release!(ctxt::cpp_unique_ptr{C})::Int where {C}
    ptr = ctxt.ptr
    ctxt.ptr = C_NULL
    return Int(UInt(ptr))
end

# ── scoped term references ────────────────────────────────────────

# PORT: SWI-cpp2.h PlTermScoped
# DIVERGES: (4) of the file header: `~PlTermScoped` is `PlTermScoped_reset` in the caller's `finally`.
"A term reference that is given back at the end of its scope, 0 = null (SWI-cpp2.h)."
mutable struct PlTermScoped
    C_::term_t
end

# PORT: SWI-cpp2.h PlTermScoped as PlTermScoped_var
"A scoped term reference, unbound (SWI-cpp2.h)."
PlTermScoped_var(ld::PL_local_data{T}) where {T} = PlTermScoped(PL_new_term_ref(ld))

# PORT: SWI-cpp2.h PlTermScoped as PlTermScoped_copy
"A scoped copy of the term reference `t` (SWI-cpp2.h)."
PlTermScoped_copy(ld::PL_local_data{T}, t::term_t) where {T} =
    PlTermScoped(PL_copy_term_ref(ld, t))

# PORT: SWI-cpp2.h PlTermScoped as PlTermScoped_move
"What `moving` holds, which is null afterwards (SWI-cpp2.h, the move constructor)."
function PlTermScoped_move(
    ld::PL_local_data{T}, moving::PlTermScoped
)::PlTermScoped where {T}
    t = PlTermScoped(moving.C_)
    PlTermScoped_reset(ld, moving)
    return t
end

# PORT: SWI-cpp2.h operator= as PlTermScoped_assign
"Give back what `t` holds and take what `moving` holds (SWI-cpp2.h, the move assignment)."
function PlTermScoped_assign(
    ld::PL_local_data{T}, t::PlTermScoped, moving::PlTermScoped
)::Nothing where {T}
    if t !== moving
        PlTermScoped_reset(ld, t, moving.C_)
        PlTermScoped_reset(ld, moving)
    end
    return nothing
end

# PORT: SWI-cpp2.h reset as PlTermScoped_reset
"Give back what `t` holds and let it hold `src`, by default null (SWI-cpp2.h)."
function PlTermScoped_reset(
    ld::PL_local_data{T}, t::PlTermScoped, src::term_t=0
)::Nothing where {T}
    t.C_ == 0 || PL_free_term_ref(ld, t.C_)
    t.C_ = src
    return nothing
end

# PORT: SWI-cpp2.h release as PlTermScoped_release
"A copy of the reference `t` holds, which is given back first (SWI-cpp2.h)."
function PlTermScoped_release(ld::PL_local_data{T}, t::PlTermScoped)::PlTermScoped where {T}
    u = t.C_
    PlTermScoped_reset(ld, t)
    return PlTermScoped_copy(ld, u)
end

# PORT: SWI-cpp2.h swap as PlTermScoped_swap
# (`static_cast<PlTerm>(src).reset(...)` works on a temporary: `src` keeps its reference.)
"Let `t` hold what `src` holds (SWI-cpp2.h)."
function PlTermScoped_swap(t::PlTermScoped, src::PlTermScoped)::Nothing
    t.C_ = src.C_
    return nothing
end

# ── blobs ────────────────────────────────────────

# PORT: SWI-cpp2.h PlBlob as PlBlob_blob_t
# DIVERGES: a class derived from it is a mutable struct with the fields `this::Int64`, the number that stands for the
# object's address (0 until it is in the table), and `symbol_::word`, its atom (0 = null); `blob_t_` is the function
# `PlBlob_blob_t`. The virtual members are the functions below, with a method for each class that overrides one.
"The base of the classes whose objects are the data of a Prolog blob (SWI-cpp2.h)."
abstract type PlBlob end

# ORIGINAL: upstream's field `blob_t_`, which the constructor of each class sets.
"The blob type of a class `C`: a class derived from `PlBlob` defines the method `PlBlob_blob_t(::Type{C})`."
function PlBlob_blob_t(::Type{C})::PL_blob_t where {C <: PlBlob}
    throw(MethodError(PlBlob_blob_t, (Type{C},)))
end

# ORIGINAL (S13CPPX3): the statics of the C++ plugins and the objects their blobs name, one set per database: `gd.cpp_states`
# holds at most one record of each type `S`, made on first use, as C++ makes a static before its first use.
"The record of type `S` among the statics of the C++ plugins of the database `gd`."
function cpp_state(gd::PL_global_data, ::Type{S})::S where {S <: AbstractSfilter}
    for s in gd.cpp_states
        s isa S && return s
    end
    PL_LOCK(gd, L_FOREIGN)
    try
        for s in gd.cpp_states                              # made by another thread in between
            s isa S && return s
        end
        s = S()
        push!(gd.cpp_states, s)
        return s
    finally
        PL_UNLOCK(gd, L_FOREIGN)
    end
end

# ORIGINAL (S13CPPX3): upstream's blob holds the address of its object; a Julia object is named by a number, never used
# twice, and lives in this table from `new` to `delete`.
"The objects of the C++ plugins' blobs by number."
mutable struct PlBlob_objects <: AbstractSfilter
    const lock_::ReentrantLock
    const objects::Dict{Int64, PlBlob}
    last::Int64
end
PlBlob_objects() = PlBlob_objects(ReentrantLock(), Dict{Int64, PlBlob}(), 0)

# ORIGINAL (S13CPPX3): `new C(...)`, the part after the constructor: the object gets its address.
"Enter the object `b` in the table of its database."
function PlBlob_new!(ld::PL_local_data{T}, b::C)::C where {T, C <: PlBlob}
    st = cpp_state(_query_gd(ld), PlBlob_objects)
    @lock st.lock_ begin
        st.last += 1
        b.this = st.last
        st.objects[b.this] = b
    end
    return b
end

# ORIGINAL (S13CPPX3): `delete b`: the destructor, then the memory. An object that is not in the table was deleted before.
"Destroy the object `b` and take it out of the table."
function PlBlob_delete(ld::PL_local_data{T}, b::PlBlob)::Nothing where {T}
    st = cpp_state(_query_gd(ld), PlBlob_objects)
    @lock st.lock_ begin
        haskey(st.objects, b.this) || return nothing
        delete!(st.objects, b.this)
    end
    PlBlob_destructor(ld, b)
    return nothing
end

# PORT: SWI-cpp2.h ~PlBlob as PlBlob_destructor
"The destructor of a blob class: nothing by default (SWI-cpp2.h)."
PlBlob_destructor(::PL_local_data{T}, ::PlBlob) where {T} = nothing

# PORT: SWI-cpp2.h pre_delete as PlBlob_pre_delete
"Whether the object may be deleted by the atom collector: true by default (SWI-cpp2.h)."
PlBlob_pre_delete(::PL_local_data{T}, ::PlBlob) where {T} = true

# PORT: SWI-cpp2.h acquire as PlBlob_acquire
"Tell the object its atom; that takes no reference, which would keep the atom from being collected (SWI-cpp2.h)."
function PlBlob_acquire(b::PlBlob, _symbol::word)::Nothing
    b.symbol_ = _symbol
    return nothing
end

# PORT: SWI-cpp2.cpp PlBlob::symbol_term as PlBlob_symbol_term
"A new term reference with the blob of `b`, or unbound where it has none yet (SWI-cpp2.cpp)."
PlBlob_symbol_term(ld::PL_local_data{T}, b::PlBlob) where {T} =
    b.symbol_ == 0 ? PlTerm_var(ld) : PlTerm_atom_t(ld, _fli_blob_symbol!(ld, b.symbol_))

# PORT: SWI-cpp2.h compare_fields as PlBlob_compare_fields
"The order of two objects of one class by their fields: 0 by default (SWI-cpp2.h)."
PlBlob_compare_fields(::PL_local_data{T}, ::C, ::C) where {T, C <: PlBlob} = 0

# PORT: SWI-cpp2.h write_fields as PlBlob_write_fields
"Write the fields of the object: nothing by default (SWI-cpp2.h)."
PlBlob_write_fields(::PL_local_data{T}, ::PlBlob, ::IOSTREAM, ::Int) where {T} = true

# PORT: SWI-cpp2.cpp PlBlob::write as PlBlob_write
"Write the object as `<type>(address fields)` (SWI-cpp2.cpp)."
function PlBlob_write(
    ld::PL_local_data{T}, b::C, s::IOSTREAM, flags::Int
)::Bool where {T, C <: PlBlob}
    Sfprintf(s, "<%s>(%p", PlBlob_blob_t(C).name, b.this) < 0 && return false
    try
        PlBlob_write_fields(ld, b, s, flags) || return false
    catch ex
        PREDICATE_CATCH(ld, ex)
        return false
    end
    return Sfprintf(s, ")") >= 0
end

# PORT: SWI-cpp2.cpp PlBlob::save as PlBlob_save
"A blob cannot be saved: warn and fail (SWI-cpp2.cpp)."
function PlBlob_save(
    ld::PL_local_data{T}, b::C, fd::IOSTREAM
)::Nothing where {T, C <: PlBlob}
    name = PlBlob_blob_t(C).name
    PL_warning(
        _query_gd(ld), ld, "Cannot save reference to <$name>(0x$(string(b.this; base=16)))"
    )
    throw(PlFail())
end

# PORT: SWI-cpp2.cpp PlBlob::load as PlBlob_load
# DIVERGES: a method of the class, no object is made for it; `PL_system_error` does not return.
"A blob cannot be loaded: warn, and a system error (SWI-cpp2.cpp)."
function PlBlob_load(
    ld::PL_local_data{T}, ::Type{C}, fd::IOSTREAM
)::word where {T, C <: PlBlob}
    name = PlBlob_blob_t(C).name
    PL_warning(_query_gd(ld), ld, "Cannot load reference to <$name>")
    PL_system_error("Cannot load reference to <$name>")
    return word(0)
end

# PORT: SWI-cpp2.h register_ref as PlBlob_register_ref
"One more reference on the atom of `b` (SWI-cpp2.h)."
PlBlob_register_ref(ld::PL_local_data{T}, b::PlBlob) where {T} =
    PL_register_atom(ld.atoms, b.symbol_)

# PORT: SWI-cpp2.h unregister_ref as PlBlob_unregister_ref
"One reference less on the atom of `b` (SWI-cpp2.h)."
PlBlob_unregister_ref(ld::PL_local_data{T}, b::PlBlob) where {T} =
    PL_unregister_atom(ld.atoms, b.symbol_, ld)

# PORT: SWI-cpp2.cpp PlTerm::unify_blob as PlTerm_unify_blob
"Unify `t` with a new blob that owns the object `b`; where that fails `b` is deleted (SWI-cpp2.cpp, the `unique_ptr` form)."
function PlTerm_unify_blob(
    ld::PL_local_data{T}, t::term_t, b::C
)::Bool where {T, C <: PlBlob}
    owned = false
    try
        data = Vector{UInt8}(reinterpret(UInt8, [b.this]))
        owned = PlWrap(ld, PL_unify_blob(ld, t, data, length(data), PlBlob_blob_t(C), b))
        return owned
    finally
        owned || PlBlob_delete(ld, b)
    end
end

# ORIGINAL (S13CPPX3): `typeid(C_t).name()` as g++ and clang give it for a class outside a namespace.
"The mangled name of the class `C`."
_cpp_typeid_name(::Type{C}) where {C <: PlBlob} =
    string(length(String(nameof(C))), nameof(C))

# PORT: SWI-cpp2.h cast as PlBlobV_cast
# DIVERGES: the size upstream checks is that of the object, here that of its number.
"The object of class `C` whose blob has the atom word `aref`, or `nothing` (SWI-cpp2.h)."
function PlBlobV_cast(
    ld::PL_local_data{T}, ::Type{C}, aref::word
)::Union{Nothing, C} where {T, C <: PlBlob}
    aref == 0 && return nothing
    data, len, type = PL_blob_data(ld.atoms, aref)
    (data === nothing || type === nothing) && return nothing
    (type !== PlBlob_blob_t(C) || blob_name_is_null(type, len, data)) && return nothing
    len == sizeof(Int64) || PL_api_error(
        "Invalid size $len (should be $(sizeof(Int64))) for $(_cpp_typeid_name(C))"
    )
    st = cpp_state(_query_gd(ld), PlBlob_objects)
    ref = @lock st.lock_ get(st.objects, reinterpret(Int64, data[1:len])[1], nothing)
    return ref isa C ? ref : nothing
end

# PORT: SWI-cpp2.h cast_ex as PlBlobV_cast_ex
"The object of class `C` the blob `t` holds; anything else is a type error (SWI-cpp2.h)."
function PlBlobV_cast_ex(
    ld::PL_local_data{T}, ::Type{C}, t::term_t
)::C where {T, C <: PlBlob}
    ref = PlBlobV_cast(ld, C, _atom_word!(ld, PlTerm_as_atom(ld, t)))
    ref === nothing && throw(PlTypeError(ld, PlBlob_blob_t(C).name, t))
    return ref
end

# PORT: SWI-cpp2.h acquire as PlBlobV_acquire
# DIVERGES: the hook gets the object itself (`PL_blob_t`, src/SWI-Prolog.jl), so nothing is cast (`cast_check`) and
# nothing can fail.
"The `acquire` hook of the class `C` (SWI-cpp2.h)."
struct PlBlobV_acquire{C <: PlBlob} <: Function end
(::PlBlobV_acquire{C})(data::C, a::word) where {C} = PlBlob_acquire(data, a)

# PORT: SWI-cpp2.h release as PlBlobV_release
"The `release` hook of the class `C`: delete the object unless its `pre_delete` keeps it (SWI-cpp2.h)."
struct PlBlobV_release{C <: PlBlob} <: Function end
function (::PlBlobV_release{C})(ld::PL_local_data{T}, a::word)::Bool where {C, T}
    data = PlBlobV_cast(ld, C, a)
    data === nothing && return true                         # deleted before
    try
        PlBlob_pre_delete(ld, data) || return false
    catch ex
        PREDICATE_CATCH(ld, ex)
        return false
    end
    PlBlob_delete(ld, data)
    return true
end

# PORT: SWI-cpp2.h compare as PlBlobV_compare
"The `compare` hook of the class `C`: by the fields, then by the address (SWI-cpp2.h)."
struct PlBlobV_compare{C <: PlBlob} <: Function end
function (::PlBlobV_compare{C})(ld::PL_local_data{T}, a::word, b::word)::Int where {C, T}
    a == b && return 0
    rc_try = false
    rc = 0
    try
        a_data = PlBlobV_cast(ld, C, a)
        b_data = PlBlobV_cast(ld, C, b)
        if a_data !== nothing && b_data !== nothing
            rc = PlBlob_compare_fields(ld, a_data, b_data)
        end
        if rc == 0
            pa = a_data === nothing ? 0 : a_data.this
            pb = b_data === nothing ? 0 : b_data.this
            rc = if pa < pb
                -1
            elseif pa > pb
                1
            else
                0
            end
        end
        rc_try = true
    catch ex
        PREDICATE_CATCH(ld, ex)
        rc = 0
    end
    rc_try || PL_api_error("Failed compare() for $(_cpp_typeid_name(C))")
    return rc
end

# PORT: SWI-cpp2.h write as PlBlobV_write
"The `write` hook of the class `C` (SWI-cpp2.h)."
struct PlBlobV_write{C <: PlBlob} <: Function end
function (::PlBlobV_write{C})(
    ld::PL_local_data{T}, s::IOSTREAM, a::word, flags::Int
)::Bool where {C, T}
    data = PlBlobV_cast(ld, C, a)
    data === nothing && return Sfprintf(s, "<%s>(%p)", _cpp_typeid_name(C), 0) >= 0
    try
        return PlBlob_write(ld, data, s, flags)
    catch ex
        PREDICATE_CATCH(ld, ex)
        return false
    end
end

# PORT: SWI-cpp2.h save as PlBlobV_save
"The `save` hook of the class `C` (SWI-cpp2.h)."
struct PlBlobV_save{C <: PlBlob} <: Function end
function (::PlBlobV_save{C})(ld::PL_local_data{T}, a::word, fd::IOSTREAM)::Bool where {C, T}
    data = PlBlobV_cast(ld, C, a)
    data === nothing && return false
    try
        PlBlob_save(ld, data, fd)
        return true
    catch ex
        PREDICATE_CATCH(ld, ex)
        return false
    end
end

# PORT: SWI-cpp2.h load as PlBlobV_load
"The `load` hook of the class `C`: the atom word, or 0 (SWI-cpp2.h)."
struct PlBlobV_load{C <: PlBlob} <: Function end
function (::PlBlobV_load{C})(ld::PL_local_data{T}, fd::IOSTREAM)::word where {C, T}
    try
        return PlBlob_load(ld, C, fd)
    catch ex
        PREDICATE_CATCH(ld, ex)
        return word(0)
    end
end

# PORT: SWI-cpp2.h PL_BLOB_DEFINITION
"The blob type `blob_name` of the class `C` (SWI-cpp2.h)."
PL_BLOB_DEFINITION(::Type{C}, blob_name::String) where {C <: PlBlob} = PL_blob_t(
    PL_BLOB_NOCOPY, blob_name, PlBlobV_release{C}(), PlBlobV_compare{C}(),
    PlBlobV_write{C}(),
    PlBlobV_acquire{C}(), PlBlobV_save{C}(), PlBlobV_load{C}()
)
