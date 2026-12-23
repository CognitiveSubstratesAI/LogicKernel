# UPSTREAM: swipl-devel packages/sgml/error.c @ 8161f403ecdb
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2011, University of Amsterdam
#
# S13SG2 (packages/sgml/error.c): `sgml2pl_error`, the codes quote.c raises: `ERR_TYPE` and `ERR_DOMAIN`.
# The other codes are not ported; a later step adds them with their callers.
#
# DIVERGES: the codes are `SGML_ERR_*` (the kernel's `PL_error` has its own `ERR_*`); `quote.c`'s two
# `ERR_ERRNO` calls report a failed `malloc` and have no caller here (Julia allocates).

const SGML_ERR_TYPE = 1      # PORT: error.h ERR_TYPE as SGML_ERR_TYPE
const SGML_ERR_DOMAIN = 2    # PORT: error.h ERR_DOMAIN as SGML_ERR_DOMAIN

# PORT: error.c sgml2pl_error
# DIVERGES: only the two codes above; no message, so the context stays unbound as for `msg == NULL`.
"Raise `error(Formal, _)` for a `type_error` or `domain_error` of `actual` (error.c); false."
function sgml2pl_error(
    ld::PL_local_data{T}, id::Int, expected::String, actual::term_t
)::Bool where {T}
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false
    except = new_term_ref(ld)
    formal = new_term_ref(ld)
    swi = new_term_ref(ld)
    if PL_is_variable(ld, actual) && !(id == SGML_ERR_TYPE && expected == "variable")
        PL_put_atom(ld, formal, mk_sym(T, :instantiation_error))
    else
        name = id == SGML_ERR_TYPE ? :type_error : :domain_error
        PL_cons_functor(
            ld, formal, _err_functor(ld, name, 2),
            _err_atom(ld, mk_sym(T, Symbol(expected))), actual
        )
    end
    return _clib_raise(ld, fid, except, formal, swi, "", 0, "")
end
