# ORIGINAL: S13TEX2A's mutant list (packages/ltx2htm/tex_parse.jl). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
TARGETS = ["test/library/test_s13tex2a_swipl.jl"]
_F = "packages/ltx2htm/tex_parse.jl"

MUTANTS = [
    dict(id='S13TEX2A-1 group-space', file=_F, targets=TARGETS,
         old="                c = Int(' ')\n            elseif cls == _TEX_EF\n                _tex_error(\n",
         new="                c = Int('_')\n            elseif cls == _TEX_EF\n                _tex_error(\n"),
    dict(id='S13TEX2A-2 argument-size', file=_F, targets=TARGETS,
         old='    c = _tex_mygetc(fd)\n    sz = size\n    buf = UInt8[]\n',
         new='    c = _tex_mygetc(fd)\n    sz = size + 1\n    buf = UInt8[]\n'),
    dict(id='S13TEX2A-3 modify-star', file=_F, targets=TARGETS,
         old='gflags |= TEX_CMD_MODIFY',
         new='gflags |= 0'),
    dict(id='S13TEX2A-4 noskipblank', file=_F, targets=TARGETS,
         old='flags |= TEX_F_NOSKIPBLANK\n',
         new='flags |= 0\n'),
    dict(id='S13TEX2A-5 env-star', file=_F, targets=TARGETS,
         old='eflags |= TEX_CMD_MODIFY',
         new='eflags |= 0'),
    dict(id='S13TEX2A-6 math-env', file=_F, targets=TARGETS,
         old='t = _tex_new_token(TEX_TOK_MATH_ENV)',
         new='t = _tex_new_token(TEX_TOK_MATH)'),
    dict(id='S13TEX2A-7 par', file=_F, targets=TARGETS,
         old='type = if lines >= 2\n                TEX_TOK_PAR',
         new='type = if lines >= 3\n                TEX_TOK_PAR'),
    dict(id='S13TEX2A-8 quote-in-word', file=_F, targets=TARGETS,
         old='_tex_isalnum(c2) || break',
         new='break'),
    dict(id='S13TEX2A-9 empty-brackets', file=_F, targets=TARGETS,
         old='word == "[]" ? "\\\\[]" : word',
         new='word'),
]
