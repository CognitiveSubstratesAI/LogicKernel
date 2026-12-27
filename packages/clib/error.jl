# UPSTREAM: swipl-devel packages/clib/error.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2023, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# FILESEX-1 (packages/clib/error.c): `pl_error`, the error raiser of the clib foreign libraries, as far as
# packages/clib/files.c and unix.c reach it: the id `ERR_ERRNO` (an operating-system call that failed, by
# `errno`), S13CUNIX, `ERR_ARGTYPE` with the `pred`/`arity` context, S13CTIME, `ERR_EXISTENCE` and `ERR_PERMISSION`,
# S13CSHA, `ERR_DOMAIN`, and S13CRLIM, `ERR_TYPE`. The other ids of error.c (`ERR_NOTIMPLEMENTED`, `ERR_RESOURCE`, `ERR_SYNTAX`)
# belong to the clib files that call them and are ported
# with those files, in their own steps. Unlike the kernel's `PL_error` (src/pl-error.jl) this raiser puts a
# FRESH VARIABLE in the context's predicate slot, as upstream's `pl_error(NULL, 0, ...)` calls do.

# ORIGINAL (FILESEX-1): the clib error ids. error.c takes them from clib.h (`ERR_ERRNO` and the others) as an
# unnamed enum; only the id files.c uses is named here.
"The id of `pl_error` for a failed operating-system call, by `errno` (clib.h `ERR_ERRNO`)."
const CLIB_ERR_ERRNO = 1
"The id of `pl_error` for a value of the wrong type (clib.h `ERR_TYPE`)."
const CLIB_ERR_TYPE = 2
"The id of `pl_error` for an argument of the wrong type (clib.h `ERR_ARGTYPE`)."
const CLIB_ERR_ARGTYPE = 3
"The id of `pl_error` for a value outside its domain (clib.h `ERR_DOMAIN`)."
const CLIB_ERR_DOMAIN = 4
"The id of `pl_error` for a missing object (clib.h `ERR_EXISTENCE`)."
const CLIB_ERR_EXISTENCE = 5
"The id of `pl_error` for a refused operation (clib.h `ERR_PERMISSION`)."
const CLIB_ERR_PERMISSION = 6

# ORIGINAL (FILESEX-1): the Linux `errno` values `pl_error` tests that the kernel's src/pl-error.jl does not
# name (errno.h), under names that do not collide with its `EPERM`, `EAGAIN`, `ENOMEM` and `EACCES`.
"`ENOENT` of errno.h."
const CLIB_ENOENT = 2
"`ESRCH` of errno.h."
const CLIB_ESRCH = 3

# PORT: error.c pl_error
# DIVERGES: the id `ERR_ERRNO` in this method (`ERR_ARGTYPE` has its own below); `errno` is an argument (upstream
# reads its varargs, `errno` included, from the caller); `pred` and `arity` are keywords (empty: upstream's
# `NULL, 0`, the context is `context(_, strerror(errno))`); no `msg` argument: no caller passes one.
# `object` 0 is a fresh reference (`!object`).
# Unlike `PL_error` it does not give way to a pending exception (error.c does not look).
"""
    pl_error(ld, CLIB_ERR_ERRNO, errno, action, type, object) -> false

Raise `error(Formal, context(_, Msg))` for the failed system call whose `errno` is given (error.c `ERR_ERRNO`):
`resource_error(no_memory)` for `ENOMEM` and `EAGAIN`, `permission_error(Action, Type, Object)` for `EACCES` and
`EPERM`, `existence_error(Type, Object)` for `ENOENT` and `ESRCH`, else the atom `system_error`; `Msg` is the
atom of `strerror(errno)`.
"""
function pl_error(
    ld::PL_local_data{T}, id::Int, errno::Int, action::String, type::String, object::term_t;
    pred::String="", arity::Int=0
)::Bool where {T}
    @assert id == CLIB_ERR_ERRNO
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false                                    # if ( !(fid=PL_open_foreign_frame()) )
    except = PL_new_term_ref(ld)
    formal = PL_new_term_ref(ld)
    swi = PL_new_term_ref(ld)
    object == 0 && (object = PL_new_term_ref(ld))                  # if ( !object ) object = PL_new_term_ref()
    msg = Base.Libc.strerror(errno)                             # msg = strerror(err)

    if errno == ENOMEM || errno == EAGAIN                       # fork(); might be other resource
        PL_cons_functor(
            ld, formal, _err_functor(ld, :resource_error, 1),
            _err_atom(ld, mk_sym(T, :no_memory))
        )
    elseif errno == EACCES || errno == EPERM
        PL_cons_functor(
            ld, formal, _err_functor(ld, :permission_error, 3),
            _err_atom(ld, mk_sym(T, Symbol(action))),
            _err_atom(ld, mk_sym(T, Symbol(type))),
            object
        )
    elseif errno == CLIB_ENOENT || errno == CLIB_ESRCH
        PL_cons_functor(
            ld, formal, _err_functor(ld, :existence_error, 2),
            _err_atom(ld, mk_sym(T, Symbol(type))), object
        )
    else
        PL_put_atom(ld, formal, mk_sym(T, :system_error))
    end

    return _clib_raise(ld, fid, except, formal, swi, pred, arity, msg)
end

