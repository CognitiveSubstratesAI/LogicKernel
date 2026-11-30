# UPSTREAM: swipl-devel packages/clib/error.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2023, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# FILESEX-1 (packages/clib/error.c): `pl_error`, the error raiser of the clib foreign libraries, as far as
# packages/clib/files.c reaches it: the id `ERR_ERRNO` (an operating-system call that failed, by `errno`).
# The other ids of error.c (`ERR_ARGTYPE`, `ERR_TYPE`, `ERR_DOMAIN`, `ERR_EXISTENCE`, `ERR_PERMISSION`,
# `ERR_NOTIMPLEMENTED`, `ERR_RESOURCE`, `ERR_SYNTAX`) belong to the clib files that call them and are ported
# with those files, in their own steps. Unlike the kernel's `PL_error` (src/pl-error.jl) this raiser puts a
# FRESH VARIABLE in the context's predicate slot, as upstream's `pl_error(NULL, 0, ...)` calls do.

# ORIGINAL (FILESEX-1): the clib error ids. error.c takes them from clib.h (`ERR_ERRNO` and the others) as an
# unnamed enum; only the id files.c uses is named here.
"The id of `pl_error` for a failed operating-system call, by `errno` (clib.h `ERR_ERRNO`)."
const CLIB_ERR_ERRNO = 1

# ORIGINAL (FILESEX-1): the Linux `errno` values `pl_error` tests that the kernel's src/pl-error.jl does not
# name (errno.h), under names that do not collide with its `EPERM`, `EAGAIN`, `ENOMEM` and `EACCES`.
"`ENOENT` of errno.h."
const CLIB_ENOENT = 2
"`ESRCH` of errno.h."
const CLIB_ESRCH = 3

# PORT: error.c pl_error
# DIVERGES: the id `ERR_ERRNO` only (see the file header); `errno` is an argument (upstream reads its
# varargs, `errno` included, from the caller); no `pred`/`arity`/`msg` arguments: files.c always passes
# `NULL, 0, NULL`, so the context is `context(_, strerror(errno))`. `object` 0 is a fresh reference (`!object`).
# Unlike `PL_error` it does not give way to a pending exception (error.c does not look).
"""
    pl_error(ld, CLIB_ERR_ERRNO, errno, action, type, object) -> false

Raise `error(Formal, context(_, Msg))` for the failed system call whose `errno` is given (error.c `ERR_ERRNO`):
`resource_error(no_memory)` for `ENOMEM` and `EAGAIN`, `permission_error(Action, Type, Object)` for `EACCES` and
`EPERM`, `existence_error(Type, Object)` for `ENOENT` and `ESRCH`, else the atom `system_error`; `Msg` is the
atom of `strerror(errno)`.
"""
function pl_error(
    ld::PL_local_data{T}, id::Int, errno::Int, action::String, type::String, object::term_t
)::Bool where {T}
    @assert id == CLIB_ERR_ERRNO
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false                                    # if ( !(fid=PL_open_foreign_frame()) )
    except = new_term_ref(ld)
    formal = new_term_ref(ld)
    swi = new_term_ref(ld)
    object == 0 && (object = new_term_ref(ld))                  # if ( !object ) object = PL_new_term_ref()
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

    predterm = new_term_ref(ld)                                 # pred is NULL: the slot stays a variable
    msgterm = new_term_ref(ld)
    PL_put_atom(ld, msgterm, mk_sym(T, Symbol(msg)))            # PL_unify_term(msgterm, PL_MBCHARS, msg)
    PL_cons_functor(ld, swi, _err_functor(ld, :context, 2), predterm, msgterm)
    PL_cons_functor(ld, except, _err_functor(ld, :error, 2), formal, swi)
    rc = PL_raise_exception(ld, except)
    PL_close_foreign_frame(ld, fid)
    return rc
end
