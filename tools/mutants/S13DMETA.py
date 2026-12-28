# ORIGINAL: S13NLP3's mutant list — no swipl-devel counterpart.
# tools/mutants/S13DMETA.py — packages/nlp/double_metaphone.jl. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13dmeta_swipl.jl"]
TARGETS = T
P = "packages/nlp/double_metaphone.jl"

MUTANTS = [
    dict(id='DMETA-upper', file=P, targets=T,
         old='        s.str[i] = ccall(:toupper, Cint, (Cint,), c) % UInt8\n',
         new='        s.str[i] = c\n'),
    dict(id='DMETA-vowely', file=P, targets=T,
         old="c == UInt8('U') || c == UInt8('Y')\nend\n",
         new="c == UInt8('U')\nend\n"),
    dict(id='DMETA-slavo', file=P, targets=T,
         old='    else\n        return false\n    end\nend\n\n# PORT: double_metaphone.c GetAt\n',
         new='    else\n        return true\n    end\nend\n\n# PORT: double_metaphone.c GetAt\n'),
    dict(id='DMETA-silent', file=P, targets=T,
         old='    if StringAt(original, 0, 2, "GN", "KN", "PN", "WR", "PS", "")\n',
         new='    if StringAt(original, 0, 2, "GN", "KN", "PN", "WR", "")\n'),
    dict(id='DMETA-x', file=P, targets=T,
         old='        MetaphAdd(primary, "S")         # \'Z\' maps to \'S\'\n',
         new='        MetaphAdd(primary, "KS")\n'),
    dict(id='DMETA-loop', file=P, targets=T,
         old='    while (primary.length < 4) || (secondary.length < 4)\n',
         new='    while (primary.length < 4) && (secondary.length < 4)\n'),
    dict(id='DMETA-cut', file=P, targets=T,
         old='        SetAt(secondary, 4, 0x00)\n',
         new='        SetAt(secondary, 5, 0x00)\n'),
    dict(id='DMETA-strncmp', file=P, targets=T,
         old='        for i in 0:(len - 1)\n',
         new='        for i in 0:(len - 2)\n'),
    dict(id='DMETA-getat', file=P, targets=T,
         old='    return Int(s.str[pos + 1])\n',
         new='    return Int(s.str[pos + 1] & 0x7f)\n'),
    dict(id='DMETA-cvtlist', file=P, targets=T,
         old='CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION',
         new='CVT_ATOM | CVT_STRING | CVT_EXCEPTION'),
    dict(id='DMETA-nul', file=P, targets=T,
         old='        result = DoubleMetaphone(_dmeta_cstring(str))\n',
         new='        result = DoubleMetaphone(Vector{UInt8}(str))\n'),
    dict(id='DMETA-order', file=P, targets=T,
         old='        if PL_unify_chars(ld, prim, flags, -1, result[1]) &&\n',
         new='        if PL_unify_chars(ld, prim, flags, -1, result[2]) &&\n'),
    dict(id='DMETA-sec', file=P, targets=T,
         old='(sec == 0 || PL_unify_chars(ld, sec, flags, -1, result[2]))',
         new='(sec == 0 || PL_unify_chars(ld, sec, flags, -1, result[1]))'),
]
