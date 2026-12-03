# ORIGINAL: the LS1 mutant list (THR-LS1: the hot lock sites of src/pl-proc.jl, pl-dwim.jl, pl-modul.jl, pl-atom.jl, pl-funct.jl, pl-thread.jl, pl-setup.jl) — LK-ONLY, written for the kernel's own lock placement.
# tools/mutants/LS1.py — the mutation battery of step THR-LS1 (pl-thread.h:332-333 LOCKMODULE/UNLOCKMODULE; pl-modul.c:93 `m->mutex`, :136-147 lookupModule;
# the procedure, module, atom and functor tables of the kernel). Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. The "aimed by" lists name the rows of
# test/thread/test_lock_sites.jl (ls01-ls12) and test/thread/test_th1b_locks.jl (r03) each mutant is WRITTEN to be caught by (read, not run): the
# battery's verdict is the evidence. Every `old` was counted in its file with a throwaway `python3 -I` script (a text count, no Julia).
# A "drop the lock" mutant removes the lock AND its unlock (the unlock alone would be refused by `countingMutexUnlock`), or keeps the try/finally with
# a no-op for the lock and the unlock.
# KILL BY COUNT, not by race: ls11 counts how often each site takes its lock on ONE task (a dropped lock changes the count) and ls12 holds the lock in a
# second task and requires the site to wait; ls01-ls07 stress the tables with N tasks and may survive a dropped lock on a run with one Julia thread
# (the tasks switch only where they wait). LEFT FOR THE BATTERY: the sites of `current_predicate/1,2`, `'$dwim_predicate'/2` and `import/1` (THR-LS1 mutants
# LS1-M5 to LS1-M12) are reached only through Prolog and no row of test_lock_sites.jl holds their lock: a survivor there is a missing blocked-row, not an
# equivalent mutant; the next piece adds a Prolog-level row for each survivor (the sources of the Prolog rows: the targets below). No mutant is suspected equivalent.
# TARGETS (audit D-0238): the new file; test_th1b_locks.jl; test/db/test_gd_template.jl (copies a database: the tables' mutexes and the module's);
# the atom and functor table files (lookupBlob, lookupFunctorDef); the files that reach lookupProcedure / isCurrentModule / lookupModule through the
# boot and the module predicates (test_module_swipl, test_module_enum_swipl, test_export_import_swipl, test_context_module_swipl, test_module_path,
# test_procedures), `current_predicate` (test_assert_swipl, test_clause_swipl, test_pr1_swipl, test_autoload_swipl, test_boot_image_swipl) and '$dwim_predicate' (test_dwim_swipl).
# THR-LS1c (LS1-G1 to LS1-G6): `L_GENERATION` at the generation sites, killed BY COUNT (ls14, ls13) and by a held lock whose holder raises the generation
# (ls15: a site that took no lock, or read before it, answers the stale generation); targets GN adds test_transaction_swipl and test_generation_swipl.
# THR-LS1c (B) (LS1-A1 to LS1-A3): `ld.alerted` `@atomic`, the swaps of updateAlerted and raiseGcSignal! (pl-wam.c:207-273), killed on ONE
# task by ls19 (the raise keeps the bits it finds, the recompute follows the state) and ls18's counts; targets AL (D-0238). Dropping the raise
# loop is G1C-S1 (re-fitted). LEFT OUT of the list, with the reason: a plain load and store in place of either swap differs only when a raise
# from another thread falls between the recompute's read and its store; no row makes that overlap (ls18 hands off by channel), so such a
# mutant cannot be told apart on any run of the rows; a row that overlaps them is the next piece's.
# LS1-G7: reconsultFinalizePredicate's region (pl-proc.c:1922-1948), killed by ls17 (the hold count and a held lock); targets GR adds the reload files.
TARGETS = [
    "test/thread/test_lock_sites.jl",
    "test/thread/test_th1b_locks.jl",
    "test/db/test_gd_template.jl",
    "test/core_lang/test_atom_table.jl",
    "test/core_lang/test_functor_table.jl",
    "test/core_lang/test_atom_api_swipl.jl",
    "test/core_lang/test_module_swipl.jl",
    "test/core_lang/test_module_enum_swipl.jl",
    "test/core_lang/test_export_import_swipl.jl",
    "test/core_lang/test_context_module_swipl.jl",
    "test/core_lang/test_module_path.jl",
    "test/db/test_procedures.jl",
    "test/db/test_assert_swipl.jl",
    "test/db/test_clause_swipl.jl",
    "test/core_lang/test_pr1_swipl.jl",
    "test/core_lang/test_autoload_swipl.jl",
    "test/db/test_boot_image_swipl.jl",
    "test/core_lang/test_dwim_swipl.jl",
    "test/core_lang/test_transaction_swipl.jl",
    "test/core_lang/test_generation_swipl.jl",
    "test/db/test_reload_blocks_swipl.jl",
    "test/files/test_reload_swipl.jl",
    "test/core_lang/test_g1c_wiring_swipl.jl",
    "test/core_lang/test_attvar_wakeup.jl",
    "test/core_lang/test_attvar_words.jl",
    "test/core_lang/test_attvar_store.jl",
    "test/core_lang/test_depth_limit_swipl.jl",
    "test/core_lang/test_depth_limit_undo_swipl.jl",
]
# the rows that run on every site (the first four) and the Prolog-level ones
LS = ["test/thread/test_lock_sites.jl", "test/thread/test_th1b_locks.jl"]
PR = LS + [
    "test/db/test_procedures.jl", "test/core_lang/test_module_swipl.jl", "test/core_lang/test_export_import_swipl.jl",
]
CP = [
    "test/db/test_assert_swipl.jl", "test/db/test_clause_swipl.jl", "test/core_lang/test_pr1_swipl.jl",
    "test/core_lang/test_autoload_swipl.jl", "test/db/test_boot_image_swipl.jl",
]
AT = LS + [
    "test/core_lang/test_atom_table.jl", "test/core_lang/test_atom_api_swipl.jl", "test/core_lang/test_functor_table.jl",
]
GT = LS + ["test/db/test_gd_template.jl"]
# THR-LS1c, the generation sites: the rows ls13-ls16 and the files that assert, retract, abolish and commit (D-0238)
GN = LS + [
    "test/core_lang/test_pr1_swipl.jl", "test/core_lang/test_transaction_swipl.jl", "test/core_lang/test_generation_swipl.jl",
    "test/db/test_assert_swipl.jl",
]
GR = GN + ["test/db/test_reload_blocks_swipl.jl", "test/files/test_reload_swipl.jl"]
# THR-LS1c (B), `alerted`: the rows ls18-ls20 and the files that raise, clear or recompute it (D-0238)
AL = LS + [
    "test/core_lang/test_g1c_wiring_swipl.jl", "test/core_lang/test_attvar_wakeup.jl", "test/core_lang/test_attvar_words.jl",
    "test/core_lang/test_attvar_store.jl", "test/core_lang/test_depth_limit_swipl.jl", "test/core_lang/test_depth_limit_undo_swipl.jl",
    "test/core_lang/test_transaction_swipl.jl",
]
P = "src/pl-proc.jl"
W = "src/pl-dwim.jl"
M = "src/pl-modul.jl"
A = "src/pl-atom.jl"
F = "src/pl-funct.jl"
T = "src/pl-thread.jl"
S = "src/pl-setup.jl"
I = "src/pl-incl.jl"
I2 = "src/pl-inline.jl"
PT = "src/pl-transaction.jl"
GC = "src/pl-gc.jl"
WM = "src/pl-wam.jl"

