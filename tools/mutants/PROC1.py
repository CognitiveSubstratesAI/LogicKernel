# ORIGINAL: PROC1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/PROC1.py - the mutation battery of pl-proc.c's activePredicate, importDefinitionModule, `$require`/1,
# `$default_predicate`/2, reconsultFinalizePredicate, `$local_definitions`/2, `$foreign_predicate_source`/2,
# `$addr2line`/2, checkDefinition, `$check_procedure`/1 and `$check_definition`/1 (src/pl-proc.jl; `$require` registered
# in src/pl-ext.jl) and of pl-cstack.c's addr2line (src/os/pl-cstack.jl). Format: tools/mutate_drive.py's: `id`,
# `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent` (the code reason) for a mutant that no test
# can kill. KILL names the rows of test/core_lang/test_proc1_swipl.jl (rq/dp/fs/ad = the program rows, the other names
# = its testsets) EXPECTED to fail: nothing was compiled or run, the verdicts are the battery's. Every `old` was
# counted to occur exactly once in its file (python3 -I ~/backups/lk-reports/mutchk.py tools/mutants/PROC1.py).
# TARGETS (audit D-0238): the new test file is first (a kill decides there); the others run the same code:
#   test/files/test_load_swipl.jl (the L2 pins on `$foreign_predicate_source`, the loader's `$require`/reload path),
#   test/db/test_thread_local_off_swipl.jl (tl20: `$local_definitions` unknown without O_ENGINES),
#   test/db/test_reload_blocks_swipl.jl (reload blocks, reconsult), test/core_lang/test_pr1_swipl.jl (predicate attributes).
# NOT LISTED: the `nindexable` count of `$check_definition` (`cref.key == 0 && (nindexable += 1)`): S13DIVPROC4.py has its row.
# The `UNIT_CLAUSE` test in
# reconsultFinalizePredicate (`number_of_rules -= 1` of an erased rule only) is seen by the rule count of the erased
# clauses c1 (a fact) and c2 (a rule) of one testset only as a sum: the `== 0` -> `!= 0` flip gives the same total, so
# only the `-=` -> `+=` flip is listed.
T = ["test/core_lang/test_proc1_swipl.jl"]
TARGETS = T + [
    "test/files/test_load_swipl.jl",
    "test/db/test_thread_local_off_swipl.jl",
    "test/db/test_reload_blocks_swipl.jl",
    "test/core_lang/test_pr1_swipl.jl",
]
NEW = ["test/core_lang/test_s13mut13.jl"]              # unbooted: its rows alone
P = "src/pl-proc.jl"
E = "src/pl-ext.jl"
C = "src/os/pl-cstack.jl"


def m(i, file, old, new, targets=TARGETS, equivalent=None):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    if equivalent is not None:
        d["equivalent"] = equivalent
    return d


# the first lines of reconsultFinalizePredicate's clause walk (src/pl-proc.jl, inside `if (r.flags & P_MODIFIED) != 0`), shared by several mutants
ERASE_TEST = (
    "                    if cl.generation_erased == rl.reload_gen && (cl.flags & CL_ERASED) == 0\n"
)
ERASE_BODY = ERASE_TEST + (
    "                        ATOMIC_OR(cl, Val(:flags), CL_ERASED)\n"
    "                        cl.generation_erased = update\n"
    "                        setLastErased(def, update)\n"
    "                        deleted += 1\n"
    "                        memory += 8 * (sizeofClause(length(cl.codes)) + SIZEOF_CREF_CLAUSE)\n"
    "                        def.impl_clauses.erased_clauses += 1\n"
    "                        MEMORY_RELEASE()                    # see setLastErased()\n"
    "                        def.impl_clauses.number_of_clauses -= 0x00000001\n"
    "                        if (cl.flags & UNIT_CLAUSE) == 0\n"
    "                            def.impl_clauses.number_of_rules -= 0x00000001\n"
)
# the dirty registration after reconsultFinalizePredicate's walk, of a predicate with new clauses too since 11.1.0
DIRTY = (
    "            if added != 0 || deleted != 0                   # see maybeUnregisterDirtyDefinition!\n"
    "                def.last_modified = update\n"
    "                registerDirtyDefinition!(gd, ld, def)\n"
)
# the foreign-flag line of $check_procedure (returns false) and of $check_definition (returns true)
CHKP_FOREIGN = (
    "    def = getProcDefinition(gd, ld, proc)\n"
    "    (def.flags & P_FOREIGN) != 0 && return FFALSE\n\n"
    "    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def)\n"
)
CHKD_FOREIGN = (
    "    def = getProcDefinition(gd, ld, proc)\n"
    "    (def.flags & P_FOREIGN) != 0 && return FTRUE\n\n"
    "    nclauses = 0\n"
)

