# S13CIFIX25's mutant list: a static extension whose system library is missing, and the names of the errno values.
# The first two rows are killed only on a system without libossp-uuid.so.16 (CI's), where `foreign(uuid)` must not load.
# not test_s13plt_clib.jl, the whole package's tests: no row needs it, and the unchanged baseline ran past its limit in it (run 52002815991)
TARGETS = [
    "test/library/test_s13cuuid_swipl.jl",
    "test/library/test_s13csock2_swipl.jl",
    "test/library/test_s13cproc_swipl.jl",
    "test/library/test_s13rows12_pk_wb.jl",
]

MUTANTS = [
    dict(id="S13CIFIX25-1 the object of a missing library opens (KILL missing library)",
         file="src/pl-load.jl", targets=TARGETS[3:4],
         old="        _static_extension_linked(fn) && (dlhandle = _DL_STATIC_JPL)",
         new="        (dlhandle = _DL_STATIC_JPL)"),
    dict(id="S13CIFIX25-2 install_uuid registers without the library (KILL install)",
         file="packages/clib/uuid.jl", targets=TARGETS[0:1],
         old='    if !_static_extension_linked("uuid")                # DIVERGES: (3)',
         new='    if false                                            # DIVERGES: (3)'),
    dict(id="S13CIFIX25-3 ENODEV has no name (KILL t53)",
         file="packages/clib/nonblockio.jl", targets=TARGETS[1:2],
         old="    19 => :enodev, 20", new="    20"),
    dict(id="S13CIFIX25-4 the child's name is the path that is started (KILL terminal)",
         file="packages/clib/process.jl", targets=TARGETS[2:3],
         old="_posix_spawn(pid, info.exe, fa, attr, info.argv, env)",
         new="_posix_spawn(pid, info.argv[1], fa, attr, info.argv, env)"),
]
