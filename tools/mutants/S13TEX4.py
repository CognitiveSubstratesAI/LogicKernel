# ORIGINAL: S13TEX4's mutant list: install_tex (packages/ltx2htm/tex_install.jl) and the paths of tex_build.jl that the
# rows of test_s13tex4_swipl reach through the parser. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
TARGETS = ["test/library/test_s13tex4_swipl.jl", "test/library/test_s13tex2b_swipl.jl"]
_I = "packages/ltx2htm/tex_install.jl"
_B = "packages/ltx2htm/tex_build.jl"

MUTANTS = [
    dict(id='S13TEX4-1 no-install-ps', file=_I, targets=TARGETS,
         old='    install_ps(gd, ld, m)\n',
         new=''),
    dict(id='S13TEX4-2 swapped-function', file=_I, targets=TARGETS,
         old='"tex_command_function", 2, pl_tex_command_function2_va',
         new='"tex_command_function", 2, pl_tex_environment_function2_va'),
    dict(id='S13TEX4-3 dropped-predicate', file=_I, targets=TARGETS,
         old='    PL_extension("tex_told", 0, pl_tex_told0_va, PL_FA_VARARGS),\n',
         new='    PL_extension("tex_tolt", 0, pl_tex_told0_va, PL_FA_VARARGS),\n'),
    dict(id='S13TEX4-4 text-argument-raw', file=_B, targets=TARGETS,
         old='        else\n            if (argspec[ga].flags & TEX_CA_TEXT) != 0\n',
         new='        else\n            if (argspec[ga].flags & TEX_CA_TEXT) == 99\n'),
    dict(id='S13TEX4-5 optional-absent', file=_B, targets=TARGETS,
         old='                rc = PL_unify_atom(ld, tmp, mk_nil(T))\n',
         new='                rc = PL_unify_atom(ld, tmp, mk_sym(T, :none))\n'),
    dict(id='S13TEX4-6 prolog-modify', file=_B, targets=TARGETS,
         old='? "*" : "-"))\n    p = PL_predicate',
         new='? "-" : "*"))\n    p = PL_predicate'),
    dict(id='S13TEX4-7 prolog-no-arguments', file=_B, targets=TARGETS,
         old='    elseif g.command.arg_count == 0\n        rc = PL_unify_term(\n            gd, ld, t0,\n',
         new='    elseif g.command.arg_count == 1\n        rc = PL_unify_term(\n            gd, ld, t0,\n'),
    dict(id='S13TEX4-8 absent-file', file=_B, targets=TARGETS,
         old='    _tex_parseTeXFile(ld, fname, _tex_build_list, ctx)\n    return FTRUE\n',
         new='    ok = _tex_parseTeXFile(ld, fname, _tex_build_list, ctx)\n    return ok ? FTRUE : FFALSE\n'),
]
