# ORIGINAL: CLAPROC2U's mutant list — no swipl-devel counterpart.
# tools/mutants/CLAPROC2U.py — the mutation battery of `clauseNo` and `isUserSystemPredicate` (src/pl-proc.jl, pl-util.c:262, :295) and of
# the `predicateName` condition that now calls the latter (`_autoload_predicate_name`). Run ONCE, in CI (.github/workflows/mutation.yml;
# locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as CLAPROC2.py): `id`, `file`, `old` (must occur EXACTLY once), `new`,
# optional `equivalent` and `targets`. Killed by test/core_lang/test_util_clause_no.jl (testsets named in each id's KILL) and, for the
# `predicateName` use, test_autoload_trap.jl. Verdicts: written by the battery, not yet run. The `old` strings are code-only substrings,
# each counted once in src/pl-proc.jl by a text search (no Julia was run by the coding agent).
# NOT LISTED (with its reason):
#   * `cref = cref.next` / `i += 1` swapped or dropped: a dropped `cref.next` is an endless loop (a timeout, not a verdict about the port).
# TARGETS (audit D-0238): every test file that exercises the mutated code. `clauseNo` has one caller test (this file; its only upstream
# caller, `put_environment`, names no clause number here); `isUserSystemPredicate` is reached through `predicateName`, whose text the
# autoload trap, the wrap and the reload-block rows compare (`git grep -l "Mixed SSU\|<closure>\|_autoload_predicate_name" test`).
TARGETS = [
    "test/core_lang/test_util_clause_no.jl", "test/core_lang/test_autoload_trap.jl",
    "test/core_lang/test_wrap_swipl.jl", "test/db/test_reload_blocks_swipl.jl",
]
# LEFTROWS9 rows N1-N8: `predicateName`'s summary and (nil) branches (src/pl-proc.jl) and `atom_summary` / `_text_summary` (src/pl-modul.jl, pl-util.c
# :105, :63). Killed by test/core_lang/test_util_predicate_name.jl; the `predicateName` rows also by the files above that compare its text; `_text_summary`
# is reached by declareModule's error context too (test_declare_destroy_swipl.jl, whose rows do not read it: TARGETS carries it by D-0238).
TARGETS_N = TARGETS + ["test/core_lang/test_util_predicate_name.jl"]
TARGETS_T = ["test/core_lang/test_util_predicate_name.jl", "test/core_lang/test_declare_destroy_swipl.jl"]
M = "src/pl-modul.jl"
P = "src/pl-proc.jl"
MUTANTS = [
    dict(id="CLAPROC2U-C1 clauseNo numbers from 0 (KILL `the list order`)",
         file=P, targets=TARGETS,
         old="    i = 1\n    cref = def.impl_clauses.first_clause\n    while cref !== nothing\n        c = cref.clause::Clause{T}\n        if visibleClause(ld, c, gen)",
         new="    i = 0\n    cref = def.impl_clauses.first_clause\n    while cref !== nothing\n        c = cref.clause::Clause{T}\n        if visibleClause(ld, c, gen)"),
    dict(id="CLAPROC2U-C2 clauseNo does not count an invisible clause (i++ only for visible ones) (KILL `a retracted clause keeps its number`)",
         file=P, targets=TARGETS,
         old="        i += 1\n        cref = cref.next\n    end\n    return -1\nend",
         new="        visibleClause(ld, c, gen) && (i += 1)\n        cref = cref.next\n    end\n    return -1\nend"),
    dict(id="CLAPROC2U-C3 clauseNo ignores generation 0's meaning: gen 0 is taken as the generation 0 (KILL `the list order`)",
         file=P, targets=TARGETS,
         old="gen = global_generation(ld.GD::PL_global_data{T})",
         new="gen = gen_t(0)"),
    dict(id="CLAPROC2U-C4 clauseNo answers 0 for a clause not found (KILL `not visible, or not in the list`)",
         file=P, targets=TARGETS,
         old="        cref = cref.next\n    end\n    return -1\nend",
         new="        cref = cref.next\n    end\n    return 0\nend"),
    dict(id="CLAPROC2U-C5 clauseNo takes the first visible clause for the one asked (KILL `the list order`)",
         file=P, targets=TARGETS,
         old="            if c === cl\n                return i",
         new="            if true\n                return i"),
    dict(id="CLAPROC2U-C6 clauseNo does not test visibility (KILL `not visible`, `a retracted clause`)",
         file=P, targets=TARGETS,
         old="        if visibleClause(ld, c, gen)\n            if c === cl",
         new="        if true\n            if c === cl"),
    dict(id="CLAPROC2U-U1 isUserSystemPredicate ignores P_LOCKED (KILL `isUserSystemPredicate` unlocked row)",
         file=P, targets=TARGETS,
         old="return (def.flags & P_LOCKED) != 0 &&",
         new="return true &&"),
    dict(id="CLAPROC2U-U2 isUserSystemPredicate ignores the data cleanup (KILL `isUserSystemPredicate` CLN_DATA row)",
         file=P, targets=TARGETS,
         old="gd.halt_cleaning != CLN_DATA &&",
         new="true &&"),
    dict(id="CLAPROC2U-U3 isUserSystemPredicate does not ask whether user has the procedure (KILL `isUserSystemPredicate` before autoImport, the autoload trap's `system:rational/1`)",
         file=P, targets=TARGETS,
         old="isCurrentProcedure(sym_key(def.name), def.arity, MODULE_user(gd)) !== nothing\nend",
         new="true\nend"),
    dict(id="CLAPROC2U-P1 predicateName prefixes the module even for a user-visible system predicate (KILL the autoload trap's `rational/1`)",
         file=P, targets=TARGETS,
         old="if def.module_ != user.index && !isUserSystemPredicate(gd, def)",
         new="if def.module_ != user.index"),
    dict(id="CLAPROC2U-N1 _text_summary traps one character late: maxlen - 5 (KILL `atom_summary` 50 and 30 rows)",
         file=M, targets=TARGETS_T,
         old="        if i == maxlen - 6\n",
         new="        if i == maxlen - 5\n"),
    dict(id="CLAPROC2U-N2 _text_summary keeps the last four characters: n - 3 (KILL `atom_summary` 50 row)",
         file=M, targets=TARGETS_T,
         old="            i = n - 4\n",
         new="            i = n - 3\n"),
    dict(id="CLAPROC2U-N3 _text_summary keeps a text of exactly maxlen characters: <= (KILL the 50-character `atom_summary` row)",
         file=M, targets=TARGETS_T,
         old="    if n < maxlen && q === nothing && all(c -> UInt32(c) < 0x80, chars)\n",
         new="    if n <= maxlen && q === nothing && all(c -> UInt32(c) < 0x80, chars)\n"),
    dict(id="CLAPROC2U-N4 atom_summary of a blob without text asks the text (KILL `atom_summary` blob row: sym_text throws)",
         file=M, targets=TARGETS_T,
         old="    is_blob(name) && return \"<blob>\"",
         new="    false && return \"<blob>\""),
    dict(id="CLAPROC2U-N5 predicateName writes the name unsummarised (KILL `the name is summarised at 50`)",
         file=P, targets=TARGETS_N,
         old="return string(prefix, atom_summary(def.name, 50), \"/\", def.arity)",
         new="return string(prefix, sym_text(def.name), \"/\", def.arity)"),
    dict(id="CLAPROC2U-N6 predicateName writes the module's name unsummarised (KILL `the module's name is summarised at 50`)",
         file=P, targets=TARGETS_N,
         old="prefix = string(atom_summary(gd.modules[def.module_].atom, 50), \":\")",
         new="prefix = string(sym_text(gd.modules[def.module_].atom), \":\")"),
    dict(id="CLAPROC2U-N7 predicateName ignores CLN_DATA (KILL `(nil) for the module under CLN_DATA`)",
         file=P, targets=TARGETS_N,
         old="if def.module_ != 0 && gd.halt_cleaning != CLN_DATA",
         new="if def.module_ != 0"),
    dict(id="CLAPROC2U-N8 predicateName's (nil) prefix is empty (KILL both `(nil)` testsets)",
         file=P, targets=TARGETS_N,
         old="prefix = \"(nil):\"",
         new="prefix = \"\""),
]

# TARGETS (D-0238; mutate_ci.py plan refuses a mutant target outside the list's TARGETS): the baseline runs the files the list
# names above and every file a mutant's own `targets` names. Every mutant here has its own `targets`, so this widens the baseline only.
TARGETS = list(dict.fromkeys(list(globals().get("TARGETS", [])) + [t for m in MUTANTS for t in m.get("targets", [])]))
