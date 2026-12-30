# ORIGINAL: S13XRD9's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13XRD9.py - what the reading of xpce's sdl (first half) repaired. NOT run.
T = "packages/xpce/test/test_%s.jl"
TD = [T % s for s in ("sdldraw",)]
TARGETS = TD
P = "packages/xpce/src/"


def m(n, what, file, old, new, targets):
    return dict(id='S13XRD9-%s %s' % (n, what), file=P + file, old=old, new=new, targets=targets)


MUTANTS = [
    m('D1', "r_3d_segments' debug text says lines", 'sdl/sdldraw.jl', 'Drawing %d segments with', 'Drawing %d lines with', TD),
]
