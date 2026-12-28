# ORIGINAL: S13HOLD3's mutant list - no swipl-devel counterpart.
# tools/mutants/S13HOLD3.py - the functor a definition holds (pl-proc.c newDefinition, pinProcedure, pinProcedureRef, unallocDefinition at af9e2e7e).
# Format: tools/mutate_drive.py's. KILL names the testset of test/core_lang/test_s13hold3_functor_swipl.jl. Nothing was run when it was written.
F = "test/core_lang/test_s13hold3_functor_swipl.jl"
FUNCTOR = "test/core_lang/test_sync10121_functor.jl"
GCT1 = "test/core_lang/test_s13big1_swipl.jl"
TRIES = ["test/core_lang/test_trie_preds_swipl.jl", "test/core_lang/test_trie_compiled_swipl.jl", "test/core_lang/test_trie_gen_swipl.jl",
         "test/core_lang/test_synb_localtrie_swipl.jl", "test/core_lang/test_tabling_triech_swipl.jl", "test/core_lang/test_s13trieag_wb.jl",
         "test/core_lang/test_s13trieagb_wb.jl"]
TARGETS = [F, FUNCTOR, GCT1] + TRIES
P = "src/pl-proc.jl"
I = "src/pl-incl.jl"
T = "src/pl-thread.jl"
S = "src/pl-setup.jl"


def m(i, file, old, new, targets=None):
    return dict(id="S13HOLD3-" + i, file=file, targets=targets or [F, FUNCTOR, GCT1], old=old, new=new)


MUTANTS = [
    m("no-functor (KILL f01 clause assertz, f02)", P,
      "    def.functor = _definition_functor(m, name, arity, permanent)    # def->functor = fd\n", ""),
    m("volatile-is-permanent (KILL f03: !_hf_permanent, f01 procedure abolish)", P,
      "        lookupFunctorRef(fa.functors, a, arity, ld)     # acquireFunctor", "        lookupFunctorDef(fa.functors, a, arity, ld)     # acquireFunctor"),
    m("permanent-is-counted (KILL f01 clause abolish, f02, f03: plain)", P,
      "        lookupFunctorDef(fa.functors, a, arity, ld)     # permanentFunctor", "        lookupFunctorRef(fa.functors, a, arity, ld)     # permanentFunctor"),
    m("reference-not-recorded (KILL f03: def.functor_ref)", P,
      "    def.functor_ref = !permanent && def.functor != 0    # released", "    def.functor_ref = false    # released"),
    m("reference-not-released (KILL f03: the count after the loser, f01 procedure abolish)", P,
      "    def.functor_ref && releaseFunctor(gd.functors, def.functor)     # releaseFunctor(def->functor->functor)\n", ""),
    m("released-without-a-reference (KILL f04: the count after the instance)", P,
      "    def.functor_ref && releaseFunctor(gd.functors, def.functor)     # releaseFunctor", "    releaseFunctor(gd.functors, def.functor)     # releaseFunctor"),
    m("pin-not-permanent (KILL f03: the lookup)", P,
      "                _permanent_definition_functor(m, proc.definition)   # permanentFunctor(f)\n", ""),
    m("pin-by-reference-not-permanent (KILL f03: pinProcedureRef)", P,
      "    def.functor == 0 || permanentFunctor(gd.functors, def.functor)\n    return nothing\nend\n", "    return nothing\nend\n"),
    m("name-keeps-the-lookup (KILL f01 procedure abolish: the atoms left)", P,
      "    has_blob_handle(name) || PL_unregister_atom(fa.atoms, a, ld)\n    return f\n", "    return f\n"),
    m("instance-counts (KILL f04: !inst.functor_ref)", T,
      "    local_def.functor = def.functor  ", "    local_def.functor_ref = def.functor_ref\n    local_def.functor = def.functor  "),
    m("copy-shares-the-table (KILL f02: the copied database)", I,
      "    y.functor_atoms = Base.deepcopy_internal(s.functor_atoms, stay) ", "    y.functor_atoms = s.functor_atoms "),
    m("boot-definition-without-functor (KILL f02: count of 0)", S,
      "    dc_def.functor = _definition_functor(system, dc, 0, true)   # newDefinition: permanentFunctor(fd->functor)\n", ""),
    m("cleared-trie-keeps-its-keys (KILL f05 w_trie: 40 names)", "src/pl-trie.jl",
      "        (n.flags & TN_CHUNKED) == 0 && release_key(gd.atoms, n.key, ld)\n        n.value != 0", "        n.value != 0", [F] + TRIES),
    m("cleared-trie-keeps-its-values (KILL f05 w_trie: 40 names)", "src/pl-trie.jl",
      "        n.value != 0 && release_value(gd, tr, n.value, ld)\n", "", [F] + TRIES),
]
