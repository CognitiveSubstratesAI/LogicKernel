# ORIGINAL: S13X00C's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13X00C.py - xpce's ker/object.jl and h/. NOT run. No target needs a started xpce.
TO = ["packages/xpce/test/test_object.jl"]
TH = ["packages/xpce/test/test_h.jl"]
TARGETS = TO + TH
O = "packages/xpce/src/ker/object.jl"


def m(n, what, file, old, new, targets):
    return dict(id='S13X00C-%s %s' % (n, what), file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m('O1', 'assignField counts an unchanged value', O, '    if old === value                                   # no change\n        return nothing\n    end\n', '', TO),
    m('O2', 'assignField counts a protected value', O, 'if isObject(value) && !isProtectedObj(value)\n        addRefObject(inst, value)', 'if isObject(value)\n        addRefObject(inst, value)', TO),
    m('O3', 'assignField keeps the old reference', O, 'if isObject(old) && !isProtectedObj(old)\n        delRefObject(inst, old)', 'if false\n        delRefObject(inst, old)', TO),
    m('O4', 'assignField tells no inspector', O, '    if onFlag(inst, F_INSPECT)\n        callSend(classOfObject(inst).changedFunction::SendFunc, inst, field)', '    if false\n        callSend(classOfObject(inst).changedFunction::SendFunc, inst, field)', TO),
    m('O5', 'addRefObject forgets the boot', O, 'if GD.inBoot || classOfObject(from).un_answer == ON', 'if classOfObject(from).un_answer == ON', TO),
    m('O6', 'delRefObject frees a locked object', O, 'noRefsObj(to) && !onFlag(to, F_LOCKED | F_PROTECTED | F_ANSWER)', 'noRefsObj(to)', TO),
    m('O7', 'unreferencedObject does not count', O, '            GD.deferredUnalloced -= 1\n', '', TO),
    m('O8', 'unreferencedObject has one error', O, 'errorPce(GD.PCE, NAME_negativeRefCountInCreate, i)', 'errorPce(GD.PCE, NAME_negativeRefCount, i)', TO),
    m('O9', 'freeObject frees a protected object', O, '    if isProtectedObj(inst)                            # cannot be freed\n        return FAIL\n    end\n', '', TO),
    m('O10', 'freeObject keeps the lock', O, '    unlockObj(inst)                                    # release possible lock\n', '', TO),
    m('O11', 'freeObject keeps the name', O, '    if onFlag(obj, F_ASSOC)\n        deleteAssoc(inst)                              # delete name association', '    if false\n        deleteAssoc(inst)                              # delete name association', TO),
    m('O12', 'freeObject does not count the deferred', O, '        GD.deferredUnalloced += 1\n', '', TO),
    m('O13', 'unlinkHypersObject takes one side only', O, '                    sendv(h, NAME_unlinkTo, 0, PceAny[])\n', '                    sendv(h, NAME_unlinkFrom, 0, PceAny[])\n', TO),
    m('O14', 'unlinkHypersObject keeps the table row', O, '        deleteHashTable(GD.ObjectHyperTable, obj)\n    end\nend\n\n# PORT: object.c unlinkObject\n', '    end\nend\n\n# PORT: object.c unlinkObject\n', TO),
    m('O15', 'updateConstraintsObject does not lock', O, '            lockConstraint(cell.value, obj)\n        end\n        @for_cell cell constraints begin\n            executeConstraint', '        end\n        @for_cell cell constraints begin\n            executeConstraint', TO),
    m('O16', 'errorObjectv shows an ignored error', O, '    if e.kind == NAME_ignored\n        return FAIL\n    end\n\n    @assign GD.PCE last_error e.id', '    @assign GD.PCE last_error e.id', TO),
    m('O17', 'errorObjectv does not pass a goal that catches', O, 'if g.flags & PCE_GF_CATCH != 0\n                    g.flags |= PCE_GF_THROW', 'if false\n                    g.flags |= PCE_GF_THROW', TO),
    m('O18', 'sendSubObject takes any receiver', O, '    if obj == orec\n        return sendv(obj, selector, argc, argv)', '    if true\n        return sendv(obj, selector, argc, argv)', TO),
    m('H1', 'EQ is reversed', 'packages/xpce/src/h/kernel.jl', 'EQ(a, b)::Bool = rawptr(a) === rawptr(b)', 'EQ(a, b)::Bool = rawptr(a) !== rawptr(b)', TH + TO),
    m('H2', 'isFunction ignores the flag', 'packages/xpce/src/h/kernel.jl', 'isFunction(obj)::Bool = isObject(obj) && onFlag(obj, F_ACTIVE)', 'isFunction(obj)::Bool = isObject(obj)', TH + TO),
]
