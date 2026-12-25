# ORIGINAL: S13WRITE2's mutant list — what S13WRITE left of the comparison of src/pl-write.jl with pl-write.c; no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the testset expected to kill it.
T = "test/core_lang/test_s13write_wb.jl"
P = "src/pl-write.jl"
TARGETS = [T]


def m(id, old, new, targets=None):
    return dict(id=id, file=P, old=old, new=new, targets=targets or [T])


MUTANTS = [
    m("S13WRITE2-A1 atomType ends at the dot (KILL 'allow_dot_in_atom')",
      "f_is_prolog_identifier_continue(Int(name[nextind(name, k)])) && dot_in_atom", "false"),
    m("S13WRITE2-A2 atomType does not look behind the dot (KILL 'allow_dot_in_atom', the row 'a..b')",
      "f_is_prolog_identifier_continue(Int(name[nextind(name, k)])) && dot_in_atom", "dot_in_atom"),
    m("S13WRITE2-A3 unquoted_text ends at the dot (KILL 'allow_dot_in_atom')",
      "if ch == Int('.') && dot_in_atom && k <= ncodeunits(text)", "if false"),
    m("S13WRITE2-A4 write_canonical/1 leaves the dot bare (KILL 'allow_dot_in_atom')",
      "    return !_ison(options, PL_WRT_NODOTINATOM)\n", "    return true\n"),
    m("S13WRITE2-A5 the flag allow_dot_in_atom is not asked (KILL 'allow_dot_in_atom')",
      "    truePrologFlagNoLD(options.ld, PLFLAG_DOT_IN_ATOM) || return false\n", ""),
    m("S13WRITE2-A6 $needs_quotes/1 does not ask the flag (KILL 'allow_dot_in_atom')",
      "MODULE_user(gd).var_prefix, truePrologFlagNoLD(ld, PLFLAG_DOT_IN_ATOM)",
      "MODULE_user(gd).var_prefix, false"),
]
