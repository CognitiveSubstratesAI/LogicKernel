# ORIGINAL: S13RESATOM's mutant list: no swipl-devel counterpart.
# tools/mutants/S13RESATOM.py: the atom slots an engine reserves (src/pl-atom.jl), and the name, the debug mode and the settings of a new
# thread (src/pl-thread.jl). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`.
# The rows of `releaseReservedAtoms` itself are ATOM3-103 to 111. NOT RUN (edit-only).
WB = "test/core_lang/test_s13resatom_wb.jl"
SW = "test/core_lang/test_s13resatom3_swipl.jl"
A3 = "test/core_lang/test_atom3_swipl.jl"
T3 = "test/core_lang/test_thr_t3_class_a_swipl.jl"
T8 = "test/core_lang/test_thr_t8_class_a_swipl.jl"
THX = "test/core_lang/test_s13thx_swipl.jl"
REST1 = "test/core_lang/test_thr_rest1_class_a_swipl.jl"
TARGETS = [WB, SW, A3, T3, T8, THX, REST1]
A = "src/pl-atom.jl"
T = "src/pl-thread.jl"
ATOMS = [WB, A3]
START = [SW, T8, THX, REST1]
COPY = [SW, T3, T8]

MUTANTS = [
    dict(id="S13RESATOM-1 a batch is one slot (KILL WB R1: highest == h + 64)", file=A, targets=ATOMS,
         old="        reserveAtomSlots(atoms, ATOM_RESERVE_BATCH, reserved.index)\n",
         new="        reserveAtomSlots(atoms, 1, reserved.index)\n"),
    dict(id="S13RESATOM-2 an engine's atom is made without its batch (KILL WB R1)", file=A, targets=ATOMS,
         old="    a = ld === nothing ? reserveAtom(atoms) : reserveAtom(atoms, ld)\n",
         new="    a = reserveAtom(atoms)\n"),
    dict(id="S13RESATOM-3 the slot after the next one is handed out (KILL WB R1: the order)", file=A, targets=ATOMS,
         old="    reserved.next += 1\n    index = reserved.index[reserved.next]\n    a = fetchAtomArray(atoms, index)\n    @assert",
         new="    reserved.next += 2\n    index = reserved.index[reserved.next]\n    a = fetchAtomArray(atoms, index)\n    @assert"),
    dict(id="S13RESATOM-4 a new batch starts at its second slot (KILL WB R1: the first atom is at h)", file=A, targets=ATOMS,
         old="        reserveAtomSlots(atoms, ATOM_RESERVE_BATCH, reserved.index)\n        reserved.next = 0\n",
         new="        reserveAtomSlots(atoms, ATOM_RESERVE_BATCH, reserved.index)\n        reserved.next = 1\n"),
    dict(id="S13RESATOM-5 the slots of the last batch are kept beside the new ones (KILL WB R1: 64 slots after the 65th atom)",
         file=A, targets=ATOMS,
         old="    empty!(slots)\n    index = atoms.no_hole_before", new="    index = atoms.no_hole_before"),
    dict(id="S13RESATOM-6 a thread that ends keeps its slots (KILL WB R5)", file=T, targets=[WB],
         old="    releaseReservedAtoms(ld)                            # releaseReservedAtoms(ld)\n", new=""),
    dict(id="S13RESATOM-7 the alias does not name the OS thread (KILL SW R3)", file=T, targets=START,
         old="            set_os_thread_name(alias::T)\n", new="            nothing\n"),
    dict(id="S13RESATOM-8 the first thread of the process is named too (KILL SW R3, when a Julia thread is the process's first)",
         file=T, targets=START,
         old="        if alias !== nothing && !_on_process_thread()\n", new="        if alias !== nothing\n"),
    dict(id="S13RESATOM-9 no OS thread is ever named (KILL SW R3, R4)", file=T, targets=START,
         old="_on_process_thread()::Bool = Sys.islinux() && Int(gettid()) == Int(Libc.getpid())\n", new="_on_process_thread()::Bool = true\n"),
    dict(id="S13RESATOM-10 the debug mode of a new thread is its creator's (KILL SW R1 cases 5, 6)", file=T, targets=START,
         old="        update_debug_mode_from_class(ld, nothing)\n\n        PL_open_foreign_frame(ld)\n",
         new="        PL_open_foreign_frame(ld)\n"),
    dict(id="S13RESATOM-11 the collector's OS thread has no name (KILL SW R4)", file=T, targets=[SW],
         old="    _on_process_thread() || set_os_thread_name_from_charp(\"gc\")\n", new=""),
    dict(id="S13RESATOM-12 the table space pool is the creator's own (KILL SW R2: p !== pool)", file=T, targets=COPY,
         old="        ldnew.tabling.node_pool = new_alloc_pool(pool.name, pool.limit)\n",
         new="        ldnew.tabling.node_pool = pool\n"),
    dict(id="S13RESATOM-13 no table space pool is copied (KILL SW R1 case 4, R2)", file=T, targets=COPY,
         old="        ldnew.tabling.node_pool = new_alloc_pool(pool.name, pool.limit)\n", new="        nothing\n"),
    dict(id="S13RESATOM-14 the string stack tripwire is not copied (KILL SW R2)", file=T, targets=COPY,
         old="    ldnew.fli.string_buffers.tripwire = ldold.fli.string_buffers.tripwire\n", new=""),
    dict(id="S13RESATOM-15 the incomparable flag is not copied (KILL SW R1 case 1, R2)", file=T, targets=COPY,
         old="    ldnew.prolog_flag_incomparable_error = ldold.prolog_flag_incomparable_error\n", new=""),
    dict(id="S13RESATOM-16 the restraints are not copied (KILL SW R1 case 2, R2)", file=T, targets=COPY,
         old="    copy_restraint!(ldnew.tabling.restraint, ldold.tabling.restraint)   #", new="    #"),
    dict(id="S13RESATOM-17 the two sizes of the table restraints are exchanged (KILL SW R1 case 2, R2)", file=T, targets=COPY,
         old="    to.max_table_answer_size = from.max_table_answer_size\n",
         new="    to.max_table_answer_size = from.max_table_subgoal_size\n"),
    dict(id="S13RESATOM-18 the restraint of the components is not copied (KILL SW R2)", file=T, targets=COPY,
         old="    to.max_scc_subgoals = from.max_scc_subgoals\n", new=""),
    dict(id="S13RESATOM-19 the table compile threshold is not copied (KILL SW R2)", file=T, targets=COPY,
         old="    ldnew.table_flags_compile_threshold = ldold.table_flags_compile_threshold\n", new=""),
    dict(id="S13RESATOM-20 the flag table_drop_intermediate is not copied (KILL SW R2)", file=T, targets=COPY,
         old="    ldnew.table_flags_drop_intermediate = ldold.table_flags_drop_intermediate\n", new=""),
    dict(id="S13RESATOM-21 thread_create/3 does not check the affinity (KILL SW R1 cases 7, 8, 9)", file=T, targets=START,
         old="    if affinity !== nothing && set_affinity(ld, affinity::Int) != 0     #", new="    if false     #"),
    dict(id="S13RESATOM-22 a thread refused for its affinity keeps its record and alias (KILL SW R1 case 9)", file=T, targets=START,
         old="        free_thread_info(gd, info)\n        return FFALSE                                   # the error of `get_cpuset` is pending\n",
         new="        return FFALSE\n"),
]
