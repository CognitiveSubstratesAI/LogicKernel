#!/usr/bin/env python3
# tools/mutants/S13ATOMHOLD.py - three holders of an atom without a reference: PL_put_list_nchars (pl-fli.c), a built-in
# atom in `_atom_word!`, the stream blob of a read error's location (pl-read.c:1138). NOT RUN (edit-only).
W = "test/core_lang/test_s13atomhold_wb.jl"
A = "test/core_lang/test_s13agc1_swipl.jl"
F = "test/core_lang/test_fli8_wb.jl"
C = "test/core_lang/test_fli_api1_cells.jl"
B = "test/core_lang/test_s13b1a_wb.jl"
D = "test/core_lang/test_s13dictlk_wb.jl"
TARGETS = [W, A, F, C, B, D]


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('S13ATOMHOLD-1 PL_put_list_nchars: the atoms are made before the cells are laid out (KILL the gTop at each read)',
      "src/pl-fli.jl",
      '        p = allocGlobalCells!(ld, len * 3)                  # p = allocGlobal(len*3)\n'
      '        ld.slots[t + 1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL)     # setHandle(t, consCompound(p))\n'
      '        for i in 0:(len - 1)\n'
      '            q = p + 3 * i\n'
      '            ld.gstack[q] = ld.functor_dot2                  # *p++ = FUNCTOR_dot2\n'
      '            ld.gstack[q + 1] = _atom_word!(ld, codeToAtom(T, Int(cs[i + 1]) & 0xff))   # *p++ = codeToAtom(*chars & 0xff)\n',
      '        ws = word[_atom_word!(ld, codeToAtom(T, Int(c) & 0xff)) for c in cs]\n'
      '        p = allocGlobalCells!(ld, len * 3)                  # p = allocGlobal(len*3)\n'
      '        ld.slots[t + 1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL)     # setHandle(t, consCompound(p))\n'
      '        for i in 0:(len - 1)\n'
      '            q = p + 3 * i\n'
      '            ld.gstack[q] = ld.functor_dot2                  # *p++ = FUNCTOR_dot2\n'
      '            ld.gstack[q + 1] = ws[i + 1]\n',
      [W, F, C]),
    m('S13ATOMHOLD-2 _atom_word!: a built-in atom of the cache is announced (KILL the announced atom stays)',
      "src/pl-inline.jl",
      '        indexAtom(w) < atoms.builtin && return w        # a built-in atom is never freed: `ATOM_<id>`, a constant upstream\n',
      '', [W, A]),
    m('S13ATOMHOLD-3 _atom_word!: the first non-built-in atom counts as built-in (KILL it is announced on a hit)',
      "src/pl-inline.jl",
      '        indexAtom(w) < atoms.builtin && return w        #',
      '        indexAtom(w) <= atoms.builtin && return w       #', [W, A]),
    m('S13ATOMHOLD-4 _stream_or_alias_term: the blob is in no term reference (KILL it survives the collection)',
      "src/pl-read.jl",
      '    PL_put_atom(ld, PL_new_term_ref(ld), a)                 # stream=PL_new_term_ref(): holds the blob until the term is made\n',
      '', [W, B, D]),
]
