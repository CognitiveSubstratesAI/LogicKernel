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
         old='''    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:1426-1463)
    try
        cl = def.impl_clauses
        if cl.last_clause === nothing
            cl.first_clause = cl.last_clause = cref
        elseif where_ === CL_START || where_ === cl.first_clause
            cref.next = cl.first_clause
            cl.first_clause = cref
        elseif where_ === CL_END
            last = cl.last_clause::ClauseRef{T}
            last.next = cref
            cl.last_clause = cref
        else                                # insert before
            cr = cl.first_clause
            while cr !== nothing
                if cr.next === where_
                    cref.next = where_::ClauseRef{T}
                    cr.next = cref
                    break
                end
                cr = cr.next
            end
            @assert cr !== nothing
        end
        cl.number_of_clauses += 1
        if (clause.flags & UNIT_CLAUSE) == 0
            cl.number_of_rules += 1
        end
        (def.flags & P_DIRTYREG) != 0 && ATOMIC_ADD(gd, Val(:clauses_dirty), 1)     # ATOMIC_INC(&GD->clauses.dirty)
        ATOMIC_ADD(gd, Val(:statistics_codes), length(clause.codes))    # GD->statistics.codes: see considerClauseGC! (1)
        if (def.flags & (P_DYNAMIC | P_LOCKED_SUPERVISOR)) == 0     # see (*) above
            freeCodesDefinition!(gd, def, true)
        end
        addClauseToIndexes!(gd, def, clause, where_)
    finally
        PL_UNLOCK(gd, L_PREDICATE)
''',
         new='''    nothing
    try
        cl = def.impl_clauses
        if cl.last_clause === nothing
            cl.first_clause = cl.last_clause = cref
        elseif where_ === CL_START || where_ === cl.first_clause
            cref.next = cl.first_clause
            cl.first_clause = cref
        elseif where_ === CL_END
            last = cl.last_clause::ClauseRef{T}
            last.next = cref
            cl.last_clause = cref
        else                                # insert before
            cr = cl.first_clause
            while cr !== nothing
                if cr.next === where_
                    cref.next = where_::ClauseRef{T}
                    cr.next = cref
                    break
                end
                cr = cr.next
            end
            @assert cr !== nothing
        end
        cl.number_of_clauses += 1
        if (clause.flags & UNIT_CLAUSE) == 0
            cl.number_of_rules += 1
        end
        (def.flags & P_DIRTYREG) != 0 && ATOMIC_ADD(gd, Val(:clauses_dirty), 1)     # ATOMIC_INC(&GD->clauses.dirty)
        ATOMIC_ADD(gd, Val(:statistics_codes), length(clause.codes))    # GD->statistics.codes: see considerClauseGC! (1)
        if (def.flags & (P_DYNAMIC | P_LOCKED_SUPERVISOR)) == 0     # see (*) above
            freeCodesDefinition!(gd, def, true)
        end
        addClauseToIndexes!(gd, def, clause, where_)
    finally
        nothing
'''),
    dict(id="S13GCT1-L3 retract_clause! erases without the lock (KILL s13 retract)", file=P, targets=TARGETS,
         old='''    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:1673-1687)
    try
        if (clause.flags & CL_ERASED) != 0
            return false
        end
        clause.flags |= CL_ERASED
        deleteActiveClauseFromIndexes!(gd, def, clause)        # just updates "dirtyness"
        def.impl_clauses.number_of_clauses -= 0x00000001
        def.impl_clauses.erased_clauses += 1
        if (clause.flags & UNIT_CLAUSE) == 0
            def.impl_clauses.number_of_rules -= 0x00000001
        end
    finally
        PL_UNLOCK(gd, L_PREDICATE)
''',
         new='''    nothing
    try
        if (clause.flags & CL_ERASED) != 0
            return false
        end
        clause.flags |= CL_ERASED
        deleteActiveClauseFromIndexes!(gd, def, clause)        # just updates "dirtyness"
        def.impl_clauses.number_of_clauses -= 0x00000001
        def.impl_clauses.erased_clauses += 1
        if (clause.flags & UNIT_CLAUSE) == 0
            def.impl_clauses.number_of_rules -= 0x00000001
        end
    finally
        nothing
'''),
    dict(id="S13GCT1-L4 cleanDefinition! unlinks a clause without the lock (KILL s13 clean)", file=P, targets=TARGETS,
         old='                gd === nothing || PL_LOCK(gd, L_PREDICATE)\n                try\n                    prev = find_prev(def, prev, cref)\n                    if prev === nothing\n                        def.impl_clauses.first_clause = cref.next\n                        if cref.next === nothing\n                            def.impl_clauses.last_clause = nothing\n                        end\n                    else\n                        prev.next = cref.next\n                        if cref.next === nothing\n                            def.impl_clauses.last_clause = prev\n                        end\n                    end\n                    removed += 1\n                    def.impl_clauses.erased_clauses -= 1\n                    if gd !== nothing                   # release_clause, unallocClause: see considerClauseGC! (1)\n                        ncodes = length(cl.codes)\n                        ATOMIC_SUB(\n                            gd,\n                            Val(:clauses_erased_size),\n                            8 * (sizeofClause(ncodes) + SIZEOF_CREF_CLAUSE)\n                        )\n                        ATOMIC_SUB(gd, Val(:statistics_codes), ncodes)\n                    end\n                finally\n                    gd === nothing || PL_UNLOCK(gd, L_PREDICATE)\n',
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
                    if gd !== nothing                   # release_clause, unallocClause: see considerClauseGC! (1)
                        ncodes = length(cl.codes)
                        ATOMIC_SUB(gd, Val(:clauses_erased_size), 8 * (sizeofClause(ncodes) + SIZEOF_CREF_CLAUSE))
                        ATOMIC_SUB(gd, Val(:statistics_codes), ncodes)
                    end
                finally
                    gd === nothing || nothing
'''),
    dict(id="S13GCT1-L5 maybeUnregisterDirtyDefinition! unregisters without the lock (KILL s13 unregister)", file=P, targets=TARGETS,
         old='''        PL_LOCK(gd, L_PREDICATE)                        # see (*): a race with removeClausesPredicate
        try
            if (def.flags & P_DIRTYREG) != 0 && def.impl_clauses.erased_clauses == 0
                unregisterDirtyDefinition!(gd, def)
            end
        finally
            PL_UNLOCK(gd, L_PREDICATE)
''',
         new='''        nothing
        try
            if (def.flags & P_DIRTYREG) != 0 && def.impl_clauses.erased_clauses == 0
                unregisterDirtyDefinition!(gd, def)
            end
        finally
            nothing
'''),
    dict(id="S13GCT1-L6 abolishProcedure! takes no lock (KILL s13 abolish)", file=P, targets=TARGETS,
         old='''    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:1523-1551)
    try
        if def.module_ != m.index                           # imported predicate; remove link
            ndef = newDefinition(def.name, def.arity, m)
            proc.definition = ndef
            ATOMIC_ADD(m, Val(:code_size), SIZEOF_DEFINITION)                # ATOMIC_ADD(&module->code_size, sizeof(*ndef))
            resetProcedure!(gd, proc, true)
            if unshareDefinition(def) == 0                  # odef: nothing shares the link's old definition any more
                lingerDefinition(gd, def)
            end
        elseif (def.flags & P_FOREIGN) != 0                 # foreign: make normal
            def.impl_clauses.first_clause = nothing
            def.impl_clauses.last_clause = nothing
            def.impl_foreign_function = 0                   # (the union member of `first_clause`)
            resetProcedure!(gd, proc, true)
        elseif (def.flags & P_THREAD_LOCAL) != 0
            thread_local_ = true                        # UNLOCKDEF(def), then the error (below)
        else                                                # normal Prolog procedure
            removeClausesPredicate!(gd, ld, def, 0, false)
            _setDynamicDefinition!(gd, def, false)     # setDynamicDefinition_unlocked(def, false): the lock is held
            resetProcedure!(gd, proc, false)
        end
    finally
        PL_UNLOCK(gd, L_PREDICATE)
