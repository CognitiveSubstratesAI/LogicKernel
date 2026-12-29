# ORIGINAL: the mutant list of the rest of the upstream sync 10.1.20 -> 10.1.21 (swipl-devel V10.1.21; pl-comp.c, os/pl-file.c, os/pl-stream.c
# and the small files); the list itself is the kernel's own. tools/mutants/SYNC10121M.py: each id names the testset that kills it. NOTHING was
# run when this list was written.
SYMBOLS = [
    "test/core_lang/test_sync10121_symbols.jl",
    "test/core_lang/test_s13agcr1_swipl.jl",
    "test/core_lang/test_s13agcr2_swipl.jl",
    "test/core_lang/test_sync10121_functor.jl",
    "test/core_lang/test_left2_atoms_reachable.jl",
    "test/compile/test_foratoms.jl",
]
LASTHEAD = ["test/core_lang/test_sync10121_lasthead.jl"]
TARGETS = [*SYMBOLS, *LASTHEAD, "test/core_lang/test_qlfb.jl", "test/core_lang/test_qlfb9_load.jl", "test/core_lang/test_blobqlf_s13dg.jl"]
C = 'src/pl-comp.jl'
Q = 'src/pl-qlf.jl'


def m(id, old, new, file=C, targets=SYMBOLS):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('SYM-A1 compileClause registers nothing (KILL cs01)', '    register_clause_symbols(gd, cl, ci.local_atoms, ld)\n', ''),
    m('SYM-A2 the atoms of every clause stay local (KILL cs04)', 'islocal ? register_local_clause_atom(a, gd) : register_clause_atom(a, gd, ld)', 'register_local_clause_atom(a, gd)'),
    m('SYM-A3 the atoms of a thread-local clause are made global (KILL cs04)', 'islocal ? register_local_clause_atom(a, gd) : register_clause_atom(a, gd, ld)', 'register_clause_atom(a, gd, ld)'),
    m('SYM-A4 the functors of a clause are not registered (KILL cs01)', "gd, clause, f -> acquireFunctor(gd.functors, f), ld, acquireProcedureRef,", "gd, clause, nothing, ld, acquireProcedureRef,"),
    m('SYM-A5 the compilation keeps the atoms it holds (KILL cs01 cs02)', '        PL_unregister_atom(ci.gd.atoms, a, ci.ld)\n', '        nothing\n'),
    m('SYM-A6 the compilation keeps the functors it holds (KILL cs01 cs02)', '        releaseFunctor(ci.gd.functors, f)\n', '        nothing\n'),
    m('SYM-A7 a clause that fails to compile keeps its atoms (KILL cs02)', '    _ci_release_symbols!(ci)                                   # the clause has', '    cl === nothing || _ci_release_symbols!(ci)                 # the clause has'),
    m("SYM-A8 '$vm_assert' registers nothing (KILL cs03)", '    register_clause_symbols(gd, cl, (def.flags & P_LOCALISED) != 0, ld)\n', ''),
    m("SYM-A9 a '$vm_assert' that fails keeps its atoms (KILL cs03)", '    if !vm_compile(gd, ld, A2, ci, pv)\n        _ci_release_symbols!(ci)\n', '    if !vm_compile(gd, ld, A2, ci, pv)\n'),
    # on the one file that reads the loader's references: with every symbol file the run was cut at the job limit
    m('SYM-A10 a loaded clause has no reference (KILL test_s13agcr2_swipl, test_s13clit)', '                register_clause_symbols(gd, clause, false, ld)\n', '', Q, ["test/core_lang/test_blobqlf_s13dg.jl", "test/core_lang/test_s13agcr2_swipl.jl"]),
    m('SYM-A11 a goal clause names no functor on the stack (KILL cs05)', '        ld.slots[ctx.here + 1] = f\n', '        ld.slots[ctx.here + 1] = word(0)\n'),
    m('SYM-A12 a goal clause holds its functor (KILL cs05)', '        return lookupVolatileFunctor(ci.local_ld::PL_local_data{T}, name, arity)\n', '        return lookupFunctorRef(ci.gd.functors, name, arity)\n'),
    m('LH-1 the last head argument is no right term (KILL lh01)', 'n == ci.arity - 1 ? A_HEAD | A_RIGHT : A_HEAD', 'A_HEAD', C, LASTHEAD),
    m('LH-2 every head argument is a right term (KILL lh01 lh02)', 'n == ci.arity - 1 ? A_HEAD | A_RIGHT : A_HEAD', 'A_HEAD | A_RIGHT', C, LASTHEAD),
    m('LH-3 a head ended in its last argument counts one argument less (KILL lh02)', '                pushed -= 1\n                argn += 1\n            end\n            @assert argn <= arity', '                pushed -= 1\n            end\n            @assert argn <= arity', C, LASTHEAD),
    m('LH-4 the collector skips the last argument of the alternative clause (KILL lh03)', '                mark_argp_gc(ld, st, ws)\n                ws.adepth = GC_NO_ADEPTH\n', '                ws.adepth = GC_NO_ADEPTH\n', 'src/pl-gcwalk.jl', LASTHEAD),
]
