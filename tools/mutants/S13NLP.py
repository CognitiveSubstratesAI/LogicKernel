# ORIGINAL: S13NLP's mutant list — no swipl-devel counterpart.
# tools/mutants/S13NLP.py — packages/nlp (isub.c, pl-isub.c). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13nlp_swipl.jl"]
TARGETS = T
R = "packages/nlp/isub.jl"
P = "packages/nlp/pl-isub.jl"

MUTANTS = [
    dict(id='NLP-lower', file=R, targets=T,
         old='            s[q] = ccall(:towlower, Cuint, (Cuint,), c)\n',
         new='            s[q] = c\n'),
    dict(id='NLP-nodot', file=R, targets=T,
         old="        normalizeString(s1, UInt32('.'))\n",
         new=''),
    dict(id='NLP-empty', file=R, targets=T,
         old='    L1 == 0 && L2 == 0 && return 1.0\n',
         new='    L1 == 0 && L2 == 0 && return 0.0\n'),
    dict(id='NLP-thresh', file=R, targets=T,
         old='        if best > substring_threshold ',
         new='        if best >= substring_threshold '),
    dict(id='NLP-prefix', file=R, targets=T,
         old='min(4, common_prefix_len)',
         new='min(3, common_prefix_len)'),
    dict(id='NLP-hamacher', file=R, targets=T,
         old='    p = 0.6 ',
         new='    p = 1.0 '),
    dict(id='NLP-zeroone', file=R, targets=T,
         old='        return (result + 1) / 2\n',
         new='        return result\n'),
    dict(id='NLP-longest', file=R, targets=T,
         old='                    if k - i > best\n',
         new='                    if k - i >= best\n'),
    dict(id='NLP-cvtlist', file=P, targets=T,
         old='CVT_ATOMIC | CVT_LIST | CVT_EXCEPTION',
         new='CVT_ATOMIC | CVT_EXCEPTION'),
    dict(id='NLP-nul', file=P, targets=T,
         old='    n = something(findfirst(iszero, s), length(s) + 1) - 1\n',
         new='    n = length(s)\n'),
    dict(id='NLP-argorder', file=P, targets=T,
         old='    toptions = PL__t0 + 3\n    tsubstring_threshold = PL__t0 + 4\n',
         new='    toptions = PL__t0 + 4\n    tsubstring_threshold = PL__t0 + 3\n'),
]