''',
         new='''    nothing
    try
        if def.module_ != m.index                           # imported predicate; remove link
            ndef = newDefinition(def.name, def.arity, m)
            proc.definition = ndef
            ATOMIC_ADD(m, Val(:code_size), SIZEOF_DEFINITION)                # ATOMIC_ADD(&module->code_size, sizeof(*ndef))
            resetProcedure!(gd, proc, true)
            if unshareDefinition(def) == 0                  # odef: nothing shares the link's old definition any more
                lingerDefinition(gd, def)
            end
        elseif (def.flags & P_FOREIGN) != 0                 # foreign: make normal
            def.impl_clauses.first_clause = nothing
            def.impl_clauses.last_clause = nothing
            def.impl_foreign_function = 0                   # (the union member of `first_clause`)
            resetProcedure!(gd, proc, true)
        elseif (def.flags & P_THREAD_LOCAL) != 0
            thread_local_ = true                        # UNLOCKDEF(def), then the error (below)
        else                                                # normal Prolog procedure
            removeClausesPredicate!(gd, ld, def, 0, false)
            _setDynamicDefinition!(gd, def, false)     # setDynamicDefinition_unlocked(def, false): the lock is held
            resetProcedure!(gd, proc, false)
        end
    finally
        nothing
'''),
    dict(id="S13GCT1-L7 setThreadLocalDefinition! takes no lock (KILL s13 thread_local)", file=P, targets=TARGETS,
         old='''    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:3800-3821)
    try
        if (val && (def.flags & P_THREAD_LOCAL) != 0) ||
            (!val && (def.flags & P_THREAD_LOCAL) == 0)
            return true
        end
        if !val                                         # local --> static
            message = "predicate is thread-local"
        elseif def.impl_clauses.first_clause === nothing    # static --> local
            def.local_ = new_ldef_vector(T)
            set(def, P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL)
            def.codes = def.code_data.thread_local      # def->codes = SUPERVISOR(thread_local)
            def.codes_crefs = ClauseRef{T}[]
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
        elseif def.impl_clauses.first_clause === nothing    # static --> local
            def.local_ = new_ldef_vector(T)
            set(def, P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL)
            def.codes = def.code_data.thread_local      # def->codes = SUPERVISOR(thread_local)
            def.codes_crefs = ClauseRef{T}[]
            return true
        end
    finally
        nothing
