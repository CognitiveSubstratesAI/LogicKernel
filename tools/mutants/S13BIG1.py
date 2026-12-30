# ORIGINAL: the mutant list of S13BIG1, the collection of procedures created at runtime (upstream ff01f74d8) read function by function
# against af9e2e7e - no swipl-devel counterpart. NOTHING was run when this list was written.
# No row: the counted reference of retractall/1 released late instead of early, which no goal shows; the seq_cst orders of the hazard and of
# PROC_DESTROY, which only a race shows.
#   tools/mutate.sh run tools/mutants/S13BIG1.py
T = "test/core_lang/test_s13big1_swipl.jl"
G = "test/core_lang/test_s13up_gc2.jl"
C = "test/core_lang/test_sync1110_comp_swipl.jl"
Q = "test/files/test_qlf_swipl.jl"
TARGETS = [T, G, C, Q]
P = "src/pl-proc.jl"


def m(id, old, new, targets=None, file=P):
    return dict(id=id, file=file, old=old, new=new, targets=targets or [T, G])


MUTANTS = [
    m("S13BIG1-1 the boot replay takes a link of autoImport for an import (KILL bg9)",
      "        (def.module_ == user.index || flags & ~PROC_PINNED == 0) && continue\n",
      "        (def.module_ == user.index || flags == 0) && continue\n", [T, Q], "src/pl-qlf.jl"),
    m("S13BIG1-2 the hazard does not keep a procedure (KILL bg1)",
      "    hazard === nothing || keepVolatileProcedure(get(marking, hazard.definition, nothing))\n", ""),
    m("S13BIG1-3 a predicate access does not keep a procedure (KILL bg2)",
      "    for_predicate_references(ld) do def\n        keepVolatileProcedure(get(marking, def, nothing))\n    end\n", ""),
    m("S13BIG1-4 a volatile procedure is seen and pinned by isCurrentProcedure (KILL bg3)",
      "        elseif flags & PROC_VOLATILE != 0 && !create\n", "        elseif false\n", [T, G, C]),
    m("S13BIG1-5 a defined candidate keeps its cell (KILL bg3 bg4)",
      "                    flags & PROC_VOLATILE == 0 &&       # defined or pinned: the candidate goes\n",
      "                    false &&\n"),
    m("S13BIG1-6 an abolished procedure is no candidate (KILL bg4)",
      "    if flags & PROC_CANDIDATE == 0\n        cell = proc_candidate{T}(proc, gd.modules[proc.definition.module_], nothing)\n",
      "    if false\n        cell = proc_candidate{T}(proc, gd.modules[proc.definition.module_], nothing)\n"),
    m("S13BIG1-7 the profiler does not stop procedure GC (KILL bg5)",
      "    gcCodeLevel(sync) >= GC_CODE_PROCEDURE && (@atomic sync.procedures_disabled) == 0\n",
      "    gcCodeLevel(sync) >= GC_CODE_PROCEDURE\n"),
    m("S13BIG1-8 purging drops the candidates of the other modules (KILL bg6)",
      "            if c.module_ !== m\n                keep_tail === nothing && (keep_tail = c)\n",
      "            if false\n                keep_tail === nothing && (keep_tail = c)\n"),
    m("S13BIG1-9 $c_current_predicate/2 hides a stub a clause calls (KILL bg7)",
      "                (!isVolatileProcedure(proc) || (@atomic proc.references) > 0)\n",
      "                !isVolatileProcedure(proc)\n"),
    m("S13BIG1-10 retractall/1 keeps its reference (KILL bg8)",
      "    proc === nothing || releaseProcedureRef(proc)       # def is now accessed (or there is no access: the same release)\n",
      ""),
    m("S13BIG1-11 a collected procedure stays in the size of its module (KILL bg1)",
      "    ATOMIC_SUB(m, Val(:code_size), SIZEOF_PROC)\n    releaseDefinition!(gd, def, ld)\n",
      "    releaseDefinition!(gd, def, ld)\n"),
]
