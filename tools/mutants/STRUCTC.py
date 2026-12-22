# ORIGINAL: STRUCTC's mutant list — no swipl-devel counterpart.
# tools/mutants/STRUCTC.py — the mutation battery of the definition's lingering list STRUCT-C added: `definition.lingering`, the record
# `linger_list`, `linger_always!` / `free_lingering!` and the LINGER_* numbers (src/pl-alloc.jl), the `free_lingering!` of `cleanDefinition!`
# (src/pl-proc.jl, pl-proc.c:1909), the `freeSupervisor` method with the database and its callers (src/pl-supervisor.jl,
# pl-supervisor.c:97-107) and the lingered wrapper reference of `'$c_wrap_predicate'/5` (src/pl-wrap.jl, pl-wrap.c:379). Run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as STRUCTA.py, STRUCTB.py): `id`,
# `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. Each id names the testset of
# test/core_lang/test_struct_c.jl that kills it (KILL). Verdicts: written by the battery, not yet run. The `old` strings are code-only
# substrings, each counted once in its file by a script run at write time (no Julia was run by the coding agent).
# TARGETS (audit D-0238): every test file that exercises the mutated code. Only the new file reads `.lingering`; the other targets are the
# files that REACH the mutated function (a survivor there proves nothing about dead code, a failed run or a changed answer is a kill):
#   * GC: `cleanDefinition!` is reached by the clause GC (`pl_garbage_collect_clauses!`, `garbage_collect_clauses/0`): per-directory
#     non-recursive grep of test/*.jl and test/*/*.jl for `cleanDefinition!|garbage_collect_clauses|ix_gc!`: test_sys_swipl, test_pr1_swipl,
#     test_event_swipl (core_lang), test_jit, test_update_view_gc, test_index_swipl (db; they call it through index_testlib's `ix_gc!`),
#     foreign/test_query.
#   * SUP: `freeSupervisor` / `freeCodesDefinition!` / `setDefaultSupervisor` are reached by every file that loads or changes a predicate;
#     the files named are those that call them or build wrappers/supervisors (grep `freeCodesDefinition|setDefaultSupervisor|wrap_predicate`):
#     test_wrap_swipl, test_det_ssu_swipl, the tabling files (a `:- table` makes `'$wrap$..'` closures through wrap_predicate/4),
#     test_trie_compiled_swipl, compile/test_ssu_compile_swipl, db/test_index_argv, db/test_reload_blocks_swipl, db/test_boot_image_swipl.
# NOT LISTED (with its reason):
#   * pl-supervisor.jl setDefaultSupervisor's `freeSupervisor(gd, def, codes, false)` -> `true` (the equalSupervisors branch): the new
#     `codes` is a shared block or equal to the old one; a lingered NON-shared equal block needs a def whose list supervisor is built twice
#     (>= 2 clauses): no row of the new file builds one (WAITING test row, not an equivalent: upstream lingers there only if do_linger).
#   * resetWrappedSupervisor's `freeSupervisor(gd, c.def, codes, do_linger)` -> `false`: needs `freeCodesDefinition!(gd, def, true)` on a
#     WRAPPED predicate; the file's wrap rows reach it only through unwrap (the other call). WAITING test row.
#   * the 11-arg `definition{T}(..., module_, shared)` constructor's three `nothing`s: a mutant must keep the field types, the only other
#     value of `lingering` is a `linger_list`, which the constructor cannot build without a database.
#   * `fieldcount == 16`: the struct row (`definition.lingering: the member, at upstream's place`) is killed by a field drop at the compile
#     level, which no source mutant here expresses without breaking every constructor.
OWN = ["test/core_lang/test_struct_c.jl"]
# free_lingering! / linger_always! are also run by STRUCT-D's lingering lists (test_struct_d.jl) and by unallocDefinition! of PROC6 (test_proc6_swipl.jl)
LING = OWN + ["test/core_lang/test_struct_d.jl", "test/core_lang/test_proc6_swipl.jl"]
GC = OWN + [
    "test/core_lang/test_sys_swipl.jl",
    "test/core_lang/test_pr1_swipl.jl",
    "test/core_lang/test_event_swipl.jl",
    "test/db/test_jit.jl",
    "test/db/test_update_view_gc.jl",
    "test/db/test_index_swipl.jl",
    "test/foreign/test_query.jl",
]
SUP = OWN + [
    "test/core_lang/test_wrap_swipl.jl",
    "test/core_lang/test_det_ssu_swipl.jl",
    "test/core_lang/test_trie_compiled_swipl.jl",
    "test/compile/test_ssu_compile_swipl.jl",
    "test/db/test_index_argv.jl",
    "test/db/test_reload_blocks_swipl.jl",
    "test/db/test_boot_image_swipl.jl",
]
WRAP = SUP + [
    "test/core_lang/test_tabling_min_swipl.jl",
    "test/core_lang/test_tabling_tb5wrap_swipl.jl",
    "test/core_lang/test_tabling_tb4_tb5_swipl.jl",
    "test/core_lang/test_tabling_tb3rows_swipl.jl",
    "test/core_lang/test_tabling_tb5rows_swipl.jl",
    "test/core_lang/test_tabling_answers_swipl.jl",
    "test/core_lang/test_tabling_w2_swipl.jl",
    "test/core_lang/test_tabling_abolish_swipl.jl",
    "test/core_lang/test_tabling_engine_finding_cleanup_throw_swipl.jl",
]
A = "src/pl-alloc.jl"
P = "src/pl-proc.jl"
S = "src/pl-supervisor.jl"
W = "src/pl-wrap.jl"
MUTANTS = [
    # free_lingering!
    dict(id="STRUCTC-F1 free_lingering!: a cell of the SAME generation goes (KILL `free_lingering!: the cells of a generation BELOW the argument go`)",
         file=A, targets=LING,
         old="if c.generation < generation",
         new="if c.generation <= generation"),
    dict(id="STRUCTC-F2 free_lingering!: the cells of a generation ABOVE the argument go (KILL `free_lingering!`)",
         file=A, targets=LING,
         old="if c.generation < generation",
         new="if c.generation > generation"),
    dict(id="STRUCTC-F3 free_lingering!: a kept cell is not the predecessor of the next (KILL `free_lingering!`)",
         file=A, targets=LING,
         old="prev = c                                # p = &(*p)->next",
         new="prev = prev                             # p = &(*p)->next"),
    dict(id="STRUCTC-F4 free_lingering!: the head is not unlinked (KILL `free_lingering!`)",
         file=A, targets=LING,
         old="def.lingering = nxt                 # *p = c->next",
         new="def.lingering = c                   # *p = c->next"),
    dict(id="STRUCTC-F5 free_lingering!: a middle or tail cell is not unlinked (KILL `free_lingering!`)",
         file=A, targets=LING,
         old="prev.next = nxt",
         new="prev.next = c"),
    dict(id="STRUCTC-F6 free_lingering!: the walk steps with c.next instead of the saved next (EQUIVALENT)",
         file=A, targets=LING,
         old="        c = nxt\n    end\n    return nothing",
         new="        c = c.next\n    end\n    return nothing",
         equivalent="src/pl-alloc.jl free_lingering!: `nxt = c.next` is read first and the unlink writes `def.lingering`/`prev.next`, never `c.next`, so `c.next == nxt` at the step"),
    # linger_always!
    dict(id="STRUCTC-L1 linger_always!: lingers only during the final data cleanup (KILL `linger_always!: GD->halt.cleaning == CLN_DATA lingers nothing`)",
         file=A, targets=LING,
         old="if gd.halt_cleaning != CLN_DATA",
         new="if gd.halt_cleaning == CLN_DATA"),
    dict(id="STRUCTC-L2 linger_always!: lingers unless the cleanup is CLN_NORMAL (KILL `linger_always!: GD->halt.cleaning == CLN_DATA lingers nothing`)",
         file=A, targets=LING,
         old="if gd.halt_cleaning != CLN_DATA",
         new="if gd.halt_cleaning != CLN_NORMAL"),
    dict(id="STRUCTC-L3 linger_always!: the new cell does not link the old head (KILL `linger_always!: a new cell at the head`)",
         file=A, targets=LING,
         old="def.lingering, global_generation(gd), objectid(object), unalloc",
         new="nothing, global_generation(gd), objectid(object), unalloc"),
    dict(id="STRUCTC-L4 linger_always!: the cell records generation 0 (KILL `linger_always!: a new cell at the head`)",
         file=A, targets=LING,
         old="def.lingering, global_generation(gd), objectid(object), unalloc",
         new="def.lingering, gen_t(0), objectid(object), unalloc"),
    dict(id="STRUCTC-L5 linger_always!: the cell records object id 0 (KILL `linger_always!: a new cell at the head`)",
         file=A, targets=LING,
         old="def.lingering, global_generation(gd), objectid(object), unalloc",
         new="def.lingering, global_generation(gd), UInt(0), unalloc"),
    dict(id="STRUCTC-L6 linger_always!: the cell records the next unalloc number (KILL `linger_always!: a new cell at the head`)",
         file=A, targets=LING,
         old="def.lingering, global_generation(gd), objectid(object), unalloc",
         new="def.lingering, global_generation(gd), objectid(object), unalloc + 1"),
    # the LINGER_* numbers
    dict(id="STRUCTC-K1 LINGER_FREE_CODES_PTR collides with LINGER_FREE_WRAPPER_CREF (KILL `linger_always!: a new cell at the head`)",
         file=A, targets=LING,
         old="const LINGER_FREE_CODES_PTR = 5",
         new="const LINGER_FREE_CODES_PTR = 4"),
    dict(id="STRUCTC-K2 LINGER_UNALLOC_CI collides with LINGER_UNALLOC_INDEX_ARRAY (KILL `linger_always!: a new cell at the head`)",
         file=A, targets=LING,
         old="const LINGER_UNALLOC_CI = 3",
         new="const LINGER_UNALLOC_CI = 2"),
    dict(id="STRUCTC-K3 LINGER_FREE_WRAPPER_CREF is 5 (KILL `linger_always!: a new cell at the head`, the wrap rows)",
         file=A, targets=LING,
         old="const LINGER_FREE_WRAPPER_CREF = 4",
         new="const LINGER_FREE_WRAPPER_CREF = 5"),
    # cleanDefinition!
    dict(id="STRUCTC-C1 cleanDefinition!: the active generation is the larger of oldest and start (KILL `cleanDefinition!`)",
         file=P, targets=GC,
         old="        if start < active\n",
         new="        if start > active\n"),
    dict(id="STRUCTC-C2 cleanDefinition!: the lingering list is freed in every generation (KILL `cleanDefinition!`)",
         file=P, targets=GC,
         old="free_lingering!(def, active)                    # free_lingering(&def->lingering, active)",
         new="free_lingering!(def, GEN_MAX)                  # free_lingering(&def->lingering, active)"),
    dict(id="STRUCTC-C3 cleanDefinition!: the lingering list is never freed (KILL `cleanDefinition!`)",
         file=P, targets=GC,
         old="free_lingering!(def, active)                    # free_lingering(&def->lingering, active)",
         new="nothing                                         # free_lingering(&def->lingering, active)"),
    dict(id="STRUCTC-C4 cleanDefinition!: the oldest access generation is ignored (KILL `cleanDefinition!`)",
         file=P, targets=GC,
         old="active = ddi_oldest_generation(ddi)             # gen_t active = ddi_oldest_generation(ddi)",
         new="active = GEN_MAX                                # gen_t active = ddi_oldest_generation(ddi)"),
    dict(id="STRUCTC-C5 cleanDefinition!: the list is freed outside the mustClean && DDI_MARKING block (KILL `cleanDefinition!`, the outside rows)",
         file=P, targets=GC,
         old="        free_lingering!(def, active)                    # free_lingering(&def->lingering, active)\n    end\n    return removed",
         new="    end\n    free_lingering!(def, GEN_MAX)\n    return removed"),
    dict(id="STRUCTC-C6 cleanDefinition!: the block runs when ONE of mustClean and DDI_MARKING holds (KILL `cleanDefinition!`, the outside rows)",
         file=P, targets=GC,
         old="if mustCleanDefinition(def) && (ddi.flags & DDI_MARKING) != 0\n        prev::Union{Nothing, ClauseRef{T}} = nothing",
         new="if mustCleanDefinition(def) || (ddi.flags & DDI_MARKING) != 0\n        prev::Union{Nothing, ClauseRef{T}} = nothing"),
    # freeSupervisor with the database
    dict(id="STRUCTC-S1 freeSupervisor/4: a block lingers only when it need not (KILL `freeSupervisor, freeCodesDefinition!`)",
         file=S, targets=SUP,
         old="        if do_linger\n            linger_always!(gd, def, LINGER_FREE_CODES_PTR, codes)",
         new="        if !do_linger\n            linger_always!(gd, def, LINGER_FREE_CODES_PTR, codes)"),
    dict(id="STRUCTC-S2 freeSupervisor/4: a shared block lingers, a private one does not (KILL `freeSupervisor, freeCodesDefinition!`)",
         file=S, targets=SUP,
         old="if !_shared_supervisor(def.code_data, codes)        # size > 0",
         new="if _shared_supervisor(def.code_data, codes)         # size > 0"),
    dict(id="STRUCTC-S3 freeSupervisor/4: the cell has the wrapper-reference kind (KILL `freeSupervisor, freeCodesDefinition!`)",
         file=S, targets=SUP,
         old="linger_always!(gd, def, LINGER_FREE_CODES_PTR, codes)",
         new="linger_always!(gd, def, LINGER_FREE_WRAPPER_CREF, codes)"),
    dict(id="STRUCTC-S4 freeSupervisor/4: always lingers a private block (KILL `freeSupervisor, freeCodesDefinition!`)",
         file=S, targets=SUP,
         old="        if do_linger\n            linger_always!(gd, def, LINGER_FREE_CODES_PTR, codes)\n        end",
         new="        if true\n            linger_always!(gd, def, LINGER_FREE_CODES_PTR, codes)\n        end"),
    dict(id="STRUCTC-S5 freeCodesDefinition!: the S_VIRGIN reset never lingers the old block (KILL `freeSupervisor, freeCodesDefinition!`)",
         file=S, targets=SUP,
         old="        else\n            def.codes = virgin\n            freeSupervisor(gd, def, codes, do_linger)",
         new="        else\n            def.codes = virgin\n            freeSupervisor(gd, def, codes, false)"),
    dict(id="STRUCTC-S6 setDefaultSupervisor: the replaced supervisor does not linger (KILL `setDefaultSupervisor: the replaced supervisor lingers`)",
         file=S, targets=SUP,
         old="freeSupervisor(gd, def, old, true)",
         new="freeSupervisor(gd, def, old, false)"),
    dict(id="STRUCTC-S7 setDefaultSupervisor: the NEW supervisor lingers instead of the replaced one (KILL `setDefaultSupervisor: the replaced supervisor lingers`)",
         file=S, targets=SUP,
         old="freeSupervisor(gd, def, old, true)",
         new="freeSupervisor(gd, def, codes, true)"),
    # the wrapper sites
    dict(id="STRUCTC-W1 '$c_wrap_predicate'/5: the replaced wrapper reference does not linger (KILL `'$c_wrap_predicate'/5 replacing a wrapper`)",
         file=W, targets=WRAP,
         old="linger_always!(gd, def, LINGER_FREE_WRAPPER_CREF, oldref)",
         new="nothing"),
    dict(id="STRUCTC-W2 '$c_wrap_predicate'/5: the replaced wrapper reference lingers as a supervisor block (KILL `'$c_wrap_predicate'/5 replacing a wrapper`)",
         file=W, targets=WRAP,
         old="linger_always!(gd, def, LINGER_FREE_WRAPPER_CREF, oldref)",
         new="linger_always!(gd, def, LINGER_FREE_CODES_PTR, oldref)"),
    dict(id="STRUCTC-W3 unwrap_predicate/2: the removed wrapper's supervisor does not linger (KILL `'$c_wrap_predicate'/5 replacing a wrapper`)",
         file=W, targets=WRAP,
         old="freeSupervisor(gd, def, codes, true)",
         new="freeSupervisor(gd, def, codes, false)"),
]

# the baseline's (mutate_ci.py plan reads TARGETS): every file a row names, in first-use order
TARGETS = list(dict.fromkeys(t for _m in MUTANTS for t in _m["targets"]))
