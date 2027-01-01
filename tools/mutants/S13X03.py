#!/usr/bin/env python3
# tools/mutants/S13X03.py - xpce package X03 (packages/xpce/src/ker: classvar, variable, declarations, conversion, goodies,
# global). The module loads only when all of packages/xpce is there. NOT RUN (edit-only).
D = "packages/xpce/test/"
CV = D + "test_classvar.jl"
VA = D + "test_variable.jl"
DE = D + "test_declarations.jl"
CO = D + "test_conversion.jl"
GO = D + "test_goodies.jl"
GL = D + "test_global.jl"
TARGETS = [CV, VA, DE, CO, GO, GL]
S = "packages/xpce/src/ker/"


def m(i, file, old, new, targets):
    return dict(id=i, file=S + file, targets=targets, old=old, new=new)


MUTANTS = [
    m('S13X03-1 class_match does not count the levels (KILL class_match, the Defaults file)', "classvar.jl",
      '        ok -= 1\n', '', [CV]),
    m('S13X03-2 matchword takes a longer word (KILL matchword)', "classvar.jl",
      'if i > ncodeunits(m) && isspace_classvar(line[s])', 'if i > ncodeunits(m)', [CV]),
    m('S13X03-3 a continued line loses the blank for its `\\` (KILL the Defaults file: bar baz)', "classvar.jl",
      "isempty(buf) || (buf[end] = UInt8(' '))", "isempty(buf) || pop!(buf)", [CV]),
    m('S13X03-4 `*` counts for every caller (KILL the Defaults file: foo_x03, false)', "classvar.jl",
      'if accept_default && cname == S_classvar.name_star', 'if cname == S_classvar.name_star', [CV]),
    m('S13X03-5 the last row wins, not the best (KILL the Defaults file: pen_x03 of box)', "classvar.jl",
      'if ok != 0 && ok >= bestok', 'if ok != 0', [CV]),
    m('S13X03-6 setting an inherited class variable changes the super-class (KILL attach, inherit and set)', "classvar.jl",
      '        if cv.context != cl\n', '        if false\n', [CV]),
    m('S13X03-7 cloneStyle keeps the old flags (KILL clone and save style)', "variable.jl",
      '    clearDFlag(var, D_CLONE)\n', '', [VA]),
    m('S13X03-8 argument 2 has a type too (KILL access)', "variable.jl",
      'if sendAccessVariable(var) && (isDefault(n) || n == ONE)', 'if sendAccessVariable(var)', [VA]),
    m('S13X03-9 a variable that takes @default does not start with it (KILL createVariable)', "variable.jl",
      '            initialValueVariable(var, DEFAULT)\n', '', [VA]),
    m('S13X03-10 an alien variable is cloned as an object (KILL createVariable)', "variable.jl",
      'setDFlag(var, D_CLONE_ALIEN | D_ALIEN)', 'setDFlag(var, D_CLONE_RECURSIVE | D_ALIEN)', [VA]),
    m('S13X03-11 a made value is shared (KILL a value is shared or made by a function)', "variable.jl",
      '    allocValueVariable(var, NIL)\n    initFunctionVariable(var, value)\n',
      '    allocValueVariable(var, value)\n    initFunctionVariable(var, NIL)\n', [VA]),
    m('S13X03-12 one operator class has another super-class (KILL classes and aliases)', "declarations.jl",
      'CtoName("@="), NAME_code,', 'CtoName("@="), NAME_object,', [DE]),
    m('S13X03-13 pp() leaves debugging off (KILL pp() of what is no whole object)', "conversion.jl",
      '        GD.PCEdebugging = old\n', '        nothing\n', [CO]),
    m('S13X03-14 toBool asks for a number first (KILL numbers convert to themselves: no TypeInt before the boot)',
      "conversion.jl",
      '    isBoolean(obj) && return obj\n', '', [CO]),
    m('S13X03-15 text with a rest is an integer (KILL text to numbers: 12x)', "conversion.jl",
      'if e[] == p + s.s_size', 'if e[] != p', [CO]),
    m('S13X03-16 only the C locale\'s numbers convert (KILL text to numbers: 0x10)', "conversion.jl",
      '            e == es && return toNum(f)\n', '', [CO]),
    m('S13X03-17 the ring never turns (KILL the ring of pp())', "conversion.jl",
      'st.ppindex = (st.ppindex + 1) % PPRINGSIZE', 'st.ppindex = st.ppindex % PPRINGSIZE', [CO]),
    m('S13X03-18 a half is rounded up (KILL rounding)', "goodies.jl",
      'f > 0.0 && return unsafe_trunc(Int, f + 0.4999999)', 'f > 0.0 && return unsafe_trunc(Int, f + 0.5)', [GO]),
    m('S13X03-19 an exponent without digits is read (KILL cstrtod)', "goodies.jl",
      '            s = e\n        end\n', '        end\n        s = e\n', [GO]),
    m('S13X03-20 the lower of the two doubles is written (KILL numbers as text: 0.6)', "goodies.jl",
      '            if v == d0 || v == d1\n', '            if v == d0\n', [GO, CO]),
    m('S13X03-21 `%-8s` pads on the left (KILL swritefv without arguments)', "goodies.jl",
      '                    if arg > 0\n', '                    if arg != 0\n', [GO]),
    m('S13X03-22 an unknown conversion is dropped (KILL swritefv without arguments: %z)', "goodies.jl",
      'for j in start:min(i, size - 1)', 'for j in start:(start - 1)', [GO]),
    m('S13X03-23 markup does not escape the arguments (KILL str_writefv_markup)', "goodies.jl",
      '                        put_markup_string\n', '                        put_string\n', [GO]),
    m('S13X03-24 a hook of FIFO goes to the tail (KILL the list of exit hooks)', "goodies.jl",
      'if flags & ATEXIT_FIFO != 0', 'if false', [GO]),
    m('S13X03-25 a format with one separator is a font (KILL isFontReference)', "global.jl",
      'if i1 != i2 && ', 'if ', [GL]),
    m('S13X03-26 a subclass that is not realised is read as if it had a table (KILL test_classvar.jl: x05_lazy)', "classvar.jl",
      'if instanceOfObject(c.class_variable_table, GD.ClassHashTable) &&\n            getMemberHashTable(c.class_variable_table, cv.name) == cv',
      'if notNil(c.class_variable_table) &&\n            getMemberHashTable(c.class_variable_table, cv.name) == cv', [CV]),
]
