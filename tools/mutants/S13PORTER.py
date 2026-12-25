# ORIGINAL: S13NLP2's mutant list — no swipl-devel counterpart.
# tools/mutants/S13PORTER.py — packages/nlp/porter_stem.jl. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13porter_swipl.jl"]
TARGETS = T
R = "packages/nlp/porter_stem.jl"

MUTANTS = [
    dict(id='PORTER-vowel', file=R, targets=T,
         old='    for i in (vs.k0):(vs.j)\n        !cons(i, vs) && return true\n',
         new='    for i in (vs.k0):(vs.j)\n        cons(i, vs) && return true\n'),
    dict(id='PORTER-mcount', file=R, targets=T,
         old='        n += 1\n        while true\n',
         new='        while true\n'),
    dict(id='PORTER-cvc-wxy', file=R, targets=T,
         old="    (ch == UInt8('w') || ch == UInt8('x') || ch == UInt8('y')) && return false\n",
         new=''),
    dict(id='PORTER-short', file=R, targets=T,
         old='    vs.k <= vs.k0 + 1 && return vs.k                               # DEPARTURE\n',
         new=''),
    dict(id='PORTER-bli', file=R, targets=T,
         old='r("ble", vs)\n        elseif ends("alli", vs)',
         new='r("bl", vs)\n        elseif ends("alli", vs)'),
    dict(id='PORTER-ion', file=R, targets=T,
         old='(\n                ends("ion", vs) && vs.j > 0 &&',
         new='(ends("ion", vs) && vs.j > 99 &&'),
    dict(id='PORTER-step5', file=R, targets=T,
         old='        if a > 1 || (a == 1 && !cvc(vs.k - 1, vs))\n',
         new='        if a > 1\n'),
    dict(id='PORTER-lower', file=R, targets=T,
         old='        s[i] = ccall(:tolower, Cint, (Cint,), reinterpret(Int8, f[i])) % UInt8\n',
         new='        s[i] = f[i]\n'),
    dict(id='PORTER-nochange', file=R, targets=T,
         old='    changes == 0 && return -to                                     # no change: negative\n',
         new=''),
    dict(id='PORTER-unacc-tab', file=R, targets=T,
         old='c < 192 ? nothing',
         new='c < 193 ? nothing'),
    dict(id='PORTER-punct', file=R, targets=T,
         old='    type == TOK_PUNCT && return true\n',
         new=''),
]
