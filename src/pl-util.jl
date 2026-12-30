# UPSTREAM: swipl-devel src/pl-util.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2015, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
#
# UTILITIES (pl-util.c), as far as the kernel's callers need them: `isUserSystemPredicate` (written in src/pl-proc.jl), the test that the text
# of a predicate in a message (`predicateName`; its kernel forms are `_autoload_predicate_name` in src/pl-proc.jl and
# `_cont_predicate_name` in src/pl-cont.jl) is built on, and `notImplemented`, the error of a predicate the kernel does
# not provide. `procedureName`, `keyName`, `sourceFileName`, `generationName`, `clauseNo` and `setInteger` are in src/pl-proc.jl, the
# summaries in src/pl-modul.jl.

# PORT: pl-util.c notImplemented
# DIVERGES: `ld` is an argument; the result is the `Bool` of `PL_error` (false), where upstream returns its `int`.
"Raise `not_implemented(procedure, Name/Arity)` for the procedure `name/arity` (pl-util.c); false."
notImplemented(ld::PL_local_data{T}, name::String, arity::Int) where {T} =
    PL_error(ld, ERR_NOT_IMPLEMENTED_PROC, (name, arity))
