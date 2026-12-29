# ORIGINAL: S13LDEF's mutant list - a thread that ends leaves its thread-local clauses to the clause collector (src/pl-wam.jl
# `destroyLocalDefinition`, src/pl-proc.jl `destroyDefinition!`); a test tool with no twin in swipl-devel.
# tools/mutants/S13LDEF.py - format: tools/mutate_drive.py's. KILL names what is expected to fail; the verdicts are the battery's.
N = "test/thread/test_s13ldef_swipl.jl"
TARGETS = [
    N, "test/core_lang/test_s13clag_wb.jl", "test/core_lang/test_s13clit_wb.jl", "test/core_lang/test_s13mut15.jl",
    "test/core_lang/test_s13psp_swipl.jl", "test/core_lang/test_thr_t14_class_a_swipl.jl", "test/core_lang/test_proc6_swipl.jl",
]
W = "src/pl-wam.jl"
P = "src/pl-proc.jl"
H = "src/pl-thread.jl"


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


INDEX = "            deleteIndexesDefinition!(def, gd, ld)\n"
MARK = INDEX + "            removeClausesPredicate!(gd, ld, def, 0, false)\n"
MUTANTS = [
    m("S13LDEF-emptied (KILL the thread ends under the collector: the list is emptied at the thread's end, as before)", W,
      "        destroyDefinition!(gd, ld0, ld)\n",
      "        destroyDefinition!(gd, ld0, ld)\n        ld0.impl_clauses.first_clause = nothing\n"
      "        ld0.impl_clauses.last_clause = nothing\n"),
    m("S13LDEF-events (KILL a thread's instance destroys the shared listeners)", P,
      "    if (def.flags & P_LOCALISED) == 0                   # bool owner = isoff(def, P_LOCALISED);\n",
      "    if true\n"),
    m("S13LDEF-not-erased (KILL the counts after clause GC)", P, MARK, INDEX),
    m("S13LDEF-no-delayed (KILL the instance leaves the dirty table)", P,
      "            def.module_ = 0                                # def->module = NULL\n            set(def, P_ERASED)\n",
      "            def.module_ = 0                                # def->module = NULL\n", ),
    m("S13LDEF-cleanup-no-ld (KILL the engine that ends is asked for a collection)", H,
      "destroyLocalDefinition(gd, def, id, ld)   # DIVERGES", "destroyLocalDefinition(gd, def, id)   # DIVERGES"),
    m("S13LDEF-attr-indicator (KILL a clause of an ended thread has no predicate)", P,
      "        clause.predicate.module_ == 0 && return FFALSE      # S13LDEF: see DIVERGES above\n", "", [N]),
    m("S13LDEF-attr-module (KILL a clause of an ended thread has no module)", P,
      "        module_ == 0 && return FFALSE                       # S13LDEF: see DIVERGES above\n", "", [N]),
]
