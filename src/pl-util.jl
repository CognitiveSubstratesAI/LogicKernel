# UPSTREAM: swipl-devel src/pl-util.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2015, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
#
# UTILITIES (pl-util.c), as far as the kernel's callers need them: `isUserSystemPredicate` (written in src/pl-proc.jl), the test that the text
# of a predicate in a message (`predicateName`; its kernel forms are `_autoload_predicate_name` in src/pl-proc.jl and
# `_cont_predicate_name` in src/pl-cont.jl) is built on, and `notImplemented`, the error of a predicate the kernel does
# not provide. `clauseNo` and `setInteger` are ported on the PROC-TRACE line (src/pl-trace.jl there).

# PORT: pl-util.c notImplemented
# DIVERGES: `ld` is an argument; the result is the `Bool` of `PL_error` (false), where upstream returns its `int`.
"Raise `not_implemented(procedure, Name/Arity)` for the procedure `name/arity` (pl-util.c); false."
notImplemented(ld::PL_local_data{T}, name::String, arity::Int) where {T} =
    PL_error(ld, ERR_NOT_IMPLEMENTED_PROC, (name, arity))
