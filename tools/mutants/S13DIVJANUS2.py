# ORIGINAL: the mutant list of S13DIVJANUS2 (py_initialize/3 reads its Argv through PyConfig) - no swipl-devel
# counterpart. NOTHING was run when this list was written.
#   tools/mutate.sh run tools/mutants/S13DIVJANUS2.py
T = "test/library/test_s13divjanus2_argv_swipl.jl"
TARGETS = [T]
KILL = " (KILL S13DIVJANUS2 py_initialize/3 == swipl 11.1.0: t_argv)"
F = "packages/swipy/janus_init.jl"


def m(id_, file, old, new, targets):
    return dict(id="S13DIVJANUS2-" + id_, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("1 Python reads one element of Argv fewer" + KILL, F,
      "p, length(argv), pointers\n", "p, max(length(argv) - 1, 0), pointers\n", [T]),
    m("2 the program's name of Argv is taken as an option" + KILL, F,
      "        if !_py_initialize_config(api, argv)\n", "        if !_py_initialize_config(api, argv[2:end])\n", [T]),
]
