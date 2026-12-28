# Mutants of S13AGCR6: the atom references of the Prolog flags, the locales, the mutexes, the event hooks and the operators.
# Verdicts: written by the battery, not yet run.
T = ["test/core_lang/test_s13agcr6_swipl.jl"]
C = "test/core_lang/"
TF = T + [C + f"test_{n}_swipl.jl" for n in ("flaggap1", "prolog_flag", "set_flag", "push_flag")]
TL = T + ["test/core_text/test_locale_swipl.jl", C + "test_setlocale_swipl.jl"]
TM = T + [C + "test_mutex1.jl", C + "test_mutex3.jl"]
TE = T + [C + "test_event_swipl.jl"]
TO = T + [C + "test_tail1.jl"]
TARGETS = sorted(set(TF + TL + TM + TE + TO))
F = "src/os/pl-prologflag.jl"
L = "src/os/pl-locale.jl"
M = "src/pl-mutex.jl"
E = "src/pl-event.jl"
O = "src/pl-op.jl"
MUTANTS = [
    dict(id="AGCR6-1 a new flag does not keep its name", file=F, targets=TF,
         old="w = _registered_atom_word!(gd.atoms, gd.atom_symbols, an)",
         new="w = _uncounted_atom_word!(gd.atoms, gd.atom_symbols, an)"),
    dict(id="AGCR6-2 set_flag_atom keeps the old value's reference", file=F, targets=TF,
         old="        PL_unregister_atom(ld, f.a)\n        PL_register_atom(ld, a)\n",
         new="        PL_register_atom(ld, a)\n"),
    dict(id="AGCR6-3 push_prolog_flag of a new table entry does not register the key", file=F, targets=TF,
         old="        register_local_flag(ld, k, nf)\n        PL_register_atom(ld, k)                                 # the partner is pop_prolog_flag\n",
         new="        register_local_flag(ld, k, nf)\n"),
    dict(id="AGCR6-4 pop of an absent flag keeps the key's reference", file=F, targets=TF,
         old="            PL_unregister_atom(ld, k)\n            return true\n",
         new="            return true\n"),
    dict(id="AGCR6-5 a locale alias is not registered", file=L, targets=TL,
         old="    _registered_atom_word!(gd.atoms, gd.atom_symbols, alias)    # PL_register_atom(alias)\n",
         new=""),
    dict(id="AGCR6-6 locale_destroy/1 keeps the alias reference", file=L, targets=TL,
         old="            PL_unregister_atom(ld, la)\n",
         new=""),
    dict(id="AGCR6-7 a named mutex does not register its name", file=M, targets=TM,
         old="        _registered_atom_word!(gd.atoms, gd.atom_symbols, id, ld)  # PL_register_atom(m->id); try_really_destroy_mutex unregisters\n",
         new="        nothing\n"),
    dict(id="AGCR6-8 destroying a named mutex keeps the name's reference", file=M, targets=TM,
         old="            if !m.anonymous\n",
         new="            if m.anonymous\n"),
    dict(id="AGCR6-9 a named listener does not register its name", file=E, targets=TE,
         old="    name === nothing || _registered_atom_word!(gd.atoms, gd.atom_symbols, name, ld)   # free_event_callback unregisters\n",
         new=""),
    dict(id="AGCR6-10 freeing a callback keeps its name's reference", file=E, targets=TE,
         old="    if name !== nothing\n        PL_unregister_atom(\n",
         new="    if false\n        PL_unregister_atom(\n"),
    dict(id="AGCR6-11 a new operator record does not register its name", file=O, targets=TO,
         old="    op === nothing && ld !== nothing && PL_register_atom(ld, name)\n",
         new=""),
]
