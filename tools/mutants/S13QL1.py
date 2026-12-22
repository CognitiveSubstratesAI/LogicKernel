# ORIGINAL: S13QL1's mutant list: no swipl-devel counterpart.
# Mutation battery of the two wrappers S13QL1 split from their bodies: `warning` over `vwarning` (src/pl-init.jl) and
# `PL_unify_text` over `unify_text` (src/os/pl-text.jl). Format: tools/mutate_drive.py's. NOT RUN: every KILL is an EXPECTATION
# read off the named test files, none observed.
# TARGETS (audit D-0238): the test files that reach the two wrappers with a list tail, a string and a warning.
TARGETS = [
    "test/core_lang/test_autoload_trap.jl",
    "test/core_lang/test_fli_left8_wb.jl",
    "test/core_lang/test_format_swipl.jl",
    "test/core_text/test_atom_text_swipl.jl",
    "test/core_text/test_text_promote_demote.jl",
]
MUTANTS = [
    dict(id="S13QL1-W1 warning does not call vwarning (KILL `warning: print_message/2 with the lines`: nothing printed)",
         file="src/pl-init.jl", targets=TARGETS,
         old="    return vwarning(gd, ld, message)\n",
         new="    return false\n"),
    dict(id="S13QL1-U1 PL_unify_text drops the list tail (KILL `wide text`: the list is closed before `tail` is bound)",
         file="src/os/pl-text.jl", targets=TARGETS,
         old="    return unify_text(ld, term, tail, text, type)\n",
         new="    return unify_text(ld, term, 0, text, type)\n"),
    dict(id="S13QL1-U2 PL_unify_text always makes a string (KILL every atom row of test_atom_text_swipl.jl)",
         file="src/os/pl-text.jl", targets=TARGETS,
         old="    return unify_text(ld, term, tail, text, type)\n",
         new="    return unify_text(ld, term, tail, text, PL_STRING)\n"),
]
