# ORIGINAL: S13RULES's mutant list - no swipl-devel counterpart.
# tools/mutants/S13RULES.py - the debug topic MSG_GC_GEN_VERIFY of the generational collector's checks (src/pl-gcdriver.jl,
# audit D-1699 item 5).
#   tools/mutate.sh run tools/mutants/S13RULES.py
T = "test/core_lang/test_s13rules_genverify_wb.jl"
TARGETS = [
    T,
    "test/core_lang/test_s13tgtn_gengc_wb.jl",
    "test/core_lang/test_s13tgtm_gengc_wb.jl",
]
G = "src/pl-gcdriver.jl"


def m(id, file, old, new, targets=None, **kw):
    return dict(id=id, file=file, old=old, new=new, targets=targets or TARGETS, **kw)


MUTANTS = [
    m("S13RULES-V1 gen_verify_enabled: never on", G,
      "    return gd !== nothing && MSG_GC_GEN_VERIFY in gd.debug_topics",
      "    return false"),
    m("S13RULES-V2 gen_verify_enabled: on without the topic", G,
      "    return gd !== nothing && MSG_GC_GEN_VERIFY in gd.debug_topics",
      "    return gd !== nothing"),
    m("S13RULES-V3 gen_verify_enabled: another topic's code", G,
      "const MSG_GC_GEN_VERIFY = 130",
      "const MSG_GC_GEN_VERIFY = 131"),
    m("S13RULES-V4 the barrier: a missing root is not reported", G,
      "        missing_count == 0 ||\n",
      "        missing_count >= 0 ||\n"),
    m("S13RULES-V5 the start of a collection: mark bits are not reported", G,
      "        bad == 0 || sysError(ld, \"GEN: $bad cells with mark bits\")\n    end\n    ld.gc.young_base == 0 && return 0",
      "        bad >= 0 || sysError(ld, \"GEN: $bad cells with mark bits\")\n    end\n    ld.gc.young_base == 0 && return 0"),
]
