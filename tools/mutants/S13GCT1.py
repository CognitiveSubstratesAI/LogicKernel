"""Mutants of S13GCT1 (predicate locking): a lock place without its lock, and the compare-and-swap of clause GC.

No row for the lock places no single process can tell apart: cleanDefinition around cleanClauseIndexes! (the unlink before it already waits),
hashDefinition! and set_candidate_indexes! (they need an index in the making), and the L_TABLE places of the dirty table (their race is
two tasks inside a `Dict`).
"""

T = "test/core_lang/test_s13gct1_swipl.jl"
TARGETS = [T]
P = "src/pl-proc.jl"
S = "src/pl-supervisor.jl"

MUTANTS = [
    dict(id="S13GCT1-L1 setDynamicDefinition! takes no lock (KILL s13 dynamic)", file=P, targets=TARGETS,
         old='''    PL_LOCK(gd, L_PREDICATE)
    try
        ld === nothing && return _setDynamicDefinition!(gd, def, isdyn)
        return setDynamicDefinition_unlocked!(gd, ld, def, isdyn)
    finally
        PL_UNLOCK(gd, L_PREDICATE)
''',
         new='''    nothing
    try
        ld === nothing && return _setDynamicDefinition!(gd, def, isdyn)
        return setDynamicDefinition_unlocked!(gd, ld, def, isdyn)
    finally
        nothing
'''),
    dict(id="S13GCT1-L2 assertDefinition links the clause without the lock (KILL s13 assert)", file=P, targets=TARGETS,
         old=(
             "    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:1426-1463)\n"
             "    if ld !== nothing && (def.flags & P_THREAD_LOCAL) != 0                  # See (********)\n"
             "        PL_UNLOCK(gd, L_PREDICATE)\n"
             "        freeClause!(gd, clause, ld)\n"
             "        PL_error(\n"
             "            ld, ERR_MODIFY_THREAD_LOCAL_PROC, def, \"predicate became thread-local\"\n"
             "        )\n"
             "        return nothing\n"
             "    end\n"
             "    if ld !== nothing && proc !== nothing && def !== proc.definition &&     # See (*****)\n"
             "        (def.flags & P_LOCALISED) == 0\n"
             "        PL_UNLOCK(gd, L_PREDICATE)\n"
             "        freeClause!(gd, clause, ld)\n"
             "        PL_error(\n"
             "            ld, ERR_PERMISSION_PROC, mk_sym(T, :redefine), mk_sym(T, :imported_procedure),\n"
             "            proc\n"
             "        )\n"
             "        return nothing\n"
             "    end\n"
             "    try\n"
             "        cl = def.impl_clauses\n"
             "        if ld !== nothing && (flags & AD_DYNAMIC) != 0 && (def.flags & P_DYNAMIC) == 0 &&\n"
             "            cl.number_of_clauses == 0                   # See (****)\n"
             "            setDynamicDefinition_unlocked!(gd, ld, def, true)\n"
             "        end\n"
             "        proc !== nothing && (@atomic proc.flags) & PROC_PINNED == 0 &&\n"
             "            unvolatileProcedure(proc)\n"
             "        waitIndexFills(gd, def)\n"
             "        if cl.last_clause === nothing\n"
             "            cl.last_clause = cref\n"
             "            STORE_RELEASE(cl, Val(:first_clause), cref)     # SYNC: 11.1.0 128d85acd\n"
             "        elseif where_ === CL_START || where_ === cl.first_clause\n"
             "            cref.next = cl.first_clause\n"
             "            STORE_RELEASE(cl, Val(:first_clause), cref)\n"
             "        elseif where_ === CL_END\n"
             "            last = cl.last_clause::ClauseRef{T}\n"
             "            STORE_RELEASE(last, Val(:next), cref)\n"
             "            cl.last_clause = cref\n"
             "        else                                # insert before\n"
             "            cr = cl.first_clause\n"
             "            while cr !== nothing\n"
             "                if cr.next === where_\n"
             "                    cref.next = where_::ClauseRef{T}\n"
             "                    STORE_RELEASE(cr, Val(:next), cref)\n"
             "                    break\n"
             "                end\n"
             "                cr = cr.next\n"
             "            end\n"
             "            @assert cr !== nothing\n"
             "        end\n"
             "        cl.number_of_clauses += 1\n"
             "        if (clause.flags & UNIT_CLAUSE) == 0\n"
             "            cl.number_of_rules += 1\n"
             "        end\n"
             "        (def.flags & P_DIRTYREG) != 0 && ATOMIC_ADD(gd, Val(:clauses_dirty), 1)     # ATOMIC_INC(&GD->clauses.dirty)\n"
             "        if (def.flags & (P_DYNAMIC | P_LOCKED_SUPERVISOR)) == 0     # see (*) above\n"
             "            freeCodesDefinition!(gd, def, true)\n"
             "        end\n"
             "        addClauseToIndexes!(gd, def, clause, where_)\n"
             "    finally\n"
             "        PL_UNLOCK(gd, L_PREDICATE)\n"
         ),
         new=(
             "    nothing                            # LOCKDEF(def) (pl-proc.c:1426-1463)\n"
             "    if ld !== nothing && (def.flags & P_THREAD_LOCAL) != 0                  # See (********)\n"
             "        nothing\n"
             "        freeClause!(gd, clause, ld)\n"
             "        PL_error(\n"
             "            ld, ERR_MODIFY_THREAD_LOCAL_PROC, def, \"predicate became thread-local\"\n"
             "        )\n"
             "        return nothing\n"
             "    end\n"
             "    if ld !== nothing && proc !== nothing && def !== proc.definition &&     # See (*****)\n"
             "        (def.flags & P_LOCALISED) == 0\n"
             "        nothing\n"
             "        freeClause!(gd, clause, ld)\n"
             "        PL_error(\n"
             "            ld, ERR_PERMISSION_PROC, mk_sym(T, :redefine), mk_sym(T, :imported_procedure),\n"
             "            proc\n"
             "        )\n"
             "        return nothing\n"
             "    end\n"
             "    try\n"
             "        cl = def.impl_clauses\n"
             "        if ld !== nothing && (flags & AD_DYNAMIC) != 0 && (def.flags & P_DYNAMIC) == 0 &&\n"
             "            cl.number_of_clauses == 0                   # See (****)\n"
             "            setDynamicDefinition_unlocked!(gd, ld, def, true)\n"
             "        end\n"
             "        proc !== nothing && (@atomic proc.flags) & PROC_PINNED == 0 &&\n"
             "            unvolatileProcedure(proc)\n"
             "        waitIndexFills(gd, def)\n"
             "        if cl.last_clause === nothing\n"
             "            cl.last_clause = cref\n"
             "            STORE_RELEASE(cl, Val(:first_clause), cref)     # SYNC: 11.1.0 128d85acd\n"
             "        elseif where_ === CL_START || where_ === cl.first_clause\n"
             "            cref.next = cl.first_clause\n"
             "            STORE_RELEASE(cl, Val(:first_clause), cref)\n"
             "        elseif where_ === CL_END\n"
             "            last = cl.last_clause::ClauseRef{T}\n"
             "            STORE_RELEASE(last, Val(:next), cref)\n"
             "            cl.last_clause = cref\n"
             "        else                                # insert before\n"
             "            cr = cl.first_clause\n"
             "            while cr !== nothing\n"
             "                if cr.next === where_\n"
             "                    cref.next = where_::ClauseRef{T}\n"
             "                    STORE_RELEASE(cr, Val(:next), cref)\n"
             "                    break\n"
             "                end\n"
             "                cr = cr.next\n"
             "            end\n"
             "            @assert cr !== nothing\n"
             "        end\n"
             "        cl.number_of_clauses += 1\n"
             "        if (clause.flags & UNIT_CLAUSE) == 0\n"
             "            cl.number_of_rules += 1\n"
             "        end\n"
             "        (def.flags & P_DIRTYREG) != 0 && ATOMIC_ADD(gd, Val(:clauses_dirty), 1)     # ATOMIC_INC(&GD->clauses.dirty)\n"
             "        if (def.flags & (P_DYNAMIC | P_LOCKED_SUPERVISOR)) == 0     # see (*) above\n"
             "            freeCodesDefinition!(gd, def, true)\n"
             "        end\n"
             "        addClauseToIndexes!(gd, def, clause, where_)\n"
             "    finally\n"
             "        nothing\n"
         )),
    dict(id="S13GCT1-L3 retract_clause! erases without the lock (KILL s13 retract)", file=P, targets=TARGETS,
         old=(
             "    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:1673-1687)\n"
             "    try\n"
             "        if (clause.flags & CL_ERASED) != 0\n"
             "            return false\n"
             "        end\n"
             "        waitIndexFills(gd, def)\n"
             "        ATOMIC_OR(clause, Val(:flags), CL_ERASED)\n"
             "        setLastErased(def, clause.generation_erased)\n"
             '        deleteActiveClauseFromIndexes!(gd, def, clause)        # just updates "dirtyness"\n'
             "        def.impl_clauses.erased_clauses += 1\n"
             "        MEMORY_RELEASE()                                # see setLastErased()\n"
             "        def.impl_clauses.number_of_clauses -= 0x00000001\n"
             "        if (clause.flags & UNIT_CLAUSE) == 0\n"
             "            def.impl_clauses.number_of_rules -= 0x00000001\n"
             "        end\n"
             "    finally\n"
             "        PL_UNLOCK(gd, L_PREDICATE)\n"
         ),
         new=(
             "    nothing                            # LOCKDEF(def) (pl-proc.c:1673-1687)\n"
             "    try\n"
             "        if (clause.flags & CL_ERASED) != 0\n"
             "            return false\n"
             "        end\n"
             "        waitIndexFills(gd, def)\n"
             "        ATOMIC_OR(clause, Val(:flags), CL_ERASED)\n"
             "        setLastErased(def, clause.generation_erased)\n"
             '        deleteActiveClauseFromIndexes!(gd, def, clause)        # just updates "dirtyness"\n'
             "        def.impl_clauses.erased_clauses += 1\n"
             "        MEMORY_RELEASE()                                # see setLastErased()\n"
             "        def.impl_clauses.number_of_clauses -= 0x00000001\n"
             "        if (clause.flags & UNIT_CLAUSE) == 0\n"
             "            def.impl_clauses.number_of_rules -= 0x00000001\n"
             "        end\n"
             "    finally\n"
             "        nothing\n"
         )),
    dict(id="S13GCT1-L4 cleanDefinition! unlinks a clause without the lock (KILL s13 clean)", file=P, targets=TARGETS,
         old='                gd === nothing || PL_LOCK(gd, L_PREDICATE)\n                try\n                    prev = find_prev(def, prev, cref)\n                    if prev === nothing\n                        def.impl_clauses.first_clause = cref.next\n                        if cref.next === nothing\n                            def.impl_clauses.last_clause = nothing\n                        end\n                    else\n                        prev.next = cref.next\n                        if cref.next === nothing\n                            def.impl_clauses.last_clause = prev\n                        end\n                    end\n                    removed += 1\n                    def.impl_clauses.erased_clauses -= 1\n                    if (cl.flags & CL_DEF_REF) == 0 &&  # see (*)\n                        cl.predicate === def &&\n                        (def.flags & P_LOCALISED) == 0 &&\n                        LOAD_SEQ_CST(def, Val(:clause_refs)) > 0\n                        ATOMIC_ADD(def, Val(:clause_refs), 1)\n                        ATOMIC_OR(cl, Val(:flags), CL_DEF_REF)\n                    end\n                finally\n                    gd === nothing || PL_UNLOCK(gd, L_PREDICATE)\n',
         new='''                gd === nothing || nothing
                try
                    prev = find_prev(def, prev, cref)
                    if prev === nothing
                        def.impl_clauses.first_clause = cref.next
                        if cref.next === nothing
                            def.impl_clauses.last_clause = nothing
                        end
                    else
                        prev.next = cref.next
                        if cref.next === nothing
                            def.impl_clauses.last_clause = prev
                        end
                    end
                    removed += 1
                    def.impl_clauses.erased_clauses -= 1
                    if (cl.flags & CL_DEF_REF) == 0 &&  # see (*)
                        cl.predicate === def &&
                        (def.flags & P_LOCALISED) == 0 &&
                        LOAD_SEQ_CST(def, Val(:clause_refs)) > 0
                        ATOMIC_ADD(def, Val(:clause_refs), 1)
                        ATOMIC_OR(cl, Val(:flags), CL_DEF_REF)
                    end
                finally
                    gd === nothing || nothing
'''),
    dict(id="S13GCT1-L5 maybeUnregisterDirtyDefinition! unregisters without the lock (KILL s13 unregister)", file=P, targets=TARGETS,
         old=(
             "        PL_LOCK(gd, L_PREDICATE)                        # see (*): a race with removeClausesPredicate\n"
             "        try\n"
             "            if (def.flags & P_DIRTYREG) != 0 && def.impl_clauses.erased_clauses == 0 &&\n"
             "                ((def.flags & P_DYNAMIC) != 0 || no_older_goal(def, ddi))\n"
             "                unregisterDirtyDefinition!(gd, def)\n"
             "            end\n"
             "        finally\n"
             "            PL_UNLOCK(gd, L_PREDICATE)\n"
         ),
         new=(
             "        nothing                        # see (*): a race with removeClausesPredicate\n"
             "        try\n"
             "            if (def.flags & P_DIRTYREG) != 0 && def.impl_clauses.erased_clauses == 0 &&\n"
             "                ((def.flags & P_DYNAMIC) != 0 || no_older_goal(def, ddi))\n"
             "                unregisterDirtyDefinition!(gd, def)\n"
             "            end\n"
             "        finally\n"
             "            nothing\n"
         )),
    dict(id="S13GCT1-L6 abolishProcedure! takes no lock (KILL s13 abolish)", file=P, targets=TARGETS,
         old=(
             "    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:1523-1551)\n"
             "    try\n"
             "        def = proc.definition                               # another thread may have changed it (SYNC 11.0.4: 4c32dfac5)\n"
             "        if def.module_ != m.index                           # imported predicate; remove link\n"
             "            ndef = newDefinition(def.name, def.arity, m, true)\n"
             "            proc.definition = ndef\n"
             "            ATOMIC_ADD(m, Val(:code_size), SIZEOF_DEFINITION)                # ATOMIC_ADD(&module->code_size, sizeof(*ndef))\n"
             "            resetProcedure!(gd, proc, true)\n"
             "            if unshareDefinition(def) == 0                  # odef: nothing shares the link's old definition any more\n"
             "                lingerDefinition(gd, def)\n"
             "            end\n"
             "        elseif (def.flags & P_FOREIGN) != 0                 # foreign: make normal\n"
             "            def.impl_clauses.first_clause = nothing\n"
             "            def.impl_clauses.last_clause = nothing\n"
             "            def.impl_foreign_function = 0                   # (the union member of `first_clause`)\n"
             "            events = resetProcedure!(gd, proc, true)\n"
             "        elseif (def.flags & P_THREAD_LOCAL) != 0\n"
             "            thread_local_ = true                        # UNLOCKDEF(def), then the error (below)\n"
             "        else                                                # normal Prolog procedure\n"
             "            removeClausesPredicate!(gd, ld, def, 0, false)\n"
             "            _setDynamicDefinition!(gd, def, false, ld) # setDynamicDefinition_unlocked(def, false): the lock is held\n"
             "            events = resetProcedure!(gd, proc, false)\n"
             "        end\n"
             "        thread_local_ || (candidate = abolishedProcedure(gd, proc))     # serialized by LOCKDEF() (SYNC: 11.1.0 ff01f74d8)\n"
             "    finally\n"
             "        PL_UNLOCK(gd, L_PREDICATE)\n"
         ),
         new=(
             "    nothing                            # LOCKDEF(def) (pl-proc.c:1523-1551)\n"
             "    try\n"
             "        def = proc.definition                               # another thread may have changed it (SYNC 11.0.4: 4c32dfac5)\n"
             "        if def.module_ != m.index                           # imported predicate; remove link\n"
             "            ndef = newDefinition(def.name, def.arity, m, true)\n"
             "            proc.definition = ndef\n"
             "            ATOMIC_ADD(m, Val(:code_size), SIZEOF_DEFINITION)                # ATOMIC_ADD(&module->code_size, sizeof(*ndef))\n"
             "            resetProcedure!(gd, proc, true)\n"
             "            if unshareDefinition(def) == 0                  # odef: nothing shares the link's old definition any more\n"
             "                lingerDefinition(gd, def)\n"
             "            end\n"
             "        elseif (def.flags & P_FOREIGN) != 0                 # foreign: make normal\n"
             "            def.impl_clauses.first_clause = nothing\n"
             "            def.impl_clauses.last_clause = nothing\n"
             "            def.impl_foreign_function = 0                   # (the union member of `first_clause`)\n"
             "            events = resetProcedure!(gd, proc, true)\n"
             "        elseif (def.flags & P_THREAD_LOCAL) != 0\n"
             "            thread_local_ = true                        # UNLOCKDEF(def), then the error (below)\n"
             "        else                                                # normal Prolog procedure\n"
             "            removeClausesPredicate!(gd, ld, def, 0, false)\n"
             "            _setDynamicDefinition!(gd, def, false, ld) # setDynamicDefinition_unlocked(def, false): the lock is held\n"
             "            events = resetProcedure!(gd, proc, false)\n"
             "        end\n"
             "        thread_local_ || (candidate = abolishedProcedure(gd, proc))     # serialized by LOCKDEF() (SYNC: 11.1.0 ff01f74d8)\n"
             "    finally\n"
             "        nothing\n"
         )),
    dict(id="S13GCT1-L7 setThreadLocalDefinition! takes no lock (KILL s13 thread_local)", file=P, targets=TARGETS,
         old='''    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:3800-3821)
    try
        if (val && (def.flags & P_THREAD_LOCAL) != 0) ||
            (!val && (def.flags & P_THREAD_LOCAL) == 0)
            return true
        end
        if !val                                         # local --> static
            message = "predicate is thread-local"
        elseif def.impl_clauses.first_clause !== nothing && # static --> local
            def.impl_clauses.number_of_clauses > 0
            # ERR_MODIFY_STATIC_PREDICATE, below
        elseif def.impl_clauses.first_clause !== nothing || # see (**)
            def.codes !== def.code_data.virgin              # see (*)
            in_use = true
        else
            def.local_ = new_ldef_vector(T)
            MEMORY_RELEASE()
            set(def, P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL)
            def.codes = def.code_data.thread_local      # def->codes = SUPERVISOR(thread_local)
            def.codes_crefs = supervisor_table(def.codes, ClauseRef{T}[])
            return true
        end
    finally
        PL_UNLOCK(gd, L_PREDICATE)
''',
         new='''    nothing
    try
        if (val && (def.flags & P_THREAD_LOCAL) != 0) ||
            (!val && (def.flags & P_THREAD_LOCAL) == 0)
            return true
        end
        if !val                                         # local --> static
            message = "predicate is thread-local"
        elseif def.impl_clauses.first_clause !== nothing && # static --> local
            def.impl_clauses.number_of_clauses > 0
            # ERR_MODIFY_STATIC_PREDICATE, below
        elseif def.impl_clauses.first_clause !== nothing || # see (**)
            def.codes !== def.code_data.virgin              # see (*)
            in_use = true
        else
            def.local_ = new_ldef_vector(T)
            MEMORY_RELEASE()
            set(def, P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL)
            def.codes = def.code_data.thread_local      # def->codes = SUPERVISOR(thread_local)
            def.codes_crefs = supervisor_table(def.codes, ClauseRef{T}[])
            return true
        end
    finally
        nothing
'''),
    dict(id="S13GCT1-L8 destroyDefinition! deletes the indexes without the lock (KILL s13 destroy)", file=P, targets=TARGETS,
         old=(
             "        PL_LOCK(gd, L_PREDICATE)\n"
             "        try\n"
             "            deleteIndexesDefinition!(def, gd, ld)\n"
             "            removeClausesPredicate!(gd, ld, def, 0, false)\n"
             "        finally\n"
             "            PL_UNLOCK(gd, L_PREDICATE)\n"
         ),
         new=(
             "        nothing\n"
             "        try\n"
             "            deleteIndexesDefinition!(def, gd, ld)\n"
             "            removeClausesPredicate!(gd, ld, def, 0, false)\n"
             "        finally\n"
             "            nothing\n"
         )),
    dict(id="S13GCT1-L9 setSupervisor! installs without the lock (KILL s13 supervisor)", file=S, targets=TARGETS,
         old='''    PL_LOCK(gd, L_PREDICATE)
    try
        old, oldrefs = installed_supervisor(def)

        if equalSupervisors(def.code_data, old, oldrefs, codes, crefs)
            freeSupervisor(gd, def, codes, false)
        else
            reconsiderIndexes!(def)
            _install_supervisor!(gd, def, codes, crefs)
        end
    finally
        PL_UNLOCK(gd, L_PREDICATE)
''',
         new='''    nothing
    try
        old, oldrefs = installed_supervisor(def)

        if equalSupervisors(def.code_data, old, oldrefs, codes, crefs)
            freeSupervisor(gd, def, codes, false)
        else
            reconsiderIndexes!(def)
            _install_supervisor!(gd, def, codes, crefs)
        end
    finally
        nothing
'''),
    dict(id="S13GCT1-L10 setDefaultSupervisor installs without the lock (KILL s13 default supervisor)", file=S, targets=TARGETS,
         old='        PL_LOCK(gd, L_PREDICATE)\n        try\n            old, oldrefs = installed_supervisor(def)\n            codes, crefs = createSupervisor(gd, def)\n            if equalSupervisors(def.code_data, old, oldrefs, codes, crefs)\n                freeSupervisor(gd, def, codes, false, ld)\n                update_primary_index!(gd, def, _reload_generation(gd), gd.clause_index)\n            else\n                reconsiderIndexes!(def)             # clause shape changed; re-decide\n                update_primary_index!(gd, def, _reload_generation(gd), gd.clause_index)\n                _install_supervisor!(gd, def, codes, crefs, ld)\n            end\n        finally\n            PL_UNLOCK(gd, L_PREDICATE)\n',
         new='        nothing\n        try\n            old, oldrefs = installed_supervisor(def)\n            codes, crefs = createSupervisor(gd, def)\n            if equalSupervisors(def.code_data, old, oldrefs, codes, crefs)\n                freeSupervisor(gd, def, codes, false, ld)\n                update_primary_index!(gd, def, _reload_generation(gd), gd.clause_index)\n            else\n                reconsiderIndexes!(def)             # clause shape changed; re-decide\n                update_primary_index!(gd, def, _reload_generation(gd), gd.clause_index)\n                _install_supervisor!(gd, def, codes, crefs, ld)\n            end\n        finally\n            nothing\n'),
    dict(id="S13GCT1-C1 a second caller of a running clause GC collects too: no compare-and-swap (KILL s13 cgc_active)", file=P, targets=TARGETS,
         old='''        (@atomicreplace gd.clauses_cgc_active false => true).success    # COMPARE_AND_SWAP_INT(&…cgc_active, false, true)
''',
         new='''        true                                                            # COMPARE_AND_SWAP_INT(&…cgc_active, false, true)
'''),
    dict(id="S13GCT1-L11 primary_index updates the index without the lock (KILL s13 pi lock)", file=P, targets=TARGETS,
         old='''            PL_LOCK(gd, L_PREDICATE)                    # LOCKDEF(def) (pl-proc.c:3726-3728)
            try
                update_primary_index!(gd, def, ld.reload_generation, gd.clause_index)
            finally
                PL_UNLOCK(gd, L_PREDICATE)
''',
         new='''            nothing
            try
                update_primary_index!(gd, def, ld.reload_generation, gd.clause_index)
            finally
                nothing
'''),
]
