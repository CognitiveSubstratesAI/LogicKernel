# UPSTREAM: swipl-devel packages/jpl/src/main/c/jpl.c @ f225c2a78bc6
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2026, Paul Singleton
#
# S13JPLP12 (packages/jpl/src/main/c/jpl.c, lines 4964-5011): the registration table `predspecs` and `install`.
# The differences from upstream: (1) jpl.c is not compiled: the table's entries are Julia functions of the
# `PL_FA_VARARGS` form (upstream: flags 0, one C argument per Prolog argument), bound at
# `_EXT_JPL_FIRST + k` (src/pl-ext.jl). (2) `install` is found by name in the static extensions (src/pl-load.jl).
# NOT RUN.

# PORT: jpl.c predspecs as jpl_extension
# DIVERGES: (1)
"jpl.c's registration table."
const jpl_extension = (
    PL_extension(
        "jni_get_created_jvm_count", 1, jni_get_created_jvm_count_plc, PL_FA_VARARGS
    ),
    PL_extension("jni_ensure_jvm", 0, jni_ensure_jvm_plc, PL_FA_VARARGS),
    PL_extension("jni_tag_to_iref", 2, jni_tag_to_iref_plc, PL_FA_VARARGS),
    PL_extension("jni_hr_info", 4, jni_hr_info_plc, PL_FA_VARARGS),
    PL_extension("jni_hr_table", 1, jni_hr_table_plc, PL_FA_VARARGS),
    PL_extension(
        "jni_byte_buf_length_to_codes", 3, jni_byte_buf_length_to_codes_plc, PL_FA_VARARGS
    ),
    PL_extension("jni_param_put", 4, jni_param_put_plc, PL_FA_VARARGS),
    PL_extension("jni_alloc_buffer", 3, jni_alloc_buffer_plc, PL_FA_VARARGS),
    PL_extension("jni_free_buffer", 1, jni_free_buffer_plc, PL_FA_VARARGS),
    PL_extension("jni_fetch_buffer_value", 4, jni_fetch_buffer_value_plc, PL_FA_VARARGS),
    PL_extension("jni_stash_buffer_value", 4, jni_stash_buffer_value_plc, PL_FA_VARARGS),
    PL_extension("jni_void", 1, jni_void_0_plc, PL_FA_VARARGS),
    PL_extension("jni_void", 2, jni_void_1_plc, PL_FA_VARARGS),
    PL_extension("jni_void", 3, jni_void_2_plc, PL_FA_VARARGS),
    PL_extension("jni_void", 4, jni_void_3_plc, PL_FA_VARARGS),
    PL_extension("jni_void", 5, jni_void_4_plc, PL_FA_VARARGS),
    PL_extension("jni_func", 2, jni_func_0_plc, PL_FA_VARARGS),
    PL_extension("jni_func", 3, jni_func_1_plc, PL_FA_VARARGS),
    PL_extension("jni_func", 4, jni_func_2_plc, PL_FA_VARARGS),
    PL_extension("jni_func", 5, jni_func_3_plc, PL_FA_VARARGS),
    PL_extension("jni_func", 6, jni_func_4_plc, PL_FA_VARARGS),
    PL_extension("jpl_c_lib_version", 1, jpl_c_lib_version_1_plc, PL_FA_VARARGS),
    PL_extension("jpl_c_lib_version", 4, jpl_c_lib_version_4_plc, PL_FA_VARARGS),
    PL_extension("jni_term_to_jref", 2, jni_term_to_jref_plc, PL_FA_VARARGS),
    PL_extension("jni_jref_to_term", 2, jni_jref_to_term_plc, PL_FA_VARARGS),
    PL_extension(
        "jni_get_default_jvm_opts", 1, jni_get_default_jvm_opts_plc, PL_FA_VARARGS
    ),
    PL_extension(
        "jni_set_default_jvm_opts", 2, jni_set_default_jvm_opts_plc, PL_FA_VARARGS
    ),
    PL_extension("jni_get_actual_jvm_opts", 1, jni_get_actual_jvm_opts_plc, PL_FA_VARARGS)
)

# PORT: jpl.c install as install_jpl
# DIVERGES: (1), (2)
"Register the predicates of jpl.c in the module `m` (jpl.c `install`)."
function install_jpl(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(jpl_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_JPL_FIRST + k, e.flags)
    end
    return nothing
end
