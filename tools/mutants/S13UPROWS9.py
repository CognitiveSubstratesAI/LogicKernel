# ORIGINAL: S13UPROWS9's mutant list. Each id names the testset that kills it. NOTHING was run when this list was written.
FT = "test/core_lang/test_functor_table.jl"
SF = "test/db/test_sync1110_srcfile.jl"
GC2 = "test/core_lang/test_s13up_gc2.jl"
TARGETS = [FT, SF, GC2]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # FT "a database holds its own functor table": the collected structs of the array are the ones of the chain
    m("FUNCTOR-free-chain-cut", "src/pl-funct.jl",
      "                    f.next_free = functors.free\n",
      "                    f.next_free = nothing\n", [FT]),
    # SF syg5, GC2 tmp_module_gc:source_files: the name of a destroyed file keeps a reference
    m("SRCFILE-name-kept", "src/pl-srcfile.jl",
      "        w = _uncounted_atom_word!(gd.atoms, gd.atom_symbols, name, ld)\n",
      "        w = _atom_word!(gd.atoms, gd.atom_symbols, name, ld)\n", [SF, GC2]),
]
