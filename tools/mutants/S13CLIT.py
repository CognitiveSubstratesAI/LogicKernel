# ORIGINAL: S13CLIT's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13CLIT.py - every path that drops a clause releases its atom literals exactly once: each drop path (clause GC after
# retract/erase/abolish/reconsult, the reconsult's kept clause, a refused clause, a destroyed thread-local instance, a copied clause),
# in both kinds: LEAK (not released, or not fully) and DOUBLE (released twice, or never registered and then released).
# Format: tools/mutate_drive.py's. Nothing was compiled or run: KILL names what is EXPECTED to fail, the verdicts are the battery's.
WB = ["test/core_lang/test_s13clit_wb.jl", "test/core_lang/test_qlfb9_load.jl"]
N = "test/core_lang/test_s13mut15.jl"      # no database, no file loaded: the rows whose programs took more than a row's time
TARGETS = WB + [N]
P = "src/pl-proc.jl"
C = "src/pl-comp.jl"
W = "src/pl-wam.jl"
S = "src/pl-srcfile.jl"
Q = "src/pl-qlf.jl"


def twice(line, call):
    """`line` with `call` in it a second time, on the same line: no other definition moves."""
    assert line.count(call) == 1
    return line.replace(call, call + "; " + call)


def m(i, file, old, new, targets=WB):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


GC = "        ATOMIC_SUB(gd, Val(:clauses_erased_size), size)\n        ATOMIC_SUB(gd, Val(:clauses_erased), 1)         # ATOMIC_DEC(&GD->clauses.erased)\n        freeClause!(gd, cl, ld)\n"       # in release_clause!
GC1 = "        freeClause!(gd, cl, ld)\n"
SSU = "        freeClause!(gd, clause, ld)                           # freeClause(clause);\n"
STATIC = "        freeClause!(gd, clause, ld)                             # derror: freeClause(clause)\n"
# (the refusal of assert_proc! before the clause is added)
RED_HEAD = "                if !redefineProcedure(gd, ld, proc, of, 0)\n"
RED = "                    freeClause!(gd, clause, ld)\n"
# NO mutant for the third refusal, `if !setDynamicDefinition!(gd, def, true)` (src/pl-comp.jl, `goto derror`): EQUIVALENT, the branch
# is never taken. `setDynamicDefinition!` (src/pl-proc.jl) is false only where `protect_static_code` protects a predicate that has
# clauses, and this call is reached only for a predicate without clauses.
ATOMS = "    forAtomsAndFunctorsInClause(                # SYNC: 10.1.21; 11.1.0 ff01f74d8, 77c3148da\n        a -> unregister_atom_clause(a, gd, ld), gd, c, f -> releaseFunctor(gd.functors, f),\n        ld,\n        releaseProcedureRef, m -> releaseModuleCodeRef(gd, m)\n    )\n"

# SYNC: 10.1.21: the rows of the references taken at each emit went with them (one walk takes them, `register_clause_symbols`): SYNC10121M.py has its rows.
MUTANTS = [
    m("S13CLIT-gc-leak (KILL retract, erase, abolish, reconsult)", P, GC, GC[:-len(GC1)]),
    m("S13CLIT-gc-double (KILL double release: two clauses name the atom)", P, GC, twice(GC, "freeClause!(gd, cl, ld)"), [N]),
    m("S13CLIT-free-no-atoms (KILL every release row)", P, ATOMS, ""),
    m("S13CLIT-free-twice (KILL double release)", P, ATOMS, twice(ATOMS, ATOMS.strip()), [N]),
    m("S13CLIT-ssu-leak (KILL SSU refusal)", P, SSU, ""),
    m("S13CLIT-ssu-double (KILL SSU refusal)", P, SSU, twice(SSU, "freeClause!(gd, clause, ld)"), [N]),
    # S13CLIT-overrule-leak removed: upstream 11.1.0 (af9e2e7e) calls overruleImportedProcedure before the clause is compiled: this exit has no
    # clause to free.
    # S13CLIT-overrule-double removed: upstream 11.1.0 (af9e2e7e) calls overruleImportedProcedure before the clause is compiled: this exit has
    # no clause to free.
    m("S13CLIT-redefine-leak (KILL may not be redefined)", C, RED_HEAD + RED, RED_HEAD),
    m("S13CLIT-redefine-double (KILL may not be redefined)", C, RED_HEAD + RED, RED_HEAD + RED + RED),
    m("S13CLIT-static-leak (KILL assertz refused)", C, STATIC, ""),
    m("S13CLIT-static-double (KILL assertz refused)", C, STATIC, STATIC + STATIC),
    # a thread-local instance: rows TGH-3 to TGH-5 of tools/mutants/S13TGTHOLD.py
    m("S13CLIT-keep-leak (KILL reconsult: unchanged clause)", S,
      "    freeClause!(gd, clause, ld)\n    advance_clause(r)\n", "    advance_clause(r)\n"),
    m("S13CLIT-keep-double (KILL reconsult: unchanged clause)", S,
      "    freeClause!(gd, clause, ld)\n    advance_clause(r)\n", "    freeClause!(gd, clause, ld)\n    freeClause!(gd, clause, ld)\n    advance_clause(r)\n"),
    m("S13CLIT-copy-no-register (KILL copy_predicate_clauses)", P,
      "                    register_atom_clause(a, gd, ld)\n                end, gd, copy_cl,\n", "                    true\n                end, gd, copy_cl,\n", [N]),
    m("S13CLIT-qlf-xr-kept (KILL qlfLoad: one reference)", Q,
      "    state.XR = t.previous                                   # pop the stack\n",
      "    state.XR = t.previous                                   # pop the stack\n    return nothing\n"),
]
