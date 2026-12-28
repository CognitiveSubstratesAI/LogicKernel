# ORIGINAL: the mutant list of S13SYNA and S13SYNA2, the changes of pl-proc.c, pl-thread.c, pl-modul.c, pl-srcfile.c and pl-funct.c from
# 10.1.20 to 11.1.0 found by reading every upstream commit - no swipl-devel counterpart. NOTHING was run when this list was written.
# No row: the two memory fences (54b16a287, 770758788), which only a race shows.
#   tools/mutate.sh run tools/mutants/S13SYNA.py
T = "test/core_lang/test_synca_fixes.jl"
F = "test/core_lang/test_sync10121_functor.jl"
S = "test/db/test_source_file_swipl.jl"
TARGETS = [T, F, S, "test/core_lang/test_bootpred3_swipl.jl"]


def m(id, file, old, new, targets=None):
    return dict(id=id, file=file, old=old, new=new, targets=targets or [T])


MUTANTS = [
    m("S13SYNA-1 PL_unify_functor makes a permanent functor (KILL sa1)", "src/pl-fli.jl",
      "            a = _alloc_compound!(ld, lookupVolatileFunctor(ld, nw, arity), arity)\n",
      "            a = _alloc_compound!(ld, lookupFunctorDef(ld.functors, nw, arity), arity)\n", [T, F]),
    m("S13SYNA-2 the check of PL_unify_functor makes the functor (KILL sa1)", "src/pl-fli.jl",
      "           ld.gstack[valPtr(w)] == isCurrentFunctor(ld.functors, nw, arity)\n",
      "           ld.gstack[valPtr(w)] == lookupVolatileFunctor(ld, nw, arity)\n"),
    m("S13SYNA-3 a put term makes permanent functors (KILL sa2)", "src/pl-inline.jl",
      "lookupVolatileFunctor(ld, name, n), n)     # (as `_import_layout!`)", "lookupFunctorDef(ld.functors, name, n), n)", [T, F]),
    m("S13SYNA-4 a cold import makes permanent functors (KILL sa2)", "src/pl-inline.jl",
      "lookupVolatileFunctor(ld, name, n), n)     # (only", "lookupFunctorDef(ld.functors, name, n), n)     # (only", [T, F]),
    m("S13SYNA-5 the decompiler makes permanent functors (KILL sa3)", "src/pl-comp.jl",
      "    a = _alloc_compound!(ld, lookupVolatileFunctor(ld, nw, arity), arity)  # (upstream's",
      "    a = _alloc_compound!(ld, lookupFunctorDef(ld.functors, nw, arity), arity)  # (upstream's", [T, F]),
    m("S13SYNA-6 $end_aux only counts (KILL sa4)", "src/pl-comp.jl",
      "    releaseSourceFile(gd, ld, sf)                                  # for $start_aux/2", "    releaseSourceFile(sf)", [T, S]),
    m("S13SYNA-7 a nested retract/1 changes where the outer one goes on (KILL sa5)", "src/pl-proc.jl",
      "                ctx.chp.cref = cref0\n", "", [T, "test/core_lang/test_bootpred3_swipl.jl"]),
]
