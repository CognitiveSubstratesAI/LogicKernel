# QLFB8d: fixes to test/core_lang/test_qlfb_save2.jl found on the read-through (NOT YET RUN: the context cap hit first).
# Run from ~/code/lk-lane-qlfb as:  python3 -I evidence/QLFB/qlfb8d_fixes.py   (each `old` must occur exactly once; it asserts).
p = 'test/core_lang/test_qlfb_save2.jl'
s = open(p).read()


def rep(old, new):
    global s
    assert s.count(old) == 1, (old, s.count(old))
    s = s.replace(old, new)


# `f() do .. end[2]` is doubtful syntax
rep('''    return _s8_run(; obfuscate=obfuscate) do st
        LK.saveXRFunctor(ld, st, LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _s8_atom(name)), ar))
        LK.qlfPutUInt32(UInt32(0), st.wicFd)
        LK.saveWicClause(ld, st, cl)
        LK.Sputc(Int('X'), st.wicFd)
        nothing
    end[2]
end''', '''    _, bytes = _s8_run(; obfuscate=obfuscate) do st
        LK.saveXRFunctor(ld, st, LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _s8_atom(name)), ar))
        LK.qlfPutUInt32(UInt32(0), st.wicFd)
        LK.saveWicClause(ld, st, cl)
        LK.Sputc(Int('X'), st.wicFd)
        nothing
    end
    return bytes
end''')
# isCurrentProcedure answers nothing for a predicate not yet made: lookupProcedure makes it
rep('_s8_defof(db, name, ar) = LK.isCurrentProcedure(LK.sym_key(_s8_atom(name)), ar, db.user).definition',
    '_s8_defof(db, name, ar) = LK.lookupProcedure(_s8_atom(name), ar, db.user).definition')
# nchildren/kind/SYM are the test layer's unqualified names (rules_common.jl uses them so)
rep('''    ar = LK.nchildren(head) - 1
    cl2 = _s8_load(db, cl, "qrl_" * label, ar < 0 ? 0 : ar)''', '''    ar = kind(head) === SYM ? 0 : nchildren(head) - 1
    cl2 = _s8_load(db, cl, "qrl_" * label, ar)''')
# the table entries have no `.opcode`: the opcode is the table index minus one (`_KERNEL_PIN_OPS`'s comment)
rep('''        kop = LK._CODE_TABLE[findfirst(e -> e.name === name, LK._CODE_TABLE)].opcode
''', '''        kop = LK.code(findfirst(e -> e.name === name, LK._CODE_TABLE) - 1)            # the opcode is the table index minus one
''')
rep('''    bad = findfirst(LK._CODE_TABLE) do e
        any(k -> k in (LK.CA1_WORD, LK.CA1_FOREIGN, LK.CA1_CLAUSEREF), e.argtype) && !LK._pin_refused(e.name) &&
            LK._KERNEL_PIN_OPS[Int(e.opcode) + 1] >= 0 && e.name !== :H_SMALLINT && e.name !== :B_SMALLINT && e.name !== :A_INTEGER
    end''', '''    bad = findfirst(1:length(LK._CODE_TABLE)) do i
        e = LK._CODE_TABLE[i]
        any(k -> k in (LK.CA1_WORD, LK.CA1_FOREIGN, LK.CA1_CLAUSEREF), e.argtype) && !LK._pin_refused(e.name) &&
            LK._KERNEL_PIN_OPS[i] >= 0 && e.name !== :H_SMALLINT && e.name !== :B_SMALLINT && e.name !== :A_INTEGER
    end''')
rep('        kop = LK._CODE_TABLE[bad].opcode\n', '        kop = LK.code(bad - 1)\n')
# the exact-bytes testset: a readable tail
rep('''    tail = vcat(
        _s8_u32(cl.prolog_vars), _s8_u32(cl.variables), _s8_u32(LK.clauseFlags(cl)),
        _s8_u32(LK.V_H_INTEGER), _s8_i64(5),                         # H_SMALLINT is the pseudo op V_H_INTEGER and the value (qlfPutInt64)
        _s8_u32(_s8_pin(:I_EXITFACT)),                               # the pin's number
    )''', '''    counts(flags) = vcat(_s8_u32(cl.prolog_vars), _s8_u32(cl.variables), _s8_u32(flags))
    instr = vcat(
        _s8_u32(LK.V_H_INTEGER), _s8_i64(5),                         # H_SMALLINT is the pseudo op V_H_INTEGER and the value (qlfPutInt64)
        _s8_u32(_s8_pin(:I_EXITFACT)),                               # the pin's number
    )
    tail = vcat(counts(LK.clauseFlags(cl)), instr)''')
rep('''    cl.flags &= ~LK.UNIT_CLAUSE
    @test LK.clauseFlags(cl) == 0
    r, bytes = _s8_run(st -> LK.saveWicClause(ld, st, cl); obfuscate=1)
    @test bytes[(end - length(tail) + 1):end] == vcat(_s8_u32(cl.prolog_vars), _s8_u32(cl.variables), _s8_u32(0), tail[(end - length(_s8_u32(LK.V_H_INTEGER)) - length(_s8_i64(5)) - length(_s8_u32(_s8_pin(:I_EXITFACT)) ) + 1):end])''',
    '''    cl.flags = cl.flags & ~UInt32(LK.UNIT_CLAUSE)
    @test LK.clauseFlags(cl) == 0
    r, bytes = _s8_run(st -> LK.saveWicClause(ld, st, cl); obfuscate=1)
    @test bytes == vcat(UInt8['C'], _s8_u32(0), UInt8[9, UInt8('-')], UInt8[0, 0x81], counts(0), instr)''')
rep('''    @test _s8_pin(:I_DEPART) >= 0
    @test any(i -> bytes[i:(i + length(pred) - 1)] == pred, 1:(length(bytes) - length(pred) + 1))     # GUESS on the module entry's own id order: see test_qlfb_save.jl saveXRProc''',
    '''    needle = vcat(_s8_u32(_s8_pin(:I_DEPART)), pred)
    @test any(i -> bytes[i:(i + length(needle) - 1)] == needle, 1:(length(bytes) - length(needle) + 1))''')
open(p, 'w').write(s)
print("fixes applied")
