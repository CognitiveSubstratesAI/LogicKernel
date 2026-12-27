# ORIGINAL: LB14's mutant list: no swipl-devel counterpart.
# tools/mutants/LB14.py: the mutation battery of LB14's first slice of the target's branch-local slot sharing (swipl-devel af9e2e7e): the clause flag
# CL_SHARED_SLOTS (pl-incl.h:1175) and `clause.shared_base` (pl-incl.h:1587), and the state file's side of them: CLAUSE_SHARED_SLOTS (pl-qlf.c:231),
# clauseFlags, saveWicClause, loadClauseFlags, loadPredicate, run ONCE, in CI (.github/workflows/mutation.yml).
# Format: tools/mutate_drive.py's (as AV9.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# TARGETS lists every test file that exercises the mutated code (D-0238): the new file, and the older rows of clauseFlags (test_qlf2_classa.jl),
# loadClauseFlags (test_qlfb.jl) and the saveWicClause / loadPredicate round trips (test_qlfb_save2.jl, test_qlfb9_load.jl).
# NOT LISTED:
#   * the `clsize_t(0)` of the five other constructors (pl-comp.jl, pl-trie.jl, pl-wam.jl): the field is 0 there as upstream's calloc'd clause; no
#     reader looks at it without CL_SHARED_SLOTS, so a 1 there is only seen by a row that sets the flag, which the compiler cannot yet (LEFT).
T = "test/core_lang/test_lb14_shared_slots.jl"
TARGETS = [T, "test/core_lang/test_qlf2_classa.jl", "test/core_lang/test_qlfb.jl",
           "test/core_lang/test_qlfb_save2.jl", "test/core_lang/test_qlfb9_load.jl"]
I = "src/pl-incl.jl"
Q = "src/pl-qlf.jl"
MUTANTS = [
    dict(id="LB14-C1 CL_SHARED_SLOTS shares the bit of CL_HEAD_TERMS (0x0400; KILL the constants row)", file=I, targets=TARGETS,
         old="const CL_SHARED_SLOTS = UInt32(0x0800)\n",
         new="const CL_SHARED_SLOTS = UInt32(0x0400)\n"),
    dict(id="LB14-C2 CLAUSE_SHARED_SLOTS shares the bit of CLAUSE_HEAD_TERMS (0x08; KILL the constants row, the exact bytes)", file=Q, targets=TARGETS,
         old="const CLAUSE_SHARED_SLOTS = UInt32(0x10)\n",
         new="const CLAUSE_SHARED_SLOTS = UInt32(0x08)\n"),
    dict(id="LB14-F1 clauseFlags never reports CL_SHARED_SLOTS (KILL the clauseFlags row, the exact bytes)", file=Q, targets=TARGETS,
         old="    (clause.flags & CL_SHARED_SLOTS) != 0 && (flags |= CLAUSE_SHARED_SLOTS)\n",
         new=""),
    dict(id="LB14-F2 clauseFlags reports CL_SHARED_SLOTS as the head-terms bit (KILL the clauseFlags row)", file=Q, targets=TARGETS,
         old="    (clause.flags & CL_SHARED_SLOTS) != 0 && (flags |= CLAUSE_SHARED_SLOTS)\n",
         new="    (clause.flags & CL_SHARED_SLOTS) != 0 && (flags |= CLAUSE_HEAD_TERMS)\n"),
    dict(id="LB14-S1 saveWicClause never writes shared_base (KILL the exact-bytes row, the round trip)", file=Q, targets=TARGETS,
         old="    (clause.flags & CL_SHARED_SLOTS) != 0 && qlfPutUInt32(UInt32(clause.shared_base), fd)\n",
         new=""),
    dict(id="LB14-S2 saveWicClause writes shared_base for every clause (KILL the exact-bytes row without the flag, test_qlfb_save2.jl)", file=Q, targets=TARGETS,
         old="    (clause.flags & CL_SHARED_SLOTS) != 0 && qlfPutUInt32(UInt32(clause.shared_base), fd)\n",
         new="    qlfPutUInt32(UInt32(clause.shared_base), fd)\n"),
    dict(id="LB14-L1 loadClauseFlags does not set CL_SHARED_SLOTS from the bit (KILL the loadClauseFlags row, the round trip)", file=Q, targets=TARGETS,
         old="        (flags & CLAUSE_SHARED_SLOTS) != 0 && (lflags |= CL_SHARED_SLOTS)\n",
         new=""),
    dict(id="LB14-L2 loadClauseFlags does not read the base (the stream stays behind; KILL the marker byte of the loadClauseFlags row)", file=Q, targets=TARGETS,
         old="        base = clsize_t(qlfGetUInt32(state.wicFd::IOSTREAM))    # read even when skipping: it is in the file\n",
         new="        base = clsize_t(0)\n"),
    dict(id="LB14-L3 loadClauseFlags reads the base only when not skipping (KILL the skip row: the marker byte)", file=Q, targets=TARGETS,
         old="    if (flags & CLAUSE_SHARED_SLOTS) != 0\n        base = clsize_t(",
         new="    if (flags & CLAUSE_SHARED_SLOTS) != 0 && !skip\n        base = clsize_t("),
    dict(id="LB14-L4 loadClauseFlags stores the base also when skipping (KILL the skip row: shared_base stays 9)", file=Q, targets=TARGETS,
         old="        skip || (cl.shared_base = base)\n",
         new="        cl.shared_base = base\n"),
    dict(id="LB14-L5 loadClauseFlags never stores the base (KILL the loadClauseFlags row, the round trip)", file=Q, targets=TARGETS,
         old="        skip || (cl.shared_base = base)\n",
         new="        skip || (cl.shared_base = clsize_t(0))\n"),
    dict(id="LB14-P1 loadPredicate starts a clause with shared_base 1 (KILL the Clause.shared_base row: a loaded clause is 0)", file=Q, targets=TARGETS,
         old="                clsize_t(0)                             # clause->shared_base = 0\n",
         new="                clsize_t(1)                             # clause->shared_base = 0\n"),
    dict(id="LB14-W1 loadPredicate casts prolog_vars to unsigned short as the pin (KILL the round trip past 16 bits)", file=Q, targets=TARGETS,
         old="            clause.prolog_vars = clsize_t(qlfGetUInt32(fd))     #",
         new="            clause.prolog_vars = clsize_t(qlfGetUInt32(fd) % UInt16)     #"),
    dict(id="LB14-W2 loadPredicate casts variables to unsigned short as the pin (KILL the round trip past 16 bits)", file=Q, targets=TARGETS,
         old="            clause.variables = clsize_t(qlfGetUInt32(fd))\n",
         new="            clause.variables = clsize_t(qlfGetUInt32(fd) % UInt16)\n"),
]
