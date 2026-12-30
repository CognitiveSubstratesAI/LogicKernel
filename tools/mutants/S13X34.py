# ORIGINAL: S13X34's mutant list — no swipl-devel counterpart.
# tools/mutants/S13X34.py — the mutation battery of packages/xpce/src/itf/ (host, hostdata, asfile, iostream, stub, console, rc) and of
# packages/xpce/swipl/interface.jl.
#   tools/mutate.sh run tools/mutants/S13X34.py packages/xpce/test/test_interface.jl
# The format is mutate_drive.py's.
SRC = "packages/xpce/"
TEST = "packages/xpce/test/test_"
FILES = {
    'P': ('swipl/interface.jl', ['interface']),
    'H': ('src/itf/host.jl', ['host']),
    'D': ('src/itf/hostdata.jl', ['hostdata', 'host', 'interface']),
    'F': ('src/itf/asfile.jl', ['asfile', 'interface']),
    'I': ('src/itf/iostream.jl', ['iostream']),
    'U': ('src/itf/stub.jl', ['stub']),
    'C': ('src/itf/console.jl', ['stub']),
}
TARGETS = sorted({TEST + t + '.jl' for _, ts in FILES.values() for t in ts})


def _m(id, old, new):
    file, tests = FILES[id[0]]
    return dict(id=id, file=SRC + file, targets=[TEST + t + '.jl' for t in tests], old=old, new=new)


