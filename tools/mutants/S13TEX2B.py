# ORIGINAL: S13TEX2B's mutant list (packages/ltx2htm/tex_build.jl). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
TARGETS = ["test/library/test_s13tex2b_swipl.jl"]
_F = "packages/ltx2htm/tex_build.jl"

MUTANTS = [
    dict(id='S13TEX2B-1 space-after-word', file=_F, targets=TARGETS,
         old='ctx.prev_type1 != TEX_TOK_WORD || t.type != TEX_TOK_WORD',
         new='ctx.prev_type1 != TEX_TOK_WORD && t.type != TEX_TOK_WORD'),
    dict(id='S13TEX2B-2 newline-atom', file=_F, targets=TARGETS,
         old='ctx.prev_type0 == TEX_TOK_SPACE ? " " : "\\n"',
         new='ctx.prev_type0 == TEX_TOK_SPACE ? " " : " "'),
    dict(id='S13TEX2B-3 pop-keeps-depth', file=_F, targets=TARGETS,
         old='        ctx.envnesting -= 1\n',
         new=''),
    dict(id='S13TEX2B-4 optional-missing', file=_F, targets=TARGETS,
         old='rc = PL_unify_atom(ld, tmp, mk_nil(T))',
         new='rc = PL_unify_atom(ld, tmp, mk_sym(T, Symbol("[]")))'),
    dict(id='S13TEX2B-5 env-star', file=_F, targets=TARGETS,
         old='if (e.environment.flags & TEX_CMD_MODIFY) != 0',
         new='if (e.flags & TEX_CMD_MODIFY) != 0'),
    dict(id='S13TEX2B-6 cmd-no-args', file=_F, targets=TARGETS,
         old='elseif g.command.arg_count == 0\n            rc = PL_unify_term(\n                gd, ld, ctx.head,',
         new='elseif g.command.arg_count < 0\n            rc = PL_unify_term(\n                gd, ld, ctx.head,'),
    dict(id='S13TEX2B-7 group-nesting-limit', file=_F, targets=TARGETS,
         old='        if ctx.envnesting >= TEX_MAXENVNESTING\n            _tex_error(ld, TEX_ERR_ENV_NESTING, _tex_texfile(ld), _tex_texline(ld))\n        end\n        ctx.envnesting += 1\n        ctx.stack[ctx.envnesting] = ctx.list\n        ctx.list = PL_copy_term_ref',
         new='        ctx.envnesting += 1\n        ctx.stack[ctx.envnesting] = ctx.list\n        ctx.list = PL_copy_term_ref'),
]
