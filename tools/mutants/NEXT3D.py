# ORIGINAL: NEXT3D's mutant list (the earlier PORT-NEXT3 list is NEXT3.py) - a test tool with no twin in swipl-devel.
# tools/mutants/NEXT3D.py - the mutation battery of the two PRED_IMPLs `pl_prolog_debug` and `pl_prolog_nodebug` (pl-debug.c:416-425,
# src/pl-debug.jl), each a one-line wrapper of the worker `prolog_debug`. Run ONCE, in CI (.github/workflows/mutation.yml).
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (EXACTLY once in its file), `new`, `targets`, optional `equivalent=` (file:line and
# reason) for a mutant no test can tell from the original. Verdicts: written by the battery, not yet run; every `old` was counted with
# python3 -I (str.count) before this file was written, no Julia run.
# TARGETS (audit D-0238): the predicates are registered (PL_predicates_from_debug), so test_debugpreds_swipl.jl calls the wrappers from
# Prolog; test_next3.jl calls them directly; test_misc1_swipl.jl drives the worker they call.
# NOT MUTATED: the worker `prolog_debug` and the topic switching (tools/mutants/MISC1.py owns them); the file has no loop here.
# NEXT3D-07 and -08 ("works on a fresh state") are removed: a wrapper is given no state since it is the database of `ld`.
D = "src/pl-debug.jl"
TARGETS = [
    "test/core_lang/test_next3.jl", "test/core_lang/test_misc1_swipl.jl",
    "test/core_lang/test_debugpreds_swipl.jl"
]

# each wrapper's signature end and body, as one text: the two bodies differ in the flag only
def sig(name):
    return (f"function {name}(\n    ld::PL_local_data{{T}}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{{T}}\n)::foreign_t where {{T}}\n")


DEBUG_SIG = sig("pl_prolog_debug1_va")
DEBUG_BODY = "    return prolog_debug(ld, PL__t0, true)\n"
NODEBUG_BODY = "    return prolog_debug(ld, PL__t0, false)\n"


def m(i, old, new, equivalent=None):
    d = dict(id=i, file=D, targets=TARGETS, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    m("NEXT3D-01 pl_prolog_debug passes the flag false (KILL: debug sets the bit)",
      DEBUG_BODY, "    return prolog_debug(ld, PL__t0, false)\n"),
    m("NEXT3D-02 pl_prolog_nodebug passes the flag true (KILL: nodebug clears the bit)",
      NODEBUG_BODY, "    return prolog_debug(ld, PL__t0, true)\n"),
    m("NEXT3D-03 pl_prolog_debug returns true whatever the worker answers (KILL: the error rows)",
      DEBUG_BODY, "    prolog_debug(ld, PL__t0, true)\n    return FTRUE\n"),
    m("NEXT3D-04 pl_prolog_nodebug returns true whatever the worker answers (KILL: the error rows)",
      NODEBUG_BODY, "    prolog_debug(ld, PL__t0, false)\n    return FTRUE\n"),
    m("NEXT3D-05 pl_prolog_debug returns the negated answer (KILL: the success rows)",
      DEBUG_BODY, "    return prolog_debug(ld, PL__t0, true) == FTRUE ? FFALSE : FTRUE\n"),
    m("NEXT3D-06 pl_prolog_nodebug returns the negated answer (KILL: the success rows)",
      NODEBUG_BODY, "    return prolog_debug(ld, PL__t0, false) == FTRUE ? FFALSE : FTRUE\n"),
    m("NEXT3D-09 pl_prolog_debug reads a fresh unbound reference, not its argument (KILL: the topic is lost)",
      DEBUG_BODY, "    return prolog_debug(ld, PL_new_term_ref(ld), true)\n"),
    m("NEXT3D-10 pl_prolog_nodebug reads a fresh unbound reference, not its argument (KILL: the topic is lost)",
      NODEBUG_BODY, "    return prolog_debug(ld, PL_new_term_ref(ld), false)\n"),
    m("NEXT3D-11 pl_prolog_debug without its return type (EQUIVALENT: the worker is declared foreign_t)",
      DEBUG_SIG, DEBUG_SIG.replace(")::foreign_t where", ") where"),
      equivalent="src/pl-debug.jl:prolog_debug is declared `::foreign_t` (its signature), so the wrapper's value is a foreign_t with or without its own annotation"),
    m("NEXT3D-12 PL_predicates_from_debug: prolog_debug has arity 2 (KILL: the table row)",
      'PL_extension("prolog_debug", 1, pl_prolog_debug1_va, PL_FA_VARARGS)',
      'PL_extension("prolog_debug", 2, pl_prolog_debug1_va, PL_FA_VARARGS)'),
    m("NEXT3D-13 PL_predicates_from_debug: prolog_nodebug holds pl_prolog_debug1_va (KILL: the table row)",
      'PL_extension("prolog_nodebug", 1, pl_prolog_nodebug1_va, PL_FA_VARARGS)',
      'PL_extension("prolog_nodebug", 1, pl_prolog_debug1_va, PL_FA_VARARGS)'),
    m("NEXT3D-14 PL_predicates_from_debug: prolog_debug has no flag (KILL: the table row)",
      'PL_extension("prolog_debug", 1, pl_prolog_debug1_va, PL_FA_VARARGS)',
      'PL_extension("prolog_debug", 1, pl_prolog_debug1_va, 0x00)'),
]
