# S13CIFIX24's mutant list: a read of a descriptor open for writing only, and the options of a table's field.
TARGETS = [
    "test/files/test_s13divstr_signal_swipl.jl",
    "test/files/test_iri_open_swipl.jl",
    "test/library/test_s13tab2_swipl.jl",
    "test/core_lang/test_s13rows12_wb.jl",
]

MUTANTS = [
    dict(id="S13CIFIX24-1 a read of a descriptor open for writing only waits (KILL EBADF)",
         file="src/os/pl-stream.jl", targets=TARGETS[3:4],
         old="    S__other_way(fdnum, events) && return 0                 # EBADF at once",
         new="    # EBADF at once"),
    dict(id="S13CIFIX24-2 the access mode is compared the other way round (KILL EBADF, the control)",
         file="src/os/pl-stream.jl", targets=TARGETS[0:1],
         old="    other = events == _POLLIN ? Base.Filesystem.JL_O_WRONLY",
         new="    other = events != _POLLIN ? Base.Filesystem.JL_O_WRONLY"),
    dict(id="S13CIFIX24-3 the arg option of a field gets a list cell of its own (KILL t08, t09)",
         file="packages/table/table.jl", targets=TARGETS[2:3],
         old="    if field.arg > 0\n",
         new="    if field.arg > 0\n        PL_unify_list(ld, tail, head, tail) || return false\n"),
]
