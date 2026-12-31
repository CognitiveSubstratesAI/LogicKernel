# ORIGINAL: S13DIVFLAG's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13DIVFLAG.py - a thread's own table of Prolog flags, the module current_prolog_flag/2 reads in, PL_set_prolog_flag.
# NOT RUN (edit-only). `row N` is the row of test_s13divflag_swipl.jl's program, `wb` its white-box testsets.
F = "test/core_lang/test_s13divflag_swipl.jl"
T = [F]
TARGETS = [
    F, "test/core_lang/test_prolog_flag_swipl.jl", "test/core_lang/test_push_flag_swipl.jl",
    "test/core_lang/test_set_flag_swipl.jl", "test/core_lang/test_flaggap1_swipl.jl"
]
P = "src/os/pl-prologflag.jl"


def m(id, old, new, targets=T, file=P):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("S13DF-L1 lookupFlag does not read the thread's table (KILL row 4, wb `=== f`)",
      "    if (flags & FF_LOCAL) != 0 && ld !== nothing\n", "    if false\n"),
    m("S13DF-L2 lookupFlag answers from the global table when only FF_LOCAL is asked (KILL wb, before the copy exists: `lookupFlag(.., FF_LOCAL) === nothing`)",
      "    if f === nothing && (flags & FF_GLOBAL) != 0\n", "    if f === nothing\n"),
    m("S13DF-L3 an accessed local flag does not mark the global one (KILL wb accessed)",
      "                fg.flags |= FF_ACCESSED\n", "                nothing\n"),
    m("S13DF-S1 set_prolog_flag/2 does not localise the flag once a second thread was made (KILL rows 7, 8, 15)",
      "        if gd.statistics_threads_created > 1 && (flags & FF_GLOBAL) == 0 &&\n",
      "        if false && (flags & FF_GLOBAL) == 0 &&\n"),
    m("S13DF-S2 it localises the flag while one thread exists (KILL row 3: scope global)",
      "        if gd.statistics_threads_created > 1 && (flags & FF_GLOBAL) == 0 &&\n",
      "        if (flags & FF_GLOBAL) == 0 &&\n"),
    m("S13DF-S3 a shared flag is localised too (KILL row 12)",
      "            (f.flags & FF_SHARED) == 0                  # localised Prolog flag\n",
      "            true                                        # localised Prolog flag\n"),
    m("S13DF-S4 local(true) creates a global flag (KILL rows 6, 10)",
      "        if (flags & FF_LOCAL) != 0\n            register_local_flag(ld, k, f)\n",
      "        if false\n            register_local_flag(ld, k, f)\n"),
    m("S13DF-S5 the thread's own flag is not found by set_prolog_flag/2 (KILL row 8: a second local flag is refused by the assertion)",
      "    f = if ltab !== nothing && (flags & FF_GLOBAL) == 0\n", "    f = if false\n"),
    m("S13DF-S6 FF_GLOBAL writes the thread's copy only (KILL row 9: global value 9)",
      "    f = if ltab !== nothing && (flags & FF_GLOBAL) == 0\n", "    f = if ltab !== nothing\n"),
    m("S13DF-S7 create_prolog_flag/3 leaves the thread's copy as it was (KILL row 9: local value 9)",
      "            lookupFlag(gd, _atom_word!(ld, k), ld, FF_LOCAL) !== nothing\n", "            false\n"),
    m("S13DF-P1 push_prolog_flag/2 changes the global flag (KILL row 4)",
      "    if (f.flags & FF_ISLOCAL) == 0\n        f = copy_prolog_flag(ld, f)\n",
      "    if false\n        f = copy_prolog_flag(ld, f)\n"),
    m("S13DF-P2 pop_prolog_flag/1 deletes an absent flag from the global table (KILL row 5: the flag is still there)",
      "            deletePrologFlag!(tab, w)\n", "            deletePrologFlag!(gd, w)\n"),
    m("S13DF-E1 the walk starts at the global table (KILL rows 4, 6: scope local first)",
      "                e.is_local = ld.prolog_flag_table !== nothing   # ATOM_local if there is a local table, else ATOM_global\n",
      "                e.is_local = false\n"),
    m("S13DF-E2 the global walk repeats a flag the thread has (KILL rows 4, 7, 8)",
      "                if !e.explicit_scope && !e.is_local && ltab !== nothing &&\n",
      "                if false && ltab !== nothing &&\n"),
    m("S13DF-E3 a named scope `global` skips the flags the thread has (KILL rows 4, 9, 15)",
      "                if !e.explicit_scope && !e.is_local && ltab !== nothing &&\n",
      "                if !e.is_local && ltab !== nothing &&\n"),
    m("S13DF-E4 the walk ends with the thread's table (KILL row 5 and every row that reads a global flag after row 4)",
      "                e.is_local = false                          # on to the global table\n                e.next = 1\n",
      "                break\n"),
    m("S13DF-M1 current_prolog_flag/2 reads a module's flag in `user` while a file is loaded (KILL row 1)",
      "        ok, module_ = PL_strip_module(gd, ld, key, MODULE_parse(ld), key)\n",
      "        ok, module_ = PL_strip_module(gd, ld, key, MODULE_user(gd).index, key)\n"),
    m("S13DF-C1 a new thread's table holds the creator's flags themselves (KILL wb `c !== f`)",
      '_atom_word!(by, k), k, copySymbolPrologFlagTable(by, k, f)\n            )', "_atom_word!(by, k), k, f)"),
    m("S13DF-C6 the copy looks its names up in the cache of the engine it copies (KILL wb `isempty(ld.atom_words)`)",
      "_atom_word!(by, k), k, copySymbol", "_atom_word!(ld, k), k, copySymbol"),
    m("S13DF-C7 copy_local_data! hands the copied engine on (KILL wb: the second `isempty(ld.atom_words)`)",
      "copyPrologFlagTable(gd, ldold, caller)", "copyPrologFlagTable(gd, ldold)", file="src/pl-thread.jl"),
    m("S13DF-C8 the prompt is counted through the copied engine (KILL wb: the second `isempty(ld.atom_words)`)",
      "PL_register_atom(caller, ldold.prompt_current)", "PL_register_atom(ldold, ldold.prompt_current)", file="src/pl-thread.jl"),
    m("S13DF-C2 the end of a table does not empty its flags (KILL wb: the flag is FT_INTEGER)",
      "            freeSymbolPrologFlagTable(ld, tab.names[i], f)\n", "            nothing\n"),
    m("S13DF-C3 the end of a table leaves it with the thread (KILL wb `=== nothing`)",
      "    ld.prolog_flag_table = nothing\n", "    nothing\n"),
    m("S13DF-C4 copy_local_data! gives a new thread no flag table (KILL rows 8, 16, 20)",
      "    ldnew.prolog_flag_table = copyPrologFlagTable(gd, ldold, caller)    # copyHTableWP(ldold->prolog_flag.table), under L_PLFLAG\n",
      "    nothing\n", file="src/pl-thread.jl"),
    m("S13DF-C5 the end of a thread keeps its flag table (KILL wb: freePrologLocalData! empties the copy)",
      "        destroyPrologFlagTable!(gd, ld)                     # destroyHTableWP(ld->prolog_flag.table), under L_PLFLAG\n",
      "        nothing\n", file="src/pl-setup.jl"),
    m("S13DF-F1 PL_set_prolog_flag ignores its FF_* bits for an atom (KILL wb FF_READONLY)",
      "    rval = _set_prolog_flag_by_term(gd, ld, name, String(val), FT_ATOM | flags)\n",
      "    rval = _set_prolog_flag_by_term(gd, ld, name, String(val), FT_ATOM)\n"),
    m("S13DF-F2 PL_set_prolog_flag leaves the engine's bit of tty_control while the I/O is down (KILL wb truePrologFlag)",
      "    if index != 0 && (flags & FF_KEEP) == 0\n", "    if false\n"),
]
