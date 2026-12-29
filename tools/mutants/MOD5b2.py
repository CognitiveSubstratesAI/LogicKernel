# ORIGINAL: MOD5b's mutant list — no swipl-devel counterpart.
# tools/mutants/MOD5b2.py — the mutation battery of MOD5b (declaring and destroying modules: pl-modul.c declareModule,
# declare_module, destroy_module, destroyModule, acquireModule, releaseModule(_unlocked), unallocModule, unlinkSourceFilesModule,
# markSourceFilesProcedure; pl-srcfile.c unlinkSourceFileModule; pl-proc.c abolishProcedure's imported-link branch), run ONCE, in
# CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as MOD5a.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent`
# and `targets`. Killed by test/core_lang/test_declare_destroy_swipl.jl (rows a01-a21, b01-b06, c01-c02, d01-d12, e01-e04, f01-f05
# named in each id's KILL; "H3" is the testset of the destroyed module's record and b06's definitions). Verdicts: written by
# the battery, not yet run.
# The `old` strings are written in the repo's formatted style BEFORE `tools/warm.sh fmt` ran (the coding agent had no
# daemon): RE-FIT any that fmt rewraps (comment alignment after code is the likely one) at the first battery run (mutate_drive.py
# refuses a string that does not occur exactly once). Every `old` was checked to occur exactly once in its file at the commit
# that adds this file (a text count, no Julia).
# TARGETS (audit D-0238): the code mutated here is reached from `'$declare_module'/6` and `'$destroy_module'/1` only (callers of
# declareModule, destroyModule, acquireModule, releaseModule, unlinkSourceFile(s)Module and the abolish branch: the grep over src/
# and test/ found test_declare_destroy_swipl.jl alone; test_export_import_swipl.jl only names '$declare_module' in a comment).
# NOT LISTED (each with its reason):
#   * _text_summary's `maxlen - 6`, the message text "Already loaded from …": it is in the error CONTEXT; the rows compare the
#     formal only, and no row names a path of more than 100 characters.
#   * The `declare_module(M, abolish(PIs))` warning branch of declareModule (rdef, unify_definition, printMessage): unreachable
#     until abolishProcedure is ported fully (Q7); an own procedure with clauses is refused first.
#   * markSourceFilesProcedure's MULTISOURCE test, unlinkSourceFilesModule's loop over the files and unlinkSourceFileModule's
#     filter: no row loads a procedure from a source file that a temporary module was declared in (`sf.procedures` is empty),
#     so a mutant of them would survive. LATER: a white-box with a consulted file that defines a predicate in the module.
#   * addModuleSourceFile's call in declareModule: the module list of a source file is read by no row.
TS = ["test/core_lang/test_declare_destroy_swipl.jl"]
# `_clear_public!` (S13MODLK) is also reached by the unload and the reload of a file (src/pl-srcfile.jl)
CLEARS = TS + [
    "test/files/test_load_swipl.jl",
    "test/db/test_source_file_swipl.jl",
    "test/db/test_reload_blocks_swipl.jl",
    "test/core_lang/test_s13modlk_swipl.jl",
]
# `unallocModule` runs only while the table is cleaned up (upstream 77c3148da)
CLEANUP = ["test/core_lang/test_leftrows16.jl"]
TARGETS = CLEARS + CLEANUP                            # the baseline's (mutate_ci.py plan reads TARGETS)
M = "src/pl-modul.jl"
SF = "src/pl-srcfile.jl"
MUTANTS = [
    # ── acquireModule / acquireModulePtr ──
    dict(id="MOD5b-A1 acquireModule counts no reference: the module is collected while it is held (KILL the testset of gc_code = module: gc_references == 1)",
         file=M, targets=TS,
         old="            @atomic m.gc_references += UInt32(1)    # seq_cst; see collector\n",
         new="            nothing                                 # seq_cst; see collector\n"),
    dict(id="MOD5b-A2 acquireModule counts the references of the permanent modules, not the others (KILL the testset of gc_code = module)",
         file=M, targets=TS,
         old="        isPermanentModule(m) && return (m, nothing)\n        if how",
         new="        isPermanentModule(m) || return (m, nothing)\n        if how"),
    # ── unallocModule ──
    dict(id="MOD5b-U1 unallocModule leaves the source module as it is: a freed module stays the source module (KILL the testsets of unallocModule)",
         file=M, targets=CLEANUP,
         old="    ld.modules_source == m.index && (ld.modules_source = user.index)\n",
         new="    nothing\n"),
    dict(id="MOD5b-U2 unallocModule leaves the typein module as it is (KILL the same)", file=M, targets=CLEANUP,
         old="    ld.modules_typein == m.index && (ld.modules_typein = user.index)\n",
         new="    nothing\n"),
    dict(id="MOD5b-U3 unallocModule puts the freed module itself back as the source module (KILL the same)", file=M, targets=CLEANUP,
         old="(ld.modules_source = user.index)",
         new="(ld.modules_source = m.index)"),
    # ── markSourceFilesProcedure, unlinkSourceFilesModule, unlinkSourceFileModule ──
    dict(id="MOD5b-L1 unlinkSourceFilesModule releases the file but keeps the module's file index (KILL H3: m1.file == 0)",
         file=M, targets=TS,
         old="        m.file = 0\n        releaseSourceFile(gd, ld, sf)\n",
         new="        releaseSourceFile(gd, ld, sf)\n"),
    # ── releaseModule_unlocked, releaseModule ──
    # MOD5b-R1 removed: releaseModule_unlocked is gone (upstream 77c3148da): releasing the last reference frees nothing, collectVolatileModules
    # does, and it tests `gc_references` twice (before MG_DESTROY and in keepReferencedModule), so no single line decides it.
    dict(id="MOD5b-R4 releaseModule releases the permanent modules, not the others (KILL the testset of gc_code = module)", file=M,
         targets=TS,
         old="    isPermanentModule(m) || (@atomic m.gc_references -= UInt32(1))\n",
         new="    isPermanentModule(m) && (@atomic m.gc_references -= UInt32(1))\n"),
    # ── destroyModule ──
    dict(id="MOD5b-D1 destroyVolatileModule leaves the name in the module table (KILL the testset of gc_code = module: findModule === nothing)", file=M, targets=TS,
         old="    delete!(gd.modules.names, m.name)                   # deleteHTableWP(GD->tables.modules, m->name)\n",
         new="    nothing                                             # deleteHTableWP(GD->tables.modules, m->name)\n"),
    dict(id="MOD5b-D2 the collector does not mark the module (KILL the testset of gc_code = module: nothing is collected)", file=M, targets=TS,
         old=(
             "                isEmptyModule(gd, m) &&\n"
             "                (@atomicreplace m.gc_flags flags => flags | MG_DESTROY).success &&\n"
         ),
         new=(
             "                isEmptyModule(gd, m) &&\n"
             "                (@atomicreplace m.gc_flags flags => flags).success &&\n"
         )),
    dict(id="MOD5b-D3 '$destroy_module'/1 does not release the reference acquireModule took (KILL the testset of gc_code = module: gc_references == 1 after it)", file=M, targets=TS,
         old=(
             "            rc = destroyTemporaryModule(gd, ld, m)\n"
             "\n"
             "            releaseModule(gd, ld, m)\n"
         ),
         new="            rc = destroyTemporaryModule(gd, ld, m)\n"),
    # MOD5b-D4 removed: destroyModule is gone (upstream 77c3148da); destroyVolatileModule deletes the name under an assertion that the table
    # maps it to the module.
    # ── '$destroy_module'/1 ──
    dict(id="MOD5b-P1 destroy_module destroys the modules that are NOT temporary and refuses the temporary ones (KILL d01, d05-d07, d10, d11)",
         file=M, targets=TS,
         old=(
             "        if sym_key(m.class) == sym_key(mk_sym(T, :temporary))\n"
             "            rc = destroyTemporaryModule"
         ),
         new=(
             "        if sym_key(m.class) != sym_key(mk_sym(T, :temporary))\n"
             "            rc = destroyTemporaryModule"
         )),
    dict(id="MOD5b-P2 destroy_module raises a modify permission error, not destroy (KILL d05-d07, d10, d11)", file=M, targets=TS,
         old="mk_sym(T, :destroy)",
         new="mk_sym(T, :modify)"),
    dict(id="MOD5b-P3 destroy_module fails for a name of no module (KILL d04)", file=M, targets=TS,
         old="    return FTRUE                                        # non-existing\n",
         new="    return FFALSE                                       # non-existing\n"),
    dict(id=(
        "MOD5b-P4 destroy_module does not release after refusing a module that is not temporary (KILL the testset of gc_code = module: gc_references == 1 after the refusal)"
    ), file=M,
         targets=TS,
         old="            releaseModule(gd, ld, m)\n            return if PL_error(",
         new="            return if PL_error("),
    dict(id="MOD5b-P5 '$destroy_module' is registered with arity 2 (KILL every d row, e01, e02, f04)", file=M, targets=TS,
         old='PL_extension("\\$destroy_module", 1, ',
         new='PL_extension("\\$destroy_module", 2, '),
    # ── declareModule ──
    dict(id="MOD5b-C1 declareModule does not set the class (KILL a01, a04, a07, c01, c02, d01)", file=M, targets=TS,
         old="    module_.class = class\n",
         new="    nothing\n"),
    dict(id="MOD5b-C2 declareModule sets the class only when it does not refuse (KILL a06: upstream sets it first)", file=M,
         targets=TS,
         old="    module_.class = class\n",
         new="    (allow_newfile || module_.file == 0 || module_.file == sf.index) ? (module_.class = class) : nothing\n"),
    dict(id="MOD5b-C3 declareModule refuses a module that has no file yet (KILL a01, every first declaration)", file=M, targets=TS,
         old="    if !allow_newfile && module_.file != 0 && module_.file != sf.index\n",
         new="    if !allow_newfile && module_.file != sf.index\n"),
    dict(id="MOD5b-C4 declareModule refuses the SAME file and accepts another (KILL a02, a03)", file=M, targets=TS,
         old="    if !allow_newfile && module_.file != 0 && module_.file != sf.index\n",
         new="    if !allow_newfile && module_.file != 0 && module_.file == sf.index\n"),
    dict(id="MOD5b-C5 declareModule refuses only when Redefine is true (KILL a03, a04, a05)", file=M, targets=TS,
         old="    if !allow_newfile && module_.file != 0 && module_.file != sf.index\n",
         new="    if allow_newfile && module_.file != 0 && module_.file != sf.index\n"),
    dict(id="MOD5b-C6 declareModule always runs the file-change branch (EQUIVALENT)", file=M, targets=TS,
         old="            if module_.file != sf.index\n                module_.file = sf.index\n",
         new="            if true\n                module_.file = sf.index\n",
         equivalent="with the same file the branch stores the same index, and addModuleSourceFile returns at once when the "
                    "module is in the file's list (src/pl-srcfile.jl, the `x === m && return true` loop)"),
    dict(id="MOD5b-C7 declareModule does not record the file (KILL a01, a04, a05)", file=M, targets=TS,
         old="        module_.file = sf.index\n",
         new="        nothing\n"),
    dict(id="MOD5b-C9 declareModule does not make the module the source module (KILL a01)", file=M, targets=TS,
         old="    ld.modules_source = module_.index\n",
         new="    nothing\n"),
    dict(id="MOD5b-C10 declareModule abolishes the dynamic predicates too (KILL a21, b04, b05)", file=M, targets=TS,
         old="        if (def.flags & (P_DYNAMIC | P_MULTIFILE | P_FOREIGN)) == 0\n",
         new="        if (def.flags & (P_MULTIFILE | P_FOREIGN)) == 0\n"),
    dict(id="MOD5b-C11 declareModule does not clear the public table (KILL a22)", file=M, targets=CLEARS,
         old="empty!(m.public_)",
         new="nothing"),
    dict(id="MOD5b-C12 declareModule does not clear the export order (KILL a19, e03)", file=M, targets=CLEARS,
         old="empty!(m.public_order)",
         new="nothing"),
    dict(id="MOD5b-C13 declareModule does not set the super module (KILL b02, b05, b06)", file=M, targets=TS,
         old="    rc = setSuperModule(gd.modules, ld, module_, smod)\n",
         new="    rc = true\n"),
    # ── '$declare_module'/6 ──
    dict(id="MOD5b-W1 declare_module passes the super where the class goes and the class where the super goes (KILL a01, b02)",
         file=M, targets=TS,
         old="declareModule(gd, ld, mname, cname, sname, sf, line_no, rdef)",
         new="declareModule(gd, ld, mname, sname, cname, sf, line_no, rdef)"),
    dict(id="MOD5b-W2 declare_module negates Redefine (KILL a03, a04, a05)", file=M, targets=TS,
         old="sf, line_no, rdef) ? FTRUE",
         new="sf, line_no, !rdef) ? FTRUE"),
    dict(id="MOD5b-W5 '$declare_module' is registered with arity 5 (KILL every row that declares)", file=M, targets=TS,
         old='PL_extension("\\$declare_module", 6, ',
         new='PL_extension("\\$declare_module", 5, '),
    # ── abolishProcedure's imported-link branch (pl-proc.c:1517-1530) ──
    dict(id="MOD5b-M1 the abolish never removes an imported link: the loop refuses it by name (KILL b06)", file="src/pl-proc.jl", targets=TS,
         old="        if def.module_ != m.index                           # imported predicate; remove link\n",
         new="        if false                           # imported predicate; remove link\n"),
    dict(id="MOD5b-M2 the abolish leaves the old definition shared once too often (KILL H3: ss.definition.shared == 1)", file="src/pl-proc.jl",
         targets=TS,
         old="            ATOMIC_ADD(m, Val(:code_size), SIZEOF_DEFINITION)                # ATOMIC_ADD(&module->code_size, sizeof(*ndef))\n            resetProcedure!(gd, proc, true)\n            if unshareDefinition(def) == 0                  # odef: nothing shares the link's old definition any more\n                lingerDefinition(gd, def)\n            end\n",
         new='            ATOMIC_ADD(m, Val(:code_size), SIZEOF_DEFINITION)                # ATOMIC_ADD(&module->code_size, sizeof(*ndef))\n            resetProcedure!(gd, proc, true)\n'),
    dict(id="MOD5b-M4 the fresh definition counts no sharer where upstream's newDefinition sets 1 (KILL H3: p5.definition.shared == 1)",
         file="src/pl-proc.jl", targets=TS,
         old="cd, 0, m.index, 1               # def->shared = 1",
         new="cd, 0, m.index, 0               # def->shared = 1"),
]
