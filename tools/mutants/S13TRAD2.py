# ORIGINAL: S13TRAD2's mutant list — the database of `--traditional` and the code that asks a database for its list constants; no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the row of test/core_lang/test_s13trad2_swipl.jl expected to kill it.
T = "test/core_lang/test_s13trad2_swipl.jl"
T_INIT = "test/core_lang/test_init3_swipl.jl"
TARGETS = [T, T_INIT]


def m(id, file, old, new, targets=None):
    return dict(id=id, file=file, old=old, new=new, targets=targets or [T])


MUTANTS = [
    m("S13TRAD2-G1 _is_nil asks the term type in both modes (KILL p([]) and p('[]'))", "src/pl-global.jl",
      "    is_reserved_symbol(gd.atom_nil) && return is_nil(t)\n", "    return is_nil(t)\n"),
    m("S13TRAD2-G2 _is_pair asks the term type in both modes (KILL X is [5]+\"a\")", "src/pl-global.jl",
      "    is_reserved_symbol(gd.atom_nil) && return is_pair(t) && !is_text_blob(child(t, 1))\n", "    return is_pair(t)\n"),
    m("S13TRAD2-G3 _is_nil reads the option, which is not set yet during the boot (KILL the row of '$append')", "src/pl-global.jl",
      "    is_reserved_symbol(gd.atom_nil) && return is_nil(t)\n", "    gd.options.traditional || return is_nil(t)\n"),
    m("S13TRAD2-G4 _is_pair reads the option, which is not set yet during the boot (KILL the row of '$append')", "src/pl-global.jl",
      "    is_reserved_symbol(gd.atom_nil) && return is_pair(t) && !is_text_blob(child(t, 1))\n", "    gd.options.traditional || return is_pair(t)\n"),
    m("S13TRAD2-S1 the traditional database keeps '[|]' as its constructor symbol (KILL 'a database made for')", "src/pl-setup.jl",
      'mk_sym(T, traditional ? Symbol(".") : LIST_CONS_NAME)', "mk_sym(T, LIST_CONS_NAME)"),
    m("S13TRAD2-S2 the traditional database keeps the reserved [] (KILL [] == '[]')", "src/pl-setup.jl",
      "atom_nil = traditional ? mk_sym(T, NIL_NAME) : mk_nil(T)", "atom_nil = mk_nil(T)"),
    m("S13TRAD2-A1 the atom table names the constructor '[|]' in both modes (KILL [a,b] =.. L)", "src/pl-atom.jl",
      's = s0 == "." && !traditional ? "[|]" : s0', 's = s0 == "." ? "[|]" : s0'),
    m("S13TRAD2-R1 [] is a reserved symbol in both modes (KILL blob([],T))", "src/pl-ressymbol.jl",
      "    if !traditional                                     # !GD->options.traditional",
      "    if true                                             # !GD->options.traditional"),
    m("S13TRAD2-Q1 the booted database keeps the SWI-7 syntax (KILL X = \"ab\")", "src/pl-qlf.jl",
      "traditional && _traditional_syntax!(gd)", "false && _traditional_syntax!(gd)"),
    m("S13TRAD2-D1 the traditional template is an SWI-7 one (KILL 'a database made for')", "src/gd_template.jl",
      "boot_global_data(T, true)", "boot_global_data(T, false)"),
    m("S13TRAD2-D2 the template itself is given out (KILL 'a copy each time')", "src/gd_template.jl",
      "    return _init_encoding_flag!(copy_global_data(t), process_encoding())\n", "    return t\n"),
    m("S13TRAD2-W1 the text atom [] is quoted (KILL writeq(f('[]','.')))", "src/pl-write.jl",
      '!is_reserved_symbol(options.gd.atom_nil) && text == "[]"', 'false && text == "[]"'),
    m("S13TRAD2-I1 `--` does not end the options (KILL the application's word)", "src/pl-init.jl",
      '        s == "--" && return false ', '        s == "--" && false '),
    m("S13TRAD2-I2 no letter takes the next word (KILL the goal of -g)", "src/pl-init.jl",
      'k += count(in("dpxofFlsgt"), s) ', "k += 0 "),
    m("S13TRAD2-I3 the finished SWI-7 database is not refused (KILL test_init3 'setTraditional!')", "src/pl-init.jl",
      "        is_reserved_symbol(gd.atom_nil) && throw(\n            NotPortedError{T}(\n                mk_sym(T, :traditional),",
      "        false && throw(\n            NotPortedError{T}(\n                mk_sym(T, :traditional),", [T_INIT]),
]
