# UPSTREAM: swipl-devel packages/sgml/error.c @ 8161f403ecdb
# UPSTREAM: swipl-devel packages/sgml/error.h @ 8161f403ecdb
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2015, University of Amsterdam
#
# packages/sgml/error.c: `sgml2pl_error`, the error raiser of the SGML foreign library, all ids (S13SG2, S13DIVSGML).
#
# DIVERGES (the file): the ids are `SGML_ERR_*` (the kernel's `PL_error` has its own `ERR_*`).

# PORT: error.h ERR_ERRNO as SGML_ERR_ERRNO
const SGML_ERR_ERRNO = 0        # errno; ENOMEM; EACCES --> file, action; ENOENT --> file
# PORT: error.h ERR_TYPE as SGML_ERR_TYPE
const SGML_ERR_TYPE = 1         # expected, actual
# PORT: error.h ERR_DOMAIN as SGML_ERR_DOMAIN
const SGML_ERR_DOMAIN = 2       # expected, actual
# PORT: error.h ERR_EXISTENCE as SGML_ERR_EXISTENCE
const SGML_ERR_EXISTENCE = 3    # type, object
# PORT: error.h ERR_FAIL as SGML_ERR_FAIL
const SGML_ERR_FAIL = 4         # goal
# PORT: error.h ERR_LIMIT as SGML_ERR_LIMIT
const SGML_ERR_LIMIT = 5        # limit, max
# PORT: error.h ERR_MISC as SGML_ERR_MISC
const SGML_ERR_MISC = 6         # id, message

# PORT: error.c sgml2pl_error
# DIVERGES: the variable arguments of each id are typed methods: a text and an integer or term here. `ERR_ERRNO`,
# `ERR_FAIL` and `ERR_MISC` have their own below.
"""
    sgml2pl_error(ld, SGML_ERR_TYPE | SGML_ERR_DOMAIN | SGML_ERR_EXISTENCE, what, term) -> false
    sgml2pl_error(ld, SGML_ERR_LIMIT, limit, maxval) -> false

Raise `error(Formal, _)` (error.c): `type_error(What, Term)` or `domain_error(What, Term)`, both `instantiation_error`
for an unbound `Term` (not for the type `variable`), `existence_error(What, Term)` or `limit_exceeded(Limit, Max)`.
"""
function sgml2pl_error(
    ld::PL_local_data{T}, id::Int, what::String, arg::Int
)::Bool where {T}
    gd = _query_gd(ld)
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false
    except = PL_new_term_ref(ld)
    formal = PL_new_term_ref(ld)
    swi = PL_new_term_ref(ld)
    rc = if id == SGML_ERR_TYPE
        if PL_is_variable(ld, arg) && what != "variable"
            PL_unify_atom_chars(ld, formal, codeunits("instantiation_error"))
        else
            PL_unify_term(gd, ld, formal,
                PL_FUNCTOR_CHARS, codeunits("type_error"), 2,
                PL_CHARS, codeunits(what),
                PL_TERM, arg)
        end
    elseif id == SGML_ERR_DOMAIN
        if PL_is_variable(ld, arg)
            PL_unify_atom_chars(ld, formal, codeunits("instantiation_error"))
        else
            PL_unify_term(gd, ld, formal,
                PL_FUNCTOR_CHARS, codeunits("domain_error"), 2,
                PL_CHARS, codeunits(what),
                PL_TERM, arg)
        end
    elseif id == SGML_ERR_EXISTENCE
        PL_unify_term(gd, ld, formal,
            PL_FUNCTOR_CHARS, codeunits("existence_error"), 2,
            PL_CHARS, codeunits(what),
            PL_TERM, arg)
    else
        @assert id == SGML_ERR_LIMIT
        PL_unify_term(gd, ld, formal,
            PL_FUNCTOR_CHARS, codeunits("limit_exceeded"), 2,
            PL_CHARS, codeunits(what),
            PL_LONG, arg)
    end
    return _sgml_raise(ld, fid, rc, except, formal, swi, "")
