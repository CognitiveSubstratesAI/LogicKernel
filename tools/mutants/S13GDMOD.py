# ORIGINAL: S13GDMOD's mutant list - a test tool with no twin in swipl-devel.
# The module records by index in blocks that never move (`module_blocks`, src/pl-incl.jl). The publication order of `push!` shows only
# as a race, so no mutant claims to test it. Written from the files' text, NOT run.
WB = "test/core_lang/test_s13gdmod_wb.jl"
TARGETS = [
    WB,
    "test/core_lang/test_s13modname_wb.jl",
    "test/core_lang/test_leftrows16.jl",
    "test/core_lang/test_module_swipl.jl",
    "test/core_lang/test_module_enum_swipl.jl",
]
I = "src/pl-incl.jl"
MUTANTS = [
    dict(id="S13GDMOD-1 getindex checks no bound", file=I, targets=TARGETS,
         old="(i - 1) % UInt < n % UInt || throw(BoundsError(a, i))\n    k = MSB(i)\n    return",
         new="(i - 1) % UInt < n % UInt || n >= 0\n    k = MSB(i)\n    return"),
    dict(id="S13GDMOD-2 push! makes a new block every time", file=I, targets=TARGETS,
         old="    if block === nothing\n        block = Vector{M}(undef, 1 << k)\n",
         new="    if true\n        block = Vector{M}(undef, 1 << k)\n"),
    dict(id="S13GDMOD-3 a block moves when it is written", file=I, targets=TARGETS,
         old="    block[i - (1 << k) + 1] = m\n",
         new="    block[i - (1 << k) + 1] = m\n    a.blocks[k + 1] = copy(block)\n"),
    dict(id="S13GDMOD-4 push! publishes the count before this record", file=I, targets=TARGETS,
         old="@atomic :release a.count = i                                # publish",
         new="@atomic :release a.count = i - 1                            # publish"),
    dict(id="S13GDMOD-5 empty! keeps the count", file=I, targets=TARGETS,
         old="    @atomic :release a.count = 0\n    return a\n",
         new="    return a\n"),
    dict(id="S13GDMOD-6 the slot table has four blocks", file=I, targets=TARGETS,
         old="const MODULE_BLOCKS = 32\n",
         new="const MODULE_BLOCKS = 4\n"),
]
