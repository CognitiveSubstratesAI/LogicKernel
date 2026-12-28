# ORIGINAL: STRUCTD's mutant list — no swipl-devel counterpart.
# tools/mutants/STRUCTD.py — the mutation battery of the MODULE's lingering list STRUCT-D added: `module_t.lingering`, the record `list_cell`,
# `lingerDefinition` / `unallocDefinition!` (src/pl-proc.jl, pl-proc.c:174, :280), its producers `autoImport` (pl-proc.c:3105-3125) and
# `abolishProcedure!` (:1544), `import_` and `fixExportModule` (src/pl-modul.jl, pl-modul.c:1718, :1646), the consumers
# `freeLingeringDefinitions` / `unallocModule` (pl-modul.c:337, :372) and the definition-list reference `lingerClauseListRef` of
# `gcClauseBucket!` (src/pl-index.jl, pl-index.c:1379). Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as STRUCTC.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and
# `targets`. Each id names the testset of test/core_lang/test_struct_d.jl that kills it (KILL). Verdicts: written by the battery, not yet
# run. The `old` strings are code-only substrings, each counted once in its file by a script run at write time (no Julia was run).
# TARGETS (audit D-0238): every test file that exercises the mutated code. Only the new file reads `.lingering` of a module; the other
# targets are the files that REACH the mutated function (a survivor there proves nothing about dead code, a failed run or a changed answer
# is a kill). Per-directory NON-recursive greps of test/*.jl and test/*/*.jl (2026-12-09):
#   * IMP: `import_`, `fixExportModule`, `autoImport` and `abolishProcedure!` are reached by every file that imports, exports, calls an
#     undefined procedure of a module or abolishes (grep `autoImport|auto_import`, `fixExport|import\(|add_import_module`, `abolish`):
#     test_export_import_swipl, test_module_swipl, test_module_enum_swipl, test_module_path, test_autoload_trap, test_pr1_swipl,
#     test_sys_swipl, test_event_swipl, test_wrap_swipl, test_rules_swipl, test_det_ssu_swipl, test_declare_destroy_swipl,
#     test_tabling_abolish_swipl, db/test_assert_swipl, db/test_source_file_swipl, db/test_nth_clause_swipl, files/test_load_swipl,
#     files/test_qlf_swipl, db/test_boot_image_swipl, foreign/test_builtins_swipl.
#   * MOD: `unallocModule` / `freeLingeringDefinitions` (grep `unallocModule|destroy_module|delete_module|empty_module|cleanupModules`):
#     test_leftrows16, test_module_enum_swipl, test_declare_destroy_swipl.
#   * GC: `gcClauseBucket!` is reached by the clause GC (`pl_garbage_collect_clauses!`, STRUCTC.py's list): test_sys_swipl, test_pr1_swipl,
#     test_event_swipl, db/test_jit, db/test_update_view_gc, db/test_index_swipl, foreign/test_query.
# NOT LISTED (with its reason):
#   * `if is_list` -> `if true` in gcClauseBucket!: the new file's gcClauseBucket! rows are list rows only (a clause-list reference), so a
#     non-list bucket never reaches the branch: WAITING test row (a bucket of single-clause references), not an equivalent.
#   * the `gd` threaded through `cleanClauseIndex!` / `cleanClauseIndexes!` / `cleanDefinition!` (replace it by `nothing`): no row builds a
#     list index with an erased list and cleans it through `cleanDefinition!` with a database, then reads `def.lingering`: WAITING test row.
#   * `module_t`'s constructor `nothing` for `lingering` (src/pl-modul.jl `_lookupModule!`): the only other value is a `list_cell`, which the
#     constructor cannot build without a definition; the `m.lingering === nothing` rows of a new module read it.
#   * `fieldcount == 21` and the field's place: killed by a field drop at the compile level, which no source mutant expresses.
OWN = ["test/core_lang/test_struct_d.jl"]
IMP = OWN + [
    "test/core_lang/test_export_import_swipl.jl",
    "test/core_lang/test_module_swipl.jl",
    "test/core_lang/test_module_enum_swipl.jl",
    "test/core_lang/test_module_path.jl",
    "test/core_lang/test_autoload_trap.jl",
    "test/core_lang/test_pr1_swipl.jl",
    "test/core_lang/test_sys_swipl.jl",
    "test/core_lang/test_event_swipl.jl",
    "test/core_lang/test_wrap_swipl.jl",
    "test/core_lang/test_rules_swipl.jl",
    "test/core_lang/test_det_ssu_swipl.jl",
    "test/core_lang/test_declare_destroy_swipl.jl",
    "test/core_lang/test_tabling_abolish_swipl.jl",
    "test/db/test_assert_swipl.jl",
    "test/db/test_source_file_swipl.jl",
    "test/db/test_nth_clause_swipl.jl",
    "test/files/test_load_swipl.jl",
    "test/files/test_qlf_swipl.jl",
    "test/db/test_boot_image_swipl.jl",
    "test/foreign/test_builtins_swipl.jl",
]
MOD = OWN + [
    "test/core_lang/test_leftrows16.jl",
    "test/core_lang/test_module_enum_swipl.jl",
    "test/core_lang/test_declare_destroy_swipl.jl",
]
GC = OWN + [
    "test/core_lang/test_sys_swipl.jl",
    "test/core_lang/test_pr1_swipl.jl",
    "test/core_lang/test_event_swipl.jl",
    "test/db/test_jit.jl",
    "test/db/test_update_view_gc.jl",
    "test/db/test_index_swipl.jl",
    "test/foreign/test_query.jl",
]
# unallocDefinition! is also run by PROC6's own file (the P_ERASED release path: destroyDefinition!, delayedDestroyDefinition!)
UNALLOC = IMP + ["test/core_lang/test_proc6_swipl.jl"]
P = "src/pl-proc.jl"
M = "src/pl-modul.jl"
I = "src/pl-index.jl"
LD = "function lingerDefinition(gd::PL_global_data{T}, def::Definition{T})::Nothing where {T}\n    "
MUTANTS = [
    # lingerDefinition
    dict(id="STRUCTD-L1 lingerDefinition: the new cell does not link the old head (KILL `lingerDefinition: a new cell at the head of the definition's OWN module`)",
         file=P, targets=IMP,
         old="m.lingering = list_cell{Definition{T}}(def, m.lingering)",
         new="m.lingering = list_cell{Definition{T}}(def, nothing)"),
    dict(id="STRUCTD-L2 lingerDefinition: lingers on `user`, not on the definition's module (KILL `lingerDefinition`)",
         file=P, targets=IMP,
         old=LD + "m = gd.modules[def.module_]",
         new=LD + "m = MODULE_user(gd)"),
    # unallocDefinition!
    dict(id="STRUCTD-U1 unallocDefinition!: the update listeners are not destroyed (KILL `unallocDefinition!: the listeners, the supervisor and the own lingering list go`)",
         file=P, targets=UNALLOC,
         old='    destroy_event_list!(ld === nothing ? gd : ld, def)  # if ( def->events ) destroy_event_list(&def->events)\n    freeCodesDefinition!(gd, def, false, ld)\n',
         new='    freeCodesDefinition!(gd, def, false, ld)\n'),
    dict(id="STRUCTD-U2 unallocDefinition!: the supervisor is not reset (KILL `unallocDefinition!`)",
         file=P, targets=UNALLOC,
         old='freeCodesDefinition!(gd, def, false, ld)\n    free_lingering!(def, GEN_MAX, gd, ld)',
         new="free_lingering!(def, GEN_MAX, gd, ld)"),
    dict(id="STRUCTD-U3 unallocDefinition!: the supervisor block lingers (do_linger true) instead of being freed (KILL `unallocDefinition!`, the GEN_MAX row of a private block)",
         file=P, targets=UNALLOC,
         old='freeCodesDefinition!(gd, def, false, ld)\n    free_lingering!(def, GEN_MAX, gd, ld)',
         new='freeCodesDefinition!(gd, def, true, ld)\n    free_lingering!(def, GEN_MAX, gd, ld)'),
    dict(id="STRUCTD-U4 unallocDefinition!: the own lingering list is not freed (KILL `unallocDefinition!`)",
         file=P, targets=UNALLOC,
         old="free_lingering!(def, GEN_MAX, gd, ld)               # free_lingering(&def->lingering, GEN_MAX)",
         new="nothing                                            # free_lingering(&def->lingering, GEN_MAX)"),
    dict(id="STRUCTD-U5 unallocDefinition!: the own lingering list is freed below generation 0 only (KILL `unallocDefinition!`)",
         file=P, targets=UNALLOC,
         old="free_lingering!(def, GEN_MAX, gd, ld)               # free_lingering(&def->lingering, GEN_MAX)",
         new="free_lingering!(def, gen_t(0), gd, ld)                      # free_lingering(&def->lingering, GEN_MAX)"),
    dict(id="STRUCTD-U6 unallocDefinition!: the cell lingered IN GEN_MAX goes too (KILL `unallocDefinition!`, the GEN_MAX row)",
         file=P, targets=UNALLOC,
         old="free_lingering!(def, GEN_MAX, gd, ld)               # free_lingering(&def->lingering, GEN_MAX)",
         new="free_lingering!(def, GEN_MAX + 1, gd, ld)                   # free_lingering(&def->lingering, GEN_MAX)"),
    # autoImport
    dict(id="STRUCTD-A1 autoImport: two threads are taken for one (KILL `autoImport (pl-proc.c:3105)`: alone it unallocates)",
         file=P, targets=IMP,
         old="if gd.statistics_threads_created - gd.statistics_threads_finished == 1",
         new="if gd.statistics_threads_created - gd.statistics_threads_finished == 2"),
    dict(id="STRUCTD-A2 autoImport: the replaced definition stays registered dirty (KILL `autoImport`)",
         file=P, targets=IMP,
         old="unregisterDirtyDefinition!(gd, odef)    # no other thread can be running odef\n",
         new="nothing                                     # no other thread can be running odef\n"),
    dict(id="STRUCTD-A3 autoImport: a second thread's replaced definition is unallocated, not lingered (KILL `autoImport`)",
         file=P, targets=IMP,
         old="lingerDefinition(gd, odef)              # a thread may be running it",
         new="unallocDefinition!(gd, odef)            # a thread may be running it"),
    dict(id="STRUCTD-A4 autoImport: a lone thread's replaced definition lingers, not unallocated (KILL `autoImport`)",
         file=P, targets=IMP,
         old='unallocDefinition!(gd, odef, ld)\n                    else',
         new="lingerDefinition(gd, odef)\n                    else"),
    dict(id="STRUCTD-A5 autoImport: a definition another procedure still shares is released (KILL `autoImport`)",
         file=P, targets=IMP,
         old="if unshareDefinition(odef) == 0",
         new="if unshareDefinition(odef) != 0"),
    # abolishProcedure!
    dict(id="STRUCTD-B1 abolishProcedure!: an imported link's old definition lingers while others share it (KILL `abolishProcedure! of an imported link`)",
         file=P, targets=IMP,
         old="if unshareDefinition(def) == 0                  # odef",
         new="if unshareDefinition(def) != 0                  # odef"),
    dict(id="STRUCTD-B2 abolishProcedure!: the unshared old definition does not linger (KILL `abolishProcedure! of an imported link`)",
         file=P, targets=IMP,
         old="                lingerDefinition(gd, def)\n            end\n        elseif (def.flags & P_FOREIGN)",
         new="                nothing\n            end\n        elseif (def.flags & P_FOREIGN)"),
    # fixExportModule
    dict(id="STRUCTD-X1 fixExportModule: lingers while another procedure still shares the old definition (KILL `fixExportModule: a definition another procedure still shares does not linger`)",
         file=M, targets=IMP,
         old="if unshareDefinition(old) == 0\n                    lingerDefinition(gd, old)",
         new="if unshareDefinition(old) != 0\n                    lingerDefinition(gd, old)"),
    dict(id="STRUCTD-X2 fixExportModule: the NEW definition lingers (KILL `fixExportModule`)",
         file=M, targets=IMP,
         old="lingerDefinition(gd, old)",
         new="lingerDefinition(gd, new)"),
    dict(id="STRUCTD-X3 fixExportModule: the unshared old definition does not linger (KILL `fixExportModule`)",
         file=M, targets=IMP,
         old="if unshareDefinition(old) == 0\n                    lingerDefinition(gd, old)",
         new="if unshareDefinition(old) == 0\n                    nothing"),
    # import_
    dict(id="STRUCTD-I1 import_: the replaced definition nothing shares any more does not linger (KILL `import (pl-modul.c:1718) and fixExportModule (:1646)`, i16)",
         file=M, targets=IMP,
         old="                else\n                    lingerDefinition(gd, odef)\n                end",
         new="                else\n                    nothing\n                end"),
    dict(id="STRUCTD-I2 import_: the replaced definition is unallocated, not lingered (KILL `import`, i16)",
         file=M, targets=IMP,
         old="                else\n                    lingerDefinition(gd, odef)\n                end",
         new="                else\n                    unallocDefinition!(gd, odef)\n                end"),
    dict(id="STRUCTD-I3 import_: a definition nothing shares is fixed up instead of lingered (KILL `import`, i16)",
         file=M, targets=IMP,
         old="if unshareDefinition(odef) > 0",
         new="if unshareDefinition(odef) >= 0"),
    # freeLingeringDefinitions, unallocModule
    dict(id="STRUCTD-F1 freeLingeringDefinitions: only the first cell is visited (KILL `freeLingeringDefinitions, unallocModule: every lingering definition is unallocated and the list dropped`)",
         file=M, targets=MOD,
         old='        unallocDefinition!(gd, c.value, ld)               # Definition def = c->value; n = c->next\n        c = c.next',
         new='        unallocDefinition!(gd, c.value, ld)               # Definition def = c->value; n = c->next\n        c = nothing'),
    dict(id="STRUCTD-F2 freeLingeringDefinitions: no definition is unallocated (KILL `freeLingeringDefinitions, unallocModule`)",
         file=M, targets=MOD,
         old='        unallocDefinition!(gd, c.value, ld)               # Definition def = c->value; n = c->next',
         new="        nothing                                         # Definition def = c->value; n = c->next"),
    dict(id="STRUCTD-F3 unallocModule: the lingering definitions are not freed (KILL `freeLingeringDefinitions, unallocModule`)",
         file=M, targets=MOD,
         old=(
             "    if m.lingering !== nothing                          # if ( m->lingering ) freeLingeringDefinitions(m->lingering)\n"
             "        freeLingeringDefinitions(gd, m.lingering, ld)\n"
             "        m.lingering = nothing\n"
         ),
         new=(
             "    if m.lingering !== nothing                          # if ( m->lingering ) freeLingeringDefinitions(m->lingering)\n"
             "        m.lingering = nothing\n"
         )),
    dict(id="STRUCTD-F4 unallocModule: the list is not dropped (KILL `freeLingeringDefinitions, unallocModule`)",
         file=M, targets=MOD,
         old=(
             "    if m.lingering !== nothing                          # if ( m->lingering ) freeLingeringDefinitions(m->lingering)\n"
             "        freeLingeringDefinitions(gd, m.lingering, ld)\n"
             "        m.lingering = nothing\n"
         ),
         new=(
             "    if m.lingering !== nothing                          # if ( m->lingering ) freeLingeringDefinitions(m->lingering)\n"
             "        freeLingeringDefinitions(gd, m.lingering, ld)\n"
         )),
    dict(id="STRUCTD-F5 unallocModule: the list is freed whether or not it is empty (EQUIVALENT)",
         file=M, targets=MOD,
         old="    if m.lingering !== nothing                          # if ( m->lingering ) freeLingeringDefinitions(m->lingering)",
         new="    if true                                             # if ( m->lingering ) freeLingeringDefinitions(m->lingering)",
         equivalent="src/pl-modul.jl unallocModule: for an empty list the body is `freeLingeringDefinitions(gd, nothing)` (its `while c !== nothing` loop does not run) and `m.lingering = nothing` (already nothing): no change"),
    # lingerClauseListRef, gcClauseBucket!
    dict(id="STRUCTD-C1 gcClauseBucket!: an unlinked clause-list reference does not linger (`if !is_list`) (KILL `gcClauseBucket!: an unlinked clause-LIST reference lingers on the definition`)",
         file=I, targets=GC,
         old="            if is_list\n                lingerClauseListRef(gd, def, c)",
         new="            if !is_list\n                lingerClauseListRef(gd, def, c)"),
    dict(id="STRUCTD-C2 gcClauseBucket!: the NEXT reference lingers, not the unlinked one (KILL `gcClauseBucket!`)",
         file=I, targets=GC,
         old="lingerClauseListRef(gd, def, c)",
         new="lingerClauseListRef(gd, def, cref)"),
    dict(id="STRUCTD-C3 lingerClauseListRef: the cell is a clause-index array (KILL `gcClauseBucket!`)",
         file=I, targets=GC,
         old="LINGER_VFREE_CLAUSE_LIST_REF, cref)",
         new="LINGER_UNALLOC_CI, cref)"),
    dict(id="STRUCTD-C4 lingerClauseListRef: lingers with no database too (KILL `gcClauseBucket!`, the gd-less row: a MethodError on `nothing`)",
         file=I, targets=GC,
         old="gd === nothing || linger_always!(gd, def, LINGER_VFREE_CLAUSE_LIST_REF, cref)",
         new="false || linger_always!(gd, def, LINGER_VFREE_CLAUSE_LIST_REF, cref)"),
    dict(id="STRUCTD-C5 lingerClauseListRef: the cell names the clause list, not the reference (KILL `gcClauseBucket!`)",
         file=I, targets=GC,
         old="LINGER_VFREE_CLAUSE_LIST_REF, cref)",
         new="LINGER_VFREE_CLAUSE_LIST_REF, cref.clauses)"),
]

# the baseline's (mutate_ci.py plan reads TARGETS): every file a row names, in first-use order
TARGETS = list(dict.fromkeys(t for _m in MUTANTS for t in _m["targets"]))
