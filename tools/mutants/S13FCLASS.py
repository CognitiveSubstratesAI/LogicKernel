# ORIGINAL: S13FCLASS's mutant list: no swipl-devel counterpart.
# tools/mutants/S13FCLASS.py: the source repairs of the step S13FCLASS (fault classes looked for in the whole tree). Run ONCE, in CI. Format:
# tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. NOT RUN.
# TARGETS (audit D-0238): every test file that reaches the mutated code.
WB = "test/foreign/test_s13fclass_wb.jl"
JPL = [WB, "test/foreign/test_jpl_convert.jl", "test/foreign/test_jpl_pool.jl"]
FFI = [WB, "test/library/test_s13cppx_ffi.jl"]
SSL = [WB, "test/library/test_s13sslt_wb.jl"]
# not test_s13plt_clib.jl, the whole package's tests, which reaches both too: on the twelfth upload it took the unchanged baseline past its limit
# (run 51904377786), and the rows were caught by the files before it
CONN = [WB, "test/library/test_s13csock2_swipl.jl"]
PROC = [WB, "test/library/test_s13cproc_swipl.jl"]
ROWS = ["test/library/test_s13rows12_pk_wb.jl"]
FIN = [WB, "test/core_lang/test_cleanup_swipl.jl"]
TARGETS = [*dict.fromkeys([*JPL, *FFI, *SSL, *CONN, *PROC, *FIN, "test/library/test_s13tab_swipl.jl", *ROWS])]

MUTANTS = [
    dict(id="S13FCLASS-1 jni_term_to_charP: the atom's own vector (KILL a char * of an atom is a copy without the 0 byte)",
         file="packages/jpl/jpl_convert.jl", targets=JPL,
         old="    return s[1:_c_strlen(s)]\n", new="    return s\n"),
    dict(id="S13FCLASS-2 jni_set_default_jvm_opts: the 0 byte stays in the option (KILL ROWS)",
         file="packages/jpl/jpl_pool.jl", targets=ROWS,
         old="String(s[1:_c_strlen(s)])", new="String(copy(s))"),
    dict(id="S13FCLASS-3 nbio_get_port: the 0 byte stays in the name (KILL the name of a service reaches getservbyname)",
         file="packages/clib/nonblockio.jl", targets=[WB],
         old="String(name[1:_c_strlen(name)])", new="String(copy(name))"),
    dict(id="S13FCLASS-4 _ffi_atom_string: the 0 byte stays (KILL a char * of an atom is a copy without the 0 byte)",
         file="packages/cpp/test_ffi.jl", targets=FFI,
         old="    return _atom_cstring(ld, t)\n", new="    return String(Char.(PL_get_atom_chars(ld, t)))\n"),
    dict(id="S13FCLASS-5 system_cacert_filename: the 0 byte stays (KILL the flag is read up to its 0 byte)",
         file="packages/ssl/ssl4pl.jl", targets=SSL,
         old="(cacert_filename = s[1:_c_strlen(s)])", new="(cacert_filename = s)"),
    dict(id="S13FCLASS-6 _connect_wait: a signal does not end the wait (KILL a signal ends the wait of connect)",
         file="packages/clib/nonblockio.jl", targets=[*CONN, *ROWS],
         old="if S__poll(ld, nothing, fd, _POLLOUT, -1) == S_SIGNALLED\n                err = Int(Libc.EINTR)",
         new="if S__poll(ld, nothing, fd, _POLLOUT, -1) == S_SIGNALLED\n                err = 0"),
    dict(id="S13FCLASS-7 _connect_wait: the socket stays non-blocking (KILL the socket blocks again)",
         file="packages/clib/nonblockio.jl", targets=CONN,
         old="        @ccall fcntl(fd::Cint, F_SETFL::Cint; fl::Cint)::Cint\n        return err\n", new="        return err\n"),
    dict(id="S13FCLASS-8 Sfilter_write: the whole buffer at once (KILL a pipe takes at most 4096 bytes a call)",
         file="packages/clib/process.jl", targets=PROC,
         old="min(size, 4096)::Csize_t", new="size::Csize_t"),
    dict(id="S13FCLASS-9 unify_finished: no room made for the reference (KILL a catcher unified at the end of the local stack grows it)",
         file="src/pl-wam.jl", targets=FIN,
         old="        t = PL_new_term_ref(ld)                            # (inside callCleanupHandler's frame)",
         new="        t = new_term_ref(ld)                            # (inside callCleanupHandler's frame)"),
    dict(id="S13FCLASS-10 in_table/3 is registered as deterministic (KILL the non-deterministic predicates of the packages are the C's)",
         file="packages/table/table.jl", targets=[WB, "test/library/test_s13tab_swipl.jl"],
         old='PL_extension("in_table", 3, pl_in_table3_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS)',
         new='PL_extension("in_table", 3, pl_in_table3_va, PL_FA_VARARGS)'),
]