'''),
    dict(id="S13GCT1-L8 destroyDefinition! deletes the indexes without the lock (KILL s13 destroy)", file=P, targets=TARGETS,
         old='''        PL_LOCK(gd, L_PREDICATE)
        try
            deleteIndexes!(def, def.impl_clauses, true, gd)    # deleteIndexesDefinition(def)
            gd.halt_cleaning == CLN_DATA || removeClausesPredicate!(gd, def, 0, false)
        finally
            PL_UNLOCK(gd, L_PREDICATE)
''',
         new='''        nothing
        try
            deleteIndexes!(def, def.impl_clauses, true, gd)    # deleteIndexesDefinition(def)
            gd.halt_cleaning == CLN_DATA || removeClausesPredicate!(gd, def, 0, false)
        finally
            nothing
'''),
    dict(id="S13GCT1-L9 setSupervisor! installs without the lock (KILL s13 supervisor)", file=S, targets=TARGETS,
         old='''    PL_LOCK(gd, L_PREDICATE)
    try
        old, oldrefs = def.codes, def.codes_crefs

        if equalSupervisors(def.code_data, old, oldrefs, codes, crefs)
            freeSupervisor(def, codes, false)
        else
            reconsiderIndexes!(def)
            def.codes = codes
            def.codes_crefs = crefs
            freeSupervisor(def, old, true)
        end
    finally
        PL_UNLOCK(gd, L_PREDICATE)
''',
         new='''    nothing
    try
        old, oldrefs = def.codes, def.codes_crefs

        if equalSupervisors(def.code_data, old, oldrefs, codes, crefs)
            freeSupervisor(def, codes, false)
        else
            reconsiderIndexes!(def)
            def.codes = codes
            def.codes_crefs = crefs
            freeSupervisor(def, old, true)
        end
    finally
        nothing
'''),
    dict(id="S13GCT1-L10 setDefaultSupervisor installs without the lock (KILL s13 default supervisor)", file=S, targets=TARGETS,
         old='        PL_LOCK(gd, L_PREDICATE)\n        try\n            old, oldrefs = def.codes, def.codes_crefs\n            codes, crefs = createSupervisor(gd, def)\n            if equalSupervisors(def.code_data, old, oldrefs, codes, crefs)\n                freeSupervisor(gd, def, codes, false, ld)\n                update_primary_index!(gd, def, _reload_generation(gd), gd.clause_index)\n            else\n                reconsiderIndexes!(def)             # clause shape changed; re-decide\n                update_primary_index!(gd, def, _reload_generation(gd), gd.clause_index)\n                def.codes_crefs = crefs\n                def.codes = codes\n                freeSupervisor(gd, def, old, true, ld)\n            end\n        finally\n            PL_UNLOCK(gd, L_PREDICATE)\n',
         new='        nothing\n        try\n            old, oldrefs = def.codes, def.codes_crefs\n            codes, crefs = createSupervisor(gd, def)\n            if equalSupervisors(def.code_data, old, oldrefs, codes, crefs)\n                freeSupervisor(gd, def, codes, false, ld)\n                update_primary_index!(gd, def, _reload_generation(gd), gd.clause_index)\n            else\n                reconsiderIndexes!(def)             # clause shape changed; re-decide\n                update_primary_index!(gd, def, _reload_generation(gd), gd.clause_index)\n                def.codes_crefs = crefs\n                def.codes = codes\n                freeSupervisor(gd, def, old, true, ld)\n            end\n        finally\n            nothing\n'),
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
