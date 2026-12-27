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


GC = "                gd === nothing || freeClause!(gd, cl, ld)\n"
SSU = "        freeClause!(gd, clause, ld)                           # freeClause(clause);\n"
STATIC = "            freeClause!(gd, clause, ld)                         # derror: freeClause(clause)\n"
TL = "            freeClause!(gd, cref.clause::Clause{T}, ld)\n"
# (the two refusals of assert_term! before the clause is added)
OVR = (
    "        if !overruleImportedProcedure(gd, ld, proc, mhead)\n"
    "            freeClause!(gd, clause, ld)                         # error: freeClause(clause);\n"
)
OVR_HEAD = "        if !overruleImportedProcedure(gd, ld, proc, mhead)\n"
RED = "                    freeClause!(gd, clause, ld)                 # goto error\n"
# NO mutant for the third refusal, `if !setDynamicDefinition!(gd, def, true)` (src/pl-comp.jl, `goto derror`): EQUIVALENT, the branch
# is never taken. `setDynamicDefinition!` (src/pl-proc.jl) is false only where `protect_static_code` protects a predicate that has
# clauses, and this call is reached only for a predicate without clauses.
ATOMS = "    forAtomsInClause(a -> unregister_atom_clause(a, gd, ld), gd, c, ld)\n"

MUTANTS = [
    m("S13CLIT-gc-leak (KILL retract, erase, abolish, reconsult)", P, GC, ""),
    m("S13CLIT-gc-double (KILL double release: two clauses name the atom)", P, GC, twice(GC, "gd === nothing || freeClause!(gd, cl, ld)"), [N]),
    m("S13CLIT-free-no-atoms (KILL every release row)", P, ATOMS, ""),
    m("S13CLIT-free-twice (KILL double release)", P, ATOMS, twice(ATOMS, ATOMS.strip()), [N]),
    m("S13CLIT-ssu-leak (KILL SSU refusal)", P, SSU, ""),
    m("S13CLIT-ssu-double (KILL SSU refusal)", P, SSU, twice(SSU, "freeClause!(gd, clause, ld)"), [N]),
    m("S13CLIT-overrule-leak (KILL strong import)", C, OVR, OVR_HEAD),
    m("S13CLIT-overrule-double (KILL strong import)", C, OVR,
      OVR + "            freeClause!(gd, clause, ld)\n"),
    m("S13CLIT-redefine-leak (KILL may not be redefined)", C, RED, ""),
    m("S13CLIT-redefine-double (KILL may not be redefined)", C, RED, RED + RED),
    m("S13CLIT-static-leak (KILL assertz refused)", C, STATIC, ""),
    m("S13CLIT-static-double (KILL assertz refused)", C, STATIC, STATIC + STATIC),
    m("S13CLIT-threadlocal-leak (KILL thread-local instance)", W, TL, ""),
    m("S13CLIT-threadlocal-double (KILL thread-local instance)", W, TL, twice(TL, TL.strip()), [N]),
    m("S13CLIT-keep-leak (KILL reconsult: unchanged clause)", S,
      "    freeClause!(gd, clause, ld)\n    advance_clause(r)\n", "    advance_clause(r)\n"),
    m("S13CLIT-keep-double (KILL reconsult: unchanged clause)", S,
      "    freeClause!(gd, clause, ld)\n    advance_clause(r)\n", "    freeClause!(gd, clause, ld)\n    freeClause!(gd, clause, ld)\n    advance_clause(r)\n"),
    m("S13CLIT-copy-no-register (KILL copy_predicate_clauses)", P,
      "            forAtomsInClause(a -> register_atom_clause(a, gd), gd, copy_cl, ld)\n", "\n", [N]),
    m("S13CLIT-walk-no-const-unify (KILL head and body literals)", C,
      "        elseif c == B_EQ_VC || c == B_UNIFY_FC || c == B_UNIFY_VC   # var, const\n",
      "        elseif c == B_UNIFY_FC   # var, const\n"),
    m("S13CLIT-qlf-no-register (KILL qlfLoad: one reference)", Q,
      "        isatom && PL_register_atom(ld.atoms, w)     # if ( isAtom(w) ) PL_register_atom(word2atom(w))\n", ""),
    m("S13CLIT-qlf-xr-kept (KILL qlfLoad: one reference)", Q,
      "    state.XR = t.previous                                   # pop the stack\n",
      "    state.XR = t.previous                                   # pop the stack\n    return nothing\n"),
]
