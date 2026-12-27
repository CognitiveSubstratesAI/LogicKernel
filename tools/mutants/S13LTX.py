# ORIGINAL: S13LTX's mutant list (packages/ltx2htm/psfile.jl). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
TARGETS = ["test/library/test_s13ltx_swipl.jl"]
_F = "packages/ltx2htm/psfile.jl"

MUTANTS = [
    dict(id='S13LTX-1 eps-type', file=_F, targets=TARGETS,
         old='_ps_substr(s, "EPSF") ? "eps" : "ps"',
         new='_ps_substr(s, "EPSF") ? "ps" : "eps"'),
    dict(id='S13LTX-2 substr', file=_F, targets=TARGETS,
         old='occursin(sub, line)',
         new='true'),
    dict(id='S13LTX-3 type-unify', file=_F, targets=TARGETS,
         old='PL_unify_atom_chars(ld, PL__t0 + 1, codeunits(type)) || return FFALSE',
         new='PL_unify_atom_chars(ld, PL__t0 + 1, codeunits(type))'),
    dict(id='S13LTX-4 percent-ws', file=_F, targets=TARGETS,
         old='Regex("^" * ws * "%" * ws * "%BoundingBox:"',
         new='Regex("^" * ws * "%%BoundingBox:"'),
    dict(id='S13LTX-5 num-ws', file=_F, targets=TARGETS,
         old='(ws * num)^4',
         new='(" " * num)^4'),
    dict(id='S13LTX-6 box-order', file=_F, targets=TARGETS,
         old='PL_FLOAT, box[1], PL_FLOAT, box[2]',
         new='PL_FLOAT, box[2], PL_FLOAT, box[1]'),
    dict(id='S13LTX-7 one-line', file=_F, targets=TARGETS,
         old='            s = _ps_fgets(fd)\n',
         new='            s = nothing\n'),
]
