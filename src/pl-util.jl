# UPSTREAM: swipl-devel src/pl-util.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2015, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
#
# UTILITIES (pl-util.c), as far as the kernel's callers need them: `isUserSystemPredicate`, the test that the text
# of a predicate in a message (`predicateName`; its kernel forms are `_autoload_predicate_name` in src/pl-proc.jl and
# `_cont_predicate_name` in src/pl-cont.jl) is built on, and `notImplemented`, the error of a predicate the kernel does
# not provide. `clauseNo` and `setInteger` are ported on the PROC-TRACE line (src/pl-trace.jl there).

# PORT: pl-util.c isUserSystemPredicate
# DIVERGES: the global data `gd` is an argument (`GET_LD` and `GD`); the functor is the definition's name and arity,
# and the procedure of the `user` module is looked up by its name's `sym_key`.
"Whether `def` is a locked (system) predicate that is also visible in `user` (pl-util.c)."
function isUserSystemPredicate(gd::PL_global_data{T}, def::Definition{T})::Bool where {T}
    if (def.flags & P_LOCKED) != 0 &&                       # ison(def, P_LOCKED)
        gd.halt_cleaning != CLN_DATA &&                     # GD->halt.cleaning != CLN_DATA
        isCurrentProcedure(sym_key(def.name), def.arity, MODULE_user(gd)) !== nothing
        return true
    end
    return false
end

# PORT: pl-util.c notImplemented
# DIVERGES: `ld` is an argument; the result is the `Bool` of `PL_error` (false), where upstream returns its `int`.
"Raise `not_implemented(procedure, Name/Arity)` for the procedure `name/arity` (pl-util.c); false."
notImplemented(ld::PL_local_data{T}, name::String, arity::Int) where {T} =
    PL_error(ld, ERR_NOT_IMPLEMENTED_PROC, (name, arity))
