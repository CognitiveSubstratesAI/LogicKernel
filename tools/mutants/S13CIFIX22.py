"""S13CIFIX22: load_foreign_library/1 of a static extension, a call on a descriptor that is no socket; not run when written."""
EX = "test/library/test_s13ex3_swipl.jl"
TARGETS = [EX, "test/foreign/test_s13jplp12_jpl.jl", "test/foreign/test_s13cifix14_wb.jl", "test/library/test_s13clibc3_tipc_stream.jl", "test/library/test_s13rows12_pk_wb.jl"]
MUTANTS = [
    dict(id="S13CIFIX22-1 the name of a static extension is not found (KILL S13EX3 test_inclpr/0)",
         file="src/pl-load.jl", targets=TARGETS,
         old="    dlhandle == C_NULL && _is_static_extension(fn, static_extensions) &&\n        _static_extension_linked(fn) && (dlhandle = _DL_STATIC_JPL)\n", new=""),
    dict(id="S13CIFIX22-4 every name counts as a static extension (KILL S13EX3 open_shared_object/2 knows the names and no other)",
         file="src/pl-load.jl", targets=[EX],
         old="    dlhandle == C_NULL && _is_static_extension(fn, static_extensions) &&\n", new="    dlhandle == C_NULL &&\n"),
    dict(id="S13CIFIX22-2 its install function is not called (KILL S13EX3 test_inclpr/0)",
         file="src/pl-load.jl", targets=TARGETS,
         old="            activate_static_extension(gd, ld, gd.modules[mi], ename) || return FFALSE\n", new=""),
    dict(id="S13CIFIX22-3 a descriptor that is no socket is polled (KILL: S13CLIBC3 the datagram calls stand still, or the row at once)",
         file="packages/clib/nonblockio.jl", targets=TARGETS[4:5],
         old='        )::Cint\n    ) == 0 || return true\n', new="    )::Cint)\n"),
]
