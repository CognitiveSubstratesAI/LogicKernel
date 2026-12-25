# ORIGINAL: S13LV5's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13LV5.py - a void argument is an unbound frame slot (src/pl-wam.jl `_argp_void!`, L_VOID). Format:
# tools/mutate_drive.py's. UNTESTED, nothing compiled.
# TARGETS (audit D-0238): the step's own file (answers, global bytes, white box), then the files that run clauses with void arguments
# and pin gTop, growth counts or the VM's readers of an unbound slot.
T = [
    "test/core_lang/test_s13lv5_swipl.jl",
    "test/core_lang/test_gc_leak_reset_upstream_swipl.jl",
    "test/core_lang/test_stack_limit.jl",
    "test/core_lang/test_rules_swipl.jl",
    "test/core_lang/test_s13lv2_wb.jl",
]
TARGETS = T
WA = "src/pl-wam.jl"
SL = "        ld.slots[a.pos + 1] = word(0)\n"
LV = "    ld.slots[varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1] = word(0)   # setVar(*varFrameP(FR, *PC++))\n"
MUTANTS = [
    dict(id="S13LV5-A1 a void argument in a slot allocates a global cell", file=WA, targets=T,
         old=SL, new="        ld.slots[a.pos + 1] = makeRefG(allocGlobalCells!(ld, 1))\n"),
    dict(id="S13LV5-A2 a void argument in a slot leaves the old word", file=WA, targets=T,
         old=SL, new="        nothing\n"),
    dict(id="S13LV5-V1 L_VOID allocates a global cell", file=WA, targets=T,
         old=LV, new="    _slot_new_var!(ld, varFrameP(ld.frames[FR].base, Int(PCc[PC])) + 1)\n"),
    dict(id="S13LV5-V2 L_VOID leaves the old word", file=WA, targets=T,
         old=LV, new="    nothing\n"),
]