end

# PORT: error.c sgml2pl_error
# DIVERGES: the ids `ERR_ERRNO` (`arg` is errno) and `ERR_FAIL` (`arg` is the goal), as one method.
"""
    sgml2pl_error(ld, SGML_ERR_ERRNO, errno, file="", action="") -> false
    sgml2pl_error(ld, SGML_ERR_FAIL, goal) -> false

Raise `error(Formal, context(_, Message))` for a failed system call (error.c `ERR_ERRNO`; `Message` is the text of
`errno`): `resource_error(no_memory)`, `permission_error(Action, file, File)`, `existence_error(file, File)` or
`system_error`; or `error(goal_failed(Goal), _)` (`ERR_FAIL`).
"""
function sgml2pl_error(
    ld::PL_local_data{T}, id::Int, arg::Int, file::String="", action::String=""
)::Bool where {T}
    gd = _query_gd(ld)
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false
    except = PL_new_term_ref(ld)
    formal = PL_new_term_ref(ld)
    swi = PL_new_term_ref(ld)
    msg = ""
    rc = if id == SGML_ERR_FAIL
        PL_unify_term(gd, ld, formal,
            PL_FUNCTOR_CHARS, codeunits("goal_failed"), 1,
            PL_TERM, arg)
    else
        @assert id == SGML_ERR_ERRNO
        msg = Base.Libc.strerror(arg)
        if arg == Base.Libc.ENOMEM
            PL_unify_term(gd, ld, formal,
                PL_FUNCTOR_CHARS, codeunits("resource_error"), 1,
                PL_CHARS, codeunits("no_memory"))
        elseif arg == Base.Libc.EACCES
            PL_unify_term(gd, ld, formal,
                PL_FUNCTOR_CHARS, codeunits("permission_error"), 3,
                PL_CHARS, codeunits(action),
                PL_CHARS, codeunits("file"),
                PL_CHARS, codeunits(file))
        elseif arg == Base.Libc.ENOENT
            PL_unify_term(gd, ld, formal,
                PL_FUNCTOR_CHARS, codeunits("existence_error"), 2,
                PL_CHARS, codeunits("file"),
                PL_CHARS, codeunits(file))
        else
            PL_unify_atom_chars(ld, formal, codeunits("system_error"))
        end
    end
    return _sgml_raise(ld, fid, rc, except, formal, swi, msg)
end

# PORT: error.c sgml2pl_error
# DIVERGES: the id `ERR_MISC`; the caller formats the message (no `vsnprintf`).
"Raise `error(miscellaneous(what), context(_, msg))` (error.c `ERR_MISC`); false."
function sgml2pl_error(
    ld::PL_local_data{T}, id::Int, what::String, msg::String
)::Bool where {T}
    @assert id == SGML_ERR_MISC
    gd = _query_gd(ld)
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false
    except = PL_new_term_ref(ld)
    formal = PL_new_term_ref(ld)
    swi = PL_new_term_ref(ld)
    rc = PL_unify_term(gd, ld, formal,
        PL_FUNCTOR_CHARS, codeunits("miscellaneous"), 1,
        PL_CHARS, codeunits(what))
    return _sgml_raise(ld, fid, rc, except, formal, swi, msg)
end

# ORIGINAL: the tail of `sgml2pl_error` after its `switch`, shared by its methods; `rc` false raises nothing.
"Raise the error term of `sgml2pl_error` and close the frame; false."
function _sgml_raise(
    ld::PL_local_data{T}, fid::fid_t, rc::Bool, except::term_t, formal::term_t, swi::term_t,
    msg::String
)::Bool where {T}
    rc && return _clib_raise(ld, fid, except, formal, swi, "", 0, msg)
    PL_close_foreign_frame(ld, fid)
    return false
end