MUTANTS = [
    _m('P1 a send error has the context of get', 'if g.flags & PCE_GF_SEND != 0\n            return PL_cons', 'if g.flags & PCE_GF_SEND == 0\n            return PL_cons'),
    _m('P2 an unbound term is a type error', '        PL_is_variable(ld, v) && @goto ex_instantiation\n\n        PL_put_atom(ld, a1, args[1]::T)\n        if !PL_cons_functor(ld, a1, K.FUNCTOR_pce1, a1) ||\n            !PL_cons_functor(ld, err, K.FUNCTOR_type_error2', '        PL_put_atom(ld, a1, args[1]::T)\n        if !PL_cons_functor(ld, a1, K.FUNCTOR_pce1, a1) ||\n                !PL_cons_functor(ld, err, K.FUNCTOR_type_error2'),
    _m('P3 a freed object is still denoted', 'is_pce_blob(ld, t, o) && o[] !== nothing && pceExistsObject(o[]) != 0', 'is_pce_blob(ld, t, o) && o[] !== nothing'),
    _m('P4 a freed object is written as one', '    if pceExistsObject(obj) == 0\n        return Sfprintf', '    if false\n        return Sfprintf'),
    _m('P5 a name is written as a blob', 'pceToCReference(obj, value) != PCE_ASSOC && return unifyBlobRef(ld, t, obj)', 'return unifyBlobRef(ld, t, obj)'),
    _m('P6 every list is a code_vector', '            classname = NAME_chain\n', '            classname = NAME_codeVector\n'),
    _m('P7 no vector from a list', '            classname = NAME_vector\n', '            classname = NAME_codeVector\n'),
    _m('P8 new/2 accepts an integer', '            new && @goto type_error\n\n            return cToPceInteger(i)', '            return cToPceInteger(i)'),
    _m('P9 new/2 accepts a float', '            new && @goto type_error                         # not an object: new(X, 3.5)\n', ''),
    _m('P10 the arity is not compared', '(name != pname || arity != parity) && return false', 'name != pname && return false'),
    _m('P11 the name is not compared', '(name != pname || arity != parity) && return false', 'arity != parity && return false'),
    _m('P12 no Name := Value', 'if PL_is_functor(ld, t, K.ATOM_assign, 2)   # Name := Value', 'if false'),
    _m('P13 no conversion of an argument', '            put_object(ld, t, obj2)\n            return true\n        end\n\n        return pceSetErrorGoal(g, PCE_ERR_ARGTYPE, obj)', '            put_object(ld, t, obj)\n            return true\n        end\n\n        return pceSetErrorGoal(g, PCE_ERR_ARGTYPE, obj)'),
    _m('P14 a class that is none is let through', '        if !get_pce_class(ld, cl, class)\n', '        if !get_pce_class(ld, cl, class) && false\n'),
    _m('P15 the error of xpce is lost', '        rval = ThrowException(ld, EX_GOAL, goal, rec, msg)\n', '        rval = false\n'),
    _m('P16 the answer is not unified', '                        rval = unifyObject(ld, ret, goal.rval, false)\n', ''),
    _m('P17 a freed handle is an error to free', '        obj[] === nothing && return true        # already released\n', '        obj[] === nothing && return false\n'),
    _m('P18 the list stays open', '    return rc && PL_unify_nil(ld, tail)\n', '    return rc\n'),
    _m('P19 the last element leaves a choice', '            if at_end\n                free_snapshot(snap, id)\n', '            if false\n                free_snapshot(snap, id)\n'),
    _m('P20 every answer is a new entry', '    id != 0 && return id\n    return @lock S.lock begin\n        S.last_snapshot', '    return @lock S.lock begin\n        S.last_snapshot'),
    _m('P21 @prolog answers before the install', '    goal = 0\n\n    S_pl2xpce.pce_initialised || return false\n', '    goal = 0\n\n'),
    _m('P22 the context module is user', '        mname !== nothing && return ModuleFromAtom(ld, mname)\n', ''),
    _m('P23 a waiting exception is lost', '    saved != 0 && PL_exception(ld, 0) == 0 && PL_raise_exception(ld, saved)\n', ''),
    _m('P24 a new exception is replaced', 'saved != 0 && PL_exception(ld, 0) == 0 && PL_raise_exception', 'saved != 0 && PL_raise_exception'),
    _m('P25 a name is no term', '            PL_put_atom(ld, t2, a)\n        else\n            return FAIL', '            return FAIL\n        else\n            return FAIL'),
    _m('P26 write does not cut off', 'flags = PCE_WRONLY | PCE_TRUNC', 'flags = PCE_WRONLY'),
    _m('P27 append writes at the start', 'flags = PCE_WRONLY | PCE_APPEND', 'flags = PCE_WRONLY'),
    _m('P28 a text stream is no text', '            s.flags |= SIO_TEXT\n', ''),
    _m('P29 the vertex is not white', 'f[o + 2] = f[o + 3] = f[o + 4] = f[o + 5] = 1.0f0', 'f[o + 2] = f[o + 3] = f[o + 4] = f[o + 5] = 0.0f0'),
    _m('P30 u and v are colours', 'at = (0, 1, 6, 7)', 'at = (0, 1, 2, 3)'),
    _m('P31 a component of 256', 'value::Int > 255', 'value::Int > 256'),
    _m('P32 a colour of 33 bits', 'if d < 0 || d > Float64(0xffffffff)', 'if d < 0'),
    _m('P33 the buffer grows by one', 'size = b.size != 0 ? b.size * 2 : 1024', 'size = index + 1'),
    _m('P34 the exit function gets no status', '    callField(Int, f, Int(rc))\n', '    callField(Int, f, 0)\n'),
    _m('P35 the second call of pce_init starts again', '        S.initialised = true\n', ''),
    _m('U1 an action that is not there succeeds', '            action, host_action_names[action + 1]\n        )\n        rval = PCE_FAIL\n', '            action, host_action_names[action + 1]\n        )\n'),
    _m('U2 halt has another status', 'exit(isempty(args) ? 1 : args[1])', 'exit(0)'),
    _m('U3 an unknown action succeeds', 'Cprintf("Unknown action request from PCE: %d\\n", action)\n        rval = PCE_FAIL', 'Cprintf("Unknown action request from PCE: %d\\n", action)'),
    _m('U4 the check succeeds', '    elseif action == HOST_CHECK_INTERRUPT\n        return PCE_FAIL', '    elseif action == HOST_CHECK_INTERRUPT\n        return PCE_SUCCEED'),
    _m('C1 one byte too many', 'while n < size - 1 && !eof(in_)', 'while n < size && !eof(in_)'),
    _m('C2 the newline does not end a line', "        line[n] == UInt8('\\n') && break\n", ''),
    _m('C3 the end is an empty line', '    n == 0 && size > 1 && return nothing\n', ''),
    _m('F1 append writes at the point', 'h.flags & PCE_APPEND != 0 ? DEFAULT : toInt(h.point)', 'toInt(h.point)'),
    _m('F2 the point stays', '            h.point += h.my_flags & MY_ISSTREAM != 0 ? size : div(size, sizeof(Cwchar_t))\n        end\n        doneScratch', '        end\n        doneScratch'),
    _m('F3 truncation is not asked for', 'if flags & PCE_TRUNC != 0', 'if false'),
    _m('F4 an object that cannot be read is opened', '        if !hasGetMethodObject(obj, NAME_readAsFile)\n', '        if false\n'),
    _m('F5 the handle stays after the close', '        S.handles[handle + 1] = nothing\n', ''),
    _m('H1 the call back is not used', '    if h.callBack == ON\n', '    if false\n'),
    _m('H2 a get while there is no call back', '    if h.callBack == OFF\n', '    if false\n'),
    _m('D1 an answer is not kept', '    if flags & PCE_ANSWER != 0\n', '    if false\n'),
    _m('D2 any object is host data', '    if isHostData(hd)\n', '    if true\n'),
    _m('D3 a referred one is unlinked', '    if refsObject(hd) == 0\n', '    if true\n'),
    _m('I1 seek from the start is from here', 'if whence == SIO_SEEK_SET', 'if false'),
    _m('I2 no byte order mark for a binary file', "if !occursin('b', mode)", 'if true'),
]
