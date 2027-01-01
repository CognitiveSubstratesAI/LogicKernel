# ORIGINAL: S13XRD6's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13XRD6.py - what the reading of xpce's evt, prg, rel, box, fmt, gnu, ari and unx repaired. NOT run.
T = "packages/xpce/test/test_%s.jl"
TE = [T % s for s in ("event", "gesture", "resizegesture", "clickgesture", "window")]
TF = [T % "iostream"]
TARGETS = TE + TF
P = "packages/xpce/src/"


def m(n, what, file, old, new, targets):
    return dict(id='S13XRD6-%s %s' % (n, what), file=P + file, old=old, new=new, targets=targets)


MUTANTS = [
    m('E1', 'x keeps the sign of -0.5', 'evt/event.jl', 'x[] = Float64(unsafe_trunc(Int, x[]))', 'x[] = trunc(x[])', TE),
    m('E2', 'y keeps its fraction', 'evt/event.jl', 'y[] = Float64(unsafe_trunc(Int, y[]))', 'y[] = y[]', TE),
    m('F1', 'a directory that cannot be expanded is /', 'unx/file.jl', '            l > 0 || continue\n', '            l != 0 || continue\n', TF),
]
