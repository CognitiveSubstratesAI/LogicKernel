# ORIGINAL: S13LEAF7 — packages/pcre/pcre4pl_types.jl against its white-box test. NOT RUN.
T = ["test/library/test_s13leaf7_pcre4pl_types.jl"]
TARGETS = T
F = 'packages/pcre/pcre4pl_types.jl'

MUTANTS = [
    dict(id='PCRE-seen', file=F, targets=T,
         old='re_options_flags() = re_options_flags(UInt32(0), UInt32(0))\n',
         new='re_options_flags() = re_options_flags(UInt32(1), UInt32(0))\n'),
    dict(id='PCRE-range', file=F, targets=T,
         old='const CAP_RANGE = 7\n', new='const CAP_RANGE = 8\n'),
    dict(id='PCRE-how', file=F, targets=T,
         old='re_cap_how() = re_cap_how(nothing, CAP_DEFAULT)\n', new='re_cap_how() = re_cap_how(nothing, CAP_STRING)\n'),
]
