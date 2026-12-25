# ORIGINAL: S13DICTLK's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13DICTLK.py - the locks of the database's Dict tables. NOT RUN (edit-only).
TQ = "test/core_lang/test_s13dictlk_wb.jl"
TARGETS = [TQ]
F = "src/os/pl-file.jl"


def m(i, file, old, new, targets):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("DK-1 the alias lookup takes no lock (KILL: the count)", F,
      "            taken = PL_LOCK_unheld(gd, L_FILE)\n            try\n                stream = get(gd.stream_aliases,",
      "            taken = false\n            try\n                stream = get(gd.stream_aliases,", [TQ]),
    m("DK-2 stream_alias_prop copies the names without the lock (KILL: the count)", F,
      "    taken = PL_LOCK_unheld(gd, L_FILE)\n    local names::Union{Nothing, Vector{T}}\n",
      "    taken = false\n    local names::Union{Nothing, Vector{T}}\n", [TQ]),
    m("DK-3 fileNameStream takes no lock (KILL: the count)", F,
      "    taken = PL_LOCK_unheld(gd, L_FILE)              # pl-file.c:532\n",
      "    taken = false\n", [TQ]),
    m("DK-4 the drop of a closed stream takes no lock (KILL: the count)", F,
      "    taken = PL_LOCK_unheld(gd, L_FILE)\n    try\n        delete!(gd.stream_erased, serial)\n",
      "    taken = false\n    try\n        delete!(gd.stream_erased, serial)\n", [TQ]),
    m("DK-5 the flag is set without the lock (KILL: the count)", F,
      "    taken = PL_LOCK_unheld(gd, L_FILE)\n    try\n        gd.stream_context_flags[ctx] =",
      "    taken = false\n    try\n        gd.stream_context_flags[ctx] =", [TQ]),
    m("DK-6 the flag is looked up and added without the lock (KILL: the count)", "src/pl-flag.jl",
      "    PL_LOCK(gd, L_FLAG)\n    try\n        of = get(gd.flags_table, key, nothing)          # lookupHTableWP(GD->flags.table, key)\n",
      "    try\n        of = get(gd.flags_table, key, nothing)          # lookupHTableWP(GD->flags.table, key)\n", [TQ]),
    m("DK-7 PL_record_az takes no lock (KILL: the count)", "src/pl-rec.jl",
      "    PL_LOCK(gd, L_RECORD)                                       # pl-rec.c:2087\n    try\n",
      "    try\n", [TQ]),
    m("DK-8 clause GC reads the size of the dirty table without the lock (KILL: the count)", "src/pl-proc.jl",
      "    PL_LOCK(gd, L_TABLE)\n    ndirty = length(gd.procedures_dirty)\n    PL_UNLOCK(gd, L_TABLE)\n",
      "    ndirty = length(gd.procedures_dirty)\n", [TQ]),
]
