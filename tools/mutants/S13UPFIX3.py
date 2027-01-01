"""Mutants of S13UPFIX3 (the last of upstream's fixes after V11.1.2 adopted on the 11.1.0 line)."""

UF = "test/core_lang/test_s13upfix.jl"
PF = "test/core_lang/test_prof_swipl.jl"
TARGETS = [UF, PF]

MUTANTS = [
    dict(id="S13UPFIX3-M1 equal keys keep the compound count of the first only (KILL: jit_mixed_deep)",
         file="src/pl-index.jl", targets=[UF],
         old="            keys[o] = key_asm(ko.key, ko.count + ks.count, ko.nvcomp + ks.nvcomp)\n",
         new="            keys[o] = key_asm(ko.key, ko.count + ks.count, ko.nvcomp)\n"),
    dict(id="S13UPFIX3-M2 a new node has the depth of its parent (KILL: the profFailToCP testset)",
         file="src/pl-prof.jl", targets=[PF],
         old="    nn.depth = cur.depth + 1     # SYNC: 11.1.3 fdf7c0733\n",
         new="    nn.depth = cur.depth\n"),
    dict(id="S13UPFIX3-M3 the last call of lco() is a subgoal of its own (KILL: tail_call_pc, last_call_pc)",
         file="src/pl-comp.jl", targets=[UF],
         old="        elseif op == I_LCALL || op == I_TCALL       # last call from lco(); the I_DEPART version follows\n",
         new="        elseif op == I_TCALL && op == I_LCALL\n"),
    dict(id="S13UPFIX3-M4 an exception before the leader runs leaves the fresh component (KILL: leader_interrupt_*)",
         file="src/pl-wam.jl", targets=[UF],
         old="        tbl_discard_fresh_component(ld)\n",
         new="        nothing\n"),
]
