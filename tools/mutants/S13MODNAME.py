# ORIGINAL: S13MODNAME's mutant list - a test tool with no twin in swipl-devel.
# The modules by name in a `name_table`: the reads that take no lock, the two places that compare the module the table holds, and
# the emptying at halt. Written from the files' text, NOT run.
WB = "test/core_lang/test_s13modname_wb.jl"
TARGETS = [
    WB,
    "test/core_lang/test_module_swipl.jl",
    "test/core_lang/test_module_enum_swipl.jl",
    "test/core_lang/test_leftrows16.jl",
]
M = "src/pl-modul.jl"
MUTANTS = [
    # S13MODNAME-1 removed: destroyModule is gone (upstream 77c3148da); destroyVolatileModule deletes the name under an assertion that the table
    # maps it to the module.
    dict(id="S13MODNAME-2 the walk lists an old record whose name was made again", file=M, targets=TARGETS,
         old="get(table.names, c.name, nothing) === c && (i = c.index)",
         new="get(table.names, c.name, nothing) !== nothing && (i = c.index)"),
    dict(id="S13MODNAME-3 a read by name takes the writers' lock", file=M, targets=TARGETS,
         old="    get(modules.names, sym_key(name), nothing)::Union{Nothing, module_t{T}}\n",
         new="    lock(() -> get(modules.names, sym_key(name), nothing), modules.names.lock)::Union{Nothing, module_t{T}}\n"),
    dict(id="S13MODNAME-4 lookupModule waits for L_MODULE before its first search", file=M, targets=TARGETS,
         old="    m = isCurrentModule(gd.modules, name)\n    m === nothing || return m\n",
         new="    PL_LOCK(gd, L_MODULE); PL_UNLOCK(gd, L_MODULE)\n    m = isCurrentModule(gd.modules, name)\n    m === nothing || return m\n"),
    dict(id="S13MODNAME-5 cleanupModules! leaves the names", file=M, targets=TARGETS,
         old="        empty!(t.names)                                 # GD->tables.modules = NULL: no name finds a module\n",
         new="        nothing\n"),
]
