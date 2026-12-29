# ORIGINAL: the mutant list of S13TGTE, the changes of pl-vmi.c, pl-wam.c, pl-comp.c, pl-proc.c and pl-atom.c from V10.1.21 to af9e2e7e
# (11.1.0) - no swipl-devel counterpart. Written by S13TGTN; NOTHING was run when this list was written. Each id names the testset of
# test/core_lang/test_sync1110_comp_swipl.jl that kills it.
#   tools/mutate.sh run tools/mutants/S13TGTE.py
T = "test/core_lang/test_sync1110_comp_swipl.jl"
Q = "test/foreign/test_query.jl"
TARGETS = [T, Q]
W = "src/pl-wam.jl"
C = "src/pl-comp.jl"
P = "src/pl-proc.jl"
A = "src/pl-atom.jl"


def m(id, file, old, new, targets=None, **kw):
    return dict(id=id, file=file, old=old, new=new, targets=targets or [T], **kw)


MUTANTS = [
    m("S13TGTE-1 S_STATIC: lTop stays where the call left it when no clause matches (KILL syc1 b)", W,
      "    if ss_cl === nothing\n        setLTop!(ld, argFrameP(ld.frames[FR].base, DEF.arity))  # lTop = (LocalFrame)argFrameP(FR, DEF->functor->arity)\n",
      "    if ss_cl === nothing\n"),
    m("S13TGTE-2 put_bound_var: an unbound variable is linked too (KILL syc2)", W,
      "    isVar(ld.slots[i]) && return false              # if ( unlikely(isVar(*p)) )\n",
      ""),
    m("S13TGTE-3 open_call_frame: no parent (KILL syc3)", W,
      "    nfr.parent = fr\n    setFramePredicate(nfr, def)                     # TBD\n",
      "    setFramePredicate(nfr, def)                     # TBD\n"),
    m("S13TGTE-4 open_call_frame: the PC is not saved in the child (KILL syc3)", W,
      "    nfr.programPointer = pc                         # save PC in child\n",
      ""),
    m("S13TGTE-5 open_call_frame: the clause of an older frame stays (KILL syc3)", W,
      "    nfr.clause = nothing                            # for save atom-gc\n    nfr.fctx",
      "    nfr.fctx"),
    m("S13TGTE-6 open_call_frame: the foreign context of an older frame stays (KILL syc3)", W,
      "    nfr.clause = nothing                            # for save atom-gc\n    nfr.fctx = UInt(0)\n",
      "    nfr.clause = nothing                            # for save atom-gc\n"),
    m("S13TGTE-7 A_ADD: the overflow is not seen (KILL syc4)", W,
      "        if !aa_ovf\n",
      "        if true\n"),
    m("S13TGTE-8 A_MUL: the overflow is not seen (KILL syc4)", W,
      "        if !am_ovf\n",
      "        if true\n"),
    m("S13TGTE-9 discardForeignFrame: the context stays (KILL syc5)", W,
      "    f.fctx = UInt(0)                                # fr->clause = NULL\n    return nothing\n",
      "    return nothing\n"),
    m("S13TGTE-10 release_compile_procs: the compiler's references stay (KILL syc6, syc7)", C,
      "    for p in ci.procs\n        releaseProcedureRef(p)\n    end\n    empty!(ci.procs)",
      "    empty!(ci.procs)"),
    m("S13TGTE-11 compileClause: release_compile_procs is not called (KILL syc6, syc7)", C,
      "    release_compile_procs(ci)                                  # after registering",
      "    # after registering"),
    m("S13TGTE-12 register_clause_symbols: a called procedure is not counted (KILL syc6)", C,
      "f -> acquireFunctor(gd.functors, f), ld, acquireProcedureRef,",
      "f -> acquireFunctor(gd.functors, f), ld, p -> nothing,"),
    m("S13TGTE-13 register_clause_symbols: a module of the code is not counted (KILL syc6)", C,
      "        m -> acquireModulePtr(gd, m)\n    )\n    return nothing\nend\n\n# PORT: pl-comp.c release_compile_procs",
      "        m -> nothing\n    )\n    return nothing\nend\n\n# PORT: pl-comp.c release_compile_procs"),
    m("S13TGTE-14 forAtomsAndFunctorsInClause: the NULL operand of I_CALLATM is a module index (KILL syc6)", C,
      "op -> op == 0 || mfunc(gd.modules[Int(op)])",
      "op -> mfunc(gd.modules[Int(op)])"),
    m("S13TGTE-15 assert_proc: a clause does not keep the definition of an unpinned procedure (KILL syc8)", C,
      "        ATOMIC_OR(clause, Val(:flags), CL_DEF_REF)\n",
      ""),
    m("S13TGTE-16 assert_proc: the flag without the count (KILL syc8)", C,
      "        ATOMIC_ADD(def, Val(:clause_refs), 1)\n        ATOMIC_OR(clause, Val(:flags), CL_DEF_REF)\n",
      "        ATOMIC_OR(clause, Val(:flags), CL_DEF_REF)\n"),
    m("S13TGTE-17 assert_proc: a pinned procedure's definition is counted too (KILL syc8)", C,
      "        (@atomic proc.flags) & PROC_PINNED == 0 &&\n        def === proc.definition &&\n",
      "        def === proc.definition &&\n"),
    m("S13TGTE-18 copy_predicate_clauses: the copy has the flag and no count (KILL syc9)", P,
      "~(CL_DEF_REF | CL_ERASED | DBREF_CLAUSE",
      "~(CL_ERASED | DBREF_CLAUSE"),
    m("S13TGTE-19 assert_proc: the imported predicate is overruled after the compile (KILL syc10)", C,
      "    if loc !== nothing && !overruleImportedProcedure(gd, ld, proc, mhead)          # See (*)\n        return nothing\n    end\n",
      ""),
    m("S13TGTE-20 returnEmptyLocalChunks: as many chunks as there are, not as many as needed (KILL syc11)", A,
      "        if empty[s + 1] > need\n            empty[s + 1] = need\n        end\n",
      ""),
    m("S13TGTE-21 returnEmptyLocalChunks: the chunks with the fewest slots stay (KILL syc11)", A,
      "    for s in LOCAL_CHUNK_SIZE:-1:1\n        need",
      "    for s in 1:LOCAL_CHUNK_SIZE\n        need"),
    m("S13TGTE-22 returnEmptyLocalChunks: an empty chunk without slots stays (KILL syc11)", A,
      "    empty[1] = 0\n\n",
      "\n"),
    m("S13TGTE-23 returnEmptyLocalChunks: the chunks in use are not counted (KILL syc11)", A,
      "        if c.used != 0\n            capacity += slots\n        else\n            empty[slots + 1] += 1\n        end\n",
      "        if c.used == 0\n            empty[slots + 1] += 1\n        end\n"),
]
