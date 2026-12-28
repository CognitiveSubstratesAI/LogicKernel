# ORIGINAL: S13RELP's mutant list - a test tool with no twin in swipl-devel.
# The hooks of the blob types of packages/, called through their slots. Format: tools/mutants/PCRE1.py.
TS = "test/library/test_s13relp_wb.jl"
A = "packages/archive/archive4pl.jl"
TIPC = "packages/tipc/tipc.jl"
YAML = "packages/yaml/yaml4pl.jl"
BDB = "packages/bdb/bdb4pl.jl"
TARGETS = [TS]
MUTANTS = [
    dict(id="S13RELP-1 the archive release keeps the handle", file=A, targets=[TS],
         old="""    archive_free_handle(ar)
    gd.archives[ar.serial] = nothing

    return true
end""",
         new="""    gd.archives[ar.serial] = nothing

    return true
end"""),
    dict(id="S13RELP-2 the archive blobs compare reversed", file=A, targets=[TS],
         old='return if na > nb\n        1\n    elseif na < nb\n        -1\n',
         new='return if na > nb\n        -1\n    elseif na < nb\n        1\n'),
    dict(id="S13RELP-3 an open tipc socket is freed too", file=TIPC, targets=[TS],
         old="s === nothing || freeSocket(s)",
         new="s === nothing || (s.socket = Cint(-1); freeSocket(s))"),
    dict(id="S13RELP-4 the emitter blob has no acquire slot", file=YAML, targets=[TS],
         old="yaml_acquire_emitter, yaml_save_emitter, yaml_load_emitter",
         new="nothing, yaml_save_emitter, yaml_load_emitter"),
    dict(id="S13RELP-5 the emitter release keeps the emitter's buffers", file=YAML, targets=[TS],
         old="""    GC.@preserve ref bytes yaml_emitter_delete(Ptr{Cvoid}(pointer(bytes)))
""",
         new=""),
    dict(id="S13RELP-6 a bdb environment does not note its atom", file=BDB, targets=[TS],
         old="    db_env.symbol = symbol\n", new=""),
    dict(id="S13RELP-7 a bdb database does not note its atom", file=BDB, targets=[TS],
         old="    db.symbol = symbol\n", new=""),
    dict(id="S13RELP-8 the released emitter stays in the table", file=YAML, targets=[TS],
         old="""    ref.stream != 0 && PL_unregister_atom(gd.atoms, ref.stream, ld)
    yaml_emitter_drop!(gd, bytes)
""",
         new="""    ref.stream != 0 && PL_unregister_atom(gd.atoms, ref.stream, ld)
"""),
]
