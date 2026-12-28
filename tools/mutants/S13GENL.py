# ORIGINAL: LK-ONLY — the S13GENL mutant list: `gd._generation` and `ld.alerted` `@atomic` (src/pl-inline.jl, pl-proc.jl, pl-transaction.jl, pl-wam.jl).
# tools/mutants/S13GENL.py — rows LS1-G1..G7 and LS1-A1..A3 of the THR-LS1c list, re-fitted to this line. Format: tools/mutate_drive.py's: `id`,
# `file`, `old` (must occur EXACTLY once), `new`, `targets`. The "aimed by" lists name the rows of test/thread/test_s13genl.jl (read, not run).
TARGETS = [
    "test/thread/test_s13genl.jl",
    "test/core_lang/test_depth_limit_swipl.jl",
    "test/core_lang/test_depth_limit_undo_swipl.jl",
]
GN = ["test/thread/test_s13genl.jl"]
AL = GN + [
    "test/core_lang/test_depth_limit_swipl.jl", "test/core_lang/test_depth_limit_undo_swipl.jl",
]
P = "src/pl-proc.jl"
I2 = "src/pl-inline.jl"
PT = "src/pl-transaction.jl"
WM = "src/pl-wam.jl"

MUTANTS = [
    dict(id='S13GENL-G1 next_generation! takes no L_GENERATION (aimed by ls13: the hold count; ls15: no wait, the stale generation)',
         file=I2, targets=GN,
         old='    PL_LOCK(gd, L_GENERATION)\n    gen = (@atomic :monotonic gd._generation) + gen_t(1)        # gen = ++GD->_generation (read and store under the lock)\n    @atomic :release gd._generation = gen\n    PL_UNLOCK(gd, L_GENERATION)\n',
         new='    gen = (@atomic :monotonic gd._generation) + gen_t(1)        # gen = ++GD->_generation (read and store under the lock)\n    @atomic :release gd._generation = gen\n'),
    dict(id='S13GENL-G2 next_generation! reads the generation before it takes L_GENERATION: a lost update (aimed by ls15: g0 + 1 for g0 + 6)',
         file=I2, targets=GN,
         old='    PL_LOCK(gd, L_GENERATION)\n    gen = (@atomic :monotonic gd._generation) + gen_t(1)        # gen = ++GD->_generation (read and store under the lock)\n',
         new='    gen = (@atomic :monotonic gd._generation) + gen_t(1)        # gen = ++GD->_generation (read and store under the lock)\n    PL_LOCK(gd, L_GENERATION)\n'),
    dict(id='S13GENL-G3 the assert takes no L_GENERATION (pl-proc.c:1474-1477) (aimed by ls14: the hold count; ls15: the stale generation)',
         file=P, targets=GN,
         old=(
             "        PL_LOCK(gd, L_GENERATION)                       # as retract_clause!: stamp, then publish the generation\n"
             "        created = (@atomic :monotonic gd._generation) + gen_t(1)\n"
             "        clause.generation_created = created\n"
             "        if (clause.flags & CL_ERASED) == 0              # See (***)\n"
             "            clause.generation_erased =\n"
             "                ld === nothing ? max_generation(def) : max_generation(ld, def)\n"
             "        end\n"
             "        @atomic :release gd._generation = created       # STORE_RELEASE(GD->_generation, created)\n"
             "        PL_UNLOCK(gd, L_GENERATION)\n"
         ),
         new=(
             "        created = (@atomic :monotonic gd._generation) + gen_t(1)\n"
             "        clause.generation_created = created\n"
             "        if (clause.flags & CL_ERASED) == 0              # See (***)\n"
             "            clause.generation_erased =\n"
             "                ld === nothing ? max_generation(def) : max_generation(ld, def)\n"
             "        end\n"
             "        @atomic :release gd._generation = created       # STORE_RELEASE(GD->_generation, created)\n"
         )),
    dict(id='S13GENL-G4 retract_clause! takes no L_GENERATION (pl-proc.c:1663-1670) (aimed by ls14: the hold count; ls15: the stale generation)',
         file=P, targets=GN,
         old=(
             "        PL_LOCK(gd, L_GENERATION)                       # See (*)\n"
             "        gen = @atomic :monotonic gd._generation\n"
             "        if clause.generation_erased > gen\n"
             "            egen = gen + gen_t(1)\n"
             "            clause.generation_erased = egen\n"
             "            @atomic :release gd._generation = egen      # MEMORY_RELEASE(); GD->_generation = egen\n"
             "        end\n"
             "        PL_UNLOCK(gd, L_GENERATION)\n"
         ),
         new=(
             "        gen = @atomic :monotonic gd._generation\n"
             "        if clause.generation_erased > gen\n"
             "            egen = gen + gen_t(1)\n"
             "            clause.generation_erased = egen\n"
             "            @atomic :release gd._generation = egen      # MEMORY_RELEASE(); GD->_generation = egen\n"
             "        end\n"
         )),
    dict(id='S13GENL-G5 removeClausesPredicate! takes no L_GENERATION (pl-proc.c:1580-1607) (aimed by ls14: the hold count; ls15: the stale generation)',
         file=P, targets=GN,
         old=(
             "    PL_LOCK(gd, L_GENERATION)\n"
             "    try\n"
             "        update = global_generation(gd) + 1\n"
             "        c = def.impl_clauses.first_clause\n"
             "        while c !== nothing\n"
             "            cl = c.clause::Clause{T}\n"
             "            next = c.next\n"
             "            if (sfindex == 0 || sfindex == cl.owner_no) &&\n"
             "                (!fromfile || cl.line_no > 0) &&\n"
             "                (cl.flags & CL_ERASED) == 0\n"
             "                ATOMIC_OR(cl, Val(:flags), CL_ERASED)\n"
             "                cl.generation_erased = update\n"
             "                setLastErased(def, update)\n"
             "                deleted += 1\n"
             "                memory += 8 * (sizeofClause(length(cl.codes)) + SIZEOF_CREF_CLAUSE)\n"
             "                def.impl_clauses.erased_clauses += 1\n"
             "                MEMORY_RELEASE()                        # see setLastErased()\n"
             "                def.impl_clauses.number_of_clauses -= 0x00000001\n"
             "                if (cl.flags & UNIT_CLAUSE) == 0\n"
             "                    def.impl_clauses.number_of_rules -= 0x00000001\n"
             "                end\n"
             "                deleteActiveClauseFromIndexes!(gd, def, cl)\n"
             "            end\n"
             "            c = next\n"
             "        end\n"
             "        if deleted > 0 && (def.flags & (P_DYNAMIC | P_LOCKED_SUPERVISOR)) == 0\n"
             "            freeCodesDefinition!(gd, def, true)         # see (*)\n"
             "        end\n"
             "        @atomic :release gd._generation = update        # MEMORY_RELEASE(); GD->_generation = update\n"
             "    finally\n"
             "        PL_UNLOCK(gd, L_GENERATION)\n"
         ),
         new=(
             "    nothing\n"
             "    try\n"
             "        update = global_generation(gd) + 1\n"
             "        c = def.impl_clauses.first_clause\n"
             "        while c !== nothing\n"
             "            cl = c.clause::Clause{T}\n"
             "            next = c.next\n"
             "            if (sfindex == 0 || sfindex == cl.owner_no) &&\n"
             "                (!fromfile || cl.line_no > 0) &&\n"
             "                (cl.flags & CL_ERASED) == 0\n"
             "                ATOMIC_OR(cl, Val(:flags), CL_ERASED)\n"
             "                cl.generation_erased = update\n"
             "                setLastErased(def, update)\n"
             "                deleted += 1\n"
             "                memory += 8 * (sizeofClause(length(cl.codes)) + SIZEOF_CREF_CLAUSE)\n"
             "                def.impl_clauses.erased_clauses += 1\n"
             "                MEMORY_RELEASE()                        # see setLastErased()\n"
             "                def.impl_clauses.number_of_clauses -= 0x00000001\n"
             "                if (cl.flags & UNIT_CLAUSE) == 0\n"
             "                    def.impl_clauses.number_of_rules -= 0x00000001\n"
             "                end\n"
             "                deleteActiveClauseFromIndexes!(gd, def, cl)\n"
             "            end\n"
             "            c = next\n"
             "        end\n"
             "        if deleted > 0 && (def.flags & (P_DYNAMIC | P_LOCKED_SUPERVISOR)) == 0\n"
             "            freeCodesDefinition!(gd, def, true)         # see (*)\n"
             "        end\n"
             "        @atomic :release gd._generation = update        # MEMORY_RELEASE(); GD->_generation = update\n"
             "    finally\n"
             "        nothing\n"
         )),
    dict(id='S13GENL-G6 transaction_commit takes no L_GENERATION (pl-transaction.c:308-343) (aimed by ls14: the hold count; ls15: the stale generation)',
         file=PT, targets=GN,
         old='        PL_LOCK(gd, L_GENERATION)\n'
             '        gen_commit = gen_t(0)\n'
             '        try\n'
             '            gen_commit = global_generation(gd) + 1\n'
             '            for (cl, lgen) in clauses\n'
             '                if IS_ASSERT_GEN(lgen)\n'
             '                    if (cl.flags & CL_ERASED) == 0\n'
             '                        cl.generation_erased = GEN_MAX\n'
             '                        MEMORY_RELEASE()\n'
             '                        cl.generation_created = gen_commit\n'
             '                    else\n'
             '                        cl.generation_erased = GEN_TR_ASSERT_ERASE\n'
             '                        MEMORY_RELEASE()\n'
             '                        cl.generation_created = GEN_TR_ASSERT_ERASE\n'
             '                    end\n'
             '                else\n'
             '                    retract_clause_gen(cl, gen_commit)\n'
             '                end\n'
             '            end\n'
             '            @atomic :release gd._generation = gen_commit\n'
             '        finally\n'
             '            PL_UNLOCK(gd, L_GENERATION)\n'
             '        end\n',
         new='        nothing\n'
             '        gen_commit = gen_t(0)\n'
             '        try\n'
             '            gen_commit = global_generation(gd) + 1\n'
             '            for (cl, lgen) in clauses\n'
             '                if IS_ASSERT_GEN(lgen)\n'
             '                    if (cl.flags & CL_ERASED) == 0\n'
             '                        cl.generation_erased = GEN_MAX\n'
             '                        MEMORY_RELEASE()\n'
             '                        cl.generation_created = gen_commit\n'
             '                    else\n'
             '                        cl.generation_erased = GEN_TR_ASSERT_ERASE\n'
             '                        MEMORY_RELEASE()\n'
             '                        cl.generation_created = GEN_TR_ASSERT_ERASE\n'
             '                    end\n'
             '                else\n'
             '                    retract_clause_gen(cl, gen_commit)\n'
             '                end\n'
             '            end\n'
             '            @atomic :release gd._generation = gen_commit\n'
             '        finally\n'
             '            nothing\n'
             '        end\n'),
    dict(id='S13GENL-G7 reconsultFinalizePredicate takes no L_GENERATION (pl-proc.c:1922-1948) (aimed by ls17: the hold count; the stale generation)',
         file=P, targets=GN,
         old=(
             "            PL_LOCK(gd, L_GENERATION)\n"
             "            try\n"
             "                update = global_generation(gd) + gen_t(1)\n"
             "                cref = def.impl_clauses.first_clause\n"
             "                while cref !== nothing\n"
             "                    cl = cref.clause::Clause{T}\n"
             "\n"
             "                    if cl.generation_erased == rl.reload_gen && (cl.flags & CL_ERASED) == 0\n"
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
             "                        end\n"
             "                        deleteActiveClauseFromIndexes!(gd, def, cl)\n"
             "                        clearBreakPointsClause(gd, ld, cl)  # (void)rc\n"
             "                    elseif cl.generation_created == rl.reload_gen\n"
             "                        cl.generation_created = update\n"
             "                        added += 1\n"
             "                    end\n"
             "                    cref = cref.next\n"
             "                end\n"
             "                if deleted != 0 && (def.flags & (P_DYNAMIC | P_LOCKED_SUPERVISOR)) == 0\n"
             "                    freeCodesDefinition!(gd, def, true)     # see removeClausesPredicate!\n"
             "                end\n"
             "                @atomic :release gd._generation = update    # MEMORY_RELEASE(); GD->_generation = update\n"
             "            finally\n"
             "                PL_UNLOCK(gd, L_GENERATION)\n"
         ),
         new=(
             "            nothing\n"
             "            try\n"
             "                update = global_generation(gd) + gen_t(1)\n"
             "                cref = def.impl_clauses.first_clause\n"
             "                while cref !== nothing\n"
             "                    cl = cref.clause::Clause{T}\n"
             "\n"
             "                    if cl.generation_erased == rl.reload_gen && (cl.flags & CL_ERASED) == 0\n"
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
             "                        end\n"
             "                        deleteActiveClauseFromIndexes!(gd, def, cl)\n"
             "                        clearBreakPointsClause(gd, ld, cl)  # (void)rc\n"
             "                    elseif cl.generation_created == rl.reload_gen\n"
             "                        cl.generation_created = update\n"
             "                        added += 1\n"
             "                    end\n"
             "                    cref = cref.next\n"
             "                end\n"
             "                if deleted != 0 && (def.flags & (P_DYNAMIC | P_LOCKED_SUPERVISOR)) == 0\n"
             "                    freeCodesDefinition!(gd, def, true)     # see removeClausesPredicate!\n"
             "                end\n"
             "                @atomic :release gd._generation = update    # MEMORY_RELEASE(); GD->_generation = update\n"
             "            finally\n"
             "                nothing\n"
         )),
    dict(id='S13GENL-A1 raiseSignal swaps in ALERT_SIGNAL alone: the bits it found are lost (aimed by ls19: ALERT_DEPTHLIMIT gone after the raise; ls18: the kept count)',
         file=WM, targets=AL,
         old='            (@atomicreplace ld.alerted alerted => alerted | ALERT_SIGNAL).success && break\n',
         new='            (@atomicreplace ld.alerted alerted => ALERT_SIGNAL).success && break\n'),
    dict(id='S13GENL-A2 updateAlerted stores nothing (the swap is gone, the loop ends) (aimed by ls19: the bits stay after the clears; ls18: the cleared count)',
         file=WM, targets=AL,
         old='        (@atomicreplace ld.alerted old => mask).success && break   # seq_cst both ways (pl-inline.h:199-201)\n',
         new='        break\n'),
    dict(id='S13GENL-A3 updateAlerted keeps the bits it found (old | mask): a cleared signal stays (aimed by ls19, ls18: the cleared count)',
         file=WM, targets=AL,
         old='        (@atomicreplace ld.alerted old => mask).success && break   # seq_cst both ways (pl-inline.h:199-201)\n',
         new='        (@atomicreplace ld.alerted old => old | mask).success && break   # seq_cst both ways (pl-inline.h:199-201)\n'),
]
