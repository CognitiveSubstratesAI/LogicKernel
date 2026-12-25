# ORIGINAL: S13CO's mutant list (the retries after GLOBAL_OVERFLOW) — no swipl-devel counterpart.
# Format: tools/mutants/S13BD.py's; every `old` matches exactly once in its file. NOT RUN YET
# (edit-only step). Each retry is turned back into the direct raise; KILL: the row of
# test/core_lang/test_g1_retry_swipl.pl named in the id answers `exception`.
# NOT LISTED: the `hasGlobalSpace(2)` test of do_number_vars_cells removed (the cells are then
# laid out past the modelled size on the growing vector: no observable difference).
G1 = "test/core_lang/test_g1_retry_swipl.jl"
BS = [
    G1,
    "test/core_lang/test_bisim_swipl.jl",
    "test/core_lang/test_term_hash_pred_swipl.jl",
    "test/core_lang/test_termhash.jl",
]
UN = [
    G1,
    "test/core_lang/test_unifiable_cells.jl",
    "test/core_lang/test_occurs_check.jl",
    "test/core_lang/test_attvar_wakeup.jl",
    "test/foreign/test_builtins_swipl.jl",
]
NV = [
    G1,
    "test/core_lang/test_numbervars_cells.jl",
    "test/core_lang/test_var_identity.jl",
    "test/core_lang/test_resource_error.jl",
    "test/core_lang/test_stack_overflow_swipl.jl",
]
SL = [
    "test/core_lang/test_g1gc_safe_points.jl",
    "test/core_lang/test_sortlist_swipl.jl",
    G1,
]
B = "src/pl-bisim.jl"
P = "src/pl-prims.jl"
L = "src/pl-list.jl"


def raised(comment, rest):
    """The loop's retry line under `comment`, and the direct raise in its place."""
    head = "        # " + comment + "\n        "
    tail = "(ld, GLOBAL_OVERFLOW"
    old = head + "makeMoreStackSpace" + tail + ", ALLOW_GC | ALLOW_SHIFT) || " + rest
    new = head + "raiseStackOverflow" + tail + ") || " + rest
    return dict(old=old, new=new)


MUTANTS = [
    dict(id="S13CO-1 term_minimal/2 raises instead of making room (KILL r1)", file=B,
         targets=BS, **raised("term_minimal/2: rc = GLOBAL_OVERFLOW", "return FFALSE\n")),
    dict(id="S13CO-2 term_canonical_form raises instead of making room (KILL r2, r11)",
         file=B, targets=BS,
         old="        # term_canonical_form: rc = GLOBAL_OVERFLOW\n"
             "        makeMoreStackSpace(ld, GLOBAL_OVERFLOW, ALLOW_GC | ALLOW_SHIFT) ||\n"
             "            return (false, attvars)\n",
         new="        # term_canonical_form: rc = GLOBAL_OVERFLOW\n"
             "        raiseStackOverflow(ld, GLOBAL_OVERFLOW) ||\n"
             "            return (false, attvars)\n"),
    dict(id="S13CO-3 term_factorized raises instead of making room (KILL r3)", file=B,
         targets=BS,
         **raised("do_term_factorized: rc = GLOBAL_OVERFLOW", "return false\n")),
    dict(id="S13CO-4 term_to_automaton raises instead of making room (KILL r4)", file=B,
         targets=BS,
         **raised("term_to_automaton: rc = GLOBAL_OVERFLOW", "return false\n")),
    dict(id="S13CO-5 automaton_to_term raises instead of making room (KILL r5)", file=B,
         targets=BS,
         **raised("automaton_to_term: rc = GLOBAL_OVERFLOW", "return false\n")),
    dict(id="S13CO-6 do_automaton_minimal raises instead of making room (KILL r6, r7)",
         file=B, targets=BS,
         **raised("do_automaton_minimal: rc = GLOBAL_OVERFLOW", "return false\n")),
    dict(id="S13CO-7 unifiable raises instead of making room (KILL r8)", file=P,
         targets=UN,
         old="        makeMoreStackSpace(ld, code, ALLOW_GC | ALLOW_SHIFT) || return false\n",
         new="        raiseStackOverflow(ld, code) || return false\n"),
    dict(id="S13CO-8 numberVars raises instead of making room (KILL r9)", file=P,
         targets=NV,
         old="            makeMoreStackSpace(ld, boolex_t(rc), ALLOW_GC | ALLOW_SHIFT) "
             "||\n                return NV_ERROR\n",
         new="            raiseStackOverflow(ld, GLOBAL_OVERFLOW) ||\n"
             "                return NV_ERROR\n"),
    dict(id="S13CO-9 the sorts ask for no room (KILL g31: the site sort_list not recorded)",
         file=L, targets=SL,
         old="    ensureGlobalSpace(ld, 3 * len, ALLOW_GC, :sort_list) || "
             "# G1-GC safe point: sort_list\n        return (SORT_ERR, nothing)\n",
         new=""),
]
# the baseline runs every file a mutant names (the target rule of tools/mutate_ci.py)
TARGETS = list(dict.fromkeys([_f for _m in MUTANTS for _f in _m.get("targets", [])]))
