# ORIGINAL: S13XRD7's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13XRD7.py - what the reading of xpce's gra, men and win repaired. NOT run.
T = "packages/xpce/test/test_%s.jl"
TF = [T % s for s in ("sdlframe", "graphical")]
TARGETS = TF
P = "packages/xpce/src/"


def m(n, what, file, old, new, targets):
    return dict(id='S13XRD7-%s %s' % (n, what), file=P + file, old=old, new=new, targets=targets)


MUTANTS = [
    m('G1', 'the frame offset is added in double precision', 'gra/graphical.jl', '\n        fox, foy = Ref(0.0f0), Ref(0.0f0)', '\n        fox, foy = Ref(0.0), Ref(0.0)', TF),
]
