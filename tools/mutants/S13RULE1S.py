# ORIGINAL: S13RULE1S's mutant list: no swipl-devel counterpart.
# Mutation battery of the notes whose reason was no reason (test/core_lang/test_s13rule1s_wb.jl).
# Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION read off the test rows, none observed.
TW = "test/core_lang/test_s13rule1s_wb.jl"
SH = "test/core_lang/test_shared_tables_swipl.jl"
IDG = "test/core_lang/test_tabling_idg_swipl.jl"
TARGETS = [TW, SH, IDG]
TAB = "src/pl-tabling.jl"
TH = "src/pl-thread.jl"
MUTANTS = [
    dict(id="S13RULE1S-A1 tbl_variant_table does not ask that the frame is in a reset/3 (KILL idg19, the last row)", file=TAB, targets=[IDG],
         old="        @assert (ld.frames[ld.environment_frame].flags & FR_INRESET) != 0   # assert(ison(environment_frame, FR_INRESET))\n", new=""),
    dict(id="S13RULE1S-A2 update_delay_list_any takes a node with a variable (KILL `varn`)", file=TAB, targets=[TW],
         old="                            @assert is_ground_trie_node(at, an)\n", new=""),
    dict(id="S13RULE1S-A3 update_delay_list_any takes any term for the trie (KILL `[f(x)+1]`)", file=TAB, targets=[TW],
         old="                        @assert isAtomW(aw)                     # assert(isAtom(*p))\n", new=""),
    dict(id="S13RULE1S-A4 update_delay_list_any takes an answer of a moded table that is no Ret/ModeArgs (KILL `ret(a)`)", file=TAB, targets=[TW],
         old="                                @assert PL_is_functor(ld, p, mk_sym(T, :/), 2)  # assert(hasFunctor(*p, FUNCTOR_divide2))\n", new=""),
    dict(id="S13RULE1S-J1 a join of the main thread is not refused (KILL the row of thread_join/2)", file=TH, targets=[TW],
         old="            info === ld.thread_info || info.detached || info.joining_by != 0 ||\n            info.task === nothing\n",
         new="            info === ld.thread_info || info.detached || info.joining_by != 0\n"),
    dict(id="S13RULE1S-L1 the lock of the shared tables is not counted (KILL `t([0,2,2,4,6,8])`)", file=TAB, targets=[TW],
         old="    m.count += UInt64(1)\n    m.lock_count += UInt32(1)\n\n    return nothing\n", new="    m.lock_count += UInt32(1)\n\n    return nothing\n"),
    dict(id="S13RULE1S-L2 no collision is counted (KILL the row of the second taker)", file=TAB, targets=[TW],
         old="        m.collisions += UInt32(1)\n        lock(l)\n", new="        lock(l)\n"),
    dict(id="S13RULE1S-L3 cleanupTabling leaves the mutex on the chain (KILL the last row)", file=TAB, targets=[TW],
         old="    deleteSimpleMutex(gd, gd.tabling_mutex)\n", new=""),
    dict(id="S13RULE1S-L4 abolish_shared_table takes the mutex uncounted (KILL `t([0,2,2,4,6,8])`)", file=TAB, targets=[TW, SH],
         old="    LOCK_SHARED_TABLE(gd)\n    try\n        if atrie.tid == 0 ", new="    lock(gd.tabling_cvar)\n    gd.tabling_mutex.lock_count += UInt32(1)\n    try\n        if atrie.tid == 0 "),
]
