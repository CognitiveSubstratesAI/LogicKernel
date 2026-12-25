# Mutants of S13ATREF1: the atom references of packages/semweb.
F = "packages/semweb/turtle.jl"
A = "packages/semweb/atom_map.jl"
T = ["test/library/test_s13atref1_wb.jl"]
TARGETS = T

MUTANTS = [
    dict(id="ATR-1 the resource of an atom registers nothing", file=F, targets=T,
         old="r.type = R_RESOURCE\n    PL_register_atom(ld, handle)\n",
         new="r.type = R_RESOURCE\n"),
    dict(id="ATR-2 the earlier atom stays registered", file=F, targets=T,
         old="h === handle && return true\n        PL_unregister_atom(ld, h::T)\n",
         new="h === handle && return true\n"),
    dict(id="ATR-3 the same atom is unregistered", file=F, targets=T,
         old="h === handle && return true\n",
         new=""),
    dict(id="ATR-4 clearing a resource unregisters nothing", file=F, targets=T,
         old="PL_unregister_atom(ld, h::T)\n        r.handle = nothing",
         new="r.handle = nothing"),
    dict(id="ATR-5 a constant loses its atom", file=F, targets=T,
         old="if !r.constant && h !== nothing",
         new="if h !== nothing"),
    dict(id="ATR-6 the atom made for a resource is not registered", file=F, targets=T,
         old="PL_register_atom(ld, h::T)                      # (PL_new_atom_wchars' reference)\n",
         new=""),
    dict(id="ATR-7 a map locks nothing", file=A, targets=T,
         old="isAtomDatum(d) && PL_register_atom(ld.atoms, atom_from_datum(ld, d))",
         new="nothing"),
    dict(id="ATR-8 a map unlocks nothing", file=A, targets=T,
         old="isAtomDatum(d) && PL_unregister_atom(ld.atoms, atom_from_datum(ld, d))",
         new="nothing"),
]