# PORT: error.c pl_error as pl_error
# DIVERGES: the id `ERR_ARGTYPE` as a method of its own (upstream's varargs); `argn` is unused as there.
"""
    pl_error(ld, CLIB_ERR_ARGTYPE, argn, actual, expected; pred, arity) -> false

Raise `instantiation_error` when `actual` is a variable (and `expected` is not `variable`), else
`type_error(Expected, Actual)`, with the context `context(Pred/Arity, _)` when `pred` is given (error.c `ERR_ARGTYPE`).
"""
function pl_error(
    ld::PL_local_data{T}, id::Int, argn::Int, actual::term_t, expected::String;
    pred::String="", arity::Int=0
)::Bool where {T}
    @assert id == CLIB_ERR_ARGTYPE
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false
    except = PL_new_term_ref(ld)
    formal = PL_new_term_ref(ld)
    swi = PL_new_term_ref(ld)

    if PL_is_variable(ld, actual) && expected != "variable"
        PL_put_atom(ld, formal, mk_sym(T, :instantiation_error))
    else
        PL_cons_functor(
            ld, formal, _err_functor(ld, :type_error, 2),
            _err_atom(ld, mk_sym(T, Symbol(expected))), actual
        )
    end

    return _clib_raise(ld, fid, except, formal, swi, pred, arity, "")
end

# PORT: error.c pl_error as pl_error
# DIVERGES: the ids `ERR_TYPE` and `ERR_DOMAIN` as one method of their own (upstream's varargs); `pred`, `arity` and
# `msg` are keywords.
"""
    pl_error(ld, CLIB_ERR_TYPE | CLIB_ERR_DOMAIN, actual, expected; msg, pred, arity) -> false

Raise `type_error(Expected, Actual)` (`instantiation_error` when `actual` is a variable and `expected` is not
`variable`) or `domain_error(Expected, Actual)`, with the context `context(Pred/Arity, Msg)` when `pred` or `msg` is
given (error.c `ERR_TYPE`, `ERR_DOMAIN`).
"""
function pl_error(
    ld::PL_local_data{T}, id::Int, actual::term_t, expected::String; msg::String="",
    pred::String="", arity::Int=0
)::Bool where {T}
    @assert id == CLIB_ERR_TYPE || id == CLIB_ERR_DOMAIN
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false
    except = PL_new_term_ref(ld)
    formal = PL_new_term_ref(ld)
    swi = PL_new_term_ref(ld)
    if id == CLIB_ERR_TYPE && PL_is_variable(ld, actual) && expected != "variable"
        PL_put_atom(ld, formal, mk_sym(T, :instantiation_error))
    else
        name = id == CLIB_ERR_TYPE ? :type_error : :domain_error
        PL_cons_functor(
            ld, formal, _err_functor(ld, name, 2),
            _err_atom(ld, mk_sym(T, Symbol(expected))), actual
        )
    end
    # the type or the domain, then the shared tail
    return _clib_raise(ld, fid, except, formal, swi, pred, arity, msg)
end

# ORIGINAL: the tail of error.c's `pl_error` after its `switch`, shared by the methods of this file.
# `error(Formal, _)` without `pred` and `msg`, else `error(Formal, context(Pred/Arity, Msg))`, a slot without a
# value staying a variable; raise it and close the frame.
"Raise the error term of `pl_error` (error.c)."
function _clib_raise(
    ld::PL_local_data{T}, fid::fid_t, except::term_t, formal::term_t, swi::term_t,
    pred::String, arity::Int, msg::String
)::Bool where {T}
    if !isempty(pred) || !isempty(msg)
        predterm = PL_new_term_ref(ld)
        msgterm = PL_new_term_ref(ld)
        if !isempty(pred)
            name = PL_new_term_ref(ld)
            num = PL_new_term_ref(ld)
            PL_put_atom(ld, name, mk_sym(T, Symbol(pred)))
            PL_put_integer(ld, num, arity)
            PL_cons_functor(ld, predterm, _err_functor(ld, :/, 2), name, num)
        end
        if !isempty(msg)
            PL_put_atom(ld, msgterm, mk_sym(T, Symbol(msg)))    # PL_unify_term(msgterm, PL_MBCHARS, msg)
        end
        PL_cons_functor(ld, swi, _err_functor(ld, :context, 2), predterm, msgterm)
    end
    PL_cons_functor(ld, except, _err_functor(ld, :error, 2), formal, swi)
    rc = PL_raise_exception(ld, except)
    PL_close_foreign_frame(ld, fid)
    return rc
end

# PORT: error.c pl_error
# DIVERGES: the `ERR_EXISTENCE` call of time.c's `existence_error_removed` (`pred` NULL).
"`existence_error(Type, Object)` with the message `msg` (error.c `ERR_EXISTENCE`); false."
function pl_error(
    ld::PL_local_data{T}, id::Int, msg::String, type::String, object::term_t
)::Bool where {T}
    @assert id == CLIB_ERR_EXISTENCE
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false
    except = PL_new_term_ref(ld)
    formal = PL_new_term_ref(ld)
    swi = PL_new_term_ref(ld)
    PL_cons_functor(
        ld, formal, _err_functor(ld, :existence_error, 2),
        _err_atom(ld, mk_sym(T, Symbol(type))), object
    )
    return _clib_raise(ld, fid, except, formal, swi, "", 0, msg)
end

# PORT: error.c pl_error
# DIVERGES: the `ERR_PERMISSION` call of time.c's `alarm_error` (`pred` NULL).
"`permission_error(Op, Type, Object)` with the message `msg` (error.c `ERR_PERMISSION`); false."
function pl_error(
    ld::PL_local_data{T}, id::Int, msg::String, object::term_t, op::String, objtype::String
)::Bool where {T}
    @assert id == CLIB_ERR_PERMISSION
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false
    except = PL_new_term_ref(ld)
    formal = PL_new_term_ref(ld)
    swi = PL_new_term_ref(ld)
    PL_cons_functor(
        ld, formal, _err_functor(ld, :permission_error, 3),
        _err_atom(ld, mk_sym(T, Symbol(op))), _err_atom(ld, mk_sym(T, Symbol(objtype))),
        object
    )
    return _clib_raise(ld, fid, except, formal, swi, "", 0, msg)
end