LM = "LOCKMODULE(m)                                   # PORT: pl-thread.h LOCKMODULE (DIVERGES, THR-LS1: see lookupProcedure)\n"
MUTANTS = [
    # lookupProcedure / isCurrentProcedure (src/pl-proc.jl)
    dict(id="LS1-M1 lookupProcedure reads the table without the module's lock (aimed by ls11, ls12, ls09)",
         file=P, targets=PR,
         old="    LOCKMODULE(m)                                       # PORT: pl-thread.h LOCKMODULE (DIVERGES: see above)\n"
             "    proc = get(m.procedures, (key, arity), nothing)     # lookupHTableWP(m->procedures, f)\n"
             "    UNLOCKMODULE(m)\n    proc === nothing || return proc\n",
         new="    proc = get(m.procedures, (key, arity), nothing)     # lookupHTableWP(m->procedures, f)\n    proc === nothing || return proc\n"),
    dict(id="LS1-M2 lookupProcedure adds without the module's lock (aimed by ls11; ls01 on a run with several threads)",
         file=P, targets=PR,
         old="    LOCKMODULE(m)                                       # PORT: pl-thread.h LOCKMODULE (DIVERGES: see above)\n"
             "    oproc = get!(m.procedures, (key, arity), proc)      # addHTableWP(m->procedures, f, proc)\n    UNLOCKMODULE(m)\n",
         new="    oproc = get!(m.procedures, (key, arity), proc)      # addHTableWP(m->procedures, f, proc)\n"),
    dict(id="LS1-M3 lookupProcedure's add overwrites: the procedure another task added is lost (aimed by ls01 on a run with several threads)",
         file=P, targets=PR,
         old="    oproc = get!(m.procedures, (key, arity), proc)      # addHTableWP(m->procedures, f, proc)\n",
         new="    oproc = (m.procedures[(key, arity)] = proc)         # addHTableWP(m->procedures, f, proc)\n"),
    dict(id="LS1-M4 isCurrentProcedure reads without the module's lock (aimed by ls11, ls12)",
         file=P, targets=PR,
         old="    LOCKMODULE(m)                                       # PORT: pl-thread.h LOCKMODULE (DIVERGES: see above)\n"
             "    proc = get(m.procedures, (name, arity), nothing)    # lookupHTableWP(m->procedures, f)\n    UNLOCKMODULE(m)\n",
         new="    proc = get(m.procedures, (name, arity), nothing)    # lookupHTableWP(m->procedures, f)\n"),
    # current_predicate/1,2 snapshots (src/pl-proc.jl)
    dict(id="LS1-M5 current_predicate/2 snapshots the table's keys without the lock (Prolog rows: the CP targets)",
         file=P, targets=LS + CP,
         old="        " + LM + "        append!(e.keys, keys(m.procedures))\n        UNLOCKMODULE(m)\n",
         new="        append!(e.keys, keys(m.procedures))\n"),
    dict(id="LS1-M6 current_predicate/2 reads an entry without the lock (Prolog rows: the CP targets)",
         file=P, targets=LS + CP,
         old="        " + LM + "        proc = get(m.procedures, key, nothing)\n        UNLOCKMODULE(m)\n",
         new="        proc = get(m.procedures, key, nothing)\n"),
    dict(id="LS1-M7 current_predicate/1 snapshots the module's keys without the lock (Prolog rows: the CP targets)",
         file=P, targets=LS + CP,
         old="            em = gd.modules[e.module_]\n            LOCKMODULE(em)                                  # PORT: pl-thread.h LOCKMODULE (DIVERGES, THR-LS1: see lookupProcedure)\n"
             "            append!(e.epred_keys, keys(em.procedures))\n            UNLOCKMODULE(em)\n",
         new="            em = gd.modules[e.module_]\n            append!(e.epred_keys, keys(em.procedures))\n"),
    dict(id="LS1-M8 current_predicate/1 reads an entry of the walk without the lock (Prolog rows: the CP targets)",
         file=P, targets=LS + CP,
         old="                LOCKMODULE(tmod)                                # PORT: pl-thread.h LOCKMODULE (DIVERGES, THR-LS1: see lookupProcedure)\n"
             "                proc = get(tmod.procedures, e.epred_keys[e.epred_next], nothing)\n                UNLOCKMODULE(tmod)\n",
         new="                proc = get(tmod.procedures, e.epred_keys[e.epred_next], nothing)\n"),
    dict(id="LS1-M9 current_predicate/1 snapshots the super module's keys without the lock (Prolog rows: the CP targets)",
         file=P, targets=LS + CP,
         old="            em = gd.modules[e.super]\n            LOCKMODULE(em)                                  # PORT: pl-thread.h LOCKMODULE (DIVERGES, THR-LS1: see lookupProcedure)\n"
             "            append!(e.epred_keys, keys(em.procedures))\n            UNLOCKMODULE(em)\n",
         new="            em = gd.modules[e.super]\n            append!(e.epred_keys, keys(em.procedures))\n"),
    # '$dwim_predicate'/2 (src/pl-dwim.jl)
    dict(id="LS1-M10 '$dwim_predicate'/2 snapshots the table's keys without the lock (Prolog rows: test_dwim_swipl)",
         file=W, targets=LS + ["test/core_lang/test_dwim_swipl.jl"],
         old="        " + LM + "        append!(e.keys, keys(m.procedures))\n        UNLOCKMODULE(m)\n",
         new="        append!(e.keys, keys(m.procedures))\n"),
    dict(id="LS1-M11 '$dwim_predicate'/2 reads an entry without the lock (Prolog rows: test_dwim_swipl)",
         file=W, targets=LS + ["test/core_lang/test_dwim_swipl.jl"],
         old="        " + LM + "        proc = get(m.procedures, key, nothing)\n        UNLOCKMODULE(m)\n",
         new="        proc = get(m.procedures, key, nothing)\n"),
    # import/1 (src/pl-modul.jl)
    dict(id="LS1-M12 import adds to the destination's table without the module's lock (Prolog rows: test_export_import_swipl)",
         file=M, targets=PR,
         old="    LOCKMODULE(destination)     # PORT: pl-thread.h LOCKMODULE (DIVERGES, THR-LS1: a Julia Dict write holds the module's mutex)\n"
             "    old = get!(destination.procedures, (proc.definition.functor_name, proc.definition.arity), nproc)    # addHTableWP\n    UNLOCKMODULE(destination)\n",
         new="    old = get!(destination.procedures, (proc.definition.functor_name, proc.definition.arity), nproc)    # addHTableWP\n"),
    # isCurrentModule / lookupModule (src/pl-modul.jl)
    dict(id="LS1-M13 isCurrentModule reads the name index without L_MODULE (aimed by ls11, ls12)",
         file=M, targets=LS + ["test/core_lang/test_module_swipl.jl", "test/core_lang/test_module_enum_swipl.jl"],
         old="    countingMutexLock(modules.mutex)                # PORT: pl-thread.h PL_LOCK(L_MODULE) (DIVERGES: see above)\n"
             "    m = _lookupHTable_modules(modules, name)\n    countingMutexUnlock(modules.mutex)              # PORT: pl-thread.h PL_UNLOCK(L_MODULE)\n",
         new="    m = _lookupHTable_modules(modules, name)\n"),
    dict(id="LS1-M14 lookupModule creates a module without L_MODULE (aimed by ls11, ls03 on a run with several threads)",
         file=M, targets=LS + ["test/core_lang/test_module_swipl.jl", "test/core_lang/test_module_enum_swipl.jl", "test/core_lang/test_context_module_swipl.jl"],
         old="    PL_LOCK(gd, L_MODULE)                           # PORT: pl-thread.h PL_LOCK(L_MODULE)\n    try\n"
             "        m = _lookupModule!(gd.modules, gd.code_data, name)\n    finally\n"
             "        PL_UNLOCK(gd, L_MODULE)                     # PORT: pl-thread.h PL_UNLOCK(L_MODULE)\n    end\n",
         new="    m = _lookupModule!(gd.modules, gd.code_data, name)\n"),
    dict(id="LS1-M15 a new module shares the table's mutex instead of one of its own (aimed by ls03, ls09)",
         file=M, targets=LS + ["test/core_lang/test_module_swipl.jl"],
         old="        counting_mutex(sym_text(name))              # m->mutex = allocSimpleMutex(PL_atom_chars(m->name))\n",
         new="        modules.mutex                               # m->mutex = allocSimpleMutex(PL_atom_chars(m->name))\n"),
    # lookupBlob (src/pl-atom.jl)
    dict(id="LS1-M16 lookupBlob runs without L_REHASH_ATOMS (aimed by ls11, ls12)",
         file=A, targets=AT,
         old="    countingMutexLock(atoms.mutex)                      # PORT: pl-thread.h PL_LOCK(L_REHASH_ATOMS) (DIVERGES: see above)\n",
         new="    nothing\n"),
    dict(id="LS1-M17 lookupBlob keeps the lock when it returns (the unlock is gone) (aimed by ls05, ls08, ls11)",
         file=A, targets=AT,
         old="        countingMutexUnlock(atoms.mutex)                # PORT: pl-thread.h PL_UNLOCK(L_REHASH_ATOMS)\n",
         new="        nothing\n"),
    # lookupFunctorDef (src/pl-funct.jl)
    dict(id="LS1-M18 lookupFunctorDef runs without L_FUNCTOR (aimed by ls11, ls12)",
         file=F, targets=AT,
         old="    countingMutexLock(functors.mutex)                   # PORT: pl-thread.h PL_LOCK(L_FUNCTOR) (DIVERGES: see above)\n",
         new="    nothing\n"),
    dict(id="LS1-M19 lookupFunctorDef keeps the lock when it returns (aimed by ls07, ls08, ls11)",
         file=F, targets=AT,
         old="        countingMutexUnlock(functors.mutex)             # PORT: pl-thread.h PL_UNLOCK(L_FUNCTOR)\n",
         new="        nothing\n"),
    # LOCKMODULE / UNLOCKMODULE (src/pl-thread.jl)
    dict(id="LS1-M20 LOCKMODULE takes nothing (aimed by ls09, ls11)",
         file=T, targets=PR,
         old="    countingMutexLock(m.mutex)\n    return nothing\n",
         new="    return nothing\n"),
    dict(id="LS1-M21 UNLOCKMODULE releases nothing (aimed by ls09, ls11)",
         file=T, targets=PR,
         old="    countingMutexUnlock(m.mutex)\n    return nothing\n",
         new="    return nothing\n"),
    # the wiring (src/pl-setup.jl, src/pl-incl.jl)
    dict(id="LS1-M22 the module table has a mutex of its own, not the database's L_MODULE (aimed by r03, ls08, ls12)",
         file=S, targets=GT,
         old="    modules = module_table{T}(mutexes[L_MODULE + 1])    # initModules: system, then user\n",
         new="    modules = module_table{T}()    # initModules: system, then user\n"),
    dict(id="LS1-M23 the atom table has a mutex of its own, not the database's L_REHASH_ATOMS (aimed by r03, ls08)",
         file=S, targets=GT,
         old="atoms_t(mutexes[L_REHASH_ATOMS + 1])",
         new="atoms_t()"),
    dict(id="LS1-M24 the functor table has a mutex of its own, not the database's L_FUNCTOR (aimed by r03, ls08)",
         file=S, targets=GT,
         old="functors_t(mutexes[L_FUNCTOR + 1])",
         new="functors_t()"),
    dict(id="LS1-M25 the database's table is made apart from the one the tables hold (a second new_PL_mutexes) (aimed by r03)",
         file=S, targets=GT,
         old="        mutexes,                                # mutexes: the L_* table (TH1-B)\n",
         new="        new_PL_mutexes(),                       # mutexes: the L_* table (TH1-B)\n"),
    dict(id='LS1-G1 next_generation! takes no L_GENERATION (aimed by ls13: the hold count; ls15: no wait, the stale generation)',
         file=I2, targets=GN,
         old='    PL_LOCK(gd, L_GENERATION)\n    gen = (@atomic :monotonic gd._generation) + gen_t(1)        # gen = ++GD->_generation (read and store under the lock)\n    @atomic :release gd._generation = gen\n    PL_UNLOCK(gd, L_GENERATION)\n',
         new='    gen = (@atomic :monotonic gd._generation) + gen_t(1)        # gen = ++GD->_generation (read and store under the lock)\n    @atomic :release gd._generation = gen\n'),
    dict(id='LS1-G2 next_generation! reads the generation before it takes L_GENERATION: a lost update (aimed by ls15: g0 + 1 for g0 + 6)',
         file=I2, targets=GN,
         old='    PL_LOCK(gd, L_GENERATION)\n    gen = (@atomic :monotonic gd._generation) + gen_t(1)        # gen = ++GD->_generation (read and store under the lock)\n',
         new='    gen = (@atomic :monotonic gd._generation) + gen_t(1)        # gen = ++GD->_generation (read and store under the lock)\n    PL_LOCK(gd, L_GENERATION)\n'),
    dict(id='LS1-G3 the assert takes no L_GENERATION (pl-proc.c:1474-1477) (aimed by ls14: the hold count; ls15: the stale generation)',
         file=P, targets=GN,
         old='        PL_LOCK(gd, L_GENERATION)                       # pl-proc.c:1474-1477\n        gen = (@atomic :monotonic gd._generation) + gen_t(1)\n        @atomic :release gd._generation = gen\n        clause.generation_created = gen                 # clause->generation.created = ++GD->_generation\n        clause.generation_erased =\n            ld === nothing ? max_generation(def) : max_generation(ld, def)\n        PL_UNLOCK(gd, L_GENERATION)\n',
         new='        gen = (@atomic :monotonic gd._generation) + gen_t(1)\n        @atomic :release gd._generation = gen\n        clause.generation_created = gen                 # clause->generation.created = ++GD->_generation\n        clause.generation_erased =\n            ld === nothing ? max_generation(def) : max_generation(ld, def)\n'),
    dict(id='LS1-G4 retract_clause! takes no L_GENERATION (pl-proc.c:1663-1670) (aimed by ls14: the hold count; ls15: the stale generation)',
         file=P, targets=GN,
         old='        PL_LOCK(gd, L_GENERATION)                       # pl-proc.c:1663-1670\n        gen = @atomic :monotonic gd._generation\n        if clause.generation_erased >= gen\n            egen = gen + gen_t(1)\n            clause.generation_erased = egen\n            @atomic :release gd._generation = egen      # MEMORY_RELEASE(); GD->_generation = egen\n        end\n        PL_UNLOCK(gd, L_GENERATION)\n',
         new='        gen = @atomic :monotonic gd._generation\n        if clause.generation_erased >= gen\n            egen = gen + gen_t(1)\n            clause.generation_erased = egen\n            @atomic :release gd._generation = egen      # MEMORY_RELEASE(); GD->_generation = egen\n        end\n'),
    dict(id='LS1-G5 removeClausesPredicate! takes no L_GENERATION (pl-proc.c:1580-1607) (aimed by ls14: the hold count; ls15: the stale generation)',
         file=P, targets=GN,
         old='    PL_LOCK(gd, L_GENERATION)\n    try\n        update = global_generation(gd) + 1\n        c = def.impl_clauses.first_clause\n        while c !== nothing\n            cl = c.clause::Clause{T}\n            next = c.next\n            if (sfindex == 0 || sfindex == cl.owner_no) &&\n                (!fromfile || cl.line_no > 0) &&\n                (cl.flags & CL_ERASED) == 0\n                cl.flags |= CL_ERASED\n                cl.generation_erased = update\n                deleted += 1\n                def.impl_clauses.number_of_clauses -= 0x00000001\n                def.impl_clauses.erased_clauses += 1\n                if (cl.flags & UNIT_CLAUSE) == 0\n                    def.impl_clauses.number_of_rules -= 0x00000001\n                end\n                deleteActiveClauseFromIndexes!(def, cl)\n            end\n            c = next\n        end\n        @atomic :release gd._generation = update\n    finally\n        PL_UNLOCK(gd, L_GENERATION)\n    end\n',
         new='    nothing\n    try\n        update = global_generation(gd) + 1\n        c = def.impl_clauses.first_clause\n        while c !== nothing\n            cl = c.clause::Clause{T}\n            next = c.next\n            if (sfindex == 0 || sfindex == cl.owner_no) &&\n                (!fromfile || cl.line_no > 0) &&\n                (cl.flags & CL_ERASED) == 0\n                cl.flags |= CL_ERASED\n                cl.generation_erased = update\n                deleted += 1\n                def.impl_clauses.number_of_clauses -= 0x00000001\n                def.impl_clauses.erased_clauses += 1\n                if (cl.flags & UNIT_CLAUSE) == 0\n                    def.impl_clauses.number_of_rules -= 0x00000001\n                end\n                deleteActiveClauseFromIndexes!(def, cl)\n            end\n            c = next\n        end\n        @atomic :release gd._generation = update\n    finally\n        nothing\n    end\n'),
    dict(id='LS1-G6 transaction_commit takes no L_GENERATION (pl-transaction.c:308-343) (aimed by ls14: the hold count; ls15: the stale generation)',
         file=PT, targets=GN,
         old='        PL_LOCK(gd, L_GENERATION)\n        gen_commit = gen_t(0)\n        try\n            gen_commit = global_generation(gd) + 1\n            for (cl, lgen) in clauses\n                if IS_ASSERT_GEN(lgen)\n                    if (cl.flags & CL_ERASED) == 0\n                        cl.generation_erased = GEN_MAX\n                        cl.generation_created = gen_commit\n                    else\n                        cl.generation_erased = GEN_TR_ASSERT_ERASE\n                        cl.generation_created = GEN_TR_ASSERT_ERASE\n                    end\n                else\n                    retract_clause_gen(cl, gen_commit)\n                end\n            end\n            @atomic :release gd._generation = gen_commit\n        finally\n            PL_UNLOCK(gd, L_GENERATION)\n        end\n',
         new='        nothing\n        gen_commit = gen_t(0)\n        try\n            gen_commit = global_generation(gd) + 1\n            for (cl, lgen) in clauses\n                if IS_ASSERT_GEN(lgen)\n                    if (cl.flags & CL_ERASED) == 0\n                        cl.generation_erased = GEN_MAX\n                        cl.generation_created = gen_commit\n                    else\n                        cl.generation_erased = GEN_TR_ASSERT_ERASE\n                        cl.generation_created = GEN_TR_ASSERT_ERASE\n                    end\n                else\n                    retract_clause_gen(cl, gen_commit)\n                end\n            end\n            @atomic :release gd._generation = gen_commit\n        finally\n            nothing\n        end\n'),
    dict(id='LS1-G7 reconsultFinalizePredicate takes no L_GENERATION (pl-proc.c:1922-1948) (aimed by ls17: the hold count; the stale generation)',
         file=P, targets=GR,
         old='        PL_LOCK(gd, L_GENERATION)\n        update = gen_t(0)\n        try\n            update = global_generation(gd) + gen_t(1)\n            cref = def.impl_clauses.first_clause\n            while cref !== nothing\n                cl = cref.clause::Clause{T}\n\n                if cl.generation_erased == rl.reload_gen && (cl.flags & CL_ERASED) == 0\n                    cl.flags |= CL_ERASED\n                    cl.generation_erased = update\n                    deleted += 1\n                    def.impl_clauses.number_of_clauses -= 0x00000001\n                    def.impl_clauses.erased_clauses += 1\n                    if (cl.flags & UNIT_CLAUSE) == 0\n                        def.impl_clauses.number_of_rules -= 0x00000001\n                    end\n                    deleteActiveClauseFromIndexes!(def, cl)\n                elseif cl.generation_created == rl.reload_gen\n                    cl.generation_created = update\n                    added += 1\n                end\n                cref = cref.next\n            end\n            @atomic :release gd._generation = update\n        finally\n            PL_UNLOCK(gd, L_GENERATION)\n        end\n',
         new='        nothing\n        update = gen_t(0)\n        try\n            update = global_generation(gd) + gen_t(1)\n            cref = def.impl_clauses.first_clause\n            while cref !== nothing\n                cl = cref.clause::Clause{T}\n\n                if cl.generation_erased == rl.reload_gen && (cl.flags & CL_ERASED) == 0\n                    cl.flags |= CL_ERASED\n                    cl.generation_erased = update\n                    deleted += 1\n                    def.impl_clauses.number_of_clauses -= 0x00000001\n                    def.impl_clauses.erased_clauses += 1\n                    if (cl.flags & UNIT_CLAUSE) == 0\n                        def.impl_clauses.number_of_rules -= 0x00000001\n                    end\n                    deleteActiveClauseFromIndexes!(def, cl)\n                elseif cl.generation_created == rl.reload_gen\n                    cl.generation_created = update\n                    added += 1\n                end\n                cref = cref.next\n            end\n            @atomic :release gd._generation = update\n        finally\n            nothing\n        end\n'),
    dict(id='LS1-A1 raiseGcSignal! swaps in ALERT_SIGNAL alone: the bits it found are lost (aimed by ls19: ALERT_DEPTHLIMIT gone after the raise; ls18: the kept count)',
         file=GC, targets=AL,
         old='        (@atomicreplace ld.alerted alerted => alerted | ALERT_SIGNAL).success && break\n',
         new='        (@atomicreplace ld.alerted alerted => ALERT_SIGNAL).success && break\n'),
    dict(id='LS1-A2 updateAlerted stores nothing (the swap is gone, the loop ends) (aimed by ls19: the bits stay after the clears; ls18: the cleared count; test_g1c_wiring_swipl S rows)',
         file=WM, targets=AL,
         old='        (@atomicreplace ld.alerted old => mask).success && break   # seq_cst both ways (pl-inline.h:199-201)\n',
         new='        break\n'),
    dict(id='LS1-A3 updateAlerted keeps the bits it found (old | mask): a cleared signal stays (aimed by ls19, ls18: the cleared count)',
         file=WM, targets=AL,
         old='        (@atomicreplace ld.alerted old => mask).success && break   # seq_cst both ways (pl-inline.h:199-201)\n',
         new='        (@atomicreplace ld.alerted old => old | mask).success && break   # seq_cst both ways (pl-inline.h:199-201)\n'),
]
