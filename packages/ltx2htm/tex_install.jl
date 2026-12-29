# UPSTREAM: swipl-devel packages/ltx2htm/tex.c @ 77513ddd5e38
# CLASS: code
# COPYRIGHT: Copyright (c)  1997-2023, University of Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# Port of swipl-devel packages/ltx2htm/tex.c (package pin b98007b7), its end: `install_tex`, which registers the thirteen predicates
# of the foreign library `tex`, sets the output context and calls `install_ps` (psfile.jl). The library is the static extension
# `tex` (src/pl-load.jl).
# NOT PORTED: `main` of tex.c, a test program under `#ifdef TEST`, which the package's build does not define.

# ORIGINAL (S13TEX4): the `PL_register_foreign` calls of `install_tex`, in their order, as the table src/pl-ext.jl binds.
"The predicates `install_tex` registers."
const tex_extension = (
    PL_extension("tex_tokens", 2, pl_tex_tokens2_va, PL_FA_VARARGS),
    PL_extension("tex_command_property", 3, pl_tex_command_property3_va, PL_FA_VARARGS),
    PL_extension("put_tex_token", 1, pl_put_tex_token1_va, PL_FA_VARARGS),
    PL_extension("put_html_token", 1, pl_put_html_token1_va, PL_FA_VARARGS),
    PL_extension("tex_debug", 2, pl_tex_debug2_va, PL_FA_VARARGS),
    PL_extension("tex_tell", 1, pl_tex_tell1_va, PL_FA_VARARGS),
    PL_extension("tex_told", 0, pl_tex_told0_va, PL_FA_VARARGS),
    PL_extension("tex_read_commands", 1, pl_tex_read_commands1_va, PL_FA_VARARGS),
    PL_extension("tex_declare", 1, pl_tex_declare1_va, PL_FA_VARARGS),
    PL_extension(
        "tex_environment_function", 2, pl_tex_environment_function2_va, PL_FA_VARARGS
    ),
    PL_extension("tex_command_function", 2, pl_tex_command_function2_va, PL_FA_VARARGS),
    PL_extension("tex_atom_to_tokens", 2, pl_tex_atom_to_tokens2_va, PL_FA_VARARGS),
    PL_extension("tex_emit_spaces", 2, pl_tex_emit_spaces2_va, PL_FA_VARARGS)
)

# PORT: tex.c install_tex
# DIVERGES: binds each predicate into `m` at `_EXT_TEX_FIRST + k` (src/pl-ext.jl); `ppctx` is the database's (GD.tex).
# The call of `initPrologConstants` is absent: the FUNCTOR_* and ATOM_* it fills are made where they are used
# (tex_build.jl). Observable: nothing.
"Register the predicates of the library `tex` in the module `m`, reset the output context and call `install_ps` (tex.c)."
function install_tex(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(tex_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_TEX_FIRST + k, e.flags)
    end

    ppctx = gd.tex.ppctx
    ppctx.envnesting = 0                        # separate predicate?
    ppctx.last_type = TEX_TOK_EOF
    ppctx.line_pos = 0
    ppctx.newlines = 0
    ppctx.spaces = 0
    ppctx.verbatim = 0                          # FALSE
    ppctx.left_margin = 0
    ppctx.right_margin = 72
    ppctx.fd = nothing                          # stdout

    install_ps(gd, ld, m)
    return nothing
end
