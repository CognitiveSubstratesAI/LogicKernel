# ORIGINAL: S13SOCKGC's mutant list — no swipl-devel counterpart. The format is tools/mutate_drive.py's; `old` occurs once.
# The blob atom of sockets and memory files (socket.c, tipc.c, nonblockio.c, memfile.c). Re-anchored on the joined tree (S13MUTL). Not run.
T = ["test/library/test_s13sockgc_wb.jl"]
TS = T + ["test/library/test_s13gl1_wb.jl", "test/library/test_s13tipc_swipl.jl", "test/library/test_s13relp_wb.jl"]
TM = T + ["test/library/test_s13cmemf_swipl.jl"]
M17 = ["test/core_lang/test_s13mut17.jl"]     # no stream is closed: a missing reference is seen as a number
TARGETS = T + TS[1:] + TM[1:] + M17

N = "packages/clib/nonblockio.jl"
S = "packages/clib/socket.jl"
M = "packages/clib/memfile.jl"

MUTANTS = [
    dict(id="SOCKGC-1 the socket's acquire hook records nothing (row: s.symbol == a)", file=S, targets=T,
         old='''    nbio_set_symbol(s, s.atoms::atoms_t, symbol)
''',
         new='''    nothing
'''),
    dict(id="SOCKGC-2 release does not close the socket (row: release closes the streams)", file=S, targets=T,
         old='''    nbio_closesocket(ld, s)                                     # no-op if already done
''',
         new=""),
    dict(id="SOCKGC-3 release does not free the record (row: !haskey after release)", file=S, targets=T,
         old='''    freeSocket(s)
    return true''',
         new='''    return true'''),
    dict(id="SOCKGC-4 a stream of a socket takes no reference (row: c0 + 2)", file=N, targets=M17,
         old='''    s.symbol != 0 && atoms !== nothing && PL_register_atom(atoms, s.symbol)
''',
         new='''    nothing
'''),
    dict(id="SOCKGC-5 freeSocket deletes an open socket (row: open, only the symbol goes)", file=N, targets=TS,
         old='''    if s.socket < 0                                             # s->magic''',
         new='''    if true                                                     # s->magic'''),
    dict(id="SOCKGC-6 closeSocket keeps a record without a symbol (row: the record goes)", file=N, targets=TS,
         old='''    s.symbol == 0 && _nbio_forget(s)                            # if ( !s->symbol ) free(s);
''',
         new=""),
    dict(id="SOCKGC-7 closeSocket frees a record with a symbol (row: the blob keeps the record)", file=N, targets=TS,
         old='''    s.symbol == 0 && _nbio_forget(s)                            # if''',
         new='''    _nbio_forget(s)                                             # if'''),
    dict(id="SOCKGC-8 opening a memory file takes no reference (row: open)", file=M, targets=TM,
         old='''        PL_register_atom(ld.atoms, m.symbol)
''',
         new='''        nothing
'''),
    dict(id="SOCKGC-9 closing a memory file drops no reference (row: opened and closed)", file=M, targets=TM,
         old='''    counted && atoms !== nothing && PL_unregister_atom(atoms, m.symbol)''',
         new='''    counted && atoms !== nothing && nothing'''),
    dict(id="SOCKGC-10 the source atom takes no reference (row: c1 >= 1)", file=M, targets=TM,
         old='''    PL_register_atom(ld.atoms, m.atom)                          # PL_register_atom(m->atom)
''',
         new='''    nothing
'''),
    dict(id="SOCKGC-11 release of a memory file destroys nothing (row: MEMFILE_CMAGIC)", file=M, targets=T,
         old='''    destroy_memory_file(mf::clib_memfile)
''',
         new='''    nothing
'''),
]
