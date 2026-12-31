# ORIGINAL: S13XRD5's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13XRD5.py - what the reading of xpce's ker, itf and adt repaired: iswspace, signed bytes, two skipped bytes,
# vectors as arguments. NOT run.
T = "packages/xpce/test/test_%s.jl"
TT, TI, TV, TO = [T % "type"], [T % "iostream"], [T % "vector"], [T % "object"]
TARGETS = TT + TI + TV + TO
P = "packages/xpce/src/"


def m(n, what, file, old, new, targets):
    return dict(id='S13XRD5-%s %s' % (n, what), file=P + file, old=old, new=new, targets=targets)


MUTANTS = [
    m('T1', 'the one character is unsigned', 'ker/type.jl', 'return Int(s[1] % Int8) ', 'return Int(s[1]) ', TT),
    m('T2', 'blanks before a number are those of Julia', 'ker/type.jl', '    while iswspace(Int(part_fetch(s, e)))\n', '    while isspace(part_fetch(s, e))\n', TT),
    m('T3', 'blanks behind a name are those of Julia', 'ker/type.jl', '    while iswspace(Int(part_fetch(str, e)))\n        e += 1\n    end\n    part_fetch(str, e) == \'=\'', '    while isspace(part_fetch(str, e))\n        e += 1\n    end\n    part_fetch(str, e) == \'=\'', TT),
    m('S1', 'the byte before a relation is unsigned', 'ker/save.jl', "            c = Int(Sgetc(fd) % Int8)     # C: a `char`, which is signed\n            if c == Int('s') ", "            c = Sgetc(fd)\n            if c == Int('s') ", TI),
    m('S2', 'the byte before an extension is unsigned', 'ker/save.jl', "        c = Int(Sgetc(fd) % Int8)\n        if c == Int('x')\n            return SUCCEED\n        elseif c == Int('a')", "        c = Sgetc(fd)\n        if c == Int('x')\n            return SUCCEED\n        elseif c == Int('a')", TI),
    m('E1', 'two characters are skipped by index', 'ker/error.jl', 'String(codeunits(strName(e.format))[3:end])', 'strName(e.format)[3:end]', TI),
    m('V1', 'the arguments have no room for those given', 'ker/object.jl', 'Vector{PceAny}(nothing, max(argn, args))', 'Vector{PceAny}(nothing, argn)', TV + TO),
]
