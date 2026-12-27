# UPSTREAM: swipl-devel packages/windows/plregtry.c @ 7b6759776199
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2015, University of Amsterdam
# allow-new-artifact: packages/windows C port (Phase 1), plregtry.c's Win32 calls and install function
#
# The Win32 side of packages/windows/plregtry.c (S13WIN0): the callables of packages/windows/plregtry.jl as calls of
# src/os/windows/win32.jl, and `install_plregtry`, the static extension `plregtry`. All of it is behind `Sys.iswindows()`: upstream
# builds the plugin on Windows only (packages/windows/CMakeLists.txt), so elsewhere `foreign(plregtry)` names no extension.

@static if Sys.iswindows()
    # ORIGINAL (S13WIN0): the statics `lang` and `lang_initialised` of `APIError`.
    "The language state of `APIError` (plregtry.c), one per process as upstream's statics are."
    const PLREGTRY_LANG = WinErrorLang()

    # ORIGINAL (S13WIN0): the registry calls of plregtry.c, by the names packages/windows/plregtry.jl calls them.
    "The Win32 calls of plregtry.c."
    const PLREGTRY_WIN32 = (
        format_message = win32_format_message_a,
        reg_enum_key = (k, i) -> win32_reg_enum_key_a(k, i, 256),
        reg_open_key = win32_reg_open_key_a,
        reg_close_key = win32_reg_close_key,
        reg_delete_key = win32_reg_delete_key_a,
        reg_enum_value = (k, i) -> win32_reg_enum_value_a(k, i, 256),
        reg_query_value = win32_reg_query_value_a,
        reg_set_value = win32_reg_set_value_a,
        reg_delete_value = win32_reg_delete_value_a,
        reg_flush_key = win32_reg_flush_key,
        reg_create_key = win32_reg_create_key_a,
        sh_change_notify = win32_sh_change_notify_assoc
    )

    # ORIGINAL (S13WIN0): the foreign call shapes of the predicates (the extension tables are varargs).
    for (va, f, n) in (
        (:pl_reg_subkeys2_va, :pl_reg_subkeys, 2),
        (:pl_reg_open_key4_va, :pl_reg_open_key, 4),
        (:pl_reg_delete_key2_va, :pl_reg_delete_key, 2),
        (:pl_reg_value_names2_va, :pl_reg_value_names, 2),
        (:pl_reg_value3_va, :pl_reg_value, 3),
        (:pl_reg_set_value3_va, :pl_reg_set_value, 3),
        (:pl_reg_delete_value2_va, :pl_reg_delete_value, 2),
        (:pl_reg_flush1_va, :pl_reg_flush, 1),
        (:pl_reg_create_key6_va, :pl_reg_create_key, 6)
    )
        @eval function $va(
            ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
        )::foreign_t where {T}
            return $f(
                ld, PLREGTRY_LANG, PLREGTRY_WIN32, $([:(PL__t0 + $i) for i in 0:(n - 1)]...)
            )
        end
    end

    "`reg_close_key/1`."
    function pl_reg_close_key1_va(
        ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
    )::foreign_t where {T}
        return pl_reg_close_key(ld, PLREGTRY_WIN32, PL__t0)
    end

    "`win_flush_filetypes/0`."
    function pl_win_flush_filetypes0_va(
        ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
    )::foreign_t where {T}
        return win_flush_filetypes(PLREGTRY_WIN32)
    end

    # ORIGINAL (S13WIN0): the `PL_register_foreign` calls of `install_plregtry`, as the table src/pl-ext.jl binds.
    "The predicates `install_plregtry` registers."
    const plregtry_extension = (
        PL_extension("reg_subkeys", 2, pl_reg_subkeys2_va, PL_FA_VARARGS),
        PL_extension("reg_open_key", 4, pl_reg_open_key4_va, PL_FA_VARARGS),
        PL_extension("reg_close_key", 1, pl_reg_close_key1_va, PL_FA_VARARGS),
        PL_extension("reg_delete_key", 2, pl_reg_delete_key2_va, PL_FA_VARARGS),
        PL_extension("reg_value_names", 2, pl_reg_value_names2_va, PL_FA_VARARGS),
        PL_extension("reg_value", 3, pl_reg_value3_va, PL_FA_VARARGS),
        PL_extension("reg_set_value", 3, pl_reg_set_value3_va, PL_FA_VARARGS),
        PL_extension("reg_delete_value", 2, pl_reg_delete_value2_va, PL_FA_VARARGS),
        PL_extension("reg_flush", 1, pl_reg_flush1_va, PL_FA_VARARGS),
        PL_extension("reg_create_key", 6, pl_reg_create_key6_va, PL_FA_VARARGS),
        PL_extension("win_flush_filetypes", 0, pl_win_flush_filetypes0_va, PL_FA_VARARGS)
    )

    # PORT: plregtry.c install_plregtry
    # DIVERGES: binds the predicates into `m` at `_EXT_PLREGTRY_FIRST + k` (src/pl-ext.jl).
    "Register the predicates of `library(registry)` in the module `m` (plregtry.c)."
    function install_plregtry(
        gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
    )::Nothing where {T}
        for (k, e) in enumerate(plregtry_extension)
            bindForeign!(
                gd, ld, m, e.predicate_name, e.arity, _EXT_PLREGTRY_FIRST + k, e.flags
            )
        end
        return nothing
    end
    # ORIGINAL (S13WIN0): the rows of `static_extensions` (src/pl-load.jl) only a Windows build has.
    "The static extensions of a Windows build that no other system has."
    const _WINDOWS_EXTENSIONS = (("plregtry", install_plregtry),)
else
    "The predicates of plregtry.c: none, the plugin is built on Windows only."
    const plregtry_extension = ()
    "The static extensions of a Windows build that no other system has: none here."
    const _WINDOWS_EXTENSIONS = ()
end
