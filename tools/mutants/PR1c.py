# ORIGINAL: PR1's mutant list — no swipl-devel counterpart.
# tools/mutants/PR1c.py — the mutation battery of PR1 (pl-proc.c: abolish/1,2 with resetProcedure, removeClausesPredicate,
# abolishProcedure, do_abolish, get_arity; pl-index.c deleteIndexes; `$c_current_predicate`/2 with PL_strip_module_nocreate;
# current_predicate/1; `$get_predicate_attribute`/3 with unify_meta_argument, unify_meta_pattern, num_visible_clauses,
# sizeof_predicate; the registrations in pl-ext.jl and pl-proc.jl), run ONCE, in CI (.github/workflows/mutation.yml; locally:
# tools/mutate.sh run). Format: tools/mutate_drive.py's (as MOD3b.py): `id`, `file`, `old` (must occur EXACTLY once), `new`,
# optional `equivalent` and `targets`. Killed by test/core_lang/test_pr1_swipl.jl (rows pr01-pr127 and the two-file rows t_rd1-t_rd7 named in each id's KILL;
# "ls" is the white-box `live_states(ld) == 0` check of its main testset, "wb" the white-box testset on erased_clauses and the index slots). Verdicts: written by the battery, not yet run.
# The `old` strings are written in the repo's formatted style BEFORE `tools/warm.sh fmt` ran (the coding agent had no
# daemon): RE-FIT any that fmt rewraps (mutate_drive.py refuses a string that does not occur exactly once). Every `old`
# was checked to occur exactly once in the source at wip/pr1 (a text count, no Julia).
# NOT LISTED (each with its reason):
#   * abolishProcedure!'s foreign branch (`(def.flags & P_FOREIGN) != 0`) and redefineProcedure's foreign branch: no row reaches
#     them (a user cannot make a foreign predicate outside `system`, which checkModifySystemProc refuses). The thread-local
#     branch of abolishProcedure! IS reached since PR1b (rows t_rd6, t_rd7: mutant PR1-R5).
#   * resetProcedure!'s `number_of_clauses = 0x00000000` and `isnew = true` (a dynamic or undefined predicate): EQUIVALENT,
#     read not run — removeClausesPredicate! decrements `number_of_clauses` for each clause it erases, so it is 0 already
#     (src/pl-proc.jl:897, removeClausesPredicate!), and `isnew` only picks how the indexes are dropped (A1, A2).
#   * setDynamicDefinition!(def, false) in abolishProcedure!: its flag change is made again by resetProcedure!'s
#     `def.flags &= (SPY_ME | P_DIRTYREG)` (EQUIVALENT, read not run).
#   * the `n = PL_get_atom(name)` / `PL_is_variable(name) || return FFALSE` test of `$c_current_predicate`/2: with a bound
#     non-atom name the later `PL_unify_atom(name, fname)` fails the same way (EQUIVALENT, read not run, see D3).
#   * a Prolog-flag-dependent or hash-order-dependent path: the procedure order of an enumeration is the table's, every
#     row compares msort-ed lists.
# TARGETS (audit D-0238): each mutant lists every test file that exercises its mutated code; the step's own file first
# (a run stops at the first target that decides). The abolish refusals of MOD5b (test_declare_destroy_swipl.jl,
# test_export_import_swipl.jl) and LB2 (test_load_swipl.jl, test_nth_clause_swipl.jl, test_source_file_swipl.jl) name
# abolish in their rows (the refusals they pinned are rows of swipl's answers since PR1b: the three refusals are re-pointed at
# abolishProcedure!), so those files are targets of the abolish mutants and rows of the new code; the enumeration and attribute mutants add the
# files that call current_predicate or `$get_predicate_attribute` from Prolog.
TS = ["test/core_lang/test_pr1_swipl.jl"]
TAB = TS + [
    "test/core_lang/test_declare_destroy_swipl.jl", "test/core_lang/test_export_import_swipl.jl",
    "test/db/test_nth_clause_swipl.jl", "test/db/test_source_file_swipl.jl", "test/files/test_load_swipl.jl",
]
TIX = TS + ["test/db/test_index_swipl.jl", "test/db/test_jit.jl", "test/db/test_update_view_gc.jl"]
TATT = TS + [
    "test/compile/test_ssu_compile_swipl.jl", "test/db/test_index_swipl.jl", "test/db/test_jit.jl",
    "test/db/test_source_file_swipl.jl",
]
TCP = TS + ["test/files/test_load_swipl.jl", "test/db/test_assert_swipl.jl"]
# a fault that ends the boot is a failing test only in a child process (S13R1110R; the run log shows the boot end)
BOOT = ["test/core_lang/test_boot_child.jl"]
TARGETS = BOOT + sorted(set(TAB + TIX + TATT + TCP + ["test/db/test_reload_blocks_swipl.jl"]))   # the baseline's (mutate_ci.py plan reads TARGETS)
P = "src/pl-proc.jl"
I = "src/pl-index.jl"
E = "src/pl-ext.jl"
MUTANTS = [
    # ── pl-index.c deleteIndexes (e832a96) ──
    dict(id="PR1-A1 deleteIndexes! drops the indexes at once when they are NOT new (KILL: the white-box testset of test_pr1_swipl.jl, a static predicate's index array stays with every slot dead)",
         file=I, targets=TIX,
         old="        if isnew\n            deleteIndexes!(nothing, clist, true, gd, ld)\n        else\n            for i in eachindex(cip)",
         new="        if !isnew\n            deleteIndexes!(nothing, clist, true, gd, ld)\n        else\n            for i in eachindex(cip)"),
    dict(id="PR1-A2 deleteIndexes! also visits a dead index (EQUIVALENT, audit D-0373 item 2)",
         file=I, targets=TIX,
         old="                ISDEADCI(cip[i]) && continue\n                deleteIndexP!(def, clist, cip, i, gd)",
         new="                deleteIndexP!(def, clist, cip, i, gd)",
         equivalent="src/pl-index.jl:1562-1575 deleteIndexes! calls deleteIndexP! -> replaceIndex! (src/pl-index.jl:1508-1527): over an already dead slot it writes DEAD_INDEX again and skips the assessment loop (`!ISDEADCI(old)` is false), and the re-sort test isSortedIndexes (src/pl-index.jl:1477-1489) skips dead slots, so its answer does not depend on the visited slot; the arrays are kept sorted by insertIndex!, so the re-sort fires only at a live visit in both versions and the final array (every slot dead) is the same — read, not run"),
    # ── resetProcedure!, removeClausesPredicate!, abolishProcedure! (69f0b07) ──
    dict(id="PR1-B1 removeClausesPredicate! counts a clause that is already erased (KILL: the white-box testset, erased_clauses is 2 and clause 1 keeps its own generation_erased; number_of_clauses is reset to 0 by resetProcedure!)",
         file=P, targets=TAB,
         old="                (cl.flags & CL_ERASED) == 0\n                ATOMIC_OR(cl, Val(:flags), CL_ERASED)",
         new="                true\n                ATOMIC_OR(cl, Val(:flags), CL_ERASED)"),
    dict(id="PR1-B2 removeClausesPredicate! takes a rule's count off for a fact (KILL pr127: a rule and two facts, abolish, assertz of a fact then of a rule: the stored count wraps below zero in the mutant, so the rule added after the abolish is counted 0 or raises, swipl's pins are [0, 1])", file=P, targets=TAB,
         old="                if (cl.flags & UNIT_CLAUSE) == 0\n                    def.impl_clauses.number_of_rules -= 0x00000001",
         new="                if (cl.flags & UNIT_CLAUSE) != 0\n                    def.impl_clauses.number_of_rules -= 0x00000001"),
    dict(id="PR1-B3 removeClausesPredicate! leaves the global generation: the erased clauses stay visible (KILL pr06, pr106)",
         file=P, targets=BOOT + TAB,
         old="        @atomic :release gd._generation = update        # MEM",
         new="        nothing        # MEM"),
    dict(id="PR1-B4 resetProcedure! keeps META (KILL pr108)", file=P, targets=TAB,
         old="        flags = flags0 ⊻ (flags0 & ~(SPY_ME | P_DIRTYREG))\n",
         new="        flags = flags0 ⊻ (flags0 & ~(SPY_ME | P_DIRTYREG | P_META))\n"),
    dict(id="PR1-B5 abolishProcedure! takes the module's own predicate for the imported link (KILL pr01, pr29)", file=P, targets=TAB,
         old="        if def.module_ != m.index                           # imported predicate; remove link\n",
         new="        if def.module_ == m.index                           # imported predicate; remove link\n"),
    dict(id="PR1-B6 abolishProcedure! resets the shared definition of an imported link, not a fresh one (KILL pr29, pr30)",
         file=P, targets=TAB,
         old="            proc.definition = ndef\n            ATOMIC_ADD(m, Val(:code_size), SIZEOF_DEFINITION)                # ATOMIC_ADD(&module->code_size, sizeof(*ndef))\n            resetProcedure!(gd, proc, true)",
         new="            resetProcedure!(gd, proc, true)"),
    dict(id="PR1-B7 abolishProcedure! does not erase the clauses of a normal predicate (KILL pr06, pr106)", file=P, targets=BOOT + TAB,
         old='            removeClausesPredicate!(gd, ld, def, 0, false)\n            _setDynamicDefinition!(gd, def, false, ld) # setDynamicDefinition_unlocked(def, false): the lock is held\n',
         new='            _setDynamicDefinition!(gd, def, false, ld) # setDynamicDefinition_unlocked(def, false): the lock is held\n'),
    # ── get_arity, do_abolish, pl_abolish, pl_abolish1, registrations (6477290) ──
    dict(id="PR1-C1 get_arity accepts an arity of -1 (KILL pr17, pr18)", file=P, targets=TAB,
         old="    if a < 0\n        PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), t)",
         new="    if a < -1\n        PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), t)"),
    dict(id="PR1-C2 get_arity never refuses an arity above the limit (KILL pr111)", file=P, targets=TAB,
         old="    if maxarity >= 0 && a > maxarity",
         new="    if maxarity < 0 && a > maxarity"),
    dict(id="PR1-C3 do_abolish fails on a predicate that does not exist (KILL pr09, pr10)", file=P, targets=TAB,
         old="    proc === nothing && return FTRUE\n\n    rc = try\n        if truePrologFlag(ld, PLFLAG_ISO)",
         new="    proc === nothing && return FFALSE\n\n    rc = try\n        if truePrologFlag(ld, PLFLAG_ISO)"),
    dict(id="PR1-C4 do_abolish refuses a dynamic predicate under the iso flag, not a static one (KILL pr26, pr27)",
         file=P, targets=TAB,
         old="(proc.definition.flags & P_DYNAMIC) == 0\n            PL_error(ld, ERR_MODIFY_STATIC_PROC, proc)",
         new="(proc.definition.flags & P_DYNAMIC) != 0\n            PL_error(ld, ERR_MODIFY_STATIC_PROC, proc)"),
    dict(id="PR1-C5 do_abolish does not ask checkModifySystemProc (KILL pr11, pr12)", file=P, targets=TAB,
         old=(
             "    checkModifySystemProc(gd, ld, sym_key(name), a) || return FFALSE\n"
             "    proc = isCurrentProcedureRef(ld, sym_key(name), a, m)"
         ),
         new="    proc = isCurrentProcedureRef(ld, sym_key(name), a, m)"),
    dict(id="PR1-C6 abolish/1 takes anything but Name/Arity for a predicate indicator (KILL pr01, pr16)", file=P, targets=BOOT + TAB,
         old="    if !PL_is_functor(ld, plain, mk_sym(T, :/), 2)\n        PL_error(ld, ERR_TYPE, mk_sym(T, :predicate_indicator), plain)",
         new="    if PL_is_functor(ld, plain, mk_sym(T, :/), 2)\n        PL_error(ld, ERR_TYPE, mk_sym(T, :predicate_indicator), plain)"),
    dict(id="PR1-C7 abolish/1 swaps the name and the arity (KILL pr01, pr21)", file=P, targets=BOOT + TAB,
         old=(
             "        _PL_get_arg(ld, 1, plain, name)\n"
             "        _PL_get_arg(ld, 2, plain, arity)\n"
             "        rc = try"
         ),
         new=(
             "        _PL_get_arg(ld, 2, plain, name)\n"
             "        _PL_get_arg(ld, 1, plain, arity)\n"
             "        rc = try"
         )),
    dict(id="PR1-C8 abolish/2 works in user, not in the module it is qualified with (KILL pr14)", file=P, targets=TAB,
         old="        do_abolish(gd, ld, gd.modules[m], plain, arity)",
         new="        do_abolish(gd, ld, MODULE_user(gd), plain, arity)"),
    dict(id="PR1-C9 garbage_collect_clauses/0 is registered under another name (KILL pr32, pr33)", file=E, targets=TS,
         old="PL_extension(\"garbage_collect_clauses\", 0,",
         new="PL_extension(\"garbage_collect_clauses_\", 0,"),
    dict(id="PR1-C10 abolish/2 is not transparent: it works in system (KILL pr04)", file=E, targets=TAB,
         old="PL_extension(\"abolish\", 2, pl_abolish, PL_FA_TRANSPARENT)",
         new="PL_extension(\"abolish\", 2, pl_abolish, 0x00)"),
    # ── PL_strip_module_nocreate, `$c_current_predicate`/2 (430b40a, 06ca276) ──
    dict(id="PR1-D1 a qualifier naming no module strips to user (KILL pr66)", file="src/pl-modul.jl", targets=TCP,
         old="                cm === nothing && return (false, rc, 0)         # return NULL",
         new="                cm === nothing && return (true, rc, MODULE_user(gd).index)"),
    dict(id="PR1-D2 `$c_current_predicate`/2 of a given functor succeeds when the procedure does NOT exist (KILL pr63, pr66)",
         file=P, targets=BOOT + TCP,
         old=(
             "            (\n"
             "                proc !== nothing &&\n"
             "                (!isVolatileProcedure(proc) || (@atomic proc.references) > 0)\n"
             "            ) || return FFALSE\n"
         ),
         new="            proc === nothing || return FFALSE\n"),
    dict(id="PR1-D3 `$c_current_predicate`/2 skips its own name test", file=P, targets=TCP,
         equivalent="src/pl-proc.jl:2244 with src/pl-proc.jl:2245 — read, not run: the next line, `PL_unify_atom(ld, name, fname) || continue`, fails for a procedure whose name differs from a bound `name` exactly as the removed test does",
         old="        (n !== nothing && sym_key(n) != sym_key(fname)) && continue\n",
         new=""),
    dict(id="PR1-D4 `$c_current_predicate`/2 never frees its state on a cut (KILL pr110, ls)", file=P, targets=TCP,
         old="        free_foreign_state!(pool, PL_foreign_context_address(ctx))\n        return FTRUE",
         new="        return FTRUE"),
    # ── the pools and current_predicate/1 (06ca276, 988e2b1) ──
    dict(id="PR1-E1 current_predicate/1 leaves its record in the pool (KILL pr60, pr109, ls)", file=P, targets=TCP,
         old="    free_foreign_state!(pool, idx)                          # freeForeignState(e, sizeof(*e))",
         new="    nothing"),
    dict(id="PR1-E2 current_predicate/1 leaves its module enumeration (KILL pr45, pr109, ls)", file=P, targets=TCP,
         old="    e.emod != 0 && freeModuleEnum(gd, ld, e.emod)           # if ( e->emod )",
         new="    nothing                                                 # if ( e->emod )"),
    dict(id="PR1-E3 `//` adds one to the arity, not two (KILL pr53, pr54)", file=P, targets=TCP,
         old="            aextra = 2",
         new="            aextra = 1"),
    dict(id="PR1-E4 current_predicate/1 accepts an arity of -1 (KILL pr59)", file=P, targets=TCP,
         old="            if earity < 0\n                PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), at)",
         new="            if earity < -1\n                PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), at)"),
    dict(id="PR1-E5 a fully specified current_predicate/1 enumerates modules instead (KILL pr34, pr35, pr43)", file=P, targets=TCP,
         old="            if e.emod == 0                                  # fully specified",
         new="            if e.emod != 0                                  # fully specified"),
    dict(id="PR1-E6 current_predicate/1 does not follow the super modules of a bound module (KILL pr49, pr50)", file=P, targets=TCP,
         old="            isempty(supers) && break                        # finished all modules",
         new="            isempty(supers) || break                        # finished all modules"),
    dict(id="PR1-E7 current_predicate/1 enumerates an undefined procedure (KILL pr112)", file=P, targets=TCP,
         old="                    defined = isDefinedProcedure(gd, proc)\n",
         new="                    defined = true\n"),
    dict(id="PR1-E8 an unbound arity of `//` is unified with the full arity (KILL pr54)", file=P, targets=TCP,
         old="e.arity < 0 && PL_unify_integer(ld, at, fdarity - aextra)",
         new="e.arity < 0 && PL_unify_integer(ld, at, fdarity)"),
    dict(id="PR1-E9 an unbound module is not unified with the answer's (KILL pr46, pr47)", file=P, targets=TCP,
         old="                    mt != 0 && PL_unify_atom(ld, mt, mod.atom)\n                    e.name === nothing",
         new="                    e.name === nothing"),
    dict(id="PR1-E10 current_predicate/1 of a given functor answers the modules where it is NOT visible (KILL pr45, pr62)",
         file=P, targets=TCP,
         old="            if hasVisibleProcedure(gd, ld, e.name::T, e.arity, mod)\n",
         new="            if !hasVisibleProcedure(gd, ld, e.name::T, e.arity, mod)\n"),
    dict(id="PR1-E11 current_predicate/1 is not transparent: it asks in system (KILL pr34)", file=P, targets=TCP,
         old="        \"current_predicate\", 1, pl_current_predicate1_va,\n        PL_FA_TRANSPARENT | PL_FA_NONDETERMINISTIC",
         new="        \"current_predicate\", 1, pl_current_predicate1_va,\n        PL_FA_NONDETERMINISTIC"),
    # ── `$get_predicate_attribute`/3 and its helpers (dee70dd) ──
    dict(id="PR1-F1 imported answers for the predicate's own module (KILL pr80, pr81)", file=P, targets=TATT,
         old="        module_.index == def.module_ && return FFALSE",
         new="        module_.index != def.module_ && return FFALSE"),
    dict(id="PR1-F2 meta_predicate answers a predicate that is no meta-predicate (KILL pr90, pr91)", file=P, targets=TATT,
         old="        (def.flags & P_META) == 0 && return FFALSE\n        return unify_meta_pattern",
         new="        (def.flags & P_META) != 0 && return FFALSE\n        return unify_meta_pattern"),
    dict(id="PR1-F3 the meta-argument `^` is written as `+` (KILL pr90)", file=P, targets=TATT,
         old="            Symbol(\"^\")",
         new="            Symbol(\"+\")"),
    dict(id="PR1-F4 the meta-argument `//` is written as `/` (KILL pr90)", file=P, targets=TATT,
         old="            Symbol(\"//\")\n        else",
         new="            Symbol(\"/\")\n        else"),
    dict(id="PR1-F5 unify_meta_pattern leaves its first argument (KILL pr90, pr92)", file=P, targets=TATT,
         old="        for i in 0:(def.arity - 1)\n            unify_meta_argument",
         new="        for i in 1:(def.arity - 1)\n            unify_meta_argument"),
    dict(id="PR1-F6 num_visible_clauses counts an erased clause not yet collected (KILL the F6 testset of test_pr1_swipl.jl: this mutant changes the 2-argument gd method, whose only caller is `_predicate_number_of_clauses`, src/boot_image.jl:85; the testset reads it and boot_image_predicates with an erased clause still in the list; the rows pr79/pr106 go through the ld method and never reached it. Caught fresh at 85e79b2f + the rows, 1407 s)", file=P, targets=TATT + ["test/db/test_reload_blocks_swipl.jl"],
         old="            if !(rules && (cl.flags & UNIT_CLAUSE) != 0) &&\n                visibleClause(cl, gen, _reload_generation(gd))",
         new="            if !(rules && (cl.flags & UNIT_CLAUSE) != 0) && true"),
    dict(id="PR1-F7 number_of_clauses answers a foreign predicate (KILL pr87)", file=P, targets=TATT,
         old="        (def.flags & P_FOREIGN) != 0 && return FFALSE\n        def = getProcDefinition(gd, ld, proc)                   # THR-T15: the calling thread's instance\n        num_clauses = num_visible_clauses(gd, ld, def, false)",
         new="        (def.flags & P_FOREIGN) == 0 && return FFALSE\n        def = getProcDefinition(gd, ld, proc)                   # THR-T15: the calling thread's instance\n        num_clauses = num_visible_clauses(gd, ld, def, false)"),
    dict(id="PR1-F8 number_of_clauses answers 0 for an undefined static predicate (KILL pr113)", file=P, targets=TATT,
         old="        num_clauses == 0 && (def.flags & P_DYNAMIC) == 0 && return FFALSE",
         new="        num_clauses == 0 && (def.flags & P_DYNAMIC) != 0 && return FFALSE"),
    dict(id="PR1-F9 number_of_rules answers 0 for an undefined static predicate (KILL pr114)", file=P, targets=TATT,
         old="        def.impl_clauses.number_of_clauses == 0 && (def.flags & P_DYNAMIC) == 0 &&\n            return FFALSE",
         new="        def.impl_clauses.number_of_clauses == 0 && (def.flags & P_DYNAMIC) != 0 &&\n            return FFALSE"),
    dict(id="PR1-F10 foreign is 1 for a Prolog predicate (KILL pr85, pr86)", file=P, targets=TATT,
         old="PL_unify_integer(ld, value, (def.flags & P_FOREIGN) != 0 ? 1 : 0)",
         new="PL_unify_integer(ld, value, (def.flags & P_FOREIGN) == 0 ? 1 : 0)"),
    dict(id="PR1-F11 line_count answers a foreign predicate (KILL pr89)", file=P, targets=TATT,
         old="        if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0\n            if clist.first_clause !== nothing",
         new="        if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) != 0\n            if clist.first_clause !== nothing"),
    dict(id="PR1-F12 exported is the opposite (KILL pr83, pr84)", file=P, targets=TATT,
         old="isPublicModule(module_, proc) ? 1 : 0",
         new="isPublicModule(module_, proc) ? 0 : 1"),
    dict(id="PR1-F13 defined is the opposite (KILL pr73, pr104)", file=P, targets=TATT,
         old="isDefinedProcedure(gd, proc) ? 1 : 0\n        return PL_unify_integer(ld, value, d)",
         new="isDefinedProcedure(gd, proc) ? 0 : 1\n        return PL_unify_integer(ld, value, d)"),
    dict(id="PR1-F14 a key that is no atom is not an error (KILL pr95)", file=P, targets=TATT,
         old="    if key === nothing\n        PL_error(ld, ERR_TYPE, mk_sym(T, :atom), what)\n        return FFALSE",
         new="    if key === nothing\n        return FFALSE"),
    dict(id="PR1-F15 an abolished (undefined) predicate has no attributes (KILL pr07, pr08)", file=P, targets=TATT,
         old=(
             "    if ref === nothing                                  # pinned module: avoid refs\n"
             "        proc = visibleProcedure(gd, fd[1], fd[2], module_)\n"
             "        if proc === nothing\n"
             "            proc = isCurrentProcedure(sym_key(fd[1]), fd[2], module_)\n"
             "            proc === nothing && return FFALSE\n"
             "        end\n"
             "        return get_predicate_attribute(gd, ld, module_, proc, what, value)\n"
             "    end\n"
             "\n"
             "    proc = visibleProcedureRef(gd, ld, fd[1], fd[2], module_)\n"
             "    if proc === nothing\n"
             "        proc = isCurrentProcedureRef(ld, sym_key(fd[1]), fd[2], module_)\n"
         ),
         new=(
             "    if ref === nothing                                  # pinned module: avoid refs\n"
             "        proc = visibleProcedure(gd, fd[1], fd[2], module_)\n"
             "        if proc === nothing\n"
             "            return FFALSE\n"
             "        end\n"
             "        return get_predicate_attribute(gd, ld, module_, proc, what, value)\n"
             "    end\n"
             "\n"
             "    proc = visibleProcedureRef(gd, ld, fd[1], fd[2], module_)\n"
             "    if proc === nothing\n"
             "        nothing\n"
         )),
    dict(id="PR1-F16 size does not count the clauses (KILL pr115)", file=P, targets=TATT,
         old="            cl = c.clause::Clause{T}\n            size += 8 * (sizeofClause(length(cl.codes)) + SIZEOF_CREF_CLAUSE)",
         new="            cl = c.clause::Clause{T}\n            size += 0"),
    dict(id="PR1-F17 last_modified_generation answers a foreign predicate (KILL pr116)", file=P, targets=TATT,
         old="        (def.flags & P_FOREIGN) != 0 && return FFALSE\n        def = getProcDefinition(gd, ld, proc)\n        g = if (def.flags & P_TRANSACT) != 0 && ld.transaction.generation != 0",
         new="        def = getProcDefinition(gd, ld, proc)\n        g = if (def.flags & P_TRANSACT) != 0 && ld.transaction.generation != 0"),
    dict(id="PR1-F18 primary_index is the 0-based index (KILL pr117)", file=P, targets=TATT,
         old="return if PL_unify_integer(ld, value, Int(clist.primary_index) + 1)",
         new="return if PL_unify_integer(ld, value, Int(clist.primary_index))"),
    dict(id="PR1-F19 `\\$get_predicate_attribute`/3 is not transparent: it asks in system (KILL pr73-pr78)", file=P, targets=TATT,
         old="\"\\$get_predicate_attribute\", 3, pl_get_predicate_attribute3_va,\n        PL_FA_TRANSPARENT | PL_FA_VARARGS",
         new="\"\\$get_predicate_attribute\", 3, pl_get_predicate_attribute3_va,\n        PL_FA_VARARGS"),
    # ── PR1b: overruleImportedProcedure, redefineProcedure and declareModule call abolishProcedure! ──
    dict(id="PR1-R1 overruleImportedProcedure: a weak import is not abolished, the definition is granted (KILL pr123, pr124, F5 row of test_export_import_swipl.jl)",
         file=P, targets=TAB,
         old="        return abolishProcedure!(gd, ld, proc, target)\n    end",
         new="        return true\n    end"),
    dict(id="PR1-R2 overruleImportedProcedure: a weak import is refused like a strong one (KILL pr123, pr124)",
         file=P, targets=TAB,
         old="    elseif (@atomic proc.flags) & PROC_WEAK != 0\n",
         new="    elseif false\n"),
    dict(id="PR1-R3 redefineProcedure: the definition of another file is not abolished (KILL t_rd1, t_rd2, t_rd4)",
         file=P, targets=TAB + ["test/db/test_reload_blocks_swipl.jl"],
         old="`abolishProcedure!`'s.\n            return abolishProcedure!(gd, ld, proc, gd.modules[def.module_])",
         new="`abolishProcedure!`'s.\n            return true"),
    dict(id="PR1-R4 redefineProcedure: a dynamic predicate of another file is kept (KILL t_rd3, t_rd4)", file=P, targets=TAB + ["test/db/test_reload_blocks_swipl.jl"],
         old="        elseif !hasProcedureSourceFile(sf, proc)\n            printMessage(",
         new="        elseif !hasProcedureSourceFile(sf, proc) && (def.flags & P_DYNAMIC) == 0\n            printMessage("),
    dict(id="PR1-R5 abolishProcedure!: a thread-local predicate is abolished, not refused (KILL t_rd6, t_rd7)", file=P, targets=TAB,
         old='        elseif (def.flags & P_THREAD_LOCAL) != 0\n            thread_local_ = true                        # UNLOCKDEF(def), then the error (below)\n',
         new=''),
    dict(id="PR1-R6 declareModule: the procedures of the redeclared module are not abolished (KILL pr125, pr126, Q7 of test_declare_destroy_swipl.jl)",
         file="src/pl-modul.jl", targets=TAB,
         old="            abolishProcedure!(gd, ld, proc, module_)\n",
         new="            nothing\n"),
    dict(id="PR1-R7 overruleImportedProcedure: the ignored_weak_import warning is printed when the flag is OFF (KILL the R7 testset of test_pr1_swipl.jl: a message hook records the warning with the flag on and not with it off, pinned from swipl 10.1.20; was a ROW GAP, audit D-0865. Caught fresh at 85e79b2f + the rows, 935 s, test_pr1_swipl.jl:690)",
         file=P, targets=TAB,
         old="        if truePrologFlag(ld, PLFLAG_WARN_OVERRIDE_IMPLICIT_IMPORT)\n            pi = PL_new_term_ref(ld)",
         new="        if !truePrologFlag(ld, PLFLAG_WARN_OVERRIDE_IMPLICIT_IMPORT)\n            pi = PL_new_term_ref(ld)"),
    # PR1-R7 is NOT an equivalent (audit D-0865 (2)): the mutant changes an observable output that no row captures (a ROW GAP), so it counts as a
    # mutant; the row (print_message_hook or message_to_codes through the driver, pinned to swipl's own text) is a later step.
]