MUTANTS = [
    # ── activePredicate ──
    m("PROC1-active-identity (KILL activePredicate)", P,
      "            d === def && return true\n", "            d !== def && return true\n"),
    m("PROC1-active-first-only (KILL activePredicate: the third argument of [d3, d1, d2])", P,
      "            d === def && return true\n", "            return d === def\n"),
    m("PROC1-active-nothing-array (KILL activePredicate: the NULL array)", P,
      "    if defs !== nothing\n        for d in defs\n", "    if true\n        for d in defs\n"),
    # ── importDefinitionModule ──
    m("PROC1-import-same-def (KILL importDefinitionModule: the same definition again)", P,
      "        if proc.definition !== def\n", "        if proc.definition === def\n"),
    m("PROC1-import-defined-test (KILL importDefinitionModule: undefined takes over, defined is kept)", P,
      "                if !isDefinedProcedure(gd, proc)\n                    odef = proc.definition\n",
      "                if isDefinedProcedure(gd, proc)\n                    odef = proc.definition\n"),
    m("PROC1-import-takeover-no-share (KILL importDefinitionModule: d2.shared == 2)", P,
      "                    shareDefinition(def)\n                    proc.definition = def\n",
      "                    proc.definition = def\n"),
    m("PROC1-import-takeover-no-unshare (KILL importDefinitionModule: odef.shared == 0)", P,
      "                unshareDefinition(odef) == 0 && lingerDefinition(gd, odef)\n", "                nothing\n"),
    m("PROC1-import-takeover-no-linger (KILL importDefinitionModule: the replaced definition lingers)", P,
      "                unshareDefinition(odef) == 0 && lingerDefinition(gd, odef)\n", "                unshareDefinition(odef)\n"),
    m("PROC1-import-weak-inverted (KILL importDefinitionModule: weak true, normal false)", P,
      "    if defined && (UInt32(flags) & PROC_WEAK) == 0\n", "    if defined && (UInt32(flags) & PROC_WEAK) != 0\n"),
    m("PROC1-import-weak-ignored (KILL importDefinitionModule: the weak import of a defined procedure)", P,
      "    if defined && (UInt32(flags) & PROC_WEAK) == 0\n", "    if defined\n"),
    m("PROC1-import-warning-rc (KILL importDefinitionModule: the normal import answers false)", P,
      "        return warning(\n            gd, ld,\n            \"Failed to import", "        warning(\n            gd, ld,\n            \"Failed to import"),
    m("PROC1-import-new-no-share (KILL importDefinitionModule: d1.shared == 2)", P,
      "                shareDefinition(def)\n                nproc =",
      "                nproc ="),
    m("PROC1-import-new-flags-dropped (KILL importDefinitionModule: p1.flags == PROC_WEAK)", P,
      "Procedure{T}(def, UInt32(flags) | PROC_PINNED, UInt32(0))", "Procedure{T}(def, PROC_PINNED, UInt32(0))"),
    m("PROC1-import-key-arity (KILL importDefinitionModule: the procedure is found under its arity)", P,
      "    key = (def.functor_name, def.arity)\n", "    key = (def.functor_name, 0)\n"),
    # ── $require/1 ──
    m("PROC1-require-resolve-inverted (KILL rq01, rq03, rq04, rq05)", P,
      "    if get_procedure(gd, ld, pred, GP_RESOLVE) === nothing\n",
      "    if get_procedure(gd, ld, pred, GP_RESOLVE) !== nothing\n"),
    m("PROC1-require-always-define (KILL \\$require testset: `$require` is not made again in user)", P,
      "    if get_procedure(gd, ld, pred, GP_RESOLVE) === nothing\n        return get_procedure(gd, ld, pred, GP_DEFINE)",
      "    if get_procedure(gd, ld, pred, GP_DEFINE) === nothing\n        return get_procedure(gd, ld, pred, GP_DEFINE)"),
    m("PROC1-require-find-not-define (KILL rq01, rq03, rq09: nothing is made)", P,
      "        return get_procedure(gd, ld, pred, GP_DEFINE) === nothing ? FFALSE : FTRUE\n",
      "        return get_procedure(gd, ld, pred, GP_FIND) === nothing ? FFALSE : FTRUE\n", targets=NEW),
    m("PROC1-require-rc-swapped (KILL rq01)", P,
      "        return get_procedure(gd, ld, pred, GP_DEFINE) === nothing ? FFALSE : FTRUE\n",
      "        return get_procedure(gd, ld, pred, GP_DEFINE) === nothing ? FTRUE : FFALSE\n"),
    m("PROC1-require-arity (KILL every rq row: `$require`/1 is unknown)", E,
      'PL_extension("\\$require", 1, pl_require, PL_FA_TRANSPARENT),',
      'PL_extension("\\$require", 2, pl_require, PL_FA_TRANSPARENT),'),
    # ── $default_predicate/2 ──
    m("PROC1-default-or-and (KILL dp01, dp04, dp05, dp08)", P,
      "    (p1.definition === p2.definition || !isDefinedProcedure(gd, p1)) && return FTRUE\n",
      "    (p1.definition === p2.definition && !isDefinedProcedure(gd, p1)) && return FTRUE\n"),
    m("PROC1-default-no-identity (KILL dp01, dp04, dp05, dp08: a shared definition is yes)", P,
      "    (p1.definition === p2.definition || !isDefinedProcedure(gd, p1)) && return FTRUE\n",
      "    !isDefinedProcedure(gd, p1) && return FTRUE\n"),
    m("PROC1-default-p1-unknown-yes (KILL dp06: an unknown first predicate fails)", P,
      "    p1 === nothing && return FFALSE\n    p2 = get_procedure(gd, ld, PL__t0 + 1, GP_FIND)\n",
      "    p1 === nothing && return FTRUE\n    p2 = get_procedure(gd, ld, PL__t0 + 1, GP_FIND)\n"),
    m("PROC1-default-p2-unknown-yes (KILL dp07: an unknown second predicate fails)", P,
      "    p2 === nothing && return FFALSE\n", "    p2 === nothing && return FTRUE\n"),
    m("PROC1-default-always-no (KILL dp01, dp04, dp05, dp08)", P,
      "    (p1.definition === p2.definition || !isDefinedProcedure(gd, p1)) && return FTRUE\n",
      "    (p1.definition === p2.definition || !isDefinedProcedure(gd, p1)) && return FFALSE\n"),
    m("PROC1-default-no-undefined-branch (pl_default_predicate2_va: p1 not defined)", P,
      "    (p1.definition === p2.definition || !isDefinedProcedure(gd, p1)) && return FTRUE\n",
      "    p1.definition === p2.definition && return FTRUE\n",
      equivalent="src/pl-proc.jl:2306 (pl_default_predicate2_va): the `!isDefinedProcedure(gd, p1)` branch is unreachable "
                 "(D-1396): `get_procedure(.., GP_FIND)` answers a procedure only through `visibleProcedure` "
                 "(src/pl-proc.jl:265), which needs `isDefinedOrAutoloadProcedure` (:253), so p1 is defined; only a "
                 "procedure marked P_AUTOLOAD while undefined would reach it, and no test builds one"),
    # ── reconsultFinalizePredicate ──
    m("PROC1-reconsult-modified-inverted (KILL reconsultFinalizePredicate: the P_MODIFIED rows)", P,
      "    if (r.flags & P_MODIFIED) != 0\n        deleted = 0\n", "    if (r.flags & P_MODIFIED) == 0\n        deleted = 0\n"),
    m("PROC1-reconsult-no-modified-guard (KILL reconsultFinalizePredicate: a record without P_MODIFIED)", P,
      "    if (r.flags & P_MODIFIED) != 0\n        deleted = 0\n", "    if true\n        deleted = 0\n"),
    m("PROC1-reconsult-erased-test (KILL reconsultFinalizePredicate: c5 stays erased at G)", P,
      ERASE_TEST, "                    if cl.generation_erased == rl.reload_gen\n"),
    m("PROC1-reconsult-erased-generation (KILL reconsultFinalizePredicate: c1, c2 erased at update)", P,
      ERASE_BODY, ERASE_BODY.replace("cl.generation_erased = update", "cl.generation_erased = rl.reload_gen")),
    m("PROC1-reconsult-no-erased-flag (KILL reconsultFinalizePredicate: CL_ERASED set on c1, c2)", P,
      ERASE_BODY, ERASE_BODY.replace("                        ATOMIC_OR(cl, Val(:flags), CL_ERASED)\n", "")),
    m("PROC1-reconsult-clauses-up (KILL reconsultFinalizePredicate: number_of_clauses == 2)", P,
      ERASE_BODY, ERASE_BODY.replace("number_of_clauses -= 0x00000001", "number_of_clauses += 0x00000001")),
    m("PROC1-reconsult-erased-count (KILL reconsultFinalizePredicate: erased_clauses == 3)", P,
      ERASE_BODY, ERASE_BODY.replace("erased_clauses += 1", "erased_clauses += 0")),
    m("PROC1-reconsult-rules-up (KILL reconsultFinalizePredicate: number_of_rules == 0)", P,
      ERASE_BODY, ERASE_BODY.replace("number_of_rules -= 0x00000001", "number_of_rules += 0x00000001")),
    m("PROC1-reconsult-created-generation (KILL reconsultFinalizePredicate: c3, cB created at update)", P,
      "                        cl.generation_created = update\n                        added += 1",
      "                        added += 1"),
    m("PROC1-reconsult-no-generation-bump (KILL reconsultFinalizePredicate: global_generation == update)", P,
      "                @atomic :release gd._generation = update    # MEM",
      "                nothing    # MEM"),
    m("PROC1-reconsult-no-last-modified (KILL reconsultFinalizePredicate: the module's last_modified)", P,
      "        if added != 0 || deleted != 0\n            flags = UInt32(0)\n",
      "        if false\n            flags = UInt32(0)\n"),
    m("PROC1-reconsult-dirty-deleted-only (KILL reconsultFinalizePredicate: a creation alone registers the predicate too)", P,
      DIRTY,
      DIRTY.replace("if added != 0 || deleted != 0  ", "if deleted != 0  ")),
    m("PROC1-reconsult-never-dirty (KILL reconsultFinalizePredicate: P_DIRTYREG after the erasure)", P,
      DIRTY, DIRTY.replace("                registerDirtyDefinition!(gd, ld, def)\n", "")),
    m("PROC1-reconsult-modified-kept (KILL reconsultFinalizePredicate: P_MODIFIED is cleared)", P,
      "        clear(def, P_MODIFIED)\n    end\n    return nothing\nend\n\n# PORT: pl-proc.c abolishProcedure",
      "    end\n    return nothing\nend\n\n# PORT: pl-proc.c abolishProcedure"),
    # ── $local_definitions/2 (called directly: not registered) ──
    m("PROC1-localdefs-no-thread-local-test (KILL \\$local_definitions: the dynamic one answers no)", P,
      "    (def.flags & P_THREAD_LOCAL) == 0 && return FFALSE\n\n    tit = PL_new_term_ref(ld)\n",
      "    tit = PL_new_term_ref(ld)\n"),
    m("PROC1-localdefs-count-test (KILL \\$local_definitions: [main-2] and [])", P,
      "                    if cc != 0 && (rc = PL_unify_list(ld, list, pair, list))\n", "                    if cc == 0 && (rc = PL_unify_list(ld, list, pair, list))\n"),
    m("PROC1-localdefs-count-value (KILL \\$local_definitions: main-2)", P,
      "_message_term(ld, :-, tit, _err_int(ld, cc))", "_message_term(ld, :-, tit, _err_int(ld, cc + 1))"),
    m("PROC1-localdefs-pair-functor (KILL \\$local_definitions: Thread-Count)", P,
      "_message_term(ld, :-, tit, _err_int(ld, cc))", "_message_term(ld, :+, tit, _err_int(ld, cc))"),
    # ── $foreign_predicate_source/2 and $addr2line/2 ──
    m("PROC1-fps-registration (KILL fs01-fs07; test_load_swipl.jl L2 rows: existence_error again)", P,
      '        "\\$foreign_predicate_source", 2, pl_foreign_predicate_source2_va,\n',
      '        "\\$foreign_predicate_source", 3, pl_foreign_predicate_source2_va,\n'),
    m("PROC1-addr2line-registration (KILL ad01-ad06)", P,
      'PL_extension("\\$addr2line", 2, pl_addr2line2_va, PL_FA_VARARGS)',
      'PL_extension("\\$addr2line", 3, pl_addr2line2_va, PL_FA_VARARGS)'),
    m("PROC1-addr2line-text (KILL ad04, fs05, fs07, addr2line testset: it answers a text)", C,
      "function addr2line(addr::Integer)::Union{Nothing, String}\n    return nothing\n",
      'function addr2line(addr::Integer)::Union{Nothing, String}\n    return "x"\n'),
    m("PROC1-addr2line-no-size-check (KILL ad01, ad02, ad06: type and domain errors of PL_get_size_ex)", P,
      "    addr = PL_get_size_ex(ld, PL__t0)\n    if addr !== nothing\n",
      "    addr = 0\n    if addr !== nothing\n"),
    m("PROC1-fps-foreign-guard (pl_foreign_predicate_source2_va: every path fails)", P,
      "    if (def.flags & P_FOREIGN) != 0\n        buf = addr2line(def.impl_foreign_function)\n",
      "    if true\n        buf = addr2line(def.impl_foreign_function)\n",
      equivalent="src/pl-proc.jl pl_foreign_predicate_source2_va: `addr2line` (src/os/pl-cstack.jl) answers `nothing` for every "
                 "address, so the predicate fails after its checks whatever the foreign test says (the DIVERGES note of the "
                 "function; the day addr2line has a text, fs05/fs07 flip and this mutant becomes killable)"),
    # ── checkDefinition, $check_procedure/1, $check_definition/1 ──
    m("PROC1-check-live-count-dropped (KILL checkDefinition: the count of 5)", P,
      "    @assert nc == def.impl_clauses.number_of_clauses\n", ""),
    m("PROC1-check-erased-count-dropped (KILL checkDefinition: the erased count of 9)", P,
      "    @assert erased == def.impl_clauses.erased_clauses\n", ""),
    m("PROC1-check-erased-test (KILL checkDefinition: the consistent definition fails)", P,
      "        if (clause.flags & CL_ERASED) == 0\n            nc += 0x00000001\n",
      "        if (clause.flags & CL_ERASED) != 0\n            nc += 0x00000001\n"),
    m("PROC1-check-procedure-foreign (KILL \\$check_procedure: the foreign `$require` fails)", P,
      CHKP_FOREIGN, CHKP_FOREIGN.replace("    (def.flags & P_FOREIGN) != 0 && return FFALSE\n\n", "")),
    m("PROC1-check-definition-foreign (KILL \\$check_definition: silent for a foreign predicate)", P,
      CHKD_FOREIGN, CHKD_FOREIGN.replace("    (def.flags & P_FOREIGN) != 0 && return FTRUE\n\n", ""), targets=NEW),
    m("PROC1-check-definition-not-found-text (KILL \\$check_definition: can't find definition)", P,
      "\"\\$check_definition/1: can't find definition\"", "\"\\$check_definition/1: nothing\""),
    m("PROC1-check-definition-erased-compare (KILL \\$check_definition: has 1 erased clauses, claims 9)", P,
      "    if nerased != def.impl_clauses.erased_clauses\n", "    if nerased == def.impl_clauses.erased_clauses\n"),
    m("PROC1-check-definition-erased-text (KILL \\$check_definition: has 1 erased clauses, claims 9)", P,
      '" erased clauses, claims "', '" erased, claims "'),
    m("PROC1-check-definition-count-compare (KILL \\$check_definition: number_of_clauses (5, should be 2))", P,
      "    if def.impl_clauses.number_of_clauses != nclauses\n", "    if def.impl_clauses.number_of_clauses == nclauses\n"),
    m("PROC1-check-definition-count-text (KILL \\$check_definition: inconsistent number_of_clauses)", P,
      '" has inconsistent number_of_clauses ("', '" has inconsistent count ("'),
]

# the unbooted file of the rows that name it alone; the other rows keep the list above
TARGETS = TARGETS + ["test/core_lang/test_s13mut13.jl"]
