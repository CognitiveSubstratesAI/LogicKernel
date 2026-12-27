# ORIGINAL: S13TGTI's mutant list - no swipl-devel counterpart.
# tools/mutants/S13TGTI.py - the changes of 11.1.0 in pl-thread.c (thread handles, popping a predicate reference out of order), os/pl-file.c
# (the reference counts of the current input), os/pl-prologflag.c (gc_code), os/pl-os.c (PL_save_ctty) and pl-atom.c (countLocalSlots).
#   tools/mutate.sh run tools/mutants/S13TGTI.py
TH = "test/core_lang/test_sync1110_thread.jl"
OS = "test/files/test_sync1110_os.jl"
IN = "test/core_lang/test_init17_swipl.jl"
LA = "test/core_lang/test_sync10121_localatom.jl"
HA = "test/core_lang/test_sync10121_handle.jl"
FI = "test/files/test_file1_rest.jl"
TARGETS = [TH, OS, IN, LA, HA, FI]
T = "src/pl-thread.jl"
F = "src/os/pl-file.jl"
P = "src/os/pl-prologflag.jl"


def m(id, file, old, new, targets):
    return dict(id="S13TGTI-" + id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    # ---- create_thread_handle_, init_interactor_mutex (tgi1, tgi2)
    m("H1 anybody makes the handle of a reserved thread (KILL tgi1)", T,
      "(!owner && info.status == PL_THREAD_RESERVED)", "false", [TH, HA]),
    m("H2 nobody makes the handle of a reserved thread (KILL tgi1)", T,
      "(!owner && info.status == PL_THREAD_RESERVED)", "info.status == PL_THREAD_RESERVED", [TH, HA]),
    m("H3 a second mutex replaces the first (KILL tgi2)", T,
      "    th.interactor_mutex === nothing && (th.interactor_mutex = ReentrantLock())\n",
      "    th.interactor_mutex = ReentrantLock()\n", [TH, HA]),
    m("H4 a handle made too early never gets a mutex (KILL tgi2)", T,
      "    th.interactor_mutex === nothing && (th.interactor_mutex = ReentrantLock())\n", "", [TH, HA]),
    # ---- thread_thread_property (tgi3)
    m("P1 the thread's atom stays registered (KILL tgi3, the count of references)", T,
      "    rc = PL_unify_atom(ld, prop, thread::T)\n    PL_unregister_atom(gd.atoms, blob_handle(thread::T), ld)\n",
      "    rc = PL_unify_atom(ld, prop, thread::T)\n", [TH, HA]),
    m("P2 the alias of the thread is not read (KILL tgi3)", T,
      "            alias = symbol_alias(gd, blob_handle(thread::T))\n", "", [TH, HA]),
    # ---- popPredicateAccessOutOfOrder (tgi4)
    m("O1 the entries above are not moved (KILL tgi4)", T,
      "                    _set_def_ref!(refs, top, def_ref(refs, top + 1))\n", "", [TH]),
    m("O2 the last entry is not moved (KILL tgi4)", T,
      "                while top < last\n                    _set_def_ref!", "                while top < last - 1\n                    _set_def_ref!", [TH]),
    # ---- the input contexts, see/1 and seen/0 (tgo1, tgo2)
    m("I1 a context takes no reference to its stream (KILL tgo2)", F,
      "    s === nothing || Sacquire(s)\n    c = input_context{T}(", "    c = input_context{T}(", [OS, FI]),
    m("I2 a context keeps its reference when it is popped (KILL tgo1, tgo2)", F,
      "        s === nothing || Srelease(s, ld)\n        ld.read_source.file = c.term_file", "        ld.read_source.file = c.term_file", [OS, FI]),
    m("I3 a closed stream is restored (KILL tgo2)", F,
      "s !== nothing && s.magic == SIO_MAGIC ? s : Suser_input(ld)", "s !== nothing ? s : Suser_input(ld)", [OS, FI]),
    m("I4 the popped stream becomes the input without a reference (KILL tgo1)", F,
      "        setStandardStream(\n            ld, SNO_CURRENT_INPUT,\n            s !== nothing && s.magic == SIO_MAGIC ? s : Suser_input(ld)\n        )\n",
      "        ld.IO_streams[SNO_CURRENT_INPUT + 1] =\n            s !== nothing && s.magic == SIO_MAGIC ? s : Suser_input(ld)\n", [OS, FI]),
    m("I5 see/1 makes the file the input without a reference (KILL tgo1)", F,
      "        push_input_context(ld, mk_sym(T, :see))         # push_input_context(ATOM_see)\n        setStandardStream(ld, SNO_CURRENT_INPUT, s)\n",
      "        push_input_context(ld, mk_sym(T, :see))         # push_input_context(ATOM_see)\n        ld.IO_streams[SNO_CURRENT_INPUT + 1] = s\n", [OS, FI]),
    # ---- setGCCode (tgo3): each level, the error
    m("G1 false is taken for clause (KILL tgo3)", P, "        level = GC_CODE_FALSE\n", "        level = GC_CODE_CLAUSE\n", [OS]),
    m("G2 clause is taken for false (KILL tgo3)", P, "        level = GC_CODE_CLAUSE\n", "        level = GC_CODE_FALSE\n", [OS]),
    m("G3 procedure is taken for clause (KILL tgo3)", P, "        level = GC_CODE_PROCEDURE\n", "        level = GC_CODE_CLAUSE\n", [OS]),
    m("G4 module is taken for procedure (KILL tgo3)", P, "        level = GC_CODE_MODULE\n", "        level = GC_CODE_PROCEDURE\n", [OS]),
    m("G5 another value is accepted (KILL tgo3, the domain error)", P,
      "        return PL_error(ld, ERR_DOMAIN, mk_sym(T, :gc_code), _flag_atom_ref(ld, a))\n", "        return true\n", [OS]),
    # ---- PL_save_ctty, PL_restore_ctty (test_init17_swipl)
    m("C1 PL_save_ctty answers a state that holds nothing (KILL init17, /dev/null)", "src/os/pl-os.jl",
      "    any(cs -> cs.dup >= 0, state) && return state\n", "    return state\n", [IN]),
    m("C2 PL_restore_ctty does nothing (KILL init17, the duplicate stays open)", "src/os/pl-os.jl",
      "    state === nothing || restore_ctty(state)\n", "", [IN]),
    # ---- the keys of $local_atoms/2 (la15)
    m("L1 slots counts the chunks without atoms only (KILL la15)", "src/pl-fli.jl",
      "countLocalSlots(ld.atoms, ld).slots\n", "countLocalSlots(ld.atoms, ld).empty_slots\n", [LA]),
    m("L2 empty is the number of their slots (KILL la15)", "src/pl-fli.jl",
      "countLocalSlots(ld.atoms, ld).empty\n", "countLocalSlots(ld.atoms, ld).empty_slots\n", [LA]),
    m("L3 empty_slots is the number of chunks (KILL la15)", "src/pl-fli.jl",
      "countLocalSlots(ld.atoms, ld).empty_slots\n", "countLocalSlots(ld.atoms, ld).empty\n", [LA]),
    m("L4 every chunk counts as empty (KILL la15, the chunk in use)", "src/pl-atom.jl",
      "        if c.used == 0\n            empty += 1\n", "        if true\n            empty += 1\n", [LA]),
]
