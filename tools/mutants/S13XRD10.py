# ORIGINAL: S13XRD10's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13XRD10.py - what the reading of xpce's sdl directory (second half) repaired. NOT run.
T = "packages/xpce/test/test_%s.jl"
TM = [T % 'sdlmenu', T % 'sdltray']
TA = [T % 'sdlaudio']
TARGETS = TM + TA
P = "packages/xpce/src/sdl/"


def m(n, what, file, old, new, targets):
    return dict(id='S13XRD10-%s %s' % (n, what), file=P + file, old=old, new=new, targets=targets)


MUTANTS = [
    m('M1', 'a text for SDL keeps its zero character', 'sdlmenu.jl', "String(first(eachsplit(s, '\\0')))", 's', TM),
    m('A1', 'a decoder message is cut at a character', 'sdlaudio.jl', 'String(codeunits(s)[1:(size - 1)])', 's[1:thisind(s, size - 1)]', TA),
]
