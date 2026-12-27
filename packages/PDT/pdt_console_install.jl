# UPSTREAM: swipl-devel packages/PDT/pdt_console.c @ 3a22d42614d7
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2015, VU University Amsterdam
# AUTHOR: Jan Wielemaker
# allow-new-artifact: packages/PDT C port (Phase 1), pdt_console.c's install function
#
# The registration of packages/PDT/pdt_console.c: `install_pdt_console`, the static extension `pdt_console`.

# ORIGINAL (S13PDT): the foreign call shape of `pdt_wrap_console` (the extension tables are varargs).
"`pdt_wrap_console/0`."
function pl_pdt_wrap_console0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pdt_wrap_console(ld)
end

# ORIGINAL (S13PDT): the `PL_register_foreign` call of `install_pdt_console`, as the table src/pl-ext.jl binds.
"The predicates `install_pdt_console` registers."
const pdt_console_extension = (
    PL_extension("pdt_wrap_console", 0, pl_pdt_wrap_console0_va, PL_FA_VARARGS),
)

# PORT: pdt_console.c install_pdt_console
# DIVERGES: binds the predicate into `m` at `_EXT_PDT_CONSOLE_FIRST + k` (src/pl-ext.jl).
"Register the predicate of `library(pdt_console)` in the module `m` (pdt_console.c)."
function install_pdt_console(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(pdt_console_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_PDT_CONSOLE_FIRST + k, e.flags
        )
    end
    return nothing
end
