# ORIGINAL: S13LEAF3 — the rows of S13NLP on packages/nlp/isub.jl, against the white-box test. NOT RUN.
T = ["test/library/test_s13leaf3_isub.jl"]
TARGETS = T

MUTANTS = [
    dict(
        id='NLP-lower',
        file='packages/nlp/isub.jl',
        targets=T,
        old='            s[q] = ccall(:towlower, Cuint, (Cuint,), c)\n',
        new='            s[q] = c\n',
    ),
    dict(
        id='NLP-nodot',
        file='packages/nlp/isub.jl',
        targets=T,
        old="        normalizeString(s1, UInt32('.'))\n",
        new='',
    ),
    dict(
        id='NLP-empty',
        file='packages/nlp/isub.jl',
        targets=T,
        old='    L1 == 0 && L2 == 0 && return 1.0\n',
        new='    L1 == 0 && L2 == 0 && return 0.0\n',
    ),
    dict(
        id='NLP-thresh',
        file='packages/nlp/isub.jl',
        targets=T,
        old='        if best > substring_threshold ',
        new='        if best >= substring_threshold ',
    ),
    dict(
        id='NLP-prefix',
        file='packages/nlp/isub.jl',
        targets=T,
        old='min(4, common_prefix_len)',
        new='min(3, common_prefix_len)',
    ),
    dict(
        id='NLP-hamacher',
        file='packages/nlp/isub.jl',
        targets=T,
        old='    p = 0.6 ',
        new='    p = 1.0 ',
    ),
    dict(
        id='NLP-zeroone',
        file='packages/nlp/isub.jl',
        targets=T,
        old='        return (result + 1) / 2\n',
        new='        return result\n',
    ),
    dict(
        id='NLP-longest',
        file='packages/nlp/isub.jl',
        targets=T,
        old='                    if k - i > best\n',
        new='                    if k - i >= best\n',
    ),
]
