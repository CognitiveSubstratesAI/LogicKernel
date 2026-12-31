# ORIGINAL: S13XRED3's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13XRED3.py - what step S13XRED3 changed in behaviour after xpce's first run on GitHub. The types given to values
# (`wfr`, `valInt(...)::Int`) and the calls of CloseHandle written out change no answer: no row.
TH = ["packages/xpce/test/test_h.jl"]
TARGETS = TH
H = "packages/xpce/src/h/objects.jl"


def m(n, what, file, old, new, targets):
    return dict(id='S13XRED3-%s %s' % (n, what), file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m('A1', 'a view of another element type is converted to the argument vector', H, '        no_conversion(AbstractVector{PceAny}, x)\n', '        x isa Array ? no_conversion(AbstractVector{PceAny}, x) : cast_argument(AbstractVector{PceAny}, x)\n', TH),
]
