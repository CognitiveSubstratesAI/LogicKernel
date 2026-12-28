# ORIGINAL: the mutant list of S13LAST, the last functions of the packages' C files - no swipl-devel counterpart. NOTHING was
# run when this list was written. Each id names the testset that kills it.
#   tools/mutate.sh run tools/mutants/S13LAST.py
SG = "test/library/test_s13leaf5_sgml.jl"
RW = "test/library/test_s13rest1_wb.jl"
TC = "test/core_lang/test_s13thrc_wb.jl"
BO = "test/library/test_s13bdb_swipl.jl"
OD = "test/library/test_s13odbct_wb.jl"
UT = "test/library/test_s13utf8_swipl.jl"
TARGETS = [SG, RW, TC, BO, OD, UT]
U = "packages/sgml/util.jl"
B = "packages/bdb/bdb4pl.jl"
O = "packages/odbc/odbc_install.jl"
N = "packages/utf8proc/unicode4pl.jl"


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13LAST-1 wputs: the text goes on past its zero (KILL S13LEAF5 sgml util.c strings)", U,
      "Char(sgml_at(s, i)) for i in 1:istrlen(s)", "Char(sgml_at(s, i)) for i in 1:length(s)", [SG]),
    m("S13LAST-2 wputs: nothing is written (KILL S13LEAF5 sgml util.c strings)", U,
      "    print(err, String(Char[Char(sgml_at(s, i)) for i in 1:istrlen(s)]))    # fwprintf(stderr, L\"%ls\", s)\n", "", [SG]),
    m("S13LAST-3 free_transaction_stack: the stack stays (KILL S13REST1 process.c, time.c, nonblockio.c, bdb4pl.c; S13LAST a thread's transaction stack)", B,
      "        delete!(st.transactions, PL_thread_self(ld))\n", "", [RW, TC, BO]),
    m("S13LAST-4 install_bdb4pl: no hook at the exit of a thread (KILL S13LAST a thread's transaction stack)", B,
      "    PL_thread_at_exit(gd, ld, free_transaction_stack, nothing, true)   # pthread_key_create(&transaction_key, ...)\n", "", [TC, RW, BO]),
    m("S13LAST-5 current_transaction: a thread without a stack makes one (KILL S13REST1 process.c, time.c, nonblockio.c, bdb4pl.c)", B,
      "        get(st.transactions, PL_thread_self(ld), nothing)\n",
      "        get!(Vector{bdb_transaction_rec}, st.transactions, PL_thread_self(ld))\n", [RW, TC, BO]),
    m("S13LAST-6 uninstall_odbc: the handle stays (KILL S13LAST uninstall_odbc)", O,
      "            st.henv = C_NULL\n", "", [OD]),
    m("S13LAST-7 uninstall_odbc: SQLFreeEnv is not called (KILL S13LAST uninstall_odbc)", O,
      "            fn === nothing || @ccall gc_safe = true $fn(st.henv::SQLHANDLE)::SQLRETURN\n", "", [OD]),
    m("S13LAST-8 install_unicode4pl: the old hook is not kept (KILL S13LAST uninstall_unicode4pl)", N,
      "    gd.atoms.unicode4pl_old_hook = PL_atom_normalize_hook(", "    PL_atom_normalize_hook(", [UT]),
    m("S13LAST-9 uninstall_unicode4pl: the hook is removed (KILL S13LAST uninstall_unicode4pl)", N,
      "    PL_atom_normalize_hook(gd, ld, gd.atoms.unicode4pl_old_hook)\n",
      "    PL_atom_normalize_hook(gd, ld, nothing)\n", [UT]),
]
