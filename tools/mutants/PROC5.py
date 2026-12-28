# ORIGINAL: PROC5's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/PROC5.py - the mutation battery of pl-proc.c's listGenerations, `$list_generations`/1 (pl_list_generations),
# ddi_generation_name and pl-util.c's generationName (src/pl-proc.jl), and of `keyName` (the key text of listGenerations!).
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent` (the code
# reason) for a mutant that no test can kill. KILL names the testset of test/core_lang/test_proc5_swipl.jl EXPECTED to fail:
# nothing was compiled or run, the verdicts are the battery's. Every `old` was counted to occur exactly once in its file
# (python3 -I ~/backups/lk-reports/mutchk.py tools/mutants/PROC5.py).
# TARGETS (audit D-0238): the new test file only. generationName, ddi_generation_name, listGenerations! and pl_list_generations
# have no caller outside it: their upstream callers are `DEBUG(MSG_CGC_...)` calls (ddi_generation_name), an unregistered predicate
# (`$list_generations`/1) and no one (listGenerations); `keyName` is reached by listGenerations! and by LEFTROWS22's test.
# NOT LISTED: the five release forms (registerRetracted, reclaimRetracted, protectCRef, unprotectCRef: a body of `nothing`, so no
# change of it exists; isProtectedCRef's `false` is listed); the frame branch of the 3-argument listGenerations!
# (`generationFrame(ld.frames[fr])`: it needs a running query, the test drives the no-frame branch only).
T = ["test/core_lang/test_proc5_swipl.jl"]
TG = T + ["test/core_lang/test_leftrows22.jl"]    # generationName and keyName are also run by LEFTROWS22's test (D-0238)
TARGETS = T
P = "src/pl-proc.jl"


def m(i, file, old, new, targets=TARGETS, equivalent=None):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    if equivalent is not None:
        d["equivalent"] = equivalent
    return d


LG_BODY = "    listGenerations!(gd, ld, def)\n    return FTRUE\n"
LG_GET = (
    "get_procedure(gd, ld, desc, GP_FIND | GP_NAMEARITY)\n"
    "    proc === nothing && return FFALSE\n"
    "    def = getProcDefinition(gd, ld, proc)\n"
    "    (def.flags & P_FOREIGN) != 0 && return FFALSE         # permission error\n"
)

MUTANTS = [
    # ── generationName ──
    m("PROC5-genname-max-dropped (KILL generationName: GEN_MAX)", P,
      '    gen == GEN_MAX && return "GEN_MAX"\n', ""),
    m("PROC5-genname-infinite-dropped (KILL generationName: GEN_INFINITE)", P,
      '    gen == GEN_INFINITE && return "GEN_INFINITE"\n', ""),
    m("PROC5-genname-base-inclusive (KILL generationName: the base itself is a plain signed number)", P,
      "    if gen > GEN_TRANSACTION_BASE\n", "    if gen >= GEN_TRANSACTION_BASE\n"),
    m("PROC5-genname-base-not-subtracted (KILL generationName: 0@1)", P,
      "tid = Int((gen - GEN_TRANSACTION_BASE) ÷ GEN_TRANSACTION_SIZE)", "tid = Int(gen ÷ GEN_TRANSACTION_SIZE)", targets=TG),
    m("PROC5-genname-tid-modulo (KILL generationName: 3@7)", P,
      "tid = Int((gen - GEN_TRANSACTION_BASE) ÷ GEN_TRANSACTION_SIZE)", "tid = Int((gen - GEN_TRANSACTION_BASE) % GEN_TRANSACTION_SIZE)", targets=TG),
    m("PROC5-genname-g2-quotient (KILL generationName: 3@7)", P,
      "g2 = reinterpret(Int64, (gen - GEN_TRANSACTION_BASE) % GEN_TRANSACTION_SIZE)",
      "g2 = reinterpret(Int64, (gen - GEN_TRANSACTION_BASE) ÷ GEN_TRANSACTION_SIZE)", targets=TG),
    m("PROC5-genname-separator (KILL generationName: tid@g2)", P,
      'return string(tid, "@", g2)', 'return string(tid, ":", g2)'),
    m("PROC5-genname-unsigned (KILL generationName: the base is -9223372036854775808)", P,
      "return string(reinterpret(Int64, gen))", "return string(gen)", targets=TG),
    m("PROC5-genname-tid-shift EQUIVALENT", P,
      "tid = Int((gen - GEN_TRANSACTION_BASE) ÷ GEN_TRANSACTION_SIZE)", "tid = Int((gen - GEN_TRANSACTION_BASE) >> 32)", targets=TG,
      equivalent="GEN_TRANSACTION_SIZE is 2^32 (src/pl-incl.jl:1246), so the quotient is a shift by 32"),
    m("PROC5-genname-g2-mask EQUIVALENT", P,
      "g2 = reinterpret(Int64, (gen - GEN_TRANSACTION_BASE) % GEN_TRANSACTION_SIZE)",
      "g2 = reinterpret(Int64, (gen - GEN_TRANSACTION_BASE) & (GEN_TRANSACTION_SIZE - UInt64(1)))", targets=TG,
      equivalent="GEN_TRANSACTION_SIZE is a power of two (src/pl-incl.jl:1246), so the remainder is the mask of its low bits"),
    # ── ddi_generation_name ──
    m("PROC5-ddi-name-open-brace (KILL ddi_generation_name: {})", P,
      "    write(io, '{')\n", "    write(io, '[')\n"),
    m("PROC5-ddi-name-close-brace (KILL ddi_generation_name: {})", P,
      "    write(io, '}')\n", "    write(io, ')')\n"),
    m("PROC5-ddi-name-intervals-test (KILL ddi_generation_name: the cells read as intervals)", P,
      "    if (ddi.flags & DDI_INTERVALS) == 0\n        for i in 1:Int(ddi.count)\n            write(io, i == 1",
      "    if (ddi.flags & DDI_INTERVALS) != 0\n        for i in 1:Int(ddi.count)\n            write(io, i == 1"),
    m("PROC5-ddi-name-first-blank (KILL ddi_generation_name: {5})", P,
      'write(io, i == 1 ? "" : " ", generationName(ddi.access[i]))',
      'write(io, i == 2 ? "" : " ", generationName(ddi.access[i]))'),
    m("PROC5-ddi-name-last-dropped (KILL ddi_generation_name: {5 GEN_MAX 0@2})", P,
      "        for i in 1:Int(ddi.count)\n            write(io, i == 1",
      "        for i in 1:(Int(ddi.count) - 1)\n            write(io, i == 1"),
    m("PROC5-ddi-name-pair-bound (KILL ddi_generation_name: {1-9})", P,
      "        while i < Int(ddi.count)\n            f = ddi.access[i + 1]",
      "        while i <= Int(ddi.count)\n            f = ddi.access[i + 1]"),
    m("PROC5-ddi-name-pair-second (KILL ddi_generation_name: {1-9})", P,
      "            t = ddi.access[i + 2]\n            i += 2\n            write(io, i == 2",
      "            t = ddi.access[i + 1]\n            i += 2\n            write(io, i == 2"),
    m("PROC5-ddi-name-pair-step (KILL ddi_generation_name: {1-9 0@1-GEN_INFINITE})", P,
      "            i += 2\n            write(io, i == 2", "            i += 1\n            write(io, i == 2"),
    m("PROC5-ddi-name-pair-first-blank (KILL ddi_generation_name: {1-9})", P,
      'write(io, i == 2 ? "" : " ", generationName(f)', 'write(io, i == 4 ? "" : " ", generationName(f)'),
    m("PROC5-ddi-name-pair-dash (KILL ddi_generation_name: {1-9})", P,
      'generationName(f), "-", generationName(t)', 'generationName(f), "+", generationName(t)'),
    # ── isProtectedCRef ──
    m("PROC5-protected-true (KILL the release forms: nothing is ever protected)", P,
      "isProtectedCRef(::ClauseRef)::Bool = false\n", "isProtectedCRef(::ClauseRef)::Bool = true\n"),
    # ── keyName (the nil, functor and integer arms are LEFTROWS22's K rows) ──
    m("PROC5-key-atom-test (KILL keyName: p5_keyatom)", P,
      "    if isAtomW(key)\n        i = indexAtom(key)", "    if !isAtomW(key)\n        i = indexAtom(key)", targets=TG),
    m("PROC5-key-atom-symbol-test (KILL keyName: p5_keyatom)", P,
      "        sym === nothing || return atom_summary(sym, 30)", "        sym === nothing && return atom_summary(sym, 30)", targets=TG),
    m("PROC5-key-atom-index-zero (KILL keyName: an atom's tag, index 0)", P,
      "sym = i > 0 ? atomSymbol(", "sym = i >= 0 ? atomSymbol(", targets=TG),
    m("PROC5-key-hex-open (KILL keyName: <0x...>)", P,
      '    return string("<0x", string(key; base=16), ">")\n', '    return string("0x", string(key; base=16), ">")\n', targets=TG),
    m("PROC5-key-hex-base (KILL keyName: <0x...>)", P,
      '    return string("<0x", string(key; base=16), ">")\n', '    return string("<0x", string(key; base=10), ">")\n', targets=TG),
    # ── listGenerations! ──
    m("PROC5-list-header-text (KILL listGenerations!: has 3 clauses at generation)", P,
      '_autoload_predicate_name(gd, def), " has ", def.impl_clauses.number_of_clauses,',
      '_autoload_predicate_name(gd, def), " had ", def.impl_clauses.number_of_clauses,'),
    m("PROC5-list-header-count (KILL listGenerations!: the live count of 2 after an erase)", P,
      '" has ", def.impl_clauses.number_of_clauses,', '" has ", def.impl_clauses.erased_clauses,'),
    m("PROC5-list-header-generation-signed (KILL listGenerations!: -9223372036854775803)", P,
      '" clauses at generation ", reinterpret(Int64, gen), "\\n"', '" clauses at generation ", gen, "\\n"'),
    m("PROC5-list-header-generation-text (KILL listGenerations!: at generation)", P,
      '" clauses at generation "', '" clauses at gen "'),
    m("PROC5-list-index-width (KILL listGenerations!: [ 1])", P,
      '": [", lpad(i, 2), "] ",', '": [", lpad(i, 3), "] ",'),
    m("PROC5-list-created-width (KILL listGenerations!: %8s)", P,
      "lpad(generationName(clause.generation_created), 8), \"-\",",
      "lpad(generationName(clause.generation_created), 9), \"-\","),
    m("PROC5-list-created-dash (KILL listGenerations!: created-erased)", P,
      "lpad(generationName(clause.generation_created), 8), \"-\",",
      "lpad(generationName(clause.generation_created), 8), \"~\","),
    m("PROC5-list-erased-width (KILL listGenerations!: %10s)", P,
      "lpad(generationName(clause.generation_erased), 10),", "lpad(generationName(clause.generation_erased), 9),"),
    m("PROC5-list-erased-flag (KILL listGenerations!: erased v b)", P,
      '(clause.flags & CL_ERASED) != 0 ? " erased" : "",', '(clause.flags & CL_ERASED) == 0 ? " erased" : "",'),
    m("PROC5-list-visible-swapped (KILL listGenerations!: v and X)", P,
      'visibleClause(ld, clause, gen) ? " v " : " X ",', 'visibleClause(ld, clause, gen) ? " X " : " v ",'),
    m("PROC5-list-key-dropped (KILL listGenerations!: the key text)", P,
      'keyName(ld, cref.key), "\\n"', '"", "\\n"'),
    m("PROC5-list-index-step (KILL listGenerations!: [ 2])", P,
      "        cref = cref.next\n        i += 1\n    end\n    release_def(ld)\n    listIndexGenerations(ld, def, gen)\n",
      "        cref = cref.next\n        i += 2\n    end\n    release_def(ld)\n    listIndexGenerations(ld, def, gen)\n"),
    m("PROC5-list-no-frame-test (KILL listGenerations!: the database's generation)", P,
      "    gen = fr != 0 ? generationFrame(ld.frames[fr]) : global_generation(gd)\n",
      "    gen = fr == 0 ? generationFrame(ld.frames[fr]) : global_generation(gd)\n"),
    m("PROC5-list-no-frame-generation (KILL listGenerations!: at generation <the database's>)", P,
      ": global_generation(gd)\n    return listGenerations!", ": gen_t(0)\n    return listGenerations!"),
    # ── pl_list_generations ──
    m("PROC5-listgen-find-creates (KILL \\$list_generations: an unknown predicate fails silently)", P,
      LG_GET, LG_GET.replace("GP_FIND |", "GP_DEFINE |")),
    m("PROC5-listgen-foreign-dropped (KILL \\$list_generations: the foreign `$require` fails)", P,
      LG_GET, LG_GET.replace("    (def.flags & P_FOREIGN) != 0 && return FFALSE         # permission error\n", "")),
    m("PROC5-listgen-no-report (KILL \\$list_generations: the report is made)", P,
      LG_BODY, "    return FTRUE\n"),
]

# TARGETS: the union of the rows (audit D-0238).
TARGETS = list(dict.fromkeys(t for _m in MUTANTS for t in _m["targets"]))
