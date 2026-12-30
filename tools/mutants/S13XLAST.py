# ORIGINAL: S13XLAST's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13XLAST.py - the pieces of xpce's C that waited for the upload scan's words. NOT run.
TARGETS = ["packages/xpce/test/test_socket.jl"]
D = "packages/xpce/src/ker/debug.jl"
S = "packages/xpce/src/ker/self.jl"
K = "packages/xpce/src/unx/socket.jl"


def m(n, what, file, old, new, targets):
    return dict(id='S13XLAST-%s %s' % (n, what), file=file, old=old, new=new, targets=targets)

C = "packages/xpce/src/ker/declarations.jl"

MUTANTS = [
    m('D1', 'signal 11 has no text', D, 'msg = "Segmentation violation"\n', 'msg = string(sig)\n', TARGETS),
    m('S1', 'the row has another selector', S, 'NAME_crash, 0, nothing, crashPce,', 'NAME_fail, 0, nothing, crashPce,', TARGETS),
    m('S2', 'the method fails instead', S, 'error("Segmentation violation")', 'return FAIL', TARGETS),
    m('K1', 'the row of 10053 has another number', K, '(10053, "Software', '(10059, "Software', TARGETS),
    m('C1', "class line has another summary", C, '"Line segment"\n', '"Line"\n', TARGETS),
]
