# ORIGINAL: S13XSEND's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13XSEND.py - the calls through xpce's function pointers (h/kernel.jl callSend, callGet), and the source lines of
# @pce's two methods (h/objects.jl). NOT run.
TH = ["packages/xpce/test/test_h.jl"]
TP = ["packages/xpce/test/test_%s.jl" % s for s in ("passing", "inline", "name", "sendmethod", "getmethod")]
TARGETS = TH + TP
K = "packages/xpce/src/h/kernel.jl"
O = "packages/xpce/src/h/objects.jl"


def m(n, what, old, new, targets, file=K):
    return dict(id='S13XSEND-%s %s' % (n, what), file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m('W1', 'callSend is a plain call: the methods of its caller\'s world', 'Base.invokelatest(fp.f, args...)::Bool', 'fp.f(args...)::Bool', TH + TP),
    m('W2', 'callGet is a plain call: the methods of its caller\'s world', '_get_result(\n    Base.invokelatest(fp.f, args...)\n)', '_get_result(\n    fp.f(args...)\n)', TH + TP),
    m('R1', 'a view is no result of a get method', '    v isa PcePtr && return getfield(v, :o)::instance\n', '', TH + TP),
    m('R2', 'a pointer gets a new record each time', '    known === nothing || return known::instance\n', '', TH),
    # equivalent: packages/xpce/src/h/objects.jl:364 puts `__source__` before this same body, and a method's file is the first one
    dict(m('L1', 'the first method of a void function names no file', 'Expr(:block, __source__, body, :(return nothing))', 'Expr(:block, body, :(return nothing))', TH, O),
         equivalent='h/objects.jl:364 prepends __source__ to the same body: the method names the definition file either way'),
    m('L2', 'the converting method names the macro', 'Expr(:block, __source__, metas..., :($f($(conv...))))', 'Expr(:block, metas..., :($f($(conv...))))', TH, O),
]
