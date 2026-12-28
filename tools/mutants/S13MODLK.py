# ORIGINAL: S13MODLK's mutant list - a test tool with no twin in swipl-devel.
# The locks of a module (LOCKMODULE, L_OP, L_MODULE, the lock of the export table): one mutant for each lock+unlock pair taken out,
# one for each read that would take a lock, and the types key_order and name_table. Written from the files' text, NOT run.
TARGETS = ["test/core_lang/test_s13modlk_swipl.jl"]
T = TARGETS
MUTANTS = [
    dict(id='S13MODLK-1 importDefinitionModule takes no lock of the module', file='src/pl-proc.jl', targets=T,
         old=(
             "    LOCKMODULE(m)                                      # pl-proc.c:351-377\n"
             "    try\n"
             "        while true                                     # (again: `lookupProcedure` added one between the search and the add)\n"
             "            proc = lookupProcTable(m, key)             # SYNC: 11.1.0 ff01f74d8\n"
             "\n"
             "            if proc === nothing\n"
             "                shareDefinition(def)\n"
             "                nproc = Procedure{T}(def, UInt32(flags) | PROC_PINNED, UInt32(0))\n"
             "                addHTable(m.procedures, key, nproc) === nproc && break\n"
             "                unshareDefinition(def)                 # another thread added one first\n"
             "                continue\n"
             "            end\n"
             "\n"
             "            if proc.definition !== def\n"
             "                if !isDefinedProcedure(gd, proc)\n"
             "                    odef = proc.definition\n"
             "\n"
             "                    shareDefinition(def)\n"
             "                    proc.definition = def\n"
             "                    unshareDefinition(odef) == 0 && lingerDefinition(gd, odef)\n"
             "                else\n"
             "                    defined = true\n"
             "                end\n"
             "            end\n"
             "            break\n"
             "        end\n"
             "    finally\n"
             "        UNLOCKMODULE(m)\n"
         ),
         new=(
             "    try\n"
             "        while true                                     # (again: `lookupProcedure` added one between the search and the add)\n"
             "            proc = lookupProcTable(m, key)             # SYNC: 11.1.0 ff01f74d8\n"
             "\n"
             "            if proc === nothing\n"
             "                shareDefinition(def)\n"
             "                nproc = Procedure{T}(def, UInt32(flags) | PROC_PINNED, UInt32(0))\n"
             "                addHTable(m.procedures, key, nproc) === nproc && break\n"
             "                unshareDefinition(def)                 # another thread added one first\n"
             "                continue\n"
             "            end\n"
             "\n"
             "            if proc.definition !== def\n"
             "                if !isDefinedProcedure(gd, proc)\n"
             "                    odef = proc.definition\n"
             "\n"
             "                    shareDefinition(def)\n"
             "                    proc.definition = def\n"
             "                    unshareDefinition(odef) == 0 && lingerDefinition(gd, odef)\n"
             "                else\n"
             "                    defined = true\n"
             "                end\n"
             "            end\n"
             "            break\n"
             "        end\n"
             "    finally\n"
         )),
    dict(id='S13MODLK-2 autoImport takes no lock of the module', file='src/pl-proc.jl', targets=T,
         old=(
             "    LOCKMODULE(m)                                       # another thread may have done the job for us (pl-proc.c:2903-2929)\n"
             "    try\n"
             "        if proc.definition !== def                          # Nope, we must link the def\n"
             "            odef = proc.definition\n"
             "            PL_LOCK(gd, L_PREDICATE)                        # LOCKDEF(odef): See (*)\n"
             "            try\n"
             "                if proc.definition !== odef || isDefinedProcedure(gd, proc)\n"
             "                    return proc.definition                  # defined concurrently\n"
             "                end\n"
             "                shareDefinition(def)\n"
             "                proc.definition = def\n"
             "            finally\n"
             "                PL_UNLOCK(gd, L_PREDICATE)\n"
             "            end\n"
             "\n"
             "            if unshareDefinition(odef) == 0\n"
             "                PL_LOCK(gd, L_THREAD)\n"
             "                try\n"
             "                    if gd.statistics_threads_created - gd.statistics_threads_finished == 1\n"
             "                        unregisterDirtyDefinition!(gd, odef)    # no other thread can be running odef\n"
             "                        unallocDefinition!(gd, odef, ld)\n"
             "                    else\n"
             "                        lingerDefinition(gd, odef)              # a thread may be running it: leave it to the module\n"
             "                    end\n"
             "                finally\n"
             "                    PL_UNLOCK(gd, L_THREAD)\n"
             "                end\n"
             "            end\n"
             "        end\n"
             "    finally\n"
             "        UNLOCKMODULE(m)\n"
         ),
         new=(
             "    try\n"
             "        if proc.definition !== def                          # Nope, we must link the def\n"
             "            odef = proc.definition\n"
             "            PL_LOCK(gd, L_PREDICATE)                        # LOCKDEF(odef): See (*)\n"
             "            try\n"
             "                if proc.definition !== odef || isDefinedProcedure(gd, proc)\n"
             "                    return proc.definition                  # defined concurrently\n"
             "                end\n"
             "                shareDefinition(def)\n"
             "                proc.definition = def\n"
             "            finally\n"
             "                PL_UNLOCK(gd, L_PREDICATE)\n"
             "            end\n"
             "\n"
             "            if unshareDefinition(odef) == 0\n"
             "                PL_LOCK(gd, L_THREAD)\n"
             "                try\n"
             "                    if gd.statistics_threads_created - gd.statistics_threads_finished == 1\n"
             "                        unregisterDirtyDefinition!(gd, odef)    # no other thread can be running odef\n"
             "                        unallocDefinition!(gd, odef, ld)\n"
             "                    else\n"
             "                        lingerDefinition(gd, odef)              # a thread may be running it: leave it to the module\n"
             "                    end\n"
             "                finally\n"
             "                    PL_UNLOCK(gd, L_THREAD)\n"
             "                end\n"
             "            end\n"
             "        end\n"
             "    finally\n"
         )),
    dict(id='S13MODLK-3 exportProcedure takes no lock of the export table', file='src/pl-modul.jl', targets=T,
         old=(
             '    lock(m.public_.lock)\n'
             '    try\n'
             '        haskey(m.public_, key) || push!(m.public_order, key)\n'
             '        m.public_[key] = proc\n'
             '    finally\n'
             '        unlock(m.public_.lock)\n'),
         new=(
             '    try\n'
             '        haskey(m.public_, key) || push!(m.public_order, key)\n'
             '        m.public_[key] = proc\n'
             '    finally\n')),
    dict(id='S13MODLK-4 fixExportModule takes no lock of the module', file='src/pl-modul.jl', targets=T,
         old=(
             '    LOCKMODULE(m)\n'
             '    try\n'
             '        for proc in values(m.procedures)\n'
             '            if proc.definition === old\n'
             '                shareDefinition(new)\n'
             '                proc.definition = new\n'
             '                if unshareDefinition(old) == 0\n'
             '                    lingerDefinition(gd, old)\n'
             '                end\n'
             '            end\n'
             '        end\n'
             '    finally\n'
             '        UNLOCKMODULE(m)\n'),
         new=(
             '    try\n'
             '        for proc in values(m.procedures)\n'
             '            if proc.definition === old\n'
             '                shareDefinition(new)\n'
             '                proc.definition = new\n'
             '                if unshareDefinition(old) == 0\n'
             '                    lingerDefinition(gd, old)\n'
             '                end\n'
             '            end\n'
             '        end\n'
             '    finally\n')),
    dict(id='S13MODLK-5 fixExport takes no L_MODULE', file='src/pl-modul.jl', targets=T,
         old=(
             "    PL_LOCK(gd, L_MODULE)                               # Otherwise tmp modules may disappear\n"
             "    try\n"
             "        for m in gd.modules\n"
             "            if isPermanentModule(m)\n"
             "                fixExportModule(gd, m, old, new)\n"
             "            else                                        # see module GC\n"
             "                @atomic m.gc_references += UInt32(1)\n"
             "                (@atomic m.gc_flags) & MG_DESTROY == 0 && fixExportModule(gd, m, old, new)\n"
             "                @atomic m.gc_references -= UInt32(1)\n"
             "            end\n"
             "        end\n"
             "    finally\n"
             "        PL_UNLOCK(gd, L_MODULE)\n"
         ),
         new=(
             "    nothing\n"
             "    try\n"
             "        for m in gd.modules\n"
             "            if isPermanentModule(m)\n"
             "                fixExportModule(gd, m, old, new)\n"
             "            else                                        # see module GC\n"
             "                @atomic m.gc_references += UInt32(1)\n"
             "                (@atomic m.gc_flags) & MG_DESTROY == 0 && fixExportModule(gd, m, old, new)\n"
             "                @atomic m.gc_references -= UInt32(1)\n"
             "            end\n"
             "        end\n"
             "    finally\n"
             "        nothing\n"
         )),
    dict(id='S13MODLK-6 import_ takes no lock of the destination', file='src/pl-modul.jl', targets=T,
         old=(
             "        LOCKMODULE(destination)                                 # pl-modul.c:1703-1760\n"
             "        try\n"
             "            old.definition === proc.definition && return true   # already done this!\n"
             "\n"
             "            if !isDefinedProcedure(gd, old)\n"
             "                odef = old.definition\n"
             "                old.definition = proc.definition\n"
             "                shareDefinition(proc.definition)\n"
             "                if unshareDefinition(odef) > 0\n"
             "                    fixup = true                                # delay to avoid a deadlock\n"
             "                else\n"
             "                    lingerDefinition(gd, odef)\n"
             "                end\n"
             "                @atomic old.flags |= pflags | PROC_IMPORTED     # set(old, pflags|PROC_IMPORTED)\n"
             "                linked = true\n"
             "            end\n"
             "            odefm = old.definition.module_                      # (read under the lock, as upstream's two tests below)\n"
             "        finally\n"
             "            UNLOCKMODULE(destination)\n"
         ),
         new=(
             "        nothing\n"
             "        try\n"
             "            old.definition === proc.definition && return true   # already done this!\n"
             "\n"
             "            if !isDefinedProcedure(gd, old)\n"
             "                odef = old.definition\n"
             "                old.definition = proc.definition\n"
             "                shareDefinition(proc.definition)\n"
             "                if unshareDefinition(odef) > 0\n"
             "                    fixup = true                                # delay to avoid a deadlock\n"
             "                else\n"
             "                    lingerDefinition(gd, odef)\n"
             "                end\n"
             "                @atomic old.flags |= pflags | PROC_IMPORTED     # set(old, pflags|PROC_IMPORTED)\n"
             "                linked = true\n"
             "            end\n"
             "            odefm = old.definition.module_                      # (read under the lock, as upstream's two tests below)\n"
             "        finally\n"
             "            nothing\n"
         )),
    dict(id='S13MODLK-7 declareModule takes no L_MODULE', file='src/pl-modul.jl', targets=T,
         old=(
             "    PL_LOCK(gd, L_MODULE)                               # pl-modul.c:1295-1346\n"
             "    try\n"
             "        if class !== nothing                                # if ( class )\n"
             "            module_.class = class\n"
             "        end\n"
             "\n"
             "        if !allow_newfile && module_.file != 0 && module_.file != sf.index\n"
             "            oldfile = module_.file\n"
             "        else\n"
             "            if module_.file != sf.index\n"
             "                module_.file = sf.index\n"
             "                addModuleSourceFile(sf, module_)\n"
             "            end\n"
             "            module_.line_no = line\n"
             "            ld.modules_source = module_.index\n"
             "\n"
             "            if sf.reload !== nothing\n"
             "                registerReloadModule(sf, module_)\n"
             "            else\n"
             "                for (pname, proc) in module_.procedures\n"
             "                    # SYNC: 11.1.0 ff01f74d8\n"
             "                    (\n"
             "                        isVolatileProcedure(proc) ||\n"
             "                        !acquireTableProcedure(module_, pname, proc)\n"
             "                    ) && continue\n"
             "                    def = proc.definition\n"
             "\n"
             "                    if (def.flags & (P_DYNAMIC | P_MULTIFILE | P_FOREIGN)) == 0\n"
             "                        if def.module_ == module_.index &&\n"
             "                            hasClausesDefinition(gd, def) !== nothing\n"
             "                            if rdef == 0\n"
             "                                rdef = PL_new_term_ref(ld)\n"
             "                                rtail = PL_copy_term_ref(ld, rdef)\n"
             "                                tmp = PL_new_term_ref(ld)\n"
             "                            end\n"
             "\n"
             "                            PL_unify_list(ld, rtail, tmp, rtail)\n"
             "                            unify_definition(\n"
             "                                gd, ld, MODULE_user(gd), tmp, def, 0, GP_NAMEARITY\n"
             "                            )\n"
             "                        end\n"
             "                        abolishProcedure!(gd, ld, proc, module_)\n"
             "                    end\n"
             "                    releaseProcedureRef(proc)\n"
             "                end\n"
             "                _clear_public!(module_)                         # clearHTableWP(module->public)\n"
             "            end\n"
             "            if super !== nothing                                # if ( super )\n"
             "                smod = _lookupModule!(                          # `L_MODULE` is held\n"
             "                    gd.modules, gd.code_data, super, gd.options.traditional, gd.atoms,\n"
             "                    gd.atom_symbols\n"
             "                )\n"
             "                rc = setSuperModule(gd.modules, ld, module_, smod)\n"
             "            end\n"
             "        end\n"
             "    finally\n"
             "        PL_UNLOCK(gd, L_MODULE)\n"
         ),
         new=(
             "    nothing\n"
             "    try\n"
             "        if class !== nothing                                # if ( class )\n"
             "            module_.class = class\n"
             "        end\n"
             "\n"
             "        if !allow_newfile && module_.file != 0 && module_.file != sf.index\n"
             "            oldfile = module_.file\n"
             "        else\n"
             "            if module_.file != sf.index\n"
             "                module_.file = sf.index\n"
             "                addModuleSourceFile(sf, module_)\n"
             "            end\n"
             "            module_.line_no = line\n"
             "            ld.modules_source = module_.index\n"
             "\n"
             "            if sf.reload !== nothing\n"
             "                registerReloadModule(sf, module_)\n"
             "            else\n"
             "                for (pname, proc) in module_.procedures\n"
             "                    # SYNC: 11.1.0 ff01f74d8\n"
             "                    (\n"
             "                        isVolatileProcedure(proc) ||\n"
             "                        !acquireTableProcedure(module_, pname, proc)\n"
             "                    ) && continue\n"
             "                    def = proc.definition\n"
             "\n"
             "                    if (def.flags & (P_DYNAMIC | P_MULTIFILE | P_FOREIGN)) == 0\n"
             "                        if def.module_ == module_.index &&\n"
             "                            hasClausesDefinition(gd, def) !== nothing\n"
             "                            if rdef == 0\n"
             "                                rdef = PL_new_term_ref(ld)\n"
             "                                rtail = PL_copy_term_ref(ld, rdef)\n"
             "                                tmp = PL_new_term_ref(ld)\n"
             "                            end\n"
             "\n"
             "                            PL_unify_list(ld, rtail, tmp, rtail)\n"
             "                            unify_definition(\n"
             "                                gd, ld, MODULE_user(gd), tmp, def, 0, GP_NAMEARITY\n"
             "                            )\n"
             "                        end\n"
             "                        abolishProcedure!(gd, ld, proc, module_)\n"
             "                    end\n"
             "                    releaseProcedureRef(proc)\n"
             "                end\n"
             "                _clear_public!(module_)                         # clearHTableWP(module->public)\n"
             "            end\n"
             "            if super !== nothing                                # if ( super )\n"
             "                smod = _lookupModule!(                          # `L_MODULE` is held\n"
             "                    gd.modules, gd.code_data, super, gd.options.traditional, gd.atoms,\n"
             "                    gd.atom_symbols\n"
             "                )\n"
             "                rc = setSuperModule(gd.modules, ld, module_, smod)\n"
             "            end\n"
             "        end\n"
             "    finally\n"
             "        nothing\n"
         )),
    dict(id='S13MODLK-8 defOperator! takes no L_OP', file='src/pl-op.jl', targets=T,
         old=(
             '    PL_LOCK(gd, L_OP)                                       # pl-op.c:162-190\n'
             '    try\n'
             '        op = get(m.operators, key, nothing)\n'
             '        if op === nothing\n'
             '            priority < 0 && return true                     # already inherited: do not change\n'
             '            types = (OP_INHERIT, OP_INHERIT, OP_INHERIT)\n'
             '            prios = (Int16(-1), Int16(-1), Int16(-1))\n'
             '        else\n'
             '            _, types, prios = op\n'
             '        end\n'
             '        prios = Base.setindex(prios, priority, t + 1)       # op->priority[t] = priority\n'
             '        types = Base.setindex(types, priority >= 0 ? type : OP_INHERIT, t + 1)\n'
             '        # a new record: PL_register_atom(name) (no local data: `initOperators!`, whose names are built-in atoms)\n'
             '        op === nothing && ld !== nothing && PL_register_atom(ld, name)\n'
             '        op === nothing && addOperatorName(gd, key)          # before the entry: a reader takes no lock\n'
             '        m.operators[key] = (name, types, prios)\n'
             '        if op === nothing                                   # addNewHTableWP(m->operators, name, op)\n'
             '            names = m.operator_names\n'
             '            if names === nothing                            # newOperatorTable(8); initOperators(): newOperatorTable(128)\n'
             '                names = newHTable(m.index == MODULE_system(gd).index ? 128 : 8)\n'
             '                m.operator_names = names\n'
             '            end\n'
             '            w = _uncounted_atom_word!(gd.atoms, gd.atom_symbols, name, ld)\n'
             '            addHTable(names, w, w)\n'
             '        end\n'
             '    finally\n'
             '        PL_UNLOCK(gd, L_OP)\n'),
         new=(
             '    try\n'
             '        op = get(m.operators, key, nothing)\n'
             '        if op === nothing\n'
             '            priority < 0 && return true                     # already inherited: do not change\n'
             '            types = (OP_INHERIT, OP_INHERIT, OP_INHERIT)\n'
             '            prios = (Int16(-1), Int16(-1), Int16(-1))\n'
             '        else\n'
             '            _, types, prios = op\n'
             '        end\n'
             '        prios = Base.setindex(prios, priority, t + 1)       # op->priority[t] = priority\n'
             '        types = Base.setindex(types, priority >= 0 ? type : OP_INHERIT, t + 1)\n'
             '        # a new record: PL_register_atom(name) (no local data: `initOperators!`, whose names are built-in atoms)\n'
             '        op === nothing && ld !== nothing && PL_register_atom(ld, name)\n'
             '        op === nothing && addOperatorName(gd, key)          # before the entry: a reader takes no lock\n'
             '        m.operators[key] = (name, types, prios)\n'
             '        if op === nothing                                   # addNewHTableWP(m->operators, name, op)\n'
             '            names = m.operator_names\n'
             '            if names === nothing                            # newOperatorTable(8); initOperators(): newOperatorTable(128)\n'
             '                names = newHTable(m.index == MODULE_system(gd).index ? 128 : 8)\n'
             '                m.operator_names = names\n'
             '            end\n'
             '            w = _uncounted_atom_word!(gd.atoms, gd.atom_symbols, name, ld)\n'
             '            addHTable(names, w, w)\n'
             '        end\n'
             '    finally\n')),
    dict(id='S13MODLK-9 fix_module takes no lock of the module', file='src/pl-srcfile.jl', targets=T,
         old=(
             '    LOCKMODULE(m)                                       # pl-srcfile.c:1445-1454\n'
             '    lock(m.public_.lock)\n'
             '    try\n'
             '        for key in m.public_order\n'
             '            haskey(r.public_, key) || delete!(m.public_, key)\n'
             '        end\n'
             '        filter!(key -> haskey(m.public_, key), m.public_order)\n'
             '    finally\n'
             '        unlock(m.public_.lock)\n'
             '        UNLOCKMODULE(m)\n'),
         new=(
             '    lock(m.public_.lock)\n'
             '    try\n'
             '        for key in m.public_order\n'
             '            haskey(r.public_, key) || delete!(m.public_, key)\n'
             '        end\n'
             '        filter!(key -> haskey(m.public_, key), m.public_order)\n'
             '    finally\n'
             '        unlock(m.public_.lock)\n')),
    dict(id='S13MODLK-10 fix_module takes no lock of the export table', file='src/pl-srcfile.jl', targets=T,
         old=(
             '    lock(m.public_.lock)\n'
             '    try\n'
             '        for key in m.public_order\n'
             '            haskey(r.public_, key) || delete!(m.public_, key)\n'
             '        end\n'
             '        filter!(key -> haskey(m.public_, key), m.public_order)\n'
             '    finally\n'
             '        unlock(m.public_.lock)\n'),
         new=(
             '    try\n'
             '        for key in m.public_order\n'
             '            haskey(r.public_, key) || delete!(m.public_, key)\n'
             '        end\n'
             '        filter!(key -> haskey(m.public_, key), m.public_order)\n'
             '    finally\n')),
    dict(id='S13MODLK-11 delAllModulesSourceFile__unlocked takes no L_MODULE', file='src/pl-srcfile.jl', targets=T,
         old=(
             '            PL_LOCK(gd, L_MODULE)                   # pl-srcfile.c:523-527\n'
             '            try\n'
             '                m.file = 0                          # m->file = NULL\n'
             '                m.line_no = 0\n'
             '                _clear_public!(m)                   # clearHTableWP(m->public)\n'
             '            finally\n'
             '                PL_UNLOCK(gd, L_MODULE)\n'),
         new=(
             '            try\n'
             '                m.file = 0                          # m->file = NULL\n'
             '                m.line_no = 0\n'
             '                _clear_public!(m)                   # clearHTableWP(m->public)\n'
             '            finally\n')),
    dict(id='S13MODLK-12 isPublicModule reads under the lock of the export table', file='src/pl-modul.jl', targets=T,
         old=(
             'isPublicModule(m::module_t, proc::Procedure)::Bool =\n'
             '    haskey(m.public_, (proc.definition.functor_name, proc.definition.arity))\n'),
         new=(
             'isPublicModule(m::module_t, proc::Procedure)::Bool =\n'
             '    lock(() -> haskey(m.public_, (proc.definition.functor_name, proc.definition.arity)), m.public_.lock)\n')),
    dict(id='S13MODLK-13 currentOperator reads under L_OP', file='src/pl-op.jl', targets=T,
         old=(
             '    op = visibleOperator(gd, mm, sym_key(name), kind)\n'
             '    if op !== nothing && op[3][kind + 1] > 0\n'),
         new=(
             '    PL_LOCK(gd, L_OP)\n'
             '    op = visibleOperator(gd, mm, sym_key(name), kind)\n'
             '    PL_UNLOCK(gd, L_OP)\n'
             '    if op !== nothing && op[3][kind + 1] > 0\n')),
    dict(id='S13MODLK-14 key_order loses the new key when it grows', file='src/pl-incl.jl', targets=T,
         old=(
             '        @atomic :release o.log = key_log{K}(names, n + 1)\n'),
         new=(
             '        @atomic :release o.log = key_log{K}(names, n)\n')),
    dict(id='S13MODLK-15 filter! of a key_order keeps everything', file='src/pl-incl.jl', targets=T,
         old=(
             '        f(name) && push!(kept, name)\n'),
         new=(
             '        push!(kept, name)\n')),
    dict(id='S13MODLK-16 empty! of a key_order does nothing', file='src/pl-incl.jl', targets=T,
         old=(
             '    @atomic :release o.log = key_log{K}(Memory{K}(undef, 16), 0)\n'
             '    return o\n'),
         new=(
             '    return o\n')),
    dict(id='S13MODLK-17 a copy of a key_order shares the log', file='src/pl-incl.jl', targets=T,
         old=(
             '    y = key_order{K}()\n'
             '    stay[o] = y\n'
             '    for name in o\n'
             '        push!(y, name)\n'
             '    end\n'),
         new=(
             '    y = key_order{K}(@atomic :acquire o.log)\n'
             '    stay[o] = y\n')),
    dict(id='S13MODLK-18 empty! of a name_table keeps the count', file='src/pl-incl.jl', targets=T,
         old=(
             '        @atomic :release t.count = 0\n'),
         new=( '')),
    dict(id='S13MODLK-19 _lookupModule! reads the first byte of a blob name', file='src/pl-modul.jl', targets=T,
         old=(
             '    elseif !is_blob(name) && sym_first_byte(name) == 0x24 '),
         new=(
             '    elseif sym_first_byte(name) == 0x24 ')),
    dict(id='S13MODLK-20 the mutex of a module named by a blob is named by its text', file='src/pl-incl.jl', targets=T,
         old=(
             'counting_mutex(is_blob(atom) ? String(blob_type(atom)) : sym_text(atom))'),
         new=(
             'counting_mutex(sym_text(atom))')),
    dict(id='S13MODLK-21 lookupModule takes no L_MODULE', file='src/pl-modul.jl', targets=T,
         old=(
             '    PL_LOCK(gd, L_MODULE)                               # pl-modul.c:142-144\n    try\n        return _lookupModule!(\n            gd.modules, gd.code_data, name, gd.options.traditional, gd.atoms,\n            gd.atom_symbols\n        )\n    finally\n        PL_UNLOCK(gd, L_MODULE)\n    end\n'),
         new=(
             '    try\n'
             '        return _lookupModule!(\n'
             '            gd.modules, gd.code_data, name, gd.options.traditional, gd.atoms, gd.atom_symbols\n'
             '        )\n'
             '    finally\n'
             '    end\n')),
]
