# UPSTREAM: swipl-devel src/pl-proc.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-proc.h @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-util.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-index.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-tabling.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-incl.h @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-proc.c: ported (b94d7de5 commit 3, 38281d6b commit 2, ea1b569b backport).
# pl-util.c here (the third UPSTREAM header, since OPEN-ROWS-1b; its PORT markers since CLAPROC2): `predicateName` (pl-util.c:137) as `_autoload_predicate_name`, `isUserSystemPredicate` (pl-util.c:295), `clauseNo` (pl-util.c:262), `functorName` (pl-util.c:162), `keyName` (pl-util.c:181) `generationName` (pl-util.c:235), `procedureName` (pl-util.c:54), `sourceFileName` (pl-util.c:226) and `setInteger` (pl-util.c:314); the other functions of pl-util.c are not in this file.
# PREDICATES AND THEIR CLAUSE LISTS — SWI-Prolog's pl-proc.c, as far as the clause database goes:
# allocating a predicate (`lookupProcedure`); the checks `assert_term` (src/pl-comp.jl) makes
# before it compiles a clause (`get_head_functor`, `checkModifySystemProc`, since V9c); adding a
# clause (`assertDefinition!`, which stamps it with a new generation of the database); retracting one (`retract_clause!`, which only sets
# its erased generation — the LOGICAL UPDATE VIEW: an enumeration started earlier still sees it);
# clause garbage collection, which unlinks erased clauses once no generation in use can see them
# (`pl_garbage_collect_clauses!`, `cleanDefinition!`, the dirty-definition records `ddi_*`); and
# the predicates `retract/1` and `retractall/1`.
#
# The database is a `PL_global_data` (`gd`, upstream's GD) and a `PL_local_data` (`ld`, LD),
# passed explicitly (src/pl-global.jl).
#
# UNIFICATION is not ported yet (the `unify` subsystem). Where `retract/1` and `retractall/1`
# unify a clause with their argument (`decompile`, `decompileHead`), the caller passes that test
# as a function; their control flow — the enumeration, the generations, the retracting — is
# upstream's. Answers go to a SINK, the kernel's model of nondeterminism: called per answer, it
# returns false to cut. Since NF2, `retract/1` is registered as upstream's NON-DETERMINISTIC foreign
# predicate (`pl_retract1_va`, its state in a pool, docs/architecture.md "Non-deterministic built-ins");
# the sink `pl_retract!` stays for its Julia callers until they are re-pointed (audit D-0136 Q3).
#
# Reload, transactions, update events, the statistics of the clauses and clause GC are ported below; the memory itself is Julia's.

# PORT: pl-proc.c resetProcedure as _userpred
# DIVERGES: only `bool userpred = stringAtom(def->functor->name)[0] != '$'`: the name is a symbol; an empty name text is a user predicate (C reads its terminating NUL); a non-text blob name (`Ref/1`) is a user predicate (C reads the first byte of the blob's data, a blob has no text here).
"Whether a predicate named `name` is a user predicate: its name text does not start with `\$` (pl-proc.c resetProcedure, pl-ext.c registerBuiltins)."
function _userpred(name::T)::Bool where {T}
    return is_blob(name) || sym_first_byte(name) != UInt8('$')
end

# PORT: pl-proc.c newDefinition
# (swipl-devel 18168e629eab, src/pl-proc.c:99-117)
# DIVERGES: the functor is its parts: the name symbol `name` and the arity (there is no functor table), the module `m` is the
# module itself; `allocHeapOrHalt` and the `memset` are a new `Definition` with flags 0, no clauses, no events or tabling; the
# `__SANITIZE_ADDRESS__` name copy is left out (a `Definition` has no field for it). The supervisor is `S_VIRGIN` (`cd.virgin`): upstream's `resetProcedure`
# gives it after the call, a `Definition` has no field without a value. `impl.any.args` is the per-argument information
# (`clauses.args`), allocated zeroed when the arity is above 0. `abolishProcedure!` calls this; `lookupProcedure` writes the
# same fields inline (and `TRACE_ME`, which `resetProcedure` sets for a user predicate).
"A new definition of `name/arity` in `m`, used by one procedure (pl-proc.c)."
function newDefinition(name::T, arity::Int, m::module_t{T})::Definition{T} where {T}
    clauses = ClauseList{T}()
    if arity > 0
        clauses.args = [arg_info() for _ in 1:arity]    # impl.any.args, zeroed
    else
        clauses.args = nothing
    end
    cd = m.code_data
    return Definition{T}(
        sym_key(name), arity, clauses, UInt64(0), name, cd.virgin,
        ClauseRef{T}[], cd, 0, m.index, 1               # def->shared = 1
    )
end

# PORT: pl-proc.c SIZEOF_PROC
# DIVERGES: upstream's numbers on a 64-bit build (`struct procedure` 24, `struct definition` 128), not this kernel's struct sizes: the
# accounting reads as SWI-Prolog's.
"Bytes a new procedure and its definition take of a module's program space (pl-proc.c)."
const SIZEOF_PROC = 152
# ORIGINAL (S13PSP): upstream writes `sizeof(*def)`, the size of `struct definition` on a 64-bit build.
"Bytes a definition takes of a module's program space (`sizeof(*def)`, pl-proc.c)."
const SIZEOF_DEFINITION = 128

# PORT: pl-proc.c lookupProcedure
# DIVERGES: the functor is its parts: the name symbol `name` and the arity (there is no functor
# table); the procedure table is keyed by the name's `sym_key`. No `resetProcedure` call: its effect on a NEW
# procedure is written inline: the debugger's `TRACE_ME` for a predicate whose name does not start with `$` (`_userpred`),
# and `SUPERVISOR(virgin)`, which the new definition starts with. No
# program-space limit or statistics. THREAD: as upstream, the search takes no lock and `addHTable` answers the procedure another thread
# added first (S13PTAB: `procedure_table`, src/pl-incl.jl). MEMORY/GC: the new procedure is then left to the garbage collector, where
# upstream calls `unallocProcedure`: no other thread has seen it, and it has no clauses.
"""
    lookupProcedure(name, arity, m) -> Procedure{T}

The procedure `name/arity` (`name` a symbol) of module `m`: the one in its procedure table, or a new
one with a new predicate — no clauses, flags 0, its per-argument information allocated (zeroed) when
it has arguments, its supervisor `S_VIRGIN` — added to the table (pl-proc.c).
"""
function lookupProcedure(name::T, arity::Int, m::module_t{T})::Procedure{T} where {T}
    key = sym_key(name)
    proc = get(m.procedures, (key, arity), nothing)
    proc === nothing || return proc
    clauses = ClauseList{T}()
    if arity > 0
        clauses.args = [arg_info() for _ in 1:arity]
    else
        clauses.args = nothing
    end
    cd = m.code_data
    def = Definition{T}(
        key, arity, clauses, _userpred(name) ? TRACE_ME : UInt64(0), name, cd.virgin,
        ClauseRef{T}[], cd, 0, m.index, 1   # def->shared = 1
    )
    proc = Procedure{T}(def, UInt32(0), UInt32(0))
    ATOMIC_ADD(m, Val(:code_size), SIZEOF_PROC)          # ATOMIC_ADD (no limit check: O_PROGLIMIT_INCL_PRED is 0, pl-proc.c:93)
    return addHTable(m.procedures, (key, arity), proc)
end

# PORT: pl-proc.c isCurrentProcedure
# DIVERGES: the functor is its name's `sym_key` and its arity.
"The procedure `name/arity` of module `m`, or `nothing` if `m` has none (pl-proc.c)."
function isCurrentProcedure(
    name::UInt64, arity::Int, m::module_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    return get(m.procedures, (name, arity), nothing)
end

# PORT: pl-proc.c isStaticSystemProcedure
# DIVERGES: the functor is its name's `sym_key` and its arity, the `system` module is `gd`'s and `ld` an argument
# (`SYSTEM_MODE`, R2 LB2); the `system` module always exists (`MODULE_system`).
"""
The `system` module's procedure `name/arity` in the database `gd` if it is static and locked — a
built-in — or `nothing` (pl-proc.c).
"""
function isStaticSystemProcedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::UInt64, arity::Int
)::Union{Nothing, Procedure{T}} where {T}
    SYSTEM_MODE(ld) && return nothing                   # !SYSTEM_MODE && …
    proc = isCurrentProcedure(name, arity, MODULE_system(gd))
    if proc !== nothing && (proc.definition.flags & P_LOCKED) != 0 &&
        (proc.definition.flags & P_DYNAMIC) == 0
        return proc
    end
    return nothing
end

# PORT: pl-proc.c checkModifySystemProc
# DIVERGES: the functor is its name's `sym_key` and its arity; the database `gd` and the local data
# `ld` are arguments (upstream: GD and LD).
"""
    checkModifySystemProc(gd, ld, name, arity) -> Bool

False, with `permission_error(modify, static_procedure, Name/Arity)` raised, when `name/arity` is
an ISO built-in of the database `gd`; true otherwise (pl-proc.c).
"""
function checkModifySystemProc(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::UInt64, arity::Int
)::Bool where {T}
    proc = isStaticSystemProcedure(gd, ld, name, arity)
    if proc !== nothing && (proc.definition.flags & P_ISO) != 0
        return PL_error(ld, ERR_MODIFY_STATIC_PROC, proc)
    end
    return true
end

# PORT: pl-proc.c getDefinitionProc
# DIVERGES: the database `gd` is an argument; the functor is the definition's name key and arity, its module
# an index into `gd`'s table.
"The procedure of `def`'s functor in `def`'s module (pl-proc.c); asserted to exist."
function getDefinitionProc(
    gd::PL_global_data{T}, def::Definition{T}
)::Procedure{T} where {T}
    proc = isCurrentProcedure(def.functor_name, def.arity, gd.modules[def.module_])
    @assert proc !== nothing "getDefinitionProc: no procedure"
    return proc
end

# PORT: pl-proc.c get_head_functor
# DIVERGES: the functor is returned as its parts — the name and the arity, arity -1 (name `[]`) for
# upstream's false — where upstream writes a `functor_t` (as `PL_get_functor` gives it). A compound
# named by a term that is no symbol (`$expr/n`, the kernel's) has no functor (`PL_get_functor`).
"""
    get_head_functor(ld, head, how) -> (name, arity)

The functor of the clause head in term reference `head` — arity -1 when it has none, the arity is
past `MAXARITY`, or the name is no callable atom: then `type_error(callable, Head)` or
`representation_error(max_procedure_arity)` is raised, unless `how` has `GP_TYPE_QUIET` (pl-proc.c).
"""
function get_head_functor(
    ld::PL_local_data{T}, head::term_t, how::Int
)::Tuple{T, Int} where {T}
    fd = PL_get_functor(ld, head)
    if fd === nothing                                           # !PL_get_functor(head, fdef)
        if (how & GP_TYPE_QUIET) == 0
            PL_error(ld, ERR_TYPE, mk_sym(T, :callable), head)
        end
        return (mk_nil(T), -1)
    end
    name, arity = fd                                            # fd = valueFunctor(*fdef)
    if arity > MAXARITY
        if (how & GP_TYPE_QUIET) == 0
            PL_error(
                ld, "", 0, "limit is $MAXARITY, request = $arity", ERR_REPRESENTATION,
                mk_sym(T, :max_procedure_arity)
            )
        end
        return (mk_nil(T), -1)
    end
    if !isCallableAtom(name)
        if (how & GP_TYPE_QUIET) == 0
            PL_error(ld, ERR_TYPE, mk_sym(T, :callable), head)
        end
        return (mk_nil(T), -1)
    end
    return (name, arity)
end

# PORT: pl-proc.c hasClausesDefinition
# DIVERGES: no `acquire_def`/`release_def` around the walk: a clause stays while it is reachable (Julia's memory), so clause GC in
# another thread cannot free what the walk holds. `LD->reload.generation` is the calling thread's (`_reload_generation`: the function has the database
# only). The `P_FOREIGN|P_THREAD_LOCAL` test is upstream's: a built-in is foreign since V5a2, so
# it has no clauses here, as upstream; the shared definition of a thread-local predicate answers `nothing`: its clauses are
# the thread's instance's (since THR-T15 a caller that wants them passes `getProcDefinition(gd, ld, proc)`).
"""
The first clause reference of `def` whose clause is visible in the current generation of the
database `gd` — the first clause at all for a static predicate not registered as dirty — or
`nothing` (pl-proc.c).
"""
function hasClausesDefinition(
    gd::PL_global_data{T}, def::Definition{T}
)::Union{Nothing, ClauseRef{T}} where {T}
    if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0 &&
        def.impl_clauses.first_clause !== nothing
        if (def.flags & P_DIRTYREG) == 0 && (def.flags & P_DYNAMIC) == 0 &&
            _reload_generation(gd) == GEN_INVALID
            return def.impl_clauses.first_clause
        else
            generation = global_generation(gd)
            c = def.impl_clauses.first_clause
            while c !== nothing
                cl = c.clause::Clause{T}
                visibleClauseCNT(cl, generation, _reload_generation(gd)) && break
                c = c.next
            end
            return c
        end
    end
    return nothing
end

# PORT: pl-proc.c isDefinedProcedure
"""
Whether `proc` is defined in the database `gd`: a flag in `PROC_DEFINED` (dynamic, multifile, …)
or a visible clause (pl-proc.c).
"""
function isDefinedProcedure(gd::PL_global_data{T}, proc::Procedure{T})::Bool where {T}
    def = proc.definition
    (def.flags & PROC_DEFINED) != 0 && return true
    return hasClausesDefinition(gd, def) !== nothing
end

# From pl-incl.h `impl.any.defined`: the second word of the definition's implementation union — the
# clause list's first clause, the foreign function, or the vector of a thread-local predicate's instances
# (`impl_local.local`: `S_VIRGIN` meets it when `dynamic` was cleared on the shared definition) — upstream's test "has a body at all".
"Whether `def` has an implementation: a clause, a foreign function, or thread-local instances (pl-incl.h `impl.any.defined`)."
_impl_any_defined(def::Definition)::Bool =
    def.impl_foreign_function != 0 || def.impl_clauses.first_clause !== nothing ||
    def.local_ !== nothing

# PORT: pl-proc.c isDefinedOrAutoloadProcedure
"Whether `proc` is defined, or marked for autoloading, in the database `gd` (pl-proc.c)."
function isDefinedOrAutoloadProcedure(
    gd::PL_global_data{T}, proc::Procedure{T}
)::Bool where {T}
    def = proc.definition
    (def.flags & (PROC_DEFINED | P_AUTOLOAD)) != 0 && return true
    return hasClausesDefinition(gd, def) !== nothing
end

# PORT: pl-proc.c visibleProcedure
# DIVERGES: the functor is its parts (name, arity); the database `gd` is an argument and the super
# modules are indices into its module table.
"The defined procedure `name/arity` visible in module `m`: its own, else the first its super modules see (pl-proc.c)."
function visibleProcedure(
    gd::PL_global_data{T}, name::T, arity::Int, m::module_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    while true
        p = isCurrentProcedure(sym_key(name), arity, m)
        p !== nothing && isDefinedOrAutoloadProcedure(gd, p) && return p
        supers = @atomic :acquire m.supers
        isempty(supers) && return nothing
        last = length(supers)
        for i in 1:(last - 1)
            r = visibleProcedure(gd, name, arity, gd.modules[supers[i]])
            r !== nothing && return r
        end
        m = gd.modules[supers[last]]                    # goto next: the last super in the loop
    end
end

# PORT: pl-proc.c resolveProcedure
# DIVERGES: the functor is its parts (name, arity); the database `gd` is an argument.
"""
    resolveProcedure(gd, name, arity, m) -> Procedure

The procedure a dynamic call to `name/arity` in `m` runs: the visible one, else an undefined one
created in `m` (pl-proc.c).
"""
function resolveProcedure(
    gd::PL_global_data{T}, name::T, arity::Int, m::module_t{T}
)::Procedure{T} where {T}
    proc = visibleProcedure(gd, name, arity, m)
    proc !== nothing && return proc
    return lookupProcedure(name, arity, m)
end

# PORT: pl-proc.c shareDefinition
"One more procedure shares the definition `def` (pl-proc.c)."
function shareDefinition(def::Definition)::Nothing
    shared = ATOMIC_ADD(def, Val(:shared), 1)           # ATOMIC_INC(&def->shared)
    @assert shared > 0
    return nothing
end

# PORT: pl-proc.c unshareDefinition
# The caller's `lingerDefinition` of a definition nothing shares any more is
# below; `destroyDefinition!` is reached from `unallocProcedure!`.
"One procedure less shares the definition `def`; the number still sharing it (pl-proc.c)."
function unshareDefinition(def::Definition)::Int
    return ATOMIC_SUB(def, Val(:shared), 1)             # ATOMIC_DEC(&def->shared)
end

# PORT: pl-proc.c importDefinitionModule
# (pl-proc.c:344-380; used by pl-qlf.c `loadImport`)
# DIVERGES: the database `gd` and the local data `ld` are arguments; the functor is the definition's name key and arity, the module
# `m` a `module_t`; a procedure made here has `source_no` 0 and the flags `flags`; a definition nothing shares any more goes
# on its module's lingering list (`lingerDefinition`). THREAD: a procedure `lookupProcedure` adds (it takes no module
# lock) between the search and the add is treated as one the search found; the warning is printed after `UNLOCKMODULE`: it runs Prolog,
# which may import into `m`, and a relock is an error here. `predicateName(def)` is `_autoload_predicate_name`.
"""
Import the definition `def` into the module `m` with the procedure flags `flags` (pl-proc.c): a procedure of `m` that has no
definition yet takes `def`; one that is defined is left, with a warning unless the import is weak; none makes a new procedure.
"""
function importDefinitionModule(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, def::Definition{T},
    flags::Int
)::Bool where {T}
    key = (def.functor_name, def.arity)
    defined = false
    LOCKMODULE(m)                                      # pl-proc.c:351-377
    try
        while true                                     # (again: `lookupProcedure` added one between the search and the add)
            proc = get(m.procedures, key, nothing)     # lookupHTableWP(m->procedures, functor)

            if proc === nothing
                shareDefinition(def)
                nproc = Procedure{T}(def, UInt32(flags), UInt32(0))
                addHTable(m.procedures, key, nproc) === nproc && break
                unshareDefinition(def)                 # another thread added one first
                continue
            end

            if proc.definition !== def
                if !isDefinedProcedure(gd, proc)
                    odef = proc.definition

                    shareDefinition(def)
                    proc.definition = def
                    unshareDefinition(odef) == 0 && lingerDefinition(gd, odef)
                else
                    defined = true
                end
            end
            break
        end
    finally
        UNLOCKMODULE(m)
    end

    if defined && (UInt32(flags) & PROC_WEAK) == 0
        return warning(
            gd, ld,
            "Failed to import $(_autoload_predicate_name(gd, def)) into $(sym_text(m.atom))"
        )
    end
    return true
end

# PORT: pl-proc.c lingerDefinition
# DIVERGES: THREAD: the cell is linked under `L_MISC` (a lock nothing is taken in) where upstream loops on a compare-and-swap of
# `m->lingering`, as `ensure_wait_area_module` does. The database `gd` is an
# argument: `def->module` is an index into its module table. MEMORY/GC: the cell holds the definition (the garbage collector keeps it
# until `freeLingeringDefinitions` drops the list), which is what upstream's list is for: other threads may still run it.
"Put the definition `def`, replaced by importing, on the lingering list of its module (pl-proc.c)."
function lingerDefinition(gd::PL_global_data{T}, def::Definition{T})::Nothing where {T}
    m = gd.modules[def.module_]                         # Module m = def->module
    PL_LOCK(gd, L_MISC)
    m.lingering = list_cell{Definition{T}}(def, m.lingering)    # c->value = def; c->next = o; m->lingering = c
    PL_UNLOCK(gd, L_MISC)
    ATOMIC_SUB(m, Val(:code_size), SIZEOF_DEFINITION)                    # ATOMIC_SUB(&m->code_size, sizeof(*def))
    return nothing
end

# PORT: pl-proc.c unallocDefinition
# DIVERGES: MEMORY: `freeHeap(def->tabling)`, `freeHeap(def->impl.any.args)` and `freeHeap(def, sizeof(*def))` are the garbage
# collector's, and `ATOMIC_DEC(&GD->statistics.predicates)` is nothing (the count is read from the tables); the definition stays a
# valid object. Second thread: one still running it reads the supervisor as the shared virgin block (`freeCodesDefinition!`).
# The database is an argument (a wrapped predicate's reset needs the closure table); `ld` is the running engine (`GET_LD`), trailing
# and `nothing` without one: the atom references of the event callbacks and of a wrapper supervisor go back in it.
"Release what the definition `def` owns: its tabling attributes, update listeners, supervisor and lingering objects (pl-proc.c)."
function unallocDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    def.tabling = nothing                               # if ( def->tabling ) freeHeap(...)
    destroy_event_list!(ld === nothing ? gd : ld, def)  # if ( def->events ) destroy_event_list(&def->events)
    freeCodesDefinition!(gd, def, false, ld)
    free_lingering!(def, GEN_MAX, gd, ld)               # free_lingering(&def->lingering, GEN_MAX)
    return nothing
end

# PORT: pl-proc.c autoImport
# DIVERGES: the functor is its parts; the database `gd` is an argument and the super modules are
# indices into its module table. The definition replaced in `m`'s procedure is unshared (MOD5a), and, where nothing shares it
# any more, unallocated (this thread alone) or lingered (a second thread exists), under L_THREAD as upstream.
"""
    autoImport(gd, name, arity, m, ld=nothing) -> Definition, or nothing

The definition of `name/arity` visible in module `m`: `m`'s own if it is defined, else a super
module's — LINKED into `m`'s procedure, created if needed — or `nothing` (pl-proc.c).
"""
function autoImport(
    gd::PL_global_data{T}, name::T, arity::Int, m::module_t{T},
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Union{Nothing, Definition{T}} where {T}
    proc = isCurrentProcedure(sym_key(name), arity, m)
    if proc !== nothing                                 # Defined: no problem
        isDefinedProcedure(gd, proc) && return proc.definition
        (proc.definition.flags & P_AUTOLOAD) != 0 && return nothing
    end
    def::Union{Nothing, Definition{T}} = nothing
    for s in (@atomic :acquire m.supers)
        def = autoImport(gd, name, arity, gd.modules[s], ld)
        def !== nothing && break                        # goto found
    end
    def === nothing && return nothing
    if proc === nothing                                 # Create header if not there
        proc = lookupProcedure(name, arity, m)
    end
    LOCKMODULE(m)                                       # another thread may have done the job for us (pl-proc.c:2903-2929)
    try
        if proc.definition !== def                          # Nope, we must link the def
            odef = proc.definition
            shareDefinition(def)
            proc.definition = def
            if unshareDefinition(odef) == 0
                PL_LOCK(gd, L_THREAD)
                try
                    if gd.statistics_threads_created - gd.statistics_threads_finished == 1
                        unregisterDirtyDefinition!(gd, odef)    # no other thread can be running odef
                        unallocDefinition!(gd, odef, ld)
                    else
                        lingerDefinition(gd, odef)              # a thread may be running it: leave it to the module
                    end
                finally
                    PL_UNLOCK(gd, L_THREAD)
                end
            end
        end
    finally
        UNLOCKMODULE(m)
    end
    return def
end

# PORT: pl-util.c isUserSystemPredicate
# (pl-util.c:295 at the pin 18168e62: `static bool isUserSystemPredicate(Definition def)`)
# DIVERGES: the database `gd` is an argument (upstream's `GD`), and `def->functor->functor` is the pair (name, arity) of the definition.
"True when `def` is a system predicate exported to the public module `user` (pl-util.c): locked, and not during the final data cleanup."
function isUserSystemPredicate(gd::PL_global_data{T}, def::Definition{T})::Bool where {T}
    return (def.flags & P_LOCKED) != 0 &&                               # ison(def, P_LOCKED)
           gd.halt_cleaning != CLN_DATA &&                               # GD->halt.cleaning != CLN_DATA
           isCurrentProcedure(sym_key(def.name), def.arity, MODULE_user(gd)) !== nothing
end

# PORT: pl-util.c predicateName as _autoload_predicate_name
# (AUTOLOAD1 A3; pl-util.c:137 at the pin 18168e62; pl-util.c is the third of this file's UPSTREAM headers)
# DIVERGES: the name is `_autoload_predicate_name` (a Julia name for a C name that returns a `char *` from `buffer_string`) and the
# result a `String`. The text of a predicate in a message, `name/arity`, prefixed by `module:` unless the module is `user` or the
# predicate is a user-visible system predicate (`isUserSystemPredicate`); the names are summarised by `atom_summary(.., 50)` as upstream
# (src/pl-modul.jl), and the prefix is `(nil):` when the module is NULL (`def.module_ == 0`) or `GD->halt.cleaning == CLN_DATA`. Upstream's
# `!def` answer `"(nil)"` is not written (a `Definition` here is never missing). Used by `test_autoload_loop` and `trapUndefined`.
# MEMORY: the text is a fresh `String`, upstream's is a `BUF_STACK` buffer that the next call may reuse (and a `char tmp[650]` of 50
# characters of up to 6 bytes each, which the `String` has no limit to); under a second thread each call has its own, and no GC moves it.
"The text `[module:]name/arity` of `def` in a message (pl-util.c `predicateName`)."
function _autoload_predicate_name(
    gd::PL_global_data{T}, def::Definition{T}
)::String where {T}
    user = MODULE_user(gd)
    prefix = ""
    if def.module_ != user.index && !isUserSystemPredicate(gd, def)
        if def.module_ != 0 && gd.halt_cleaning != CLN_DATA     # if ( def->module && GD->halt.cleaning != CLN_DATA )
            prefix = string(atom_summary(gd.modules[def.module_].atom, 50), ":")
        else
            prefix = "(nil):"                                   # strcpy(e, "(nil)"); *e++ = ':'
        end
    end
    return string(prefix, atom_summary(def.name, 50), "/", def.arity)
end

# PORT: pl-util.c clauseNo
# (pl-util.c:262 at the pin 18168e62: "the clause index of the given clause at the given generation; the current generation if `gen` is 0")
# DIVERGES: THREAD/MEMORY: upstream brackets the walk with `acquire_def(def)` / `release_def(def)`, which keep the definition's clause
# list from being reclaimed under a concurrent `cleanDefinition`; this port takes no such reference (as `hasClausesDefinition` above,
# and `acquire_def` is not ported): a second thread that retracts a clause of `def` and runs the clause GC (`pl_garbage_collect_clauses!`)
# during the walk may unlink a clause the walk is about to read. Under GC: no term or stack is touched. The local data `ld` is an
# argument (upstream's `GET_LD`); `visibleClause(ld, ..)` reads the reload generation and the transaction from it.
"The 1-based index of clause `cl` in its predicate's clause list, counting the clauses visible in generation `gen` (the current one for 0); -1 if it is not among them (pl-util.c)."
function clauseNo(ld::PL_local_data{T}, cl::Clause{T}, gen::gen_t)::Int where {T}
    def = cl.predicate::Definition{T}
    if gen == 0
        gen = global_generation(ld.GD::PL_global_data{T})       # gen = global_generation()
    end
    i = 1
    cref = def.impl_clauses.first_clause
    while cref !== nothing
        c = cref.clause::Clause{T}
        if visibleClause(ld, c, gen)
            if c === cl
                return i
            end
        end
        i += 1
        cref = cref.next
    end
    return -1
end

# PORT: pl-util.c procedureName
# (pl-util.c:54 at the pin 18168e62; LEFTROWS22; the fourth of this file's pl-util.c headers)
# DIVERGES: `gd` is an argument (upstream's `GD`); the result a `String` (upstream's `char *` into a `BUF_STACK` buffer): see `_autoload_predicate_name`,
# which is upstream's `predicateName` and which this calls. MEMORY: a fresh `String` per call; under a second thread each call has its own
# and no GC moves it.
"The text `[module:]name/arity` of procedure `proc` in a message (pl-util.c `procedureName`)."
function procedureName(gd::PL_global_data{T}, proc::Procedure{T})::String where {T}
    return _autoload_predicate_name(gd, proc.definition)        # predicateName(proc->definition)
end

# ORIGINAL: the summary (`atom_summary`, at most `maxlen` characters) of the atom WORD `w`, for `functorName` and `keyName`. Upstream's `atom_t`
# is both the word and the atom; here `atom_summary` takes the interface symbol, which the atom table records by index (`atomSymbol`). An atom with
# no recorded symbol (a name no Prolog term can hold) has no text to summarise: `<blob>`, as upstream's
# `get_atom_text` failing on a non-text atom that is not `[]`.
"The summary of atom word `w`, at most about `maxlen` characters: `<blob>` when the atom has no text (see `atom_summary`)."
function _atom_word_summary(ld::PL_local_data{T}, w::word, maxlen::Int)::String where {T}
    sym = atomSymbol(ld.atom_symbols, indexAtom(w))
    sym === nothing && return "<blob>"
    return atom_summary(sym, maxlen)
end

# PORT: pl-util.c functorName
# (pl-util.c:162 at the pin 18168e62)
# DIVERGES: `ld` is an argument (the functor table and the atom symbols live in the local data); `f` is the functor word and the result a
# `String` (upstream's `char *` into a `BUF_STACK` buffer, built in a `char tmp[650]`, which the `String` has no limit to). MEMORY: a fresh
# `String` per call; under a second thread each call has its own and no GC moves it.
"The text `name/arity` of functor word `f` in a message; `<not-a-functor>` if `f` is not a functor (pl-util.c)."
function functorName(ld::PL_local_data{T}, f::word)::String where {T}
    isFunctor(f) || return "<not-a-functor>"
    fd = valueFunctor(ld.functors, f)
    return string(_atom_word_summary(ld, fd.name, 50), "/", fd.arity)
end

# PORT: pl-util.c keyName
# (pl-util.c:181 at the pin 18168e62)
# DIVERGES: `ld` is an argument; the result a `String`. A key here is a `word` of the clause index (src/pl-index.jl): the functor word, an atom,
# a tagged integer, or, for an indirect value (a float, a string, a big integer), a hash (pl-index.c:218-240), so there is no value to print.
# Every word that is not 0, a functor, an inline integer or an atom with a symbol is answered as its bits, `<0x...>`, and nothing is raised.
# MEMORY: a fresh `String` per call; under a second thread each call has its own and no GC moves it.
"The text of clause-index key `key` in a message: `<nil>` for 0, `name/arity`, the integer, the atom summarised to 30 characters, else `<0x...>`."
function keyName(ld::PL_local_data{T}, key::word)::String where {T}
    key == 0 && return "<nil>"
    isFunctor(key) && return functorName(ld, key)
    isTaggedIntW(key) && return string(valInt(key))             # Ssprintf(tmp, "%" PRIi64, n.value.i)
    if isAtomW(key)
        i = indexAtom(key)                                      # (a hashed key with an atom's tag has no symbol)
        sym = i > 0 ? atomSymbol(ld.atom_symbols, i) : nothing
        sym === nothing || return atom_summary(sym, 30)         # atom_summary(word2atom(key), 30)
    end
    return string("<0x", string(key; base=16), ">")
end

# PORT: pl-util.c sourceFileName
# (pl-util.c:226 at the pin 18168e62)
# DIVERGES: the result a `String` (upstream's `char *` into a `BUF_STACK` buffer); `sf.name` is the file's atom as the interface symbol, so
# `atom_summary` takes it as it is. MEMORY: a fresh `String` per call; under a second thread each call has its own and no GC moves it.
"The name of source file `sf` in a message, summarised to 50 characters (pl-util.c)."
function sourceFileName(sf::SourceFile{T})::String where {T}
    return atom_summary(sf.name, 50)
end

# PORT: pl-util.c generationName
# (pl-util.c:235 at the pin 18168e62)
# DIVERGES: the result a `String` (upstream's `char *` into a `BUF_STACK` buffer, or a literal for the two limits). `GEN_TRANSACTION_BASE` itself is
# printed as upstream's `(int64_t)gen` prints it, the negative number (`reinterpret`, not a checked conversion). MEMORY: a fresh `String` per call;
# under a second thread each call has its own and no GC moves it.
"The text of generation `gen` in a message: `GEN_MAX`, `GEN_INFINITE`, `tid@generation` for a transaction's, else the number (pl-util.c)."
function generationName(gen::gen_t)::String
    gen == GEN_MAX && return "GEN_MAX"
    gen == GEN_INFINITE && return "GEN_INFINITE"
    if gen > GEN_TRANSACTION_BASE
        tid = Int((gen - GEN_TRANSACTION_BASE) ÷ GEN_TRANSACTION_SIZE)           # (int)((gen-BASE)/SIZE)
        g2 = reinterpret(Int64, (gen - GEN_TRANSACTION_BASE) % GEN_TRANSACTION_SIZE)    # (gen-BASE)%SIZE
        return string(tid, "@", g2)
    else
        return string(reinterpret(Int64, gen))                  # (int64_t)gen
    end
end

# PORT: pl-util.c setInteger
# (pl-util.c:314 at the pin 18168e62)
# DIVERGES: the C `int *flag` is a `Ref{Int}` (the new value is stored through it); the result is a `foreign_t`, `FTRUE` / `FFALSE`. `old` is
# unified first with the current value; the flag is only assigned when `new` is an integer in the C `int` range (`PL_get_integer_ex`: otherwise
# the error is raised and the flag is not touched).
"Unify `old` with the integer in `flag`, then set `flag` from the integer `new` (pl-util.c, the helper of `debuglevel/2`-style predicates)."
function setInteger(
    ld::PL_local_data{T}, flag::Base.RefValue{Int}, old::term_t, new::term_t
)::foreign_t where {T}
    PL_unify_integer(ld, old, flag[]) || return FFALSE
    v = PL_get_integer_ex(ld, new)
    v === nothing && return FFALSE
    flag[] = v
    return FTRUE
end

# PORT: pl-proc.c test_autoload_loop
# DIVERGES: the chain `LD->autoload.nesting` is a vector, the innermost LAST (A2 of AUTOLOAD1), so the walks go from its end;
# `gd` is an argument (for the names in the messages). The messages are not written to a stream: upstream's `Sdprintf` is
# collected on `ld.messages` as the boot loop's are (`_qlf_Sdprintf!`, src/pl-qlf.jl; the kernel has no stream-side
# `Sdprintf`; print_message/2's messages are not collected there since LB4 b2, a test reads those through a `user:message_hook/3` collector). As upstream, `LD->autoload.loop` is only set here, never cleared here (upstream clears it in `resetProlog`; since R2 TOP1 src/pl-pro.jl `resetProlog` does).
"""
    test_autoload_loop(gd, ld, def) -> Bool

False, with the loop reported, if the autoloader is already loading `def` (pl-proc.c); true otherwise.
"""
function test_autoload_loop(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Bool where {T}
    nesting = ld.autoload_nesting
    for i in length(nesting):-1:1
        if nesting[i] === def
            ld.autoload_loop = def
            _qlf_Sdprintf!(ld, "ERROR: autoload loop:\n")
            _qlf_Sdprintf!(ld, string("ERROR:   ", _autoload_predicate_name(gd, def), "\n"))
            for j in length(nesting):-1:1
                _qlf_Sdprintf!(
                    ld, string("ERROR:   ", _autoload_predicate_name(gd, nesting[j]), "\n")
                )
                nesting[j] === def && break
            end
            return false
        end
    end
    return true
end

# PORT: pl-proc.c autoLoader
# `GD->procedures.undefinterc4` is not cached: the table is searched on each call.
# DIVERGES: `gd`, `ld` are arguments; the chain is a vector (A2); the answer is `nothing` for `ATOM_nil`.
"""
    autoLoader(gd, ld, def) -> atom, or nothing

Call `system:'\$undefined_procedure'(Module, Name, Arity, Action)` for `def` in a query of its own, with the autoloader's
input context and `def` on the nesting; the atom `Action` it answers, or `nothing` (upstream's `ATOM_nil`) (pl-proc.c).
"""
function autoLoader(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Union{Nothing, T} where {T}
    answer::Union{Nothing, T} = nothing
    hook = lookupProcedure(mk_sym(T, Symbol("\$undefined_procedure")), 4, MODULE_system(gd))

    cid = PL_open_foreign_frame(ld)
    cid == 0 && return answer
    argv = PL_new_term_refs(ld, 4)
    PL_put_atom(ld, argv, gd.modules[def.module_].atom)
    PL_put_atom(ld, argv + 1, def.name)
    PL_put_integer(ld, argv + 2, def.arity)

    push_input_context(ld, mk_sym(T, :autoload))
    push!(ld.autoload_nesting, def)
    qid = PL_open_query(
        gd, ld, MODULE_system(gd), PL_Q_NODEBUG | PL_Q_PASS_EXCEPTION, hook, argv
    )
    if qid != 0
        if PL_next_solution(gd, ld, qid) != 0
            answer = PL_get_atom(ld, argv + 3)
        end
        PL_close_query(ld, qid)
    elseif PL_exception(ld, 0) != 0
        PL_clear_exception(ld)
    end
    pop!(ld.autoload_nesting)
    pop_input_context(ld)
    PL_discard_foreign_frame(ld, cid)
    return answer
end

# PORT: pl-proc.c trapUndefined
# DIVERGES: the database `gd` is an argument; the module is the definition's index into its table. The
# local data `ld` is an argument as upstream's `DECL_LD` (A1 of AUTOLOAD1): the autoloader's query runs on it.
# DIVERGES: the code after `retry:` is a `while true` loop (Julia has no `goto`): `goto retry` is the next round, `goto error` a
# `break`. The module and the functor of `def` are fixed through the retries, as upstream's `module` and `functor`.
# The autoloader branch is `test_autoload_loop` and `autoLoader` above.
# An undefined predicate during `gd.bootsession` is `sysError("Undefined predicate: ...")` (pl-proc.c:3051-3053, swipl-devel cbf4e189; :3027 skips the
# autoloader in the boot session).
"""
    trapUndefined(gd, ld, def) -> Definition

Resolve the undefined `def`: a definition `autoImport` finds through its module's supers; else, with the `autoload`
flag and outside the boot session, the autoloader's `'\$undefined_procedure'/4` (`autoLoader`: `fail` returns `def`,
`error` goes to the supervisor, `retry` goes round again once, a second `retry` is reported by `warning`); else
`def` itself, its supervisor `S_UNDEF` unless it is defined otherwise or its module's `unknown`
flag is `fail` (pl-proc.c).
"""
function trapUndefined(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Definition{T} where {T}
    m = gd.modules[def.module_]
    name = def.name
    arity = def.arity
    retry_times = 0
    while true                                          # retry:
        newdef = autoImport(gd, name, arity, m, ld)     # Auto import
        newdef !== nothing && return newdef
        if (def.flags & PROC_DEFINED) != 0 || getUnknownModule(gd, m) == UNKNOWN_FAIL
            return def                                  # Pred/Module does not want to trap
        end
        if truePrologFlag(ld, PLFLAG_AUTOLOAD) && !gd.bootsession   # Trap via exception/3
            test_autoload_loop(gd, ld, def) || return def
            answer = autoLoader(gd, ld, def)
            def = lookupProcedure(name, arity, m).definition        # lookupDefinition(functor, module)
            if answer !== nothing
                key = sym_key(answer)
                key == sym_key(mk_sym(T, :fail)) && return def
                key == sym_key(mk_sym(T, :error)) && break          # goto error
                if key == sym_key(mk_sym(T, :retry))
                    if retry_times != 0                 # retry_times++
                        text = string(
                            "[Thread ", PL_thread_self(ld),
                            "]: exception handler failed to define ",
                            _autoload_predicate_name(gd, def), "\n"
                        )
                        warning(gd, ld, text)           # pl-init.c warning()
                        return def
                    end
                    retry_times += 1
                    continue                            # goto retry
                end
            end
        end
        break
    end
    # error:
    if gd.bootsession                                   # pl-proc.c:3051: sysError("Undefined predicate: %s", ...)
        sysError(gd, ld, string("Undefined predicate: ", _autoload_predicate_name(gd, def)))
        return def
    end
    createUndefSupervisor(def)                          # No one wants to intercept
    return def
end

# PORT: pl-proc.c setDynamicDefinition
# DIVERGES: this method has no database and so takes no `LOCKDEF`: for the tests' database builders only, src calls the method with `gd`; and the form without `ld` is `_setDynamicDefinition!` (below): it does not read `protect_static_code`
# (it has no flags to read), so making a static predicate with clauses dynamic is allowed, as in a default swipl.
# `setDynamicDefinition_unlocked!` is the form with `ld` that reads the flag.
"""
    setDynamicDefinition!(def, isdyn) -> Bool

Make `def` dynamic (`:- dynamic`) or static: set or clear `P_DYNAMIC` and `P_TRANSACT`
(pl-proc.c). Returns true.
"""
function setDynamicDefinition!(def::Definition, isdyn::Bool)::Bool
    return _setDynamicDefinition!(nothing, def, isdyn)
end

# PORT: pl-proc.c setDynamicDefinition
# DIVERGES: the method with the database (TAB1 TB5): a wrapped (tabled) predicate keeps its wrapper and resets the wrapped supervisor
# (`freeCodesDefinition!` with `gd`); the method without it raises a named error for a wrapped predicate. The callers that have the
# database use this one. `ld` is the local data `setDynamicDefinition_unlocked` finds with `GET_LD`, which is the default; without
# one (a task attached to no engine) there is no flag `protect_static_code` to read.
"Make `def` dynamic or static under `LOCKDEF`; false with the error raised where `protect_static_code` refuses it (pl-proc.c)."
function setDynamicDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, isdyn::Bool,
    ld::Union{Nothing, PL_local_data{T}}=GET_LD(gd)
)::Bool where {T}
    PL_LOCK(gd, L_PREDICATE)
    try
        ld === nothing && return _setDynamicDefinition!(gd, def, isdyn)
        return setDynamicDefinition_unlocked!(gd, ld, def, isdyn)
    finally
        PL_UNLOCK(gd, L_PREDICATE)
    end
end

# PORT: pl-proc.c setDynamicDefinition_unlocked as setDynamicDefinition_unlocked!
# DIVERGES: `GET_LD` is the argument `ld` and the database `gd` is one too; the caller holds `L_PREDICATE`, as
# upstream. The `protect_static_code` branch is upstream's (pl-proc.c:3770-3773), the error
# `PL_error(NULL, 0, NULL, ERR_MODIFY_STATIC_PREDICATE, def)` is `PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "")` (src/pl-error.jl);
# the flags and the supervisor are set by `_setDynamicDefinition!` below, the one body of all the forms.
"""
    setDynamicDefinition_unlocked!(gd, ld, def, isdyn) -> Bool

Make `def` dynamic (`isdyn`) or static: set or clear `P_DYNAMIC` and `P_TRANSACT`, then reset the supervisor. Making a static
predicate that has clauses dynamic is a `permission_error(modify, static_procedure, PI)` while the flag `protect_static_code` is
true (pl-proc.c).
"""
function setDynamicDefinition_unlocked!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, isdyn::Bool
)::Bool where {T}
    if (isdyn && (def.flags & P_DYNAMIC) != 0) || (!isdyn && (def.flags & P_DYNAMIC) == 0)
        return true
    end
    if isdyn                                            # static --> dynamic
        if truePrologFlag(ld, PLFLAG_PROTECT_STATIC_CODE) &&
            hasClausesDefinition(gd, def) !== nothing
            return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "")
        end
    end
    return _setDynamicDefinition!(gd, def, isdyn)
end

# ORIGINAL (TAB1 TB5): the body of both `setDynamicDefinition!` methods; `gd === nothing` selects the 2-argument `freeCodesDefinition!`.
function _setDynamicDefinition!(
    gd::Union{Nothing, PL_global_data{T}}, def::Definition{T}, isdyn::Bool
)::Bool where {T}
    if (isdyn && (def.flags & P_DYNAMIC) != 0) || (!isdyn && (def.flags & P_DYNAMIC) == 0)
        return true
    end
    if isdyn                                            # static --> dynamic
        set(def, P_DYNAMIC | P_TRANSACT)
    else                                                # dynamic --> static
        clear(def, P_DYNAMIC | P_TRANSACT)
    end
    if gd === nothing
        freeCodesDefinition!(def, true)                 # reset to S_VIRGIN
    else
        freeCodesDefinition!(gd, def, true)             # reset to S_VIRGIN
    end
    return true
end

# PORT: pl-proc.c newClauseRef
"A clause reference to `clause` with index key `key` (pl-proc.c)."
newClauseRef(clause::Clause{T}, key::word) where {T} =
    ClauseRef{T}(nothing, key, clause, nothing)

# PORT: pl-proc.c setLastModifiedPredicate as setLastModifiedPredicate!
# (pl-proc.c:1336-1355 at the pin) DIVERGES: the form with `ld` and `flags` is upstream's: a generation of the transaction's space
# (`>= GEN_TRANSACTION_BASE`) is recorded in the transaction (`transaction_set_last_modified`); the form without them is for a
# generation of the global space only, and wakes no waiting thread (it has no `ld`: its callers are the tests' database builders,
# where no thread waits). The wakeup of the form with `ld`
# is upstream's `wakeupThreads(def, flags)` for a dynamic predicate (THR-A29).
"Record that a clause of `def` was added or erased at generation `gen`: `def.last_modified` is `gen` and the module's `last_modified` rises to it (pl-proc.c)."
function setLastModifiedPredicate!(
    gd::PL_global_data{T}, def::Definition{T}, gen::gen_t
)::Nothing where {T}
    m = gd.modules[def.module_]
    def.last_modified = gen                             # def->last_modified = gen
    while true                                          # do { ... } while ( lmm < gen && !COMPARE_AND_SWAP_UINT64(...) )
        lmm = m.last_modified
        lmm < gen && !COMPARE_AND_SWAP_UINT64(m, Val(:last_modified), lmm, gen) || break
    end
    return nothing
end
function setLastModifiedPredicate!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, gen::gen_t,
    flags::UInt32
)::Nothing where {T}
    if gen < GEN_TRANSACTION_BASE
        setLastModifiedPredicate!(gd, def, gen)
        if (def.flags & P_DYNAMIC) != 0                 # if ( ison(def, P_DYNAMIC) ) wakeupThreads(def, flags)
            wakeupThreads(gd, ld, def, flags)
        end
    else
        transaction_set_last_modified(ld, def, gen, flags)
    end
    return nothing
end

# PORT: pl-proc.c add_ssu_clause
# DIVERGES: `ld` is an argument, where upstream's `PL_error` reaches LD (since SSU1).
"""
    add_ssu_clause(ld, def, clause) -> Bool

The first clause of `def` decides whether it is an SSU predicate (`P_SSU_DET`): `clause`, an SSU
clause (`=>`, `?=>`) or not, may be added only to a predicate of its kind, or to one without
clauses, whose kind it then sets; otherwise `permission_error(assert, procedure, PI)` is raised
and false returned (pl-proc.c:1351-1369).
"""
function add_ssu_clause(
    ld::PL_local_data{T}, def::Definition{T}, clause::Clause{T}
)::Bool where {T}
    if (clause.flags & (SSU_COMMIT_CLAUSE | SSU_CHOICE_CLAUSE)) != 0
        if (def.flags & P_SSU_DET) == 0
            if def.impl_clauses.number_of_clauses == 0
                set(def, P_SSU_DET)
            else
                return PL_error(ld, ERR_PERMISSION_SSU_DEF, def)
            end
        end
    else
        if (def.flags & P_SSU_DET) != 0
            if def.impl_clauses.number_of_clauses == 0
                clear(def, P_SSU_DET)
            else
                return PL_error(ld, ERR_PERMISSION_SSU_DEF, def)
            end
        end
    end
    return true
end

# PORT: pl-proc.c freeClause
# (swipl-devel cbf4e189, src/pl-proc.c:1760-1769, with `unallocClause`, :1727-1743)
# DIVERGES: the RELEASE part only. A clause's memory is Julia's. What stays is the source-file references `assert_term!` took
# (`source_no`, `owner_no`), given back by `unallocClause!` so that the acquire/release pairs of the reload
# (`copy_clause_source`, `keep_clause`) stay balanced. Called where upstream's `release_clause` would reach it:
# `cleanDefinition!` (no clause reference count). `ld` is the running engine (upstream's `GET_LD` in
# `unregister_atom`), trailing and `nothing` where the caller has none. No caller reads an atom of the clause after this, so without `ld`
# no word is left for a collection to lose.
"Release the atom and source-file references of a clause that is not used (pl-proc.c `freeClause`)."
function freeClause!(
    gd::PL_global_data{T}, c::Clause{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    forAtomsInClause(a -> unregister_atom_clause(a, gd, ld), gd, c, ld)

    if (c.flags & DBREF_CLAUSE) != 0            # will be freed from symbol
        c.flags |= DBREF_ERASED_CLAUSE
    else
        unallocClause!(gd, c)
    end
    return nothing
end

# PORT: pl-proc.c assertDefinition
# DIVERGES: the predicate's update event is raised (EV1); `nothing` is upstream's NULL (since SSU1: `add_ssu_clause`
# refused the clause, its error raised, or, since EV1, a listener of the predicate raised), and `ld` is an argument, where upstream's `PL_error` reaches LD. A caller that
# selects clauses outside the VM (clause/2, retract/1, the index tests) runs `reconsiderIndexes!` and
# `update_primary_index!` itself before the next call of a static predicate, as the VM's `S_VIRGIN`
# does through `setDefaultSupervisor`.
"""
    assertDefinition!(gd, ld, def, clause, where_) -> ClauseRef, or nothing

Add `clause` to predicate `def` — at its start (`CL_START`), its end (`CL_END`) or before the
clause reference `where_` — keyed on the primary index, add it to the predicate's indexes, and
make it visible from a new generation of the database on (pl-proc.c). `nothing`, with
`permission_error(assert, procedure, PI)` raised in `ld` and nothing changed, when the clause would
mix SSU and normal clauses in `def` (`add_ssu_clause`).
"""
function assertDefinition!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}
)::Union{Nothing, ClauseRef{T}} where {T}
    if !add_ssu_clause(ld, def, clause)
        freeClause!(gd, clause, ld)                           # freeClause(clause);
        return nothing                                        # return NULL;
    end
    return _assertDefinition!(gd, ld, def, clause, where_)
end

# DIVERGES (no upstream function): a caller without local data — the tests' database builders —
# adds a clause that is not SSU to a predicate that is not SSU (asserted), where `add_ssu_clause`
# cannot raise; the rest is `assertDefinition`'s.
"""
    assertDefinition!(gd, def, clause, where_) -> ClauseRef

`assertDefinition!` for a normal clause of a predicate that holds no SSU clauses (asserted), with
no local data to raise an error in.
"""
function assertDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}
)::ClauseRef{T} where {T}
    @assert (clause.flags & CLAUSE_SSU_FLAGS) == 0 && (def.flags & P_SSU_DET) == 0
    return _assertDefinition!(gd, def, clause, where_)
end

# DIVERGES (no upstream function): without local data no listener of the predicate is called (the tests' database builders).
function _assertDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}
)::ClauseRef{T} where {T}
    return _assertDefinition!(gd, nothing, def, clause, where_)::ClauseRef{T}
end

# From pl-proc.c assertDefinition (pl-proc.c:1409-1489): everything after `add_ssu_clause`.
# The update event (pl-proc.c:1472-1478) is raised when `ld` is given and `def` has listeners: a veto (a listener that
# raised) takes the clause out again and returns `nothing`.
"`assertDefinition`'s body after `add_ssu_clause`: link `clause` into `def` at `where_` (pl-proc.c)."
function _assertDefinition!(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, def::Definition{T},
    clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}
)::Union{Nothing, ClauseRef{T}} where {T}
    key = argKey(gd, Code(clause, 1), Int(def.impl_clauses.primary_index))
    cref = newClauseRef(clause, key)
    clause.generation_created =
        ld === nothing ? max_generation(def) : max_generation(ld, def)   # invisible while it is linked in
    clause.generation_erased = gen_t(1)
    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:1426-1463)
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
    end
    if ld !== nothing && ld.transaction.generation != 0 && (def.flags & P_TRANSACT) != 0
        tr = ld.transaction
        if tr.generation < tr.gen_max
            tr.generation += 1
            clause.generation_created = tr.generation
            clause.generation_erased = max_generation(ld, def)
        else
            PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :transaction_generations))   # PL_representation_error("transaction_generations")
            retractClauseDefinition!(gd, ld, def, clause, false)      # goto error
            return nothing
        end
    else
        PL_LOCK(gd, L_GENERATION)                       # pl-proc.c:1474-1477
        gen = (@atomic :monotonic gd._generation) + gen_t(1)
        @atomic :release gd._generation = gen
        clause.generation_created = gen                 # clause->generation.created = ++GD->_generation
        clause.generation_erased =
            ld === nothing ? max_generation(def) : max_generation(ld, def)
        PL_UNLOCK(gd, L_GENERATION)
    end
    if ld === nothing
        setLastModifiedPredicate!(gd, def, clause.generation_created)   # setLastModifiedPredicate(def, …created, TWF_ASSERT)
        return cref
    end
    if def.events !== nothing && (ld.transaction.flags & TR_BULK) == 0 &&   # def->events && !(LD->transaction.flags&TR_BULK)
        !predicate_update_event(
            gd,
            ld,
            def,
            mk_sym(T, where_ === CL_START ? :asserta : :assertz),
            clause,
            UInt32(0)
        )
        retractClauseDefinition!(gd, ld, def, clause, false)          # error: retractClauseDefinition(def, clause, false)
        return nothing
    end
    setLastModifiedPredicate!(gd, ld, def, clause.generation_created, TWF_ASSERT)
    if ld.transaction.generation != 0 &&
        clause.generation_created >= ld.transaction.gen_base
        transaction_assert_clause(ld, clause, where_)
    end
    return cref
end

# PORT: pl-proc.c assertProcedure as assertProcedure!
# DIVERGES: the database `gd` is an argument (upstream: GD), and the local data `ld` (since SSU1:
# `assertDefinition!` may raise); `getProcDefinition(proc)` since THR-T15 (the calling thread's instance of a thread-local predicate).
"Add `clause` to procedure `proc` at `where_` (pl-proc.c): see [`assertDefinition!`](@ref); `nothing` when refused."
assertProcedure!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}, clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}
) where {T} = assertDefinition!(gd, ld, getProcDefinition(gd, ld, proc), clause, where_)

# PORT: pl-proc.c retract_clause
# The counts are kept as `considerClauseGC!` says; upstream notifies no incremental table here (`setLastModifiedPredicate` does).
# DIVERGES: the database and the local data are arguments. The break-points of the clause are cleared with
# `clearBreakPointsClause` (pl-proc.c:1704, BRK1) when there is local data to run the listeners in. `ld` is `nothing` where there is
# no local data (the tests' database builders, `retractClauseDefinition!` without `ld`): then no transaction runs, no break-point is
# cleared and `setLastModifiedPredicate!` takes the global generation. The transaction branch (pl-proc.c:1652-1664) gives the clause its erase generation from the transaction's
# space for a predicate with P_TRANSACT; `GEN_TR_DISCARD_ASSERT` (a discarded transaction's clause) does not set the last-modified
# mark (pl-proc.c:1701).
"""
    retract_clause!(gd, ld, clause, generation) -> Bool

Retract `clause`: it becomes invisible from `generation` on — or, given 0, from a new generation
of the database (the transaction's, inside one). False when it was already retracted (pl-proc.c).
"""
function retract_clause!(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, clause::Clause{T},
    generation::gen_t
)::Bool where {T}
    def = clause.predicate
    if generation != 0
        if clause.generation_erased > generation
            clause.generation_erased = generation
        end
    elseif ld !== nothing && ld.transaction.generation != 0 && (def.flags & P_TRANSACT) != 0
        tr = ld.transaction
        if tr.generation < tr.gen_max
            if clause.generation_erased >= tr.generation
                tr.generation += 1
                clause.generation_erased = tr.generation
            end
        else
            return PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :transaction_generations))
        end
    else
        PL_LOCK(gd, L_GENERATION)                       # pl-proc.c:1663-1670
        gen = @atomic :monotonic gd._generation
        if clause.generation_erased >= gen
            egen = gen + gen_t(1)
            clause.generation_erased = egen
            @atomic :release gd._generation = egen      # MEMORY_RELEASE(); GD->_generation = egen
        end
        PL_UNLOCK(gd, L_GENERATION)
    end
    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:1673-1687)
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
    end
    size = 8 * (sizeofClause(length(clause.codes)) + SIZEOF_CREF_CLAUSE)    # bytes
    ATOMIC_ADD(gd, Val(:clauses_erased_size), size)     # ATOMIC_ADD(&GD->clauses.erased_size, size)
    (def.flags & P_DIRTYREG) != 0 && ATOMIC_SUB(gd, Val(:clauses_dirty), 1)     # ATOMIC_DEC(&GD->clauses.dirty)
    registerDirtyDefinition!(gd, ld, def)
    ATOMIC_SUB(gd.modules[def.module_], Val(:code_size), size)              # ATOMIC_SUB(&def->module->code_size, size)
    if generation != GEN_TR_DISCARD_ASSERT
        if ld === nothing
            setLastModifiedPredicate!(gd, def, clause.generation_erased)      # …, TWF_RETRACT
        else
            setLastModifiedPredicate!(gd, ld, def, clause.generation_erased, TWF_RETRACT)
        end
    end
    ld === nothing && return true                       # DIVERGES: no local data, no listener to run (see above)
    return clearBreakPointsClause(gd, ld, clause) >= 0  # -1: a listener of the event `retract` raised
end
"`retract_clause!` without local data: no transaction (pl-proc.c)."
function retract_clause!(
    gd::PL_global_data{T}, clause::Clause{T}, generation::gen_t
)::Bool where {T}
    return retract_clause!(gd, nothing, clause, generation)
end

# PORT: pl-proc.c retractClauseDefinition
# DIVERGES: the database and the local data are arguments (the break-points are cleared in `retract_clause!`). The method without `ld` raises no
# update event (`notify` is kept for the signature: the tests' database builders, which have no local data).
"Retract `clause` of `def` (pl-proc.c) without telling the listeners of `def`."
retractClauseDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, clause::Clause{T}, notify::Bool
) where {T} = retract_clause!(gd, nothing, clause, gen_t(0))

# PORT: pl-proc.c retractClauseDefinition
# DIVERGES: as above; the update event (pl-proc.c:1706-1712) is raised, with `ld` to run the listeners in, unless the transaction is
# a bulk one (TR_BULK); inside a transaction (P_TRANSACT) the retract is first offered to `transaction_retract_clause` (pl-proc.c:1714-1721).
"Retract `clause` of `def` (pl-proc.c): erase/1, retract/1 and retractall/1 come through here; false when a listener raised."
function retractClauseDefinition!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, clause::Clause{T},
    notify::Bool
)::Bool where {T}
    if def.events !== nothing && notify && (ld.transaction.flags & TR_BULK) == 0 &&
        !predicate_update_event(gd, ld, def, mk_sym(T, :retract), clause, UInt32(0))
        return false
    end

    if ld.transaction.generation != 0 && (def.flags & P_TRANSACT) != 0
        rc = transaction_retract_clause(gd, ld, clause)
        if rc == 1
            return true
        end
        if rc < 0
            return false
        end
    end
    return retract_clause!(gd, ld, clause, gen_t(0))
end

# PORT: pl-proc.c find_prev
"The clause reference before `cref` in `def`'s clause list; `prev` is the likely one (pl-proc.c)."
function find_prev(
    def::Definition{T}, prev::Union{Nothing, ClauseRef{T}}, cref::ClauseRef{T}
)::Union{Nothing, ClauseRef{T}} where {T}
    if (prev === nothing && def.impl_clauses.first_clause === cref) ||
        (prev !== nothing && prev.next === cref)
        return prev
    end
    p = def.impl_clauses.first_clause
    while p !== nothing
        if p.next === cref
            return p
        end
        p = p.next
    end
    @assert false "find_prev: clause reference not in the clause list"
    return nothing
end

# PORT: pl-proc.c announceErasedClause
"Tell the listeners of the `erase` event that `clause` is going (pl-proc.c): false when a listener raised."
function announceErasedClause(
    gd::PL_global_data{T}, ld::PL_local_data{T}, clause::Clause{T}
)::Bool where {T}
    return callEventHook(gd, ld, PLEV_ERASED_CLAUSE, clause)
end

# PORT: pl-proc.c cleanDefinition
# DIVERGES: the `erase` event (`announceErasedClause`) is raised when `gd` and `ld` are
# given (EV1), `rcp` (upstream's `bool *`) a `Ref`; the method without them is the tests' (no listeners), and the
# unlinked references are left to the garbage collector (upstream lingers them on `GD->clauses.lingering`, `lingerClauseRef`) — an
# unlinked reference keeps its `next`, so an enumeration standing on it continues. The DEFINITION's own list is ported (STRUCT-C):
# `free_lingering!(def, active)` closes the block as upstream does (pl-proc.c:1909); what lingers on it is put there by
# `linger_always!` (the wrapper reference of pl-wrap.c, the clause-list references of `gcClauseBucket!` (STRUCT-D, given `gd`); the other
# index references of pl-index.c are waiting, see src/pl-index.jl). `LOCKDEF` as upstream (try/finally: forced, a Julia exception must not leave it held); the caller sets `cgc_active`, which
# upstream asserts.
# DIVERGES: no clause reference count (declared at src/pl-incl.jl, `clause`): upstream lingers the unlinked reference
# (`lingerClauseRef`) and `gcClauseRefs` → `release_clause` → `freeClause` later; here the clause is freed (its atom and
# source-file references released) as it is unlinked, once. Without `gd` (no atom table) nothing is released.
"""
Unlink from `def`'s clause list every erased clause no generation in use can see, then clean its
indexes; the number removed (pl-proc.c).
"""
function cleanDefinition!(
    gd::Union{Nothing, PL_global_data{T}}, ld::Union{Nothing, PL_local_data{T}},
    def::Definition{T},
    ddi::dirty_def_info{T}, start::gen_t, tr_starts::Union{Nothing, Vector{gen_t}},
    rcp::Base.RefValue{Bool}
)::Int where {T}
    removed = 0
    if mustCleanDefinition(def) && (ddi.flags & DDI_MARKING) != 0
        prev::Union{Nothing, ClauseRef{T}} = nothing
        cref = def.impl_clauses.first_clause
        while cref !== nothing && def.impl_clauses.erased_clauses != 0
            cl = cref.clause::Clause{T}
            if (cl.flags & CL_ERASED) != 0 && ddi_is_garbage(ddi, start, tr_starts, cl)
                if gd !== nothing && ld !== nothing && !announceErasedClause(gd, ld, cl)
                    rcp[] = false                       # *rcp = false
                end
                gd === nothing || PL_LOCK(gd, L_PREDICATE)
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
                        ATOMIC_SUB(
                            gd,
                            Val(:clauses_erased_size),
                            8 * (sizeofClause(ncodes) + SIZEOF_CREF_CLAUSE)
                        )
                        ATOMIC_SUB(gd, Val(:statistics_codes), ncodes)
                    end
                finally
                    gd === nothing || PL_UNLOCK(gd, L_PREDICATE)
                end
                # lingerClauseRef(cref) … release_clause → freeClause: see DIVERGES above
                gd === nothing || freeClause!(gd, cl, ld)
            else
                prev = cref
            end
            cref = cref.next
        end
        if removed != 0
            gd === nothing || PL_LOCK(gd, L_PREDICATE)
            try
                cleanClauseIndexes!(gd, def, def.impl_clauses, ddi, start, tr_starts)
            finally
                gd === nothing || PL_UNLOCK(gd, L_PREDICATE)
            end
        end
        active = ddi_oldest_generation(ddi)             # gen_t active = ddi_oldest_generation(ddi)
        if start < active
            active = start
        end
        free_lingering!(def, active, gd, ld)            # free_lingering(&def->lingering, active)
    end
    return removed
end

# DIVERGES (no upstream function): the tests' call: no `erase` event and no result.
function cleanDefinition!(
    def::Definition{T}, ddi::dirty_def_info{T}, start::gen_t
)::Int where {T}
    return cleanDefinition!(nothing, nothing, def, ddi, start, nothing, Ref(true))
end

# PORT: pl-proc.c mustCleanDefinition
"True when `def` has erased clauses to collect (pl-proc.c)."
mustCleanDefinition(def::definition)::Bool = def.impl_clauses.erased_clauses > 0

# ── dirty definition info (pl-proc.c) ───────────────────────────────────────────────────────────
# A clause can be collected if it is invisible in all registered access generations. Up to
# PROC_DIRTY_GENS generations are kept one by one; beyond, the record keeps their interval.

# PORT: pl-proc.c ddi_new
"A dirty-definition record for `def`, not yet marking (pl-proc.c)."
ddi_new(def::Definition{T}) where {T} =
    dirty_def_info{T}(0x0000, 0x0000, def, zeros(gen_t, PROC_DIRTY_GENS))

# PORT: pl-proc.c ddi_reset
"Start marking: no access generations recorded (pl-proc.c)."
function ddi_reset!(ddi::dirty_def_info)::Nothing
    ddi.count = 0x0000
    ddi.flags = DDI_MARKING
    return nothing
end

# PORT: pl-proc.c ddi_generation_name
# DIVERGES: upstream's body is under `O_DEBUG` (its only callers are `DEBUG(MSG_CGC_...)` calls); a String in place of the
# `buffer_string(s, BUF_DISCARDABLE)` of a 1024-byte stack buffer.
"The text `{g1 g2 ...}` (or `{f-t f-t ...}` once intervals) of a dirty definition's access generations (pl-proc.c)."
function ddi_generation_name(ddi::dirty_def_info)::String
    io = IOBuffer()
    write(io, '{')
    if (ddi.flags & DDI_INTERVALS) == 0
        for i in 1:Int(ddi.count)
            write(io, i == 1 ? "" : " ", generationName(ddi.access[i]))
        end
    else
        # upstream's index, 0-based, advanced twice per pair
        i = 0
        while i < Int(ddi.count)
            f = ddi.access[i + 1]
            t = ddi.access[i + 2]
            i += 2
            write(io, i == 2 ? "" : " ", generationName(f), "-", generationName(t))
        end
    end
    write(io, '}')
    return String(take!(io))
end

# PORT: pl-proc.c ddi_contains_gen
"True when access generation `access` is already recorded (pl-proc.c)."
function ddi_contains_gen(ddi::dirty_def_info, access::gen_t)::Bool
    if (ddi.flags & DDI_INTERVALS) == 0
        for i in 1:Int(ddi.count)
            if ddi.access[i] == access
                return true
            end
        end
    else
        i = 1
        while i <= Int(ddi.count)
            f = ddi.access[i]
            t = ddi.access[i + 1]
            i += 2
            if access >= f && access <= t
                return true
            end
        end
    end
    return false
end

# PORT: pl-proc.c ddi_to_intervals
"Collapse the recorded generations and `access` into one interval (pl-proc.c)."
function ddi_to_intervals!(ddi::dirty_def_info, access::gen_t)::Nothing
    min = access
    max = access
    for i in 1:Int(ddi.count)
        a = ddi.access[i]
        if a < min
            min = a
        end
        if a > max
            max = a
        end
    end
    ddi.access[1] = min
    ddi.access[2] = max
    ddi.count = 0x0002
    ddi.flags |= DDI_INTERVALS
    return nothing
end

# PORT: pl-proc.c ddi_interval_add_access_gen
"Widen the recorded interval to include `access` (pl-proc.c)."
function ddi_interval_add_access_gen!(ddi::dirty_def_info, access::gen_t)::Nothing
    if access < ddi.access[1]
        ddi.access[1] = access
    end
    if access > ddi.access[2]
        ddi.access[2] = access
    end
    return nothing
end

# PORT: pl-proc.c ddi_add_access_gen
"Record that the predicate is accessed in generation `access`, while marking (pl-proc.c)."
function ddi_add_access_gen!(ddi::dirty_def_info, access::gen_t)::Nothing
    if (ddi.flags & DDI_MARKING) != 0
        if !ddi_contains_gen(ddi, access)
            if (ddi.flags & DDI_INTERVALS) == 0
                if ddi.count < PROC_DIRTY_GENS
                    ddi.count += 0x0001
                    ddi.access[ddi.count] = access
                else
                    ddi_to_intervals!(ddi, access)
                end
            else
                ddi_interval_add_access_gen!(ddi, access)
            end
        end
    end
    return nothing
end

# PORT: pl-incl.h GEN_TRMAX
"The last generation of the transaction whose generations contain `g0` (pl-incl.h)."
GEN_TRMAX(g0::gen_t)::gen_t = g0 | (GEN_TRANSACTION_SIZE - gen_t(1))

# PORT: pl-proc.c ddi_is_garbage
# (pl-proc.c:2487-2524 at the pin) `tr_starts` holds the current generation of every transaction that runs (`markPredicatesInEnvironments`).
# DIVERGES: the buffer is a vector, `nothing` upstream's NULL. The method without it is the tests'.
"""
True when erased clause `cl` can be collected: erased before clause GC started, or by a transaction at a generation none of the
running ones (`tr_starts`) is at or before, and invisible in every generation the predicate is accessed in (pl-proc.c).
"""
function ddi_is_garbage(
    ddi::dirty_def_info, start::gen_t, tr_starts::Union{Nothing, Vector{gen_t}}, cl::clause
)::Bool
    @assert (ddi.flags & DDI_MARKING) != 0
    erased = cl.generation_erased
    if erased >= start
        if erased >= GEN_TRANSACTION_BASE && tr_starts !== nothing && !isempty(tr_starts)
            for g0 in tr_starts
                if erased >= g0 && erased < GEN_TRMAX(g0)
                    return false
                end
            end
        else
            return false
        end
    end
    if (ddi.flags & DDI_INTERVALS) == 0
        for i in 1:Int(ddi.count)
            if GLOBALLY_VISIBLE_CLAUSE(cl, ddi.access[i])
                return false
            end
        end
    else
        @assert ddi.count == 2
        f = ddi.access[1]
        t = ddi.access[2]
        if !(cl.generation_erased < f || cl.generation_created > t)
            return false
        end
    end
    return true
end

"`ddi_is_garbage` with no transaction running (pl-proc.c)."
ddi_is_garbage(ddi::dirty_def_info, start::gen_t, cl::clause)::Bool =
    ddi_is_garbage(ddi, start, nothing, cl)

# PORT: pl-proc.c ddi_oldest_generation
"The oldest generation the predicate is accessed in; `GEN_MAX` when none (pl-proc.c)."
function ddi_oldest_generation(ddi::dirty_def_info)::gen_t
    oldest = GEN_MAX
    if (ddi.flags & DDI_INTERVALS) == 0
        for i in 1:Int(ddi.count)
            if ddi.access[i] < oldest
                oldest = ddi.access[i]
            end
        end
    else
        i = 1
        while i <= Int(ddi.count)
            f = ddi.access[i]
            if f < oldest
                oldest = f
            end
            i += 2
        end
    end
    return oldest
end

# PORT: pl-proc.c considerClauseGC
# DIVERGES: (1) `GD->clauses.erased_size`, `GD->clauses.dirty` and `GD->statistics.codes` are kept as upstream keeps them (`ATOMIC_ADD` and
# `ATOMIC_SUB` where a clause is asserted, erased and reclaimed), with two places moved: a clause leaves `erased_size` and `codes` when clause
# GC unlinks it (`cleanDefinition!`; upstream: when its last reference goes, `release_clause`, and the kernel counts no references), and it
# enters `codes` when it is listed (`assertDefinition!`; upstream: when it is compiled), so a clause that is refused is never counted.
# The `(size_t)-1` value of `GD->clauses.dirty` ("already kicked in") is never set, upstream included, so its test is not written.
# (2) No `DEBUG(MSG_CGC_CONSIDER, ...)` messages. (3) `cgc_stats` and `cgc_thread_stats` are in src/pl-thread.jl (pl-thread.c).
"""
    considerClauseGC!(gd, ld) -> Bool

Whether clause GC should be started now: too much erased-clause space since the last run, or (at most once every 500 inferences) the
erased clauses a search skipped cost more than marking the stacks and scanning the dirty predicates (pl-proc.c).
"""
function considerClauseGC!(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Bool where {T}
    if gd.clauses_cgc_space_factor > 0
        pending = (gd.clauses_erased_size % UInt) - (gd.clauses_erased_size_last % UInt)   # size_t: wraps
        codesize = (gd.statistics_codes % UInt) * UInt(sizeof(code))
        if pending > codesize ÷ UInt(gd.clauses_cgc_space_factor) &&
            gd.halt_cleaning == CLN_NORMAL
            return true
        end
    end

    if ld.statistics.inferences > ld.clauses_cgc_inferences
        ld.clauses_cgc_inferences = ld.statistics.inferences + 500
        stats = cgc_stats()
        stats.dirty_pred_clauses = gd.clauses_dirty
        cgc_thread_stats(ld, stats) || return false
        rgc =
            Float64(stats.erased_skipped) >
            Float64(stats.local_size) * gd.clauses_cgc_stack_factor +
            Float64(stats.dirty_pred_clauses) * gd.clauses_cgc_clause_factor
        return rgc && gd.halt_cleaning == CLN_NORMAL
    end

    return false
end

# PORT: pl-proc.c registerDirtyDefinition
# DIVERGES: the database and the local data are arguments. A caller that has no engine (`nothing`: the tests' database builders, and the
# destruction of a definition by its last owner, which gets none) registers and asks for no collection: the next caller with one does. So does
# a caller whose engine is attached to no database (`ld.GD === nothing`): the signal functions read the collector's record from there.
"Register `def` as having erased clauses, and ask for clause GC when there is enough to collect (pl-proc.c)."
function registerDirtyDefinition!(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, def::Definition{T}
)::Nothing where {T}
    gd.halt_cleaning == CLN_DATA && return nothing

    if (def.flags & P_DIRTYREG) == 0
        ddi = ddi_new(def)
        PL_LOCK(gd, L_TABLE)
        try
            if get!(gd.procedures_dirty, def, ddi) === ddi
                set(def, P_DIRTYREG)
                ATOMIC_ADD(gd, Val(:clauses_dirty), Int(def.impl_clauses.number_of_clauses))
            end
        finally
            PL_UNLOCK(gd, L_TABLE)
        end
    end
    (ld === nothing || ld.GD === nothing) && return nothing
    if !isSignalledGCThread(ld, SIG_CLAUSE_GC) &&       # already asked for
        !(@atomic gd.clauses_cgc_active) &&             # currently running
        considerClauseGC!(gd, ld)
        signalGCThread(ld, SIG_CLAUSE_GC)
    end
    return nothing
end

"`registerDirtyDefinition!` for a caller without an engine (pl-proc.c)."
registerDirtyDefinition!(gd::PL_global_data{T}, def::Definition{T}) where {T} =
    registerDirtyDefinition!(gd, nothing, def)

# PORT: pl-proc.c unregisterDirtyDefinition
# DIVERGES (here and in `registerDirtyDefinition!`): `GD->procedures.dirty` is a `Dict` under `L_TABLE` where upstream's table is lock-free.
# `L_PREDICATE` may be held by the caller (`abolishProcedure!`, `maybeUnregisterDirtyDefinition!`) and is not recursive, so it cannot serve;
# `L_TABLE` is a leaf: nothing is locked while it is held.
"Forget that `def` has erased clauses (pl-proc.c)."
function unregisterDirtyDefinition!(
    gd::PL_global_data{T}, def::Definition{T}
)::Nothing where {T}
    PL_LOCK(gd, L_TABLE)
    try
        if haskey(gd.procedures_dirty, def)
            delete!(gd.procedures_dirty, def)
            clear(def, P_DIRTYREG)
            ATOMIC_SUB(gd, Val(:clauses_dirty), Int(def.impl_clauses.number_of_clauses))
        end
    finally
        PL_UNLOCK(gd, L_TABLE)
    end
    return nothing
end

# PORT: pl-proc.c maybeUnregisterDirtyDefinition
# A predicate is erased (`P_ERASED`) by `destroyDefinition!`: a predicate of a destroyed module, an instance of a thread that ended.
"Unregister `def` when clause GC left it no erased clauses; finish destroying an erased predicate (pl-proc.c)."
function maybeUnregisterDirtyDefinition!(
    gd::PL_global_data{T}, def::Definition{T},
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    if (def.flags & P_DIRTYREG) != 0 && def.impl_clauses.erased_clauses == 0
        PL_LOCK(gd, L_PREDICATE)                        # see (*): a race with removeClausesPredicate
        try
            if (def.flags & P_DIRTYREG) != 0 && def.impl_clauses.erased_clauses == 0
                unregisterDirtyDefinition!(gd, def)
            end
        finally
            PL_UNLOCK(gd, L_PREDICATE)
        end
    end
    (def.flags & P_ERASED) != 0 && delayedDestroyDefinition!(gd, def, ld)
    return nothing
end

# ORIGINAL: `printMessage(ATOM_informational, PL_FUNCTOR_CHARS, "cgc", 1, PL_CHARS, "start")` of `pl_garbage_collect_clauses`.
"Print the message `cgc(start)`; false when that raised."
function _cgc_message_start(ld::PL_local_data{T})::Bool where {T}
    msg = PL_new_term_ref(ld)
    a = PL_new_term_ref(ld)
    return PL_unify_functor(ld, msg, mk_sym(T, :cgc), 1) && _PL_get_arg(ld, 1, msg, a) &&
           PL_unify_atom(ld, a, mk_sym(T, :start)) &&
           printMessage(ld, :informational, msg)
end

# ORIGINAL: `printMessage(ATOM_informational, PL_FUNCTOR_CHARS, "cgc", 1, PL_FUNCTOR_CHARS, "done", 4, ...)` of `pl_garbage_collect_clauses`.
"Print the message `cgc(done(Removed, Bytes, Pending, Time))`; false when that raised."
function _cgc_message_done(
    ld::PL_local_data{T}, removed::Int, reclaimed::Int, pending::Int, t::Float64
)::Bool where {T}
    msg = PL_new_term_ref(ld)
    done = PL_new_term_ref(ld)
    a = PL_new_term_ref(ld)
    return PL_unify_functor(ld, msg, mk_sym(T, :cgc), 1) &&
           _PL_get_arg(ld, 1, msg, done) &&
           PL_unify_functor(ld, done, mk_sym(T, :done), 4) &&
           _PL_get_arg(ld, 1, done, a) && PL_unify_int64(ld, a, removed) &&
           _PL_get_arg(ld, 2, done, a) && PL_unify_int64(ld, a, reclaimed) &&
           _PL_get_arg(ld, 3, done, a) && PL_unify_int64(ld, a, pending) &&
           _PL_get_arg(ld, 4, done, a) && PL_unify_float(ld, a, t) &&
           printMessage(ld, :informational, msg)
end

# ORIGINAL (S13JETPKG): the run of `pl_garbage_collect_clauses` between the claim of `cgc_active` and the label `out:`, a function of its own.
"The body of `pl_garbage_collect_clauses!`: false when a message or a listener raised."
function _cgc_run!(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    removed = 0
    erased_pending = gd.clauses_erased_size
    t0 = ThreadCPUTime(CPU_USER)
    start_gen = global_generation(gd)
    verbose = truePrologFlag(ld, PLFLAG_TRACE_GC) && ld.in_print_message == 0
    tr_starts = gen_t[]                             # initBuffer(&tr_starts)

    if verbose && !_cgc_message_start(ld)
        return false                                # goto out: the caller clears cgc_active
    end

    PL_LOCK(gd, L_TABLE)
    try
        for ddi in values(gd.procedures_dirty)
            ddi_reset!(ddi)                         # see (*)
        end
    finally
        PL_UNLOCK(gd, L_TABLE)
    end
    gd.thread_enabled && _membarrier()              # the running engines' stores arrive before they are read
    markPredicatesInEnvironments!(ld, gd, tr_starts)
    forThreadLocalDataUnsuspended(
        ld, (e, starts) -> markPredicatesInEnvironments!(e, gd, starts), tr_starts
    )
    markPredicatesHostEngines(gd, ld, tr_starts)    # DIVERGES: the engines no thread record names (see there)
    rcp = Ref(true)                                 # `&rc` of cleanDefinition()
    PL_LOCK(gd, L_TABLE)
    dirty = try
        collect(gd.procedures_dirty)                # maybeUnregister… deletes entries
    finally
        PL_UNLOCK(gd, L_TABLE)
    end
    for (def, ddi) in dirty
        if (def.flags & P_FOREIGN) == 0 && def.impl_clauses.erased_clauses > 0
            removed += cleanDefinition!(gd, ld, def, ddi, start_gen, tr_starts, rcp)
        end
        maybeUnregisterDirtyDefinition!(gd, def, ld)
    end
    rc = rcp[]
    gd.clauses_cgc_count += 1                       # GD->clauses.cgc_count++
    gd.clauses_cgc_reclaimed += removed             # cgc_reclaimed += removed
    gct = ThreadCPUTime(CPU_USER) - t0
    gd.clauses_cgc_time += gct                      # cgc_time += (gct=ThreadCPUTime(CPU_USER) - t0)
    gd.clauses_erased_size_last = gd.clauses_erased_size     # GD->clauses.erased_size_last = GD->clauses.erased_size
    if verbose
        rc = _cgc_message_done(
            ld, removed, erased_pending - gd.clauses_erased_size,
            gd.clauses_erased_size, gct
        )
    end
    return rc
end

# PORT: pl-proc.c pl_garbage_collect_clauses
# (pl-proc.c:2684-2778 at the pin) The label `out:`, where upstream clears `cgc_active`, is a `finally` (DIVERGES, forced: a Julia
# exception in the run would leave it true, and no clause GC would ever run again).
# False when a message or a listener of the `erase` event raised (`cleanDefinition`'s `rcp`); with the messages on, the last one's
# result replaces the listener's, as upstream. `trace_gc` prints `cgc(start)` and `cgc(done(Removed, Bytes, Pending, Time))`.
# DIVERGES: no list of lingering references (`gcClauseRefs`: an unlinked reference is the garbage collector's)
# (the counts `cgc_count`, `cgc_reclaimed`, `cgc_time` are kept: `statistics(cgc|cgc_gained|cgc_time, V)`, MISC3; `GD->clauses.erased_size_last` is set from `_statistics_erased`); the predicates a
# running enumeration accesses are those it registered with `pushPredicateAccessObj!`.
"""
    pl_garbage_collect_clauses!(gd, ld) -> Bool

`garbage_collect_clauses/0`: collect every erased clause no generation in use can see — erased
before clause GC started, and invisible to every enumeration still running (pl-proc.c).
"""
function pl_garbage_collect_clauses!(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Bool where {T}
    rc = true
    # DIVERGES: the size of `GD->procedures.dirty` is read under L_TABLE (upstream: without a lock; ours is a `Dict`, DK-8)
    PL_LOCK(gd, L_TABLE)
    ndirty = length(gd.procedures_dirty)
    PL_UNLOCK(gd, L_TABLE)
    if ndirty > 0 &&
        (@atomicreplace gd.clauses_cgc_active false => true).success    # COMPARE_AND_SWAP_INT(&…cgc_active, false, true)
        rc = try
            _cgc_run!(gd, ld)
        finally                                         # out: every way out of the run, as upstream
            @atomic gd.clauses_cgc_active = false
        end
    end
    return rc
end

# PORT: pl-proc.c resetProcedure
# DIVERGES: the tabling attributes are cleared and the update listeners destroyed
# (EV1). Upstream's
# `def->impl.any.defined` (the union member overlaying the first clause or the foreign function) is the first clause or
# the foreign function index.
"Reset `proc`'s definition to a pristine one but for `SPY_ME` and `P_DIRTYREG`; `isnew`: drop the indexes at once (pl-proc.c)."
function resetProcedure!(proc::Procedure{T}, isnew::Bool)::Nothing where {T}
    return _resetProcedure!(nothing, proc, isnew)
end

# PORT: pl-proc.c resetProcedure
# DIVERGES: the method with the database (TAB1 TB5), see `setDynamicDefinition!`: a wrapped (tabled) predicate is reset by
# `freeCodesDefinition!(gd, ...)`; the method without it asserts that there is none.
"As `resetProcedure!(proc, isnew)`, for a database (pl-proc.c)."
function resetProcedure!(
    gd::PL_global_data{T}, proc::Procedure{T}, isnew::Bool
)::Nothing where {T}
    return _resetProcedure!(gd, proc, isnew)
end

# ORIGINAL (TAB1 TB5): the body of both `resetProcedure!` methods; `gd === nothing` selects the 2-argument `freeCodesDefinition!`.
function _resetProcedure!(
    gd::Union{Nothing, PL_global_data{T}}, proc::Procedure{T}, isnew::Bool
)::Nothing where {T}
    def = proc.definition
    if (def.flags & P_DYNAMIC) != 0 || !_impl_any_defined(def)
        isnew = true
    end
    if gd !== nothing && (def.flags & P_DIRTYREG) != 0
        ATOMIC_SUB(gd, Val(:clauses_dirty), Int(def.impl_clauses.number_of_clauses))
    end
    userpred = _userpred(def.name)
    while true
        flags0 = def.flags
        flags = flags0 ⊻ (flags0 & ~(SPY_ME | P_DIRTYREG))
        if userpred
            flags |= TRACE_ME
        end
        COMPARE_AND_SWAP_UINT64(def, Val(:flags), flags0, flags) && break
    end
    def.impl_clauses.number_of_clauses = 0x00000000
    if gd === nothing                                   # (no atom table at hand: the names' and closures' atoms stay registered)
        def.events = nothing
    else
        destroy_event_list!(gd, def)                    # if ( def->events ) destroy_event_list(&def->events) (EV1)
    end
    def.tabling === nothing || tbl_reset_tabling_attributes!(def)   # if ( def->tabling ) tbl_reset_tabling_attributes(def)
    deleteIndexes!(def, def.impl_clauses, isnew, gd)
    if gd === nothing
        freeCodesDefinition!(def, !isnew)
    else
        freeCodesDefinition!(gd, def, !isnew)
    end
    return nothing
end

# PORT: pl-proc.c removeClausesPredicate
# (pl-proc.c:1568-1633 at the pin) The marking runs under `L_GENERATION` as upstream's; the region is a try/finally (DIVERGES,
# forced: a Julia exception inside it would leave the C lock held; path to close: none needed, the C cannot raise there).
# At the final cleanup (`CLN_DATA`) the clauses are released at once and the list is emptied; the answer is 0, as upstream.
# DIVERGES: no `acquire_def`/`release_def` (the unlinked references are the garbage collector's) and no count `GD->clauses.erased`
# (`_statistics_erased` adds it up); `registerRetracted` is empty in a release build; the database `gd` is an argument. No clause
# reference count: `freeClauseRef` is `freeClause!`, so a clause an index still lists is released here too, and one freed once is
# never met again (the list is empty).
"Mark every clause of `def` that comes from source file `sfindex` (0: any) erased; the number marked (pl-proc.c)."
function removeClausesPredicate!(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, def::Definition{T},
    sfindex::Integer, fromfile::Bool
)::Int where {T}
    (def.flags & P_THREAD_LOCAL) != 0 && return 0
    deleted = 0
    memory = 0
    if gd.halt_cleaning == CLN_DATA                     # final cleanup (pl-proc.c:1620-1630)
        c = def.impl_clauses.first_clause
        while c !== nothing
            cl = c.clause::Clause{T}
            next = c.next
            cl.flags |= CL_ERASED
            freeClause!(gd, cl, ld)                     # freeClauseRef(c)
            c = next
        end
        def.impl_clauses.first_clause = nothing
        def.impl_clauses.last_clause = nothing
        return deleted
    end
    PL_LOCK(gd, L_GENERATION)
    try
        update = global_generation(gd) + 1
        c = def.impl_clauses.first_clause
        while c !== nothing
            cl = c.clause::Clause{T}
            next = c.next
            if (sfindex == 0 || sfindex == cl.owner_no) &&
                (!fromfile || cl.line_no > 0) &&
                (cl.flags & CL_ERASED) == 0
                cl.flags |= CL_ERASED
                cl.generation_erased = update
                deleted += 1
                memory += 8 * (sizeofClause(length(cl.codes)) + SIZEOF_CREF_CLAUSE)
                def.impl_clauses.number_of_clauses -= 0x00000001
                def.impl_clauses.erased_clauses += 1
                if (cl.flags & UNIT_CLAUSE) == 0
                    def.impl_clauses.number_of_rules -= 0x00000001
                end
                deleteActiveClauseFromIndexes!(gd, def, cl)
            end
            c = next
        end
        @atomic :release gd._generation = update
    finally
        PL_UNLOCK(gd, L_GENERATION)
    end
    if deleted > 0
        def.module_ == 0 || ATOMIC_SUB(gd.modules[def.module_], Val(:code_size), memory)    # if ( def->module )
        ATOMIC_ADD(gd, Val(:clauses_erased_size), memory)
        (def.flags & P_DIRTYREG) != 0 && ATOMIC_SUB(gd, Val(:clauses_dirty), deleted)
        registerDirtyDefinition!(gd, ld, def)
    end
    return deleted
end

"`removeClausesPredicate!` for a caller without an engine: no collection is asked for (pl-proc.c)."
removeClausesPredicate!(
    gd::PL_global_data{T}, def::Definition{T}, sfindex::Integer, fromfile::Bool
) where {T} = removeClausesPredicate!(gd, nothing, def, sfindex, fromfile)

# PORT: pl-proc.c reconsultFinalizePredicate
# (swipl-devel 18168e62, src/pl-proc.c:1914-1976)
# The marking runs under `L_GENERATION` (pl-proc.c:1922-1948), a try/finally as `removeClausesPredicate!` (DIVERGES, forced, named there).
# The break-points of an erased clause are cleared (pl-proc.c:1938). DIVERGES: the events of that are delayed here until `L_GENERATION` is
# free, where upstream relies on its caller (`endReconsult` delays, `flush_procedure` does not): a listener that changes the database takes
# the same lock, which is not recursive. The result is ignored, as upstream.
# DIVERGES: no `acquire_def`/`release_def` (the unlinked references are the garbage collector's), no count `GD->clauses.erased`
# (`_statistics_erased` adds it up), no debug messages; `registerRetracted` is empty in a release build; the database
# and the local data are arguments (`setLastModifiedPredicate!` takes `ld`).
"Finalize a reloaded predicate: the clauses the reload left at its magic generation are erased and the new ones created, at one new generation (pl-proc.c)."
function reconsultFinalizePredicate(
    gd::PL_global_data{T}, ld::PL_local_data{T}, rl::sf_reload{T}, def::Definition{T},
    r::p_reload{T}
)::Nothing where {T}
    if (r.flags & P_MODIFIED) != 0
        deleted = 0
        memory = 0
        added = 0

        delayEvents(ld)
        PL_LOCK(gd, L_GENERATION)
        update = gen_t(0)
        try
            update = global_generation(gd) + gen_t(1)
            cref = def.impl_clauses.first_clause
            while cref !== nothing
                cl = cref.clause::Clause{T}

                if cl.generation_erased == rl.reload_gen && (cl.flags & CL_ERASED) == 0
                    cl.flags |= CL_ERASED
                    cl.generation_erased = update
                    deleted += 1
                    memory += 8 * (sizeofClause(length(cl.codes)) + SIZEOF_CREF_CLAUSE)
                    def.impl_clauses.number_of_clauses -= 0x00000001
                    def.impl_clauses.erased_clauses += 1
                    if (cl.flags & UNIT_CLAUSE) == 0
                        def.impl_clauses.number_of_rules -= 0x00000001
                    end
                    deleteActiveClauseFromIndexes!(gd, def, cl)
                    clearBreakPointsClause(gd, ld, cl)      # (void)rc
                elseif cl.generation_created == rl.reload_gen
                    cl.generation_created = update
                    added += 1
                end
                cref = cref.next
            end
            @atomic :release gd._generation = update
        finally
            PL_UNLOCK(gd, L_GENERATION)
            sendDelayedEvents(gd, ld, true)
        end

        if added != 0 || deleted != 0
            flags = UInt32(0)
            added != 0 && (flags |= TWF_ASSERT)
            deleted != 0 && (flags |= TWF_RETRACT)
            setLastModifiedPredicate!(gd, ld, def, update, flags)
        end

        if deleted != 0
            ATOMIC_SUB(gd.modules[def.module_], Val(:code_size), memory)    # ATOMIC_SUB(&def->module->code_size, memory)
            ATOMIC_ADD(gd, Val(:clauses_erased_size), memory)
            (def.flags & P_DIRTYREG) != 0 && ATOMIC_SUB(gd, Val(:clauses_dirty), deleted)
            registerDirtyDefinition!(gd, ld, def)
        end
        clear(def, P_MODIFIED)
    end
    return nothing
end

# PORT: pl-proc.c abolishProcedure
# DIVERGES: no statistics; `LOCKDEF` is a try/finally; the fresh
# definition of an imported link has `shared` 1, as upstream's `newDefinition` (b94d7de5; it was 0, a definition another
# module imported then lost its sharer's count); `proc`'s module is given as `m`.
"Abolish `proc` of module `m`: an imported link is removed, a foreign predicate made normal, else its clauses erased (pl-proc.c)."
function abolishProcedure!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}, m::module_t{T}
)::Bool where {T}
    def = proc.definition
    thread_local_ = false
    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:1523-1551)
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
    end
    thread_local_ && return PL_error(
        ld, ERR_PERMISSION_PROC, mk_sym(T, :modify), mk_sym(T, :thread_local_procedure),
        proc
    )
    return true
end

# PORT: pl-proc.c retract as pl_retract
# DIVERGES: the predicate is given (no module lookup); `retract(Head)` only — its body is `true`, so
# only facts answer (a rule's body is V9's `decompile`); an SSU clause is no fact, so it never answers
# (upstream's `CLAUSE_SSU_FLAGS` test, a bare head's flags being `UNIT_CLAUSE`; since SSU1) — so the clause is
# unified by its head (`decompileHead!`; upstream `decompile`, whose body side is `true` here). Each
# answer — the retracted clause — is a call of `sink(clause)::Bool` (false to cut) with the bindings
# in place in `ld`, undone when it returns: SWI's foreign frame is rewound after a failed attempt and
# its bindings are undone by backtracking after an answer.
"""
    pl_retract!(gd, ld, def, head, sink)

`retract/1` on dynamic predicate `def` with argument head `head` (pl-proc.c). In the generation
it starts in, unify `head` with each clause in turn; retract each that unifies and call
`sink(clause)` while the bindings hold. A clause someone else retracted first is skipped, and the
enumeration moves to the current generation.
"""
function pl_retract!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, head::term_t, sink::S
)::Nothing where {T, S}
    if (def.flags & P_FOREIGN) != 0
        error("retract/1: permission_error(modify, static_procedure)")
    end
    if (def.flags & P_DYNAMIC) == 0
        if def.impl_clauses.number_of_clauses > 0       # isDefinedProcedure(proc)
            error("retract/1: permission_error(modify, static_procedure)")
        end
        set(def, P_DYNAMIC)                          # setDynamicDefinition(def, true)
        return nothing                                  # no clauses
    end
    dref = pushPredicateAccessObj!(ld, gd, def)
    dref.predicate === nothing && return nothing            # return false, with the error pending
    popped = false
    try
        gen = dref.generation                           # setGenerationFrameVal()
        chp = ClauseChoice{T}(nothing, word(0))
        cref = firstClause!(ld, _head_argv(ld, def, head), gen, def, chp)
        first_call = true                               # CTX_CNTRL == FRG_FIRST_CALL
        while cref !== nothing
            clause = cref.clause::Clause{T}
            m = Mark(ld)                                # PL_open_foreign_frame()
            try
                # retract(Head) is retract((Head :- true)): a rule's body is not `true`
                if (clause.flags & UNIT_CLAUSE) != 0 && decompileHead!(ld, clause, head)
                    if retractClauseDefinition!(gd, ld, def, clause, true) || !first_call
                        if chp.cref === nothing         # deterministic last one
                            popPredicateAccess!(ld, def)
                            popped = true
                            sink(clause)
                            return nothing
                        end
                        sink(clause) || return nothing  # FRG_CUTTED
                        first_call = false              # FRG_REDO
                    else
                        gen = setGenerationFrame(gd, ld, def)
                    end
                end
                ld.exception_term != 0 && return nothing   # if ( PL_exception(0) ) break
            finally
                Undo!(ld, m)                            # PL_rewind_foreign_frame(fid)
            end
            cref = nextClause!(ld, chp, _head_argv(ld, def, head), gen, def)
        end
    finally
        popped || popPredicateAccess!(ld, def)
    end
    return nothing
end

# PORT: pl-proc.c allVars
# DIVERGES: on the cells — distinct unbound argument cells after `_deref_loc`, a set of positions
# where upstream marks each variable and unmarks them after; a head that is not a compound (an
# atom) has no argument, so `true`.
"True when every argument of the head term reference `head` is a distinct unbound variable (pl-proc.c)."
function allVars(ld::PL_local_data{T}, head::term_t)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(head + 1))
    (k == DU_WORD && _is_gcompound(w)) || return true
    q = valPtr(w)
    seen = Set{Int}()
    for i in 1:arityFunctor(ld.functors, ld.gstack[q])
        ka, _, p = _deref_loc(ld, q + i)
        if ka != DU_CELL || p in seen
            return false
        end
        push!(seen, p)
    end
    return true
end

# PORT: pl-proc.c retractall as pl_retractall
# DIVERGES: the predicate is given (no module lookup). The update events are upstream's (pl-proc.c:3308, :3397): `start` before,
# `end` after unless the call returned early (no first clause, or the last of the clause choice). A clause is unified by its
# head (`decompileHead!`) and the bindings are undone before the next (`PL_rewind_foreign_frame`).
"""
    pl_retractall!(gd, ld, def, head) -> Bool

`retractall/1` on predicate `def` (pl-proc.c): retract every clause visible in the generation it
starts in whose head unifies with `head` — all of them, without unifying, when every argument of
`head` is a distinct variable. Leaves no binding behind. `false` when an exception is pending (an
occurs-check error from a head), which stops it.
"""
function pl_retractall!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, head::term_t
)::Bool where {T}
    if (def.flags & P_FOREIGN) != 0
        error("retractall/1: permission_error(modify, static_procedure)")
    end
    if (def.flags & P_DYNAMIC) == 0
        if def.impl_clauses.number_of_clauses > 0       # isDefinedProcedure(proc)
            error("retractall/1: permission_error(modify, static_procedure)")
        end
        set(def, P_DYNAMIC)                          # setDynamicDefinition(def, true)
        return true                                     # nothing to retract
    end
    if def.events !== nothing && !retractall_event(gd, ld, def, head, :start)   # retractall_event(def, thehead, FUNCTOR_start1)
        return false
    end
    allvars = allVars(ld, head)
    rc = true
    send = true                                         # false at upstream's `return true` exits: no `end` event
    dref = pushPredicateAccessObj!(ld, gd, def)
    dref.predicate === nothing && return false              # if ( !(dref=pushPredicateAccessObj(def)) ) return false
    try
        gen = dref.generation
        if allvars
            cref = def.impl_clauses.first_clause
            while cref !== nothing
                cl = cref.clause::Clause{T}
                if visibleClauseCNT(ld, cl, gen)
                    if !retractClauseDefinition!(gd, ld, def, cl, true)
                        ld.exception_term != 0 && break    # if ( PL_exception(0) ) break
                    end
                end
                cref = cref.next
            end
            rc = ld.exception_term == 0                 # ignore plain failures, keep an exception
        else
            chp = ClauseChoice{T}(nothing, word(0))
            cref = firstClause!(ld, _head_argv(ld, def, head), gen, def, chp)
            cref === nothing && (send = false)          # return true
            while cref !== nothing
                cl = cref.clause::Clause{T}
                m = Mark(ld)
                stop = false
                try
                    if decompileHead!(ld, cl, head)
                        if !retractClauseDefinition!(gd, ld, def, cl, true)
                            stop = ld.exception_term != 0   # if ( PL_exception(0) ) break
                            stop && (rc = false)            # rc = retractClauseDefinition(...)
                        end
                    elseif ld.exception_term != 0
                        rc = false                      # rc = false; break
                        stop = true
                    end
                finally
                    Undo!(ld, m)                        # PL_rewind_foreign_frame(fid)
                end
                stop && break
                if chp.cref === nothing
                    send = false                        # return true
                    break
                end
                cref = nextClause!(ld, chp, _head_argv(ld, def, head), gen, def)
            end
        end
    finally
        popPredicateAccess!(ld, def)
    end
    if rc && send && def.events !== nothing
        rc = retractall_event(gd, ld, def, head, :end)  # rc = retractall_event(def, thehead, FUNCTOR_end1)
    end
    return rc
end

# PORT: pl-proc.h mode_arg_is_unbound
"True when argument `arg0` (0-based) of `def` has mode `-` (pl-proc.h)."
mode_arg_is_unbound(def::definition, arg0::Int)::Bool =
    (def.impl_clauses.args::Vector{arg_info})[arg0 + 1].meta == MA_VAR

# ── defining a predicate from a file (pl-proc.c), since R1f ─────────────────────────────────────

# PORT: pl-proc.c overruleImportedProcedure
# DIVERGES: the database `gd` is an argument; a module is an index into its table. A weak (implicit) import is overruled as
# upstream does (pl-proc.c:515-529): the `ignored_weak_import` warning under the flag `warn_override_implicit_import`, then
# `abolishProcedure!` of the link in `target`; `'$import'(PI, weak)` (MOD5a, pl-modul.jl `import_`) makes a weak import and reaches it.
"""
May `target` define `proc` — its own, or an import it may overrule (pl-proc.c)? Raises
`permission_error(redefine, built_in_procedure | imported_procedure, PI)` when not.
"""
function overruleImportedProcedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}, target::module_t{T}
)::Bool where {T}
    def = proc.definition                   # we do *not* want a thread-local version
    if (def.flags & P_AUTOLOAD) != 0
        return PL_error(
            ld, ERR_PERMISSION_PROC, mk_sym(T, :redefine), mk_sym(T, :imported_procedure),
            proc
        )
    end
    def.module_ == target.index && return true
    if (gd.modules[def.module_].flags & M_SYSTEM) != 0
        return PL_error(
            ld, ERR_PERMISSION_PROC, mk_sym(T, :redefine), mk_sym(T, :built_in_procedure),
            proc
        )
    elseif (proc.flags & PROC_WEAK) != 0
        if truePrologFlag(ld, PLFLAG_WARN_OVERRIDE_IMPLICIT_IMPORT)
            pi = PL_new_term_ref(ld)
            pi == 0 && return false
            unify_definition(gd, ld, MODULE_user(gd), pi, def, 0, GP_NAMEARITY) ||
                return false                        # PL_unify_predicate(pi, proc, GP_NAMEARITY)
            printMessage(
                ld, :warning,
                _message_term(ld, :ignored_weak_import, _err_atom(ld, target.atom), pi)
            ) || return false
        end
        return abolishProcedure!(gd, ld, proc, target)
    end
    return PL_error(
        ld, ERR_PERMISSION_PROC, mk_sym(T, :redefine), mk_sym(T, :imported_procedure), proc
    )
end

# `Name/Arity` of `def` in a new term reference, as `PL_unify_term`'s `_PL_PREDICATE_INDICATOR` makes it
# (`unify_definition`, GP_HIDESYSTEM; on the cells since f3b-4).
function _redefine_indicator(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::term_t where {T}
    t = PL_new_term_ref(ld)
    t == 0 && return 0
    unify_definition(gd, ld, MODULE_user(gd), t, def, 0, GP_HIDESYSTEM | GP_NAMEARITY)
    return t
end


# PORT: pl-proc.c redefineProcedure
# DIVERGES: the database `gd` is an argument; the warnings go to `printMessage`. A definition another file — or C — made is abolished (`abolishProcedure!`: a second file defining a
# predicate, a foreign predicate redefined) after its warning; for a thread-local predicate that is the
# `thread_local_procedure` permission error of abolishProcedure (since LB2, now by `abolishProcedure!` itself).
"""
`proc` is about to get a clause from the source file `sf`, which owns the definition: warn of a
discontiguous predicate or a redefinition, as the style checks ask (pl-proc.c). True to go on.
"""
function redefineProcedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}, sf::SourceFile{T},
    suppress::Int
)::Bool where {T}
    def = proc.definition

    if (def.flags & P_FOREIGN) != 0
        # first call printMessage() so we can provide info about the old definition
        printMessage(                               # PL_FUNCTOR_CHARS, "redefined_procedure", 2,
            ld, :warning,                           #   PL_CHARS, "foreign", _PL_PREDICATE_INDICATOR
            _message_term(
                ld, :redefined_procedure, _err_atom(ld, mk_sym(T, :foreign)),
                _redefine_indicator(gd, ld, def)
            )
        ) || return false
        # ... then abolish
        return abolishProcedure!(gd, ld, proc, gd.modules[def.module_])
    elseif (def.flags & P_MULTIFILE) == 0
        def = getLocalProcDefinition(gd, ld, def)   # the calling thread's instance (THR-T15): its definition has P_THREAD_LOCAL cleared (pl-proc.c:8102)
        first = hasClausesDefinition(gd, def)
        first === nothing && return true            # (*) see above

        cl = first.clause::Clause{T}
        if cl.owner_no == sf.index
            sf.reload !== nothing && !reloadHasClauses(sf, proc) && return true      # (**) see above
            if ((ld.debugstatus_styleCheck & ~suppress) & DISCONTIGUOUS_STYLE) != 0 &&
                (def.flags & P_DISCONTIGUOUS) == 0 && sf.current_procedure !== nothing
                cur = (sf.current_procedure::Procedure{T}).definition
                printMessage(                       # PL_FUNCTOR_CHARS, "discontiguous", 2,
                    ld, :warning,                   #   _PL_PREDICATE_INDICATOR ×2
                    _message_term(
                        ld, :discontiguous, _redefine_indicator(gd, ld, def),
                        _redefine_indicator(gd, ld, cur)
                    )
                ) || return false
            end
        elseif !hasProcedureSourceFile(sf, proc)
            printMessage(                           # PL_FUNCTOR_CHARS, "redefined_procedure", 2,
                ld, :warning,                       #   PL_CHARS, "static", _PL_PREDICATE_INDICATOR
                _message_term(
                    ld, :redefined_procedure, _err_atom(ld, mk_sym(T, :static)),
                    _redefine_indicator(gd, ld, def)
                )
            ) || return false
            # again, _after_ the printMessage()
            # pl-proc.c:4014 (`ison(def, P_THREAD_LOCAL)` -> ERR_MODIFY_THREAD_LOCAL_PROC) is dead upstream: `def` is the local
            # definition there, which has P_THREAD_LOCAL cleared (pl-proc.c:8102); measured on swipl 10.1.19: the warning
            # `Redefined static procedure`, then abolishProcedure()'s permission_error (pl-proc.c:1537), here `abolishProcedure!`'s.
            return abolishProcedure!(gd, ld, proc, gd.modules[def.module_])
        end
    end
    return true
end

# PORT: pl-proc.c remoduleClause as remoduleClause!
# (pl-proc.c:4081-4122 at the pin 18168e62)
# DIVERGES: the database `gd` is an argument and the modules are `module_t`s. A procedure operand is the index of the procedure in
# `clause.procedures` (not the pointer), so the entry at that index is replaced; two operands that share an index are then both
# the procedure of the new module, as each of upstream's two words is. A module operand is the module's index.
"""
    remoduleClause!(gd, clause, old, new)

Move the body of `clause` from module `old` to `new` (pl-proc.c): every procedure called after `I_ENTER` whose predicate is not
`system`'s is looked up again, by its functor, in `new`, and every module operand naming `old` names `new`.
"""
function remoduleClause!(
    gd::PL_global_data{T}, clause::Clause{T}, old::module_t{T}, new::module_t{T}
)::Nothing where {T}
    (clause.flags & UNIT_CLAUSE) != 0 && return nothing
    system = MODULE_system(gd).index
    codes = clause.codes
    in_body = false
    pc = 1
    while pc <= length(codes)                           # for( ; PC < end; PC = stepPC(PC) )
        PC = Code(clause, pc)
        op = fetchop(gd, PC)                     # fetchop(PC)
        if in_body
            info = codeTable(op)
            an = 0
            while an < 4 && info.argtype[an + 1] != 0   # for(an=0; ats[an]; an++)
                k = info.argtype[an + 1]
                an += 1
                if k == CA1_PROC || k == CA1_LPROC
                    i = Int(codes[pc + an])
                    def = clause.procedures[i].definition
                    if def.module_ != system
                        clause.procedures[i] = lookupProcedure(def.name, def.arity, new)
                    end
                elseif k == CA1_MODULE
                    Int(codes[pc + an]) == old.index && (codes[pc + an] = code(new.index))
                end
            end
        elseif op == I_ENTER
            in_body = true
        end
        pc = stepPC(gd, PC).pc
    end
    return nothing
end

# PORT: pl-proc.c copy_predicate_clauses as pl_copy_predicate_clauses2_va
# (PRED_IMPL("copy_predicate_clauses", 2, copy_predicate_clauses, PL_FA_TRANSPARENT), pl-proc.c:4124-4184 at the pin 18168e62)
# DIVERGES: the database is `_query_gd(ld)`. `memcpy` of the clause is a new `Clause` with its own code, literal and procedure
# vectors (`remoduleClause!` writes the first and the last). The kernel's `freeClause!` gives back the source-file references of a clause with a
# `source_no`, so the copy takes its own, as `'\$record_clause'` does for a copied origin. No `enterDefinition` (a no-op
# upstream) and no `acquire_def` / `release_def`, as the other walks of a clause list. The statements follow upstream's one by one.
"`copy_predicate_clauses(:From, :To)` (pl-proc.c): add a copy of every visible clause of From to the dynamic predicate To; det."
function pl_copy_predicate_clauses2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1

    from = get_procedure(gd, ld, A1, GP_NAMEARITY | GP_RESOLVE)
    from === nothing && return FFALSE
    if !isDefinedProcedure(gd, from)
        # may link From to an imported definition
        trapUndefined(gd, ld, getProcDefinition(gd, ld, from))
    end
    def = getProcDefinition(gd, ld, from)
    generation = global_generation(gd)                  # take a consistent snapshot

    if (def.flags & P_FOREIGN) != 0
        PL_error(
            ld, ERR_PERMISSION_PROC, mk_sym(T, :access), mk_sym(T, :private_procedure), from
        )
        return FFALSE
    end

    to = get_procedure(gd, ld, A2, GP_NAMEARITY | GP_CREATE)
    to === nothing && return FFALSE

    copy_def = getProcDefinition(gd, ld, to)
    if (copy_def.flags & P_FOREIGN) != 0
        PL_error(ld, ERR_MODIFY_STATIC_PROC, to)
        return FFALSE
    end
    if (copy_def.flags & P_DYNAMIC) == 0
        if isDefinedProcedure(gd, to)
            PL_error(ld, ERR_MODIFY_STATIC_PROC, to)
            return FFALSE
        end
        setDynamicDefinition!(gd, copy_def, true) || return FFALSE
    end

    cref = def.impl_clauses.first_clause
    while cref !== nothing
        cl = cref.clause::Clause{T}

        if visibleClause(ld, cl, generation)
            copy_cl = Clause{T}(
                copy_def, cl.generation_created, cl.generation_erased, cl.variables,
                cl.prolog_vars, cl.flags, copy(cl.codes), copy(cl.literals),
                copy(cl.procedures), cl.line_no, cl.source_no, cl.owner_no,
                cl.shared_base      # memcpy of the whole clause (pl-proc.c copy_predicate_clauses)
            )
            if copy_cl.source_no != 0
                acquireSourceFileNo(gd, copy_cl.source_no)
                if copy_cl.source_no != copy_cl.owner_no
                    acquireSourceFileNo(gd, copy_cl.owner_no)
                end
            end
            if def.module_ != copy_def.module_
                remoduleClause!(
                    gd, copy_cl, gd.modules[def.module_], gd.modules[copy_def.module_]
                )
            end
            forAtomsInClause(a -> register_atom_clause(a, gd), gd, copy_cl, ld)
            assertProcedure!(gd, ld, to, copy_cl, CL_END)
        end
        cref = cref.next
    end

    return FTRUE
end

# PORT: pl-proc.c lookupProcedureToDefine
# DIVERGES: the functor is its parts (name, arity); the database `gd` is an argument.
"The procedure `name/arity` of `m` to give a definition, or `nothing` with the error raised (pl-proc.c)."
function lookupProcedureToDefine(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, arity::Int, m::module_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    proc = isCurrentProcedure(sym_key(name), arity, m)
    if proc !== nothing
        overruleImportedProcedure(gd, ld, proc, m) || return nothing
        return proc
    end
    checkModifySystemProc(gd, ld, sym_key(name), arity) &&
        return lookupProcedure(name, arity, m)
    return nothing
end

# PORT: pl-proc.c patt_masks
"The predicate attributes `'\$set_predicate_attribute'/3` sets, by name (pl-proc.c)."
const patt_masks = (
    (:dynamic, P_DYNAMIC), (:transact, P_TRANSACT), (:multifile, P_MULTIFILE),
    (:locked, P_LOCKED), (:system, P_LOCKED), (:spy, SPY_ME), (:trace, TRACE_ME),
    (:hide_childs, HIDE_CHILDS), (:transparent, P_TRANSPARENT),
    (:discontiguous, P_DISCONTIGUOUS), (:volatile, P_VOLATILE),
    (:thread_local, P_THREAD_LOCAL),
    (:noprofile, P_NOPROFILE), (:iso, P_ISO), (:public, P_PUBLIC),
    (:non_terminal, P_NON_TERMINAL), (:quasi_quotation_syntax, P_QUASI_QUOTATION_SYNTAX),
    (:clausable, P_CLAUSABLE), (:autoload, P_AUTOLOAD), (:ssu, P_SSU_DET), (:det, P_DET),
    (:sig_atomic, P_SIG_ATOMIC)
)

# PORT: pl-proc.c attribute_mask
# DIVERGES: the key is an atom term; the domain error's culprit is put in a new term reference.
"The mask of the predicate attribute `key`, or 0 with `domain_error(predicate_property, Key)` (pl-proc.c)."
function attribute_mask(ld::PL_local_data{T}, key::T)::UInt64 where {T}
    for (k, mask) in patt_masks
        sym_key(key) == sym_key(mk_sym(T, k)) && return mask
    end
    t = PL_new_term_ref(ld)
    setSlotValue!(ld, t + 1, key)
    PL_domain_error(ld, "predicate_property", t)
    return UInt64(0)
end

# PORT: pl-proc.c get_bool_or_int_ex
# DIVERGES: returns the value, or `nothing` with the error raised, where upstream writes it
# through `val`.
"`true`/`on`/1 → 1, `false`/`off`/0 → 0; else `nothing` with `type_error(bool, T)` (pl-proc.c)."
function get_bool_or_int_ex(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    b = PL_get_bool(ld, t)
    b === nothing || return Int(b)                  # if ( PL_get_bool(t, val) ) return true
    v = PL_get_integer(ld, t)
    v !== nothing && (v & ~1) == 0 && return v      # accept 0 and 1
    b = PL_get_bool_ex(ld, t)                       # generate an error
    return b === nothing ? nothing : Int(b)
end

# PORT: pl-proc.c get_module as get_module_how
# DIVERGES: the database and the local data are arguments; `mname` is the qualifier's atom WORD (0: none, as
# `stripModuleName_cells` gives it); the module is returned, `contextModule(environment_frame)` an index into
# `gd`'s table. `lookupModule` (a `GP_CREATE`/`GP_DEFINE` qualifier) creates the module, `isCurrentModule` (the
# others) never does.
"The module `get_procedure` looks in: the qualifier `mname` names (created for `GP_CREATE`/`GP_DEFINE`), else the context module (pl-proc.c)."
function get_module_how(
    gd::PL_global_data{T}, ld::PL_local_data{T}, mname::word, how::Int
)::module_t{T} where {T}
    if mname != 0
        hm = how & GP_HOW_MASK
        if hm == GP_CREATE || hm == GP_DEFINE
            return lookupModule(gd, _atom_value(ld, mname))
        elseif hm == GP_FIND || hm == GP_FINDHERE || hm == GP_RESOLVE
            m = isCurrentModule(gd.modules, _atom_value(ld, mname))
            return m === nothing ? MODULE_user(gd) : m
        end
    end
    if ld.environment_frame != 0                        # environment_frame ? contextModule(…) : MODULE_user
        return gd.modules[contextModule(gd, ld, ld.environment_frame)]
    end
    return MODULE_user(gd)
end

# PORT: pl-proc.c get_procedure
# DIVERGES: the procedure is returned (`nothing`: false, with the error raised where upstream raises one), where upstream
# writes it through `proc`; the functor is its parts (`get_head_functor`, `get_functor`: `(name, arity)`); `h` (upstream's
# `term_t h`, since MOD4; 0: none) receives the plain term. The `get_procedure_*` functions below are this one with `how` fixed (two of
# them take the context module as an argument, until their callers use this one); this is every mode of the C function: `GP_FIND`,
# `GP_FINDHERE`, `GP_CREATE`, `GP_DEFINE`, `GP_RESOLVE`, with or without `GP_NAMEARITY`, `GP_TYPE_QUIET`, `GP_EXISTENCE_ERROR`.
"The procedure the term `descr` (`M:Head` or, with `GP_NAMEARITY`, `M:Name/Arity`) names, found or made as `how` says; the plain term into `h` (pl-proc.c)."
function get_procedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, how::Int, h::term_t=0
)::Union{Nothing, Procedure{T}} where {T}
    if (how & GP_NAMEARITY) != 0
        name, arity, mi = get_functor(
            gd, ld, descr, 0, h, GF_PROCEDURE | (how & GP_TYPE_QUIET)
        )
        arity < 0 && return nothing
        m = gd.modules[mi]
    else
        head = PL_new_term_ref(ld)
        ok, loc, mname = stripModuleName_cells(ld, -(descr + 1))    # stripModuleName(valTermRef(descr), &mname)
        ok || return nothing
        _slot_link_loc!(ld, head + 1, loc)                          # *valTermRef(head) = linkValNoG(p)
        m = get_module_how(gd, ld, mname, how)
        h != 0 && PL_put_term(ld, h, head)                          # if ( h ) PL_put_term(h, head)
        name, arity = get_head_functor(ld, head, how)
        arity < 0 && return nothing
    end

    hm = how & GP_HOW_MASK
    if hm == GP_CREATE
        return lookupBodyProcedure(gd, name, arity, m)
    elseif hm == GP_DEFINE
        return lookupProcedureToDefine(gd, ld, name, arity, m)      # nothing: the permission error is raised
    elseif hm == GP_RESOLVE
        return resolveProcedure(gd, name, arity, m)                 # creates an undefined one: no notfound
    end
    p = if hm == GP_FINDHERE
        isCurrentProcedure(sym_key(name), arity, m)
    elseif hm == GP_FIND
        visibleProcedure(gd, name, arity, m)
    else
        error("get_procedure: unknown mode $hm (assert(0) upstream)")
    end
    p !== nothing && return p
    if (how & GP_EXISTENCE_ERROR) != 0                              # notfound:
        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :procedure), descr)
    end
    return nothing
end

# PORT: pl-proc.c get_procedure as get_procedure_findhere
# (the `GP_FINDHERE` path, without `GP_NAMEARITY`, and get_module)
# DIVERGES: `contextModule(environment_frame)`, the module an unqualified term is looked up in, is an
# argument (`context`): it is not ported, and the one caller (`'$source_file'/2`) is not transparent, so
# its context is `system`. A `Module:` qualifier names an existing module, else `user` (get_module's
# `GP_FINDHERE` case: no module is created). The procedure is returned, or `nothing` (a failure, or
# an error raised in `ld`); `h` is not returned.
"The procedure the head `M:Head` in `descr` names, looked up in that module only (pl-proc.c `GP_FINDHERE`)."
function get_procedure_findhere(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, context::module_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    ok, rc, nm = stripModuleName_cells(ld, -(descr + 1))    # stripModuleName(valTermRef(descr), &mname)
    ok || return nothing
    head = PL_new_term_ref(ld)
    _slot_link_loc!(ld, head + 1, rc)                       # *valTermRef(head) = linkValNoG(p)
    if nm != 0                                              # get_module(mname, GP_FINDHERE)
        m = isCurrentModule(gd.modules, _atom_value(ld, nm))
        m === nothing && (m = MODULE_user(gd))
    else
        m = context
    end
    name, arity = get_head_functor(ld, head, 0)
    arity < 0 && return nothing
    return isCurrentProcedure(sym_key(name), arity, m)      # isCurrentProcedure(fdef, m)
end

# PORT: pl-proc.c $set_predicate_attribute as pl_set_predicate_attribute3_va
# (PRED_IMPL("$set_predicate_attribute", 3, set_predicate_attribute, PL_FA_TRANSPARENT))
# DIVERGES: `ReadingSource` is `LD->read_source`'s file and line (src/pl-modul.jl), `MODULE_parse` the source
# module while reading, else the typein module.
"`'\$set_predicate_attribute'(:Head, +Key, +Value)` (pl-proc.c): set a predicate attribute."
function pl_set_predicate_attribute3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    pred, what, value = PL__t0, PL__t0 + 1, PL__t0 + 2

    key = PL_get_atom_ex(ld, what)
    key === nothing && return FFALSE
    if _tbl_is_predicate_attribute(T, sym_key(key))     # if ( tbl_is_predicate_attribute(key) )
        proc = get_procedure(gd, ld, pred, GP_DEFINE | GP_NAMEARITY)
        proc === nothing && return FFALSE
        return tbl_set_predicate_attribute(ld, proc.definition, key, value) ? FTRUE : FFALSE
    end
    val = get_bool_or_int_ex(ld, value)
    val === nothing && return FFALSE
    att = attribute_mask(ld, key)
    att == 0 && return FFALSE

    proc = get_procedure(
        gd, ld, pred, (att & SPY_ME) != 0 ? GP_RESOLVE : GP_DEFINE | GP_NAMEARITY
    )
    proc === nothing && return FFALSE
    def = proc.definition

    reading = ReadingSource(ld)
    mparse = MODULE_parse(ld)
    if reading && mparse == def.module_
        sf = lookupSourceFile(gd, ld.read_source.file::T, true)::SourceFile{T}
        rc = setAttrProcedureSource(gd, ld, sf, proc, att, val == 1)
        releaseSourceFile(sf)
        return rc ? FTRUE : FFALSE
    else
        return setAttrDefinition(ld, def, att, val == 1) ? FTRUE : FFALSE
    end
end

# PORT: pl-proc.c $default_predicate as pl_default_predicate2_va
# (PRED_IMPL("$default_predicate", 2, default_predicate, PL_FA_TRANSPARENT); pl-proc.c:3937-3949 at
# the pin 18168e62)
# DIVERGES: the database is the query's (`_query_gd`); `get_procedure` returns the procedure, or `nothing`.
"`'\$default_predicate'(:P1, :P2)` (pl-proc.c): `P1` and `P2` share a definition, or `P1` is not defined."
function pl_default_predicate2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)

    p1 = get_procedure(gd, ld, PL__t0, GP_FIND)
    p1 === nothing && return FFALSE
    p2 = get_procedure(gd, ld, PL__t0 + 1, GP_FIND)
    p2 === nothing && return FFALSE
    (p1.definition === p2.definition || !isDefinedProcedure(gd, p1)) && return FTRUE

    return FFALSE
end

# PORT: pl-proc.c $get_clause_attribute as pl_get_clause_attribute3_va
# (PRED_IMPL("$get_clause_attribute", 3, get_clause_attribute, 0))
# DIVERGES: `size` is `8 * sizeofClause(length(codes))` bytes — upstream's `offsetof(struct clause, codes[n])` formula over the
# KERNEL's code words (pl-incl.jl: 64 bytes of fields + 8 per word), so the number differs from swipl's whenever the kernel
# compiles a clause to a different number of words. An erased reference is NOT refused (`PL_get_clref` rc -1), only a
# non-reference is (`type_error(db_reference, T)`); `erased` asks the visibility in the environment frame's generation. A clause whose
# definition is destroyed (`def->module` NULL: its thread or its module is gone) has no `module` and no `predicate_indicator`: the goal fails
# (S13LDEF; upstream does not test the module; path to close: none needed, test/thread/test_s13ldef_swipl.jl pins it).
"`'\$get_clause_attribute'(+Ref, +Attribute, -Value)` (pl-proc.c): `line_count`, `file`, `owner`, `size`, `fact`, `erased`, `predicate_indicator` or `module` of a clause."
function pl_get_clause_attribute3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    ref, att, value = PL__t0, PL__t0 + 1, PL__t0 + 2

    rc, clause = PL_get_clref(gd, ld, ref)
    rc == 0 && return FFALSE                                # !PL_get_clref(ref, &clause): the error is raised
    clause = clause::Clause{T}
    a = PL_get_atom_ex(ld, att)
    a === nothing && return FFALSE
    k = sym_key(a)

    if k == sym_key(mk_sym(T, :line_count))
        clause.line_no != 0 &&
            return PL_unify_integer(ld, value, Int(clause.line_no)) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :file))
        sf = indexToSourceFile(gd, clause.source_no)
        sf !== nothing && return PL_unify_atom(ld, value, sf.name) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :owner))
        sf = indexToSourceFile(gd, clause.owner_no)
        sf !== nothing && return PL_unify_atom(ld, value, sf.name) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :size))
        return if PL_unify_integer(ld, value, 8 * sizeofClause(length(clause.codes)))
            FTRUE
        else
            FFALSE
        end
    elseif k == sym_key(mk_sym(T, :fact))
        return PL_unify_bool(ld, value, (clause.flags & UNIT_CLAUSE) != 0) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :erased))
        gen = generationFrame(ld.frames[ld.environment_frame])
        return PL_unify_bool(ld, value, !visibleClause(ld, clause, gen)) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :predicate_indicator))
        clause.predicate.module_ == 0 && return FFALSE      # S13LDEF: see DIVERGES above
        unify_definition(
            gd, ld, MODULE_user(gd), value, clause.predicate, 0, GP_QUALIFY | GP_NAMEARITY
        ) && return FTRUE
    elseif k == sym_key(mk_sym(T, :module))
        module_ = clauseBodyContext(gd, clause)
        module_ == 0 && return FFALSE                       # S13LDEF: see DIVERGES above
        return if PL_unify_atom(ld, value, gd.modules[module_].atom)
            FTRUE
        else
            FFALSE
        end
    end
    return FFALSE
end

# PORT: pl-proc.c setThreadLocalDefinition
# (pl-proc.c:3797-3838 at the pin, the `O_ENGINES` branch; THR-T15, audit D-1271 decision R12 (a): per-thread definitions are always on.
#     LOCKDEF(def);
#     if ( (val && ison(def, P_THREAD_LOCAL)) || (!val && isoff(def, P_THREAD_LOCAL)) )
#     { UNLOCKDEF(def); return true; }
#     if ( val )                                 /* static --> local */
#     { if ( def->impl.clauses.first_clause )
#       { UNLOCKDEF(def); return PL_error(NULL, 0, NULL, ERR_MODIFY_STATIC_PREDICATE, def); }
#       def->impl.local.local = new_ldef_vector();
#       MEMORY_RELEASE();
#       set(def, P_DYNAMIC|P_TRANSACT|P_VOLATILE|P_THREAD_LOCAL);
#       def->codes = SUPERVISOR(thread_local);
#       UNLOCKDEF(def); return true;
#     } else                                     /* local --> static */
#     { UNLOCKDEF(def);
#       return PL_error(NULL, 0, "predicate is thread-local", ERR_MODIFY_STATIC_PREDICATE, def); }  )
# DIVERGES: `ld` stays an argument (the refusal raises through it), `LOCKDEF` is a try/finally, the error raised after it.
# `def->impl.local.local` is the field `local_` (its own field, the union of upstream's `impl`
# is not kept), so the first-clause test precedes the vector as upstream's does. The new supervisor is the
# shared block, which has no operand, so the side table `codes_crefs` is emptied with it. The ENGINES=OFF branch (`setDynamicDefinition(def, val)`, then `P_VOLATILE|P_THREAD_LOCAL`) and the shared
# clause list as the thread's own are gone (THR-T14's DIVERGES lists replaced: the rows `tl13`-`tl19` of test/db/test_thread_local_off_swipl.jl
# answer as swipl 10.1.20 does).
"Make `def` thread-local (`val`: refused with a clause in its list) or refuse to make a thread-local predicate static; the per-thread vector is `new_ldef_vector` (pl-proc.c, the `O_ENGINES` branch)."
function setThreadLocalDefinition!(
    ld::PL_local_data{T}, def::Definition{T}, val::Bool
)::Bool where {T}
    gd = _query_gd(ld)
    message = ""
    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:3800-3821)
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
    end
    return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, message)   # after UNLOCKDEF(def), as upstream
end

# PORT: pl-proc.c setClausableDefinition
# DIVERGES: `ld` and the database `gd` are arguments (upstream reads `LD`); the refusal is `PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "")`
# (upstream's `ERR_MODIFY_STATIC_PREDICATE` carries no message).
"Set (`val`) or clear `P_CLAUSABLE` on `def`; setting it on a predicate with clauses is refused under `protect_static_code` (pl-proc.c)."
function setClausableDefinition!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, val::Bool
)::Bool where {T}
    if val
        if truePrologFlag(ld, PLFLAG_PROTECT_STATIC_CODE) &&
            hasClausesDefinition(gd, def) !== nothing
            return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "")
        end
        set(def, P_CLAUSABLE)
    else
        clear(def, P_CLAUSABLE)
    end
    return true
end

# PORT: pl-proc.c setDetDefinition
# DIVERGES: the database `gd` is an argument (`freeCodesDefinition!` resets a wrapped predicate through its closure).
"Set (`isdet`) or clear `P_DET` on `def`; either way the supervisor is reset to `S_VIRGIN`, so the next call chains `S_DET` in or out (pl-proc.c)."
function setDetDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, isdet::Bool
)::Bool where {T}
    if (isdet && (def.flags & P_DET) != 0) || (!isdet && (def.flags & P_DET) == 0)
        return true
    end
    if isdet                                        # nondet --> det
        set(def, P_DET)
        freeCodesDefinition!(gd, def, true)         # reset to S_VIRGIN
    else                                            # det --> nondet
        clear(def, P_DET)
        freeCodesDefinition!(gd, def, true)         # reset to S_VIRGIN
    end
    return true
end

# PORT: pl-proc.c setAttrDefinition
# DIVERGES: `ld` is an argument (the thread-local setter raises).
"Set (or clear) attribute `attr` of `def` (pl-proc.c)."
function setAttrDefinition(
    ld::PL_local_data{T}, def::Definition{T}, attr::UInt64, val::Bool
)::Bool where {T}
    attr == P_DYNAMIC && return setDynamicDefinition!(_query_gd(ld), def, val, ld)
    attr == P_THREAD_LOCAL && return setThreadLocalDefinition!(ld, def, val)
    attr == P_CLAUSABLE && return setClausableDefinition!(_query_gd(ld), ld, def, val)
    attr == P_DET && return setDetDefinition!(_query_gd(ld), def, val)
    if val
        set(def, attr)
    else
        clear(def, attr)
    end
    return true
end

# ── meta-predicate declarations (pl-proc.c:1992-2122 at the pin), since MOD4 ─────────────────────
# PORT: pl-proc.c isTransparentMetamask
"Whether the argument masks `args` make `def` transparent — an argument `0..9`, `:`, `^` or `//` (pl-proc.c)."
function isTransparentMetamask(def::Definition{T}, args::Vector{arg_info})::Bool where {T}
    arity = def.arity                               # size_t i, arity = def->functor->arity
    transparent = false
    for i in 0:(arity - 1)
        transparent && break                        # i<arity && !transparent
        ma = args[i + 1].meta
        if MA_NEEDS_TRANSPARENT(ma)
            transparent = true
            break
        end
    end
    return transparent
end

# PORT: pl-proc.c setMetapredicateMask
# DIVERGES: the masks are `def.impl_clauses.args` (upstream's `def->impl.any.args`, the union's common
# field: `lookupProcedure` allocates it for every predicate with arguments).
"Give `def` the argument masks `args`: `P_META`, and `P_TRANSPARENT` as `isTransparentMetamask` says (pl-proc.c)."
function setMetapredicateMask(def::Definition{T}, args::Vector{arg_info})::Nothing where {T}
    arity = def.arity
    if arity > 0
        dargs = def.impl_clauses.args::Vector{arg_info}
        for i in 0:(arity - 1)
            dargs[i + 1].meta = args[i + 1].meta    # def->impl.any.args[i].meta = args[i].meta
        end
    end
    if isTransparentMetamask(def, args)
        set(def, P_TRANSPARENT)
    else
        clear(def, P_TRANSPARENT)
    end
    set(def, P_META)
    return nothing
end

# PORT: pl-proc.c clear_meta_declaration
# (swipl-devel cbf4e189, src/pl-proc.c:2235-2242)
# DIVERGES: the masks are `def.impl_clauses.args` (see `setMetapredicateMask`).
"Remove the meta-predicate declaration of `def`: every argument `MA_ANY`, `P_META` and `P_TRANSPARENT` cleared (pl-proc.c)."
function clear_meta_declaration(def::Definition{T})::Nothing where {T}
    if def.arity > 0
        dargs = def.impl_clauses.args::Vector{arg_info}
        for i in 1:def.arity
            dargs[i].meta = MA_ANY
        end
    end
    clear(def, P_META | P_TRANSPARENT)
    return nothing
end

# PORT: pl-proc.c meta_declaration
# (swipl-devel cbf4e189, src/pl-proc.c:2025-2089; since R2 LB4 b2 the `ReadingSource` branch is upstream's,
# `setMetapredicateSource` of src/pl-srcfile.jl: the first boot runs init.pl's `:- meta_predicate` directives)
# DIVERGES: the masks are a vector, where upstream's are on the C stack.
"Declare the meta-argument (`ismeta`) or mode masks of the predicate `spec` names (pl-proc.c)."
function meta_declaration(
    gd::PL_global_data{T}, ld::PL_local_data{T}, spec::term_t, ismeta::Bool
)::Bool where {T}
    head = PL_new_term_ref(ld)
    arg = PL_new_term_ref(ld)
    proc = get_procedure(gd, ld, spec, GP_DEFINE, head)
    proc === nothing && return false
    na = PL_get_name_arity(ld, head)
    na === nothing && return false
    name, arity = na
    args = [arg_info() for _ in 1:arity]            # arg_info args[arity]
    for i in 0:(arity - 1)
        _PL_get_arg(ld, i + 1, head, arg)
        if ismeta && PL_is_integer(ld, arg)
            e = PL_cvt_i_uint(ld, arg)
            e === nothing && return false
            e > 9 && return PL_domain_error(ld, "meta_argument_specifier", arg)
            args[i + 1].meta = UInt8(e & 0xf)       # args[i].meta = e&0xf
        elseif (ma = PL_get_atom(ld, arg)) !== nothing
            mk = sym_key(ma)
            m = if mk == sym_key(mk_sym(T, :+))
                MA_NONVAR
            elseif mk == sym_key(mk_sym(T, :-))
                MA_VAR
            elseif mk == sym_key(mk_sym(T, :?))
                MA_ANY
            elseif !ismeta
                return PL_domain_error(ld, "mode", arg)
            elseif mk == sym_key(mk_sym(T, :*))
                MA_ANY                              # `*` mapped to ?
            elseif mk == sym_key(mk_sym(T, :(:)))
                MA_META
            elseif mk == sym_key(mk_sym(T, :^))
                MA_HAT
            elseif mk == sym_key(mk_sym(T, Symbol("//")))
                MA_DCG
            else
                return PL_domain_error(ld, "meta_argument_specifier", arg)
            end
            args[i + 1].meta = m & 0x0f             # args[i].meta = m&0xf
        elseif ismeta
            return PL_type_error(ld, "meta_argument_specifier", arg)
        else
            return PL_type_error(ld, "mode", arg)
        end
    end

    rc = if ReadingSource(ld)
        sf = lookupSourceFile(gd, ld.read_source.file::T, true)::SourceFile{T}   # lookupSourceFile(source_file_name, true)
        r = setMetapredicateSource(gd, ld, sf, proc, args)
        releaseSourceFile(sf)
        r
    else
        setMetapredicateMask(proc.definition, args)
        true
    end
    PL_reset_term_refs(ld, head)
    return rc
end

# PORT: pl-proc.c meta_predicate
"Declare each `,`-separated specification of `spec` (pl-proc.c)."
function meta_predicate(
    gd::PL_global_data{T}, ld::PL_local_data{T}, spec::term_t, ismeta::Bool
)::Bool where {T}
    tail = PL_copy_term_ref(ld, spec)
    head = PL_new_term_ref(ld)
    while PL_is_functor(ld, tail, mk_sym(T, Symbol(",")), 2)    # PL_is_functor(tail, FUNCTOR_comma2)
        _PL_get_arg(ld, 1, tail, head)
        meta_declaration(gd, ld, head, ismeta) || return false
        _PL_get_arg(ld, 2, tail, tail)
    end
    meta_declaration(gd, ld, tail, ismeta) || return false
    return true
end

# PORT: pl-proc.c meta_predicate as pl_meta_predicate1_va
# (PRED_IMPL("meta_predicate", 1, meta_predicate, PL_FA_TRANSPARENT))
"`meta_predicate(:Spec)` (pl-proc.c): declare meta-predicates."
function pl_meta_predicate1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return meta_predicate(_query_gd(ld), ld, PL__t0, true) ? FTRUE : FFALSE
end

# PORT: pl-proc.c mode as pl_mode1_va
# (PRED_IMPL("mode", 1, mode, PL_FA_TRANSPARENT))
"`mode(:Spec)` (pl-proc.c): declare argument modes (`+`, `-`, `?`)."
function pl_mode1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return meta_predicate(_query_gd(ld), ld, PL__t0, false) ? FTRUE : FFALSE
end

# PORT: pl-proc.c PL_meta_predicate
# (pl-proc.c:2173-2231 at the pin, since MOD4)
# DIVERGES: `ld` is an argument, nothing at boot before the calling task has an engine (upstream's `fatalError` finds it itself); the spec is
# a `String` read by byte, as upstream's `const unsigned char *`.
"Declare the meta-argument masks of `proc` from the C spec string `spec_s` (`\"+0\"`, `\":?\"`, …) (pl-proc.c)."
function PL_meta_predicate(
    ld::Union{Nothing, PL_local_data{T}}, proc::Procedure{T}, spec_s::String
)::Bool where {T}
    def = proc.definition
    arity = def.arity
    transparent = false
    s = codeunits(spec_s)
    j = 1                                           # const unsigned char *s = spec_s
    for i in 0:(arity - 1)
        spec_c = j <= length(s) ? s[j] : 0x00       # int spec_c = *s
        spec = if spec_c == UInt8('+')
            MA_NONVAR
        elseif spec_c == UInt8('-')
            MA_VAR
        elseif spec_c == UInt8('?')
            MA_ANY
        elseif spec_c == UInt8(':')
            MA_META
        elseif spec_c == UInt8('^')
            MA_HAT
        elseif spec_c == UInt8('/') && j + 1 <= length(s) && s[j + 1] == UInt8('/')
            j += 1                                  # s++
            MA_DCG
        elseif UInt8('0') <= spec_c <= UInt8('9')
            UInt8(spec_c - UInt8('0'))
        else                                        # invalid:
            pname =
                if ld === nothing
                    "$(def.name)/$(arity)"
                else
                    procedureName(_query_gd(ld), proc)
                end
            fatalError(ld, "Invalid meta-argument for $(pname): $(spec_s)\n")
            return false
        end
        (def.impl_clauses.args::Vector{arg_info})[i + 1].meta = spec & 0x0f   # def->impl.any.args[i].meta
        MA_NEEDS_TRANSPARENT(spec) && (transparent = true)
        j += 1                                      # i++, s++
    end
    if transparent
        set(def, P_TRANSPARENT)
    else
        clear(def, P_TRANSPARENT)
    end
    set(def, P_META)
    return true
end

# PORT: pl-proc.c get_procedure as get_procedure_create
"`get_procedure(descr, &proc, h, GP_CREATE)`: the procedure the head term `descr` (`M:Head`) names, found or created for a body to call (pl-proc.c)."
get_procedure_create(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, h::term_t
) where {T} = get_procedure(gd, ld, descr, GP_CREATE, h)

# PORT: pl-proc.c get_procedure as get_procedure_find
"`get_procedure(descr, &proc, 0, GP_FIND)`: the defined procedure the head term `descr` (`M:Head`) names, as seen from its module, or `nothing` (pl-proc.c)."
get_procedure_find(gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t) where {T} =
    get_procedure(gd, ld, descr, GP_FIND)

# PORT: pl-proc.c get_procedure as get_procedure_resolve
"`get_procedure(descr, &proc, 0, GP_RESOLVE)`: the procedure a dynamic call to the head term `descr` (`M:Head`) runs, created undefined when none is visible (pl-proc.c)."
get_procedure_resolve(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t
) where {T} =
    get_procedure(gd, ld, descr, GP_RESOLVE)

# PORT: pl-proc.c get_functor as get_functor_procedure
# (the body of `get_functor` after the module is stripped; `how` as upstream's: `GF_PROCEDURE`, `GF_NAMEARITY`)
# DIVERGES: returns `(name, arity)`, arity -1 with the error raised where upstream returns false and writes `fdef`; no `h`.
# `GP_TYPE_QUIET` in `how` (since W1-SRC2: `get_procedure` passes it on) raises no `type_error(predicate_indicator, Head)`.
"The `(name, arity)` of `Name/Arity`, `Name//Arity` (+2) or, without `GF_NAMEARITY`, a head in `head`, else arity -1 with an error raised (pl-proc.c)."
function get_functor_procedure(
    ld::PL_local_data{T}, head::term_t, how::Int=GF_PROCEDURE
)::Tuple{T, Int} where {T}
    dcgpi = false
    if PL_is_functor(ld, head, mk_sym(T, :/), 2) ||
        (dcgpi = PL_is_functor(ld, head, mk_sym(T, :(//)), 2))
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, head, a)
        name = PL_get_atom_ex(ld, a)                    # PL_get_atom_ex(a, &name)
        name === nothing && return (mk_nil(T), -1)
        _PL_get_arg(ld, 2, head, a)
        arity = get_arity(
            ld, a, dcgpi ? 2 : 0, (how & GF_PROCEDURE) != 0 ? MAXARITY : -1
        )
        arity === nothing && return (mk_nil(T), -1)
        return (name, arity)
    end
    fd = (how & GF_NAMEARITY) == 0 ? PL_get_functor(ld, head) : nothing   # !(how&GF_NAMEARITY) && PL_get_functor(head, fdef)
    if fd === nothing
        (how & GP_TYPE_QUIET) == 0 &&           # if ( how & GP_TYPE_QUIET ) return false
            PL_error(ld, ERR_TYPE, mk_sym(T, :predicate_indicator), head)
        return (mk_nil(T), -1)
    end
    return (fd[1], fd[2])
end

# PORT: pl-proc.c get_functor
# DIVERGES: returns `(name, arity, m)` - arity -1 with the error raised for upstream's false; the module is an
# index into `gd`'s table, passed in (0 for upstream's NULL: the context module, `PL_strip_module`'s rule) and
# returned; `h` (0: none) receives the plain term as upstream's. `GP_TYPE_QUIET` in `how` is `get_functor_procedure`'s.
"The `(name, arity, m)` of the `M:Name/Arity` (or head) in `descr`; `GP_NOT_QUALIFIED` leaves `m` and the term as given (pl-proc.c)."
function get_functor(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, m::Int, h::term_t, how::Int
)::Tuple{T, Int, Int} where {T}
    head = descr
    if (how & GP_NOT_QUALIFIED) == 0
        head = PL_new_term_ref(ld)
        ok, m = PL_strip_module(gd, ld, descr, m, head)     # PL_strip_module(descr, m, head)
        ok || return (mk_nil(T), -1, m)
    end
    name, arity = get_functor_procedure(ld, head, how)
    arity < 0 && return (name, -1, m)
    h != 0 && PL_put_term(ld, h, head)                  # if ( h ) PL_put_term(h, head)
    return (name, arity, m)
end

# PORT: pl-proc.c get_procedure as get_procedure_namearity
# (the `GP_NAMEARITY` case with `GP_FIND` or `GP_FINDHERE`, optionally `GP_EXISTENCE_ERROR`: `'$end_aux'/2` and compile_predicates/1)
# DIVERGES: `contextModule` is an argument (`context`, an unqualified term's module; both callers: `system` for the non-transparent
# `'$end_aux'/2`, `user` for the transparent compile_predicates/1, whose caller's context is not ported); `get_functor`'s
# `PL_strip_module` is the kernel's (a qualifier names its module, which `lookupModule` creates, as upstream: measured). The procedure
# is returned, or `nothing` (a failure or an error raised in `ld`). The existence error's culprit is `descr` itself.
"The procedure the `M:Name/Arity` (or head) in `descr` names, per `how` (`GP_FIND`/`GP_FINDHERE`, `GP_EXISTENCE_ERROR`), or `nothing` (pl-proc.c)."
function get_procedure_namearity(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, context::module_t{T},
    how::Int
)::Union{Nothing, Procedure{T}} where {T}
    head = PL_new_term_ref(ld)
    ok, mi = PL_strip_module(gd, ld, descr, context.index, head)   # PL_strip_module(descr, m, head)
    ok || return nothing
    name, arity = get_functor_procedure(ld, head)
    arity < 0 && return nothing
    m = gd.modules[mi]
    p = if (how & GP_HOW_MASK) == GP_FINDHERE
        isCurrentProcedure(sym_key(name), arity, m)
    else
        visibleProcedure(gd, name, arity, m)
    end
    if p === nothing && (how & GP_EXISTENCE_ERROR) != 0
        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :procedure), descr)
    end
    return p
end

# PORT: pl-proc.c get_procedure as get_procedure_find_namearity
# (`get_procedure(A2, &proc, 0, GP_NAMEARITY)`, GP_FIND being 0, as `'$end_aux'/2` asks it)
"The procedure the `M:Name/Arity` (or head) in `descr` names, as visible from its module, or `nothing` (pl-proc.c)."
get_procedure_find_namearity(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, context::module_t{T}
) where {T} = get_procedure_namearity(gd, ld, descr, context, GP_FIND | GP_NAMEARITY)

# PORT: pl-proc.c get_procedure as get_procedure_resolve_namearity
"`get_procedure(descr, &proc, 0, GP_RESOLVE|GP_NAMEARITY)`: as `get_procedure_resolve` for the `M:Name/Arity` (or head) in `descr` (pl-proc.c)."
get_procedure_resolve_namearity(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t
) where {T} = get_procedure(gd, ld, descr, GP_RESOLVE | GP_NAMEARITY)

# ── retract/1, a non-deterministic foreign predicate (pl-proc.c; NF2, docs/architecture.md) ─────────────
# PORT: pl-proc.c alloc_retract_context as alloc_retract_context!
# DIVERGES: the heap copy is a record of the local data's pool (`ld.retract_contexts`, design D3) and the
# result is its index — the `REDO_PTR` context `PL_retry_address` encodes — where upstream's is the address.
# `*ctx = *ctx0` copies field by field (the record's `chp` is its own).
"Copy the first call's context `ctx0` into a record of retract/1's pool; the record's index (pl-proc.c)."
function alloc_retract_context!(
    ld::PL_local_data{T}, ctx0::retract_context{T}
)::Int where {T}
    k = alloc_foreign_state!(ld.retract_contexts)      # allocForeignState(sizeof(*ctx))
    ctx = ld.retract_contexts.states[k]
    ctx.def = ctx0.def                                  # *ctx = *ctx0
    ctx.chp.cref = ctx0.chp.cref
    ctx.chp.key = ctx0.chp.key
    ctx.allocated = true
    return k
end

# PORT: pl-proc.c free_retract_context as free_retract_context!
# DIVERGES: the context is its record and its pool index `k` (0 for the first call's buffer, which is not
# `allocated`). `leaveDefinition` is a no-op upstream (pl-incl.h:1348).
"Release retract/1's context `ctx` (index `k`): pop its predicate access, free its record if it is one (pl-proc.c)."
function free_retract_context!(
    ld::PL_local_data{T}, ctx::retract_context{T}, k::Int
)::Nothing where {T}
    popPredicateAccess!(ld, ctx.def::Definition{T})
    # leaveDefinition(ctx->def): (void)0 upstream
    if ctx.allocated
        free_foreign_state!(ld.retract_contexts, k)     # freeForeignState(ctx, sizeof(*ctx))
    end
    return nothing
end

# PORT: pl-proc.c retract as pl_retract1_va
# The pin cbf4e189 plus upstream fix ea1b569bd (BP2, a named backport): `cl` takes the SSU neck of the flags.
# (PRED_IMPL("retract", 1, retract, PL_FA_TRANSPARENT|PL_FA_NONDETERMINISTIC|PL_FA_ISO))
# DIVERGES: the context is a record of `ld.retract_contexts`, its index the `REDO_PTR` context (design D3);
# `ctxbuf`, upstream's C-stack buffer, is the local data's scratch record `ld.retract_ctxbuf` (no Prolog
# runs during a call, so it is never in use twice), and `ctx === ctxbuf` is upstream's `ctx == &ctxbuf`.
# THE CLAUSE TERM IS ITS TWO SIDES (`decompile!`'s convention): upstream builds `cl` — the head when the
# body is `true`, else `Head :- Body` — and `decompile(clause, cl)`; a bare head matches a FACT only
# (`decompile` fails a rule against a term that is no `:-/2`, pl-comp.c:6308), so it is
# `UNIT_CLAUSE && decompileHead!`, and `Head :- Body` is `decompile!(clause, head, body)` (a fact's body
# unifies with `true`, pl-comp.c:6293-6302) of a fact or of a clause whose neck is `:-` (upstream's
# `PL_unify_functor(term, clause_functor(clause))`, pl-comp.c:6308, against the neck of the call's flags — the
# rebuilt `:-/2` until upstream's fix ea1b569bd, which gives `cl` the neck its SSU flags name:
# `retract((H => B))` removes an SSU clause); `cl` itself is not built. Upstream's `CLAUSE_SSU_FLAGS` test
# (pl-proc.c) is written as is (since SSU1). The functor and its
# `type_error(callable, Head)` are `get_head_functor`'s (the kernel's `PL_get_functor` takes any word;
# the callable test is upstream's `PL_get_functor`'s). `argv` is the head's argument cells
# (`_head_argv`), read where a search reads it. `protectCRef`/`unprotectCRef` are `(void)0` upstream
# without `O_DEBUG` (pl-proc.c:83-88); no `DEBUG` lines.
"`retract(+Clause)` (pl-proc.c): retract a clause that unifies with `Clause`, one per answer, on backtracking the next."
function pl_retract1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    term = PL__t0
    ctxbuf = ld.retract_ctxbuf
    pool = ld.retract_contexts

    if PL_foreign_control(PL__ctx) == FRG_CUTTED
        k = PL_foreign_context_address(PL__ctx)          # ctx = CTX_PTR
        ctx = pool.states[k]
        # unprotectCRef(ctx->chp.cref): (void)0
        free_retract_context!(ld, ctx, k)
        return FTRUE
    end

    gd = _query_gd(ld)
    fr = ld.environment_frame
    m = 0                                               # Module m = NULL
    cl = PL_new_term_ref(ld)
    head = PL_new_term_ref(ld)
    body = PL_new_term_ref(ld)

    ok, m = PL_strip_module_ex(gd, ld, term, m, cl)
    ok || return FFALSE
    ok, m, flags = get_head_and_body_clause(gd, ld, cl, head, body, m)
    ok || return FFALSE
    bk, bw, _ = _deref_loc(ld, -(body + 1))
    # !(flags&CLAUSE_SSU_FLAGS) && PL_get_atom(body, &b) && b == ATOM_true: `cl` is the head, else `Neck(Head, Body)`
    cl_is_head =
        (flags & CLAUSE_SSU_FLAGS) == 0 && bk == DU_WORD &&
        bw == _atom_word!(ld, mk_sym(T, Symbol("true")))

    if PL_foreign_control(PL__ctx) == FRG_FIRST_CALL
        name, arity = get_head_functor(ld, head, 0)     # PL_get_functor(head, &fd), else ERR_TYPE callable
        arity < 0 && return FFALSE
        fd = sym_key(name)
        proc = isCurrentProcedure(fd, arity, gd.modules[m])
        if proc === nothing
            checkModifySystemProc(gd, ld, fd, arity)
            return FFALSE
        end

        def = getProcDefinition(gd, ld, proc)

        if (def.flags & P_FOREIGN) != 0
            return PL_error(ld, ERR_MODIFY_STATIC_PROC, proc) ? FTRUE : FFALSE
        end
        if (def.flags & P_DYNAMIC) == 0
            if isDefinedProcedure(gd, proc)
                return PL_error(ld, ERR_MODIFY_STATIC_PROC, proc) ? FTRUE : FFALSE
            end
            setDynamicDefinition!(gd, def, true)        # implicit
            return FFALSE                               # no clauses
        end

        # enterDefinition(def): (void)0 upstream
        dref = pushPredicateAccessObj!(ld, gd, def)
        dref.predicate === nothing && return FFALSE     # the error is pending (upstream reads the generation of its NULL)
        # The frame's generation is the access object's, as upstream stores it (pl-proc.c:3179-3180), whatever generation the
        # frame took at the call (audit D-0713 (3): no assert that the two are equal).
        ld.frames[fr].generation = dref.generation      # setGenerationFrameVal(environment_frame, dref->generation)
        ctxbuf.chp.cref = nothing
        ctxbuf.chp.key = word(0)
        cref = firstClause!(
            ld, _head_argv(ld, def, head), generationFrame(ld.frames[fr]), def, ctxbuf.chp
        )
        if cref === nothing
            popPredicateAccess!(ld, def)
            # leaveDefinition(def): (void)0
            return FFALSE
        end

        ctx = ctxbuf
        ctx.def = def
        ctx.allocated = false
        k = 0
    else
        k = PL_foreign_context_address(PL__ctx)          # ctx = CTX_PTR
        ctx = pool.states[k]
        def = ctx.def::Definition{T}
        # unprotectCRef(ctx->chp.cref): (void)0
        cref = nextClause!(
            ld, ctx.chp, _head_argv(ld, def, head), generationFrame(ld.frames[fr]), def
        )
    end

    fid = PL_open_foreign_frame(ld)
    if fid == 0
        free_retract_context!(ld, ctx, k)
        return FFALSE
    end

    while cref !== nothing
        clause = cref.clause::Clause{T}

        # (clause->flags&CLAUSE_SSU_FLAGS) == (flags&CLAUSE_SSU_FLAGS) && decompile(clause, cl, 0)
        # decompile's PL_unify_functor(term, clause_functor(clause)) against the neck of the call's flags; a fact
        # (UNIT_CLAUSE) matches only `Head :- true`
        neck_ok =
            if (clause.flags & UNIT_CLAUSE) != 0
                (flags & CLAUSE_SSU_FLAGS) == 0
            else
                clause_functor(ld, clause.flags) == clause_functor(ld, flags)
            end
        matched =
            (clause.flags & CLAUSE_SSU_FLAGS) == (flags & CLAUSE_SSU_FLAGS) && if cl_is_head
                (clause.flags & UNIT_CLAUSE) != 0 && decompileHead!(ld, clause, head)
            else
                neck_ok && decompile!(ld, clause, head, body)
            end
        if matched
            if retractClauseDefinition!(gd, ld, def, clause, true) ||
                PL_foreign_control(PL__ctx) != FRG_FIRST_CALL
                if ctx.chp.cref === nothing             # deterministic last one
                    free_retract_context!(ld, ctx, k)
                    PL_close_foreign_frame(ld, fid)
                    return FTRUE
                end

                if ctx === ctxbuf                       # non-determinisic; save state
                    k = alloc_retract_context!(ld, ctx)
                    ctx = pool.states[k]
                end

                # protectCRef(ctx->chp.cref): (void)0
                PL_close_foreign_frame(ld, fid)
                return PL_retry_address(k)              # ForeignRedoPtr(ctx)
            else
                setGenerationFrame(gd, ld, fr)          # the first clause was retracted meanwhile
            end
        end

        PL_exception(ld, 0) != 0 && break

        PL_rewind_foreign_frame(ld, fid)
        cref = nextClause!(
            ld, ctx.chp, _head_argv(ld, def, head), generationFrame(ld.frames[fr]), def
        )
    end

    PL_close_foreign_frame(ld, fid)
    free_retract_context!(ld, ctx, k)
    return FFALSE
end

# PORT: pl-proc.c retractall as pl_retractall1_va
# (PRED_IMPL("retractall", 1, retractall, PL_FA_NONDETERMINISTIC|PL_FA_ISO))
# DIVERGES: the work is `pl_retractall!` below (its permission checks are the ones here, done first with the Prolog error); the update
# events are `pl_retractall!`'s. Registered non-deterministic, as upstream, though the body never leaves a choice point:
# `vm_list(system:retractall(_))` shows it.
"`retractall(+Head)`: retract every clause whose head unifies with `Head`, creating the predicate dynamic if it is new (pl-proc.c)."
function pl_retractall1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    head = PL__t0
    thehead = PL_new_term_ref(ld)
    proc = get_procedure_create(gd, ld, head, thehead)
    proc === nothing && return FFALSE
    def = getProcDefinition(gd, ld, proc)                           # THR-T15: the calling thread's instance
    if (def.flags & P_FOREIGN) != 0
        PL_error(ld, ERR_MODIFY_STATIC_PROC, proc)
        return FFALSE
    end
    if (def.flags & P_DYNAMIC) == 0
        if isDefinedProcedure(gd, proc)
            PL_error(ld, ERR_MODIFY_STATIC_PROC, proc)
            return FFALSE
        end
        return setDynamicDefinition!(gd, def, true) ? FTRUE : FFALSE  # nothing to retract
    end
    return pl_retractall!(gd, ld, def, thehead) ? FTRUE : FFALSE
end

# PORT: pl-proc.c get_arity
# DIVERGES: returns the arity, or `nothing` with the error raised, where upstream writes it through `arity`.
"The arity in `t` plus `extra` (an integer not below 0, at most `maxarity` unless that is negative), or `nothing` with an error raised (pl-proc.c)."
function get_arity(
    ld::PL_local_data{T}, t::term_t, extra::Int, maxarity::Int
)::Union{Nothing, Int} where {T}
    a = PL_get_integer_ex(ld, t)
    a === nothing && return nothing
    if a < 0
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), t)
        return nothing
    end
    a += extra
    if maxarity >= 0 && a > maxarity
        PL_error(
            ld, "", 0, "limit is $maxarity, request = $a", ERR_REPRESENTATION,
            mk_sym(T, :max_procedure_arity)
        )
        return nothing
    end
    return a
end

# PORT: pl-proc.c do_abolish
# DIVERGES: the functor is its parts; `isCurrentFunctor` (no functor, so no procedure: success) is the lookup of the
# procedure itself, `checkModifySystemProc` of a name that has no functor having nothing to refuse.
"Abolish the procedure `atom`/`arity` of module `m` (pl-proc.c)."
function do_abolish(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, atom::term_t, arity::term_t
)::foreign_t where {T}
    name = PL_get_atom_ex(ld, atom)
    name === nothing && return FFALSE
    a = get_arity(ld, arity, 0, MAXARITY)
    a === nothing && return FFALSE

    checkModifySystemProc(gd, ld, sym_key(name), a) || return FFALSE
    proc = isCurrentProcedure(sym_key(name), a, m)
    proc === nothing && return FTRUE

    if truePrologFlag(ld, PLFLAG_ISO) && (proc.definition.flags & P_DYNAMIC) == 0
        PL_error(ld, ERR_MODIFY_STATIC_PROC, proc)
        return FFALSE
    end

    return abolishProcedure!(gd, ld, proc, m) ? FTRUE : FFALSE
end

# PORT: pl-proc.c pl_abolish
# (FRG("abolish", 2, pl_abolish, META), pl-ext.c:126)
# DIVERGES: the database is the query's (`_query_gd`); the module an index into its table.
"`abolish(:Name, +Arity)`: abolish the predicate `Name/Arity` (pl-proc.c)."
function pl_abolish(
    ld::PL_local_data{T}, name::term_t, arity::term_t
)::foreign_t where {T}
    gd = _query_gd(ld)
    plain = PL_new_term_ref(ld)
    ok, m = PL_strip_module(gd, ld, name, 0, plain)     # PL_strip_module(name, &m, name)
    ok || return FFALSE
    return do_abolish(gd, ld, gd.modules[m], plain, arity)
end

# PORT: pl-proc.c pl_abolish1
# (FRG("abolish", 1, pl_abolish1, META|ISO), pl-ext.c:125)
# DIVERGES: as pl_abolish.
"`abolish(:PredicateIndicator)`: abolish the predicate `Name/Arity` (pl-proc.c)."
function pl_abolish1(ld::PL_local_data{T}, spec::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    name = PL_new_term_ref(ld)
    arity = PL_new_term_ref(ld)
    plain = PL_new_term_ref(ld)

    ok, m = PL_strip_module(gd, ld, spec, 0, plain)     # PL_strip_module(spec, &m, spec)
    ok || return FFALSE

    if !PL_is_functor(ld, plain, mk_sym(T, :/), 2)
        PL_error(ld, ERR_TYPE, mk_sym(T, :predicate_indicator), plain)
        return FFALSE
    end

    _PL_get_arg(ld, 1, plain, name)
    _PL_get_arg(ld, 2, plain, arity)

    return do_abolish(gd, ld, gd.modules[m], name, arity)
end

# PORT: pl-proc.c pl_require
# (FRG("$require", 1, pl_require, META), pl-ext.c:133; pl-proc.c:3070-3077 at the pin 18168e62)
# DIVERGES: the database is the query's (`_query_gd`); `get_procedure` returns the procedure, or `nothing` with the error
# raised.
"`'\$require'(:Head)`: the procedure `Head` runs, made (undefined) where none is visible (pl-proc.c)."
function pl_require(ld::PL_local_data{T}, pred::term_t)::foreign_t where {T}
    gd = _query_gd(ld)

    if get_procedure(gd, ld, pred, GP_RESOLVE) === nothing
        return get_procedure(gd, ld, pred, GP_DEFINE) === nothing ? FFALSE : FTRUE
    end

    return FTRUE
end

# PORT: pl-proc.c pl_garbage_collect_clauses as pl_garbage_collect_clauses0
# (FRG("garbage_collect_clauses", 0, pl_garbage_collect_clauses, 0), pl-ext.c:171)
# DIVERGES: the database is the query's (`_query_gd`); `pl_garbage_collect_clauses!` is the Julia function.
"`garbage_collect_clauses`: collect the erased clauses nothing can see (pl-proc.c)."
pl_garbage_collect_clauses0(ld::PL_local_data{T}) where {T} =
    pl_garbage_collect_clauses!(_query_gd(ld), ld) ? FTRUE : FFALSE

# Upstream: pl-fli.c PL_strip_module_flags, as PL_strip_module_nocreate
# DIVERGES: `PL_strip_module_flags` with `SM_NOCREATE`; as `PL_strip_module` (the module an index into `gd`'s table, returned; `m` is NULL on entry) with the flag fixed to
# `SM_NOCREATE` (src/pl-modul.jl `stripModule_cells`): a qualifier naming no existing module makes the strip FAIL.
"""
    PL_strip_module_nocreate(gd, ld, raw, plain) -> (ok, m)

Put the term in `raw`, stripped of its atom `Module:` qualifiers, into `plain`, and return the module they name, which must
exist; with no qualifier the context module (pl-fli.c, pl-modul.c).
"""
function PL_strip_module_nocreate(
    gd::PL_global_data{T}, ld::PL_local_data{T}, raw::term_t, plain::term_t
)::Tuple{Bool, Int} where {T}
    k, w, q = _deref_loc(ld, -(raw + 1))                    # p = valTermRef(raw); deRef(p)
    if _is_colon2_word(ld, k, w)                            # hasFunctor(*p, FUNCTOR_colon2)
        ok, rc, m = stripModule_cells(gd, ld, -(raw + 1), SM_NOCREATE)
        ok || return (false, 0)
        _slot_link_loc!(ld, plain + 1, rc)                  # setHandle(plain, linkValI(p))
        return (true, m)
    end
    m = if ld.environment_frame != 0                        # *m = environment_frame ? contextModule(…) : MODULE_user
        contextModule(gd, ld, ld.environment_frame)
    else
        MODULE_user(gd).index
    end
    raw != plain && _slot_link_loc!(ld, plain + 1, (k, w, q))
    return (true, m)
end

# ORIGINAL: PL_get_functor of a term that is a compound or a text atom; a number or a string has no functor (upstream's
# `PL_get_functor` fails for them: its `isTerm` and `isTextAtom` tests; the kernel's reads an atom word of any non-compound word).
"The `(name, arity)` of the compound or text atom `t` holds, else `nothing` (pl-fli.c `PL_get_functor`)."
function _cp_get_functor(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Tuple{T, Int}} where {T}
    (PL_is_compound(ld, t) || PL_is_atom(ld, t)) || return nothing
    return PL_get_functor(ld, t)
end

# PORT: pl-proc.c pl_current_predicate
# (FRG("\$c_current_predicate", 2, pl_current_predicate, NDET|META), pl-ext.c:132)
# DIVERGES: the state is a record of the local data's pool (`ld.cur_pred_enums`), its index the `REDO_PTR` context; the
# procedures are the keys of the module's table at the first call, in its order (upstream's hash order), each looked up again
# when its turn comes (one removed meanwhile is skipped). The database is the query's (`_query_gd`).
"`\$c_current_predicate(?Name, :Head)`: the predicates of a module, one per answer (pl-proc.c)."
function pl_current_predicate(
    ld::PL_local_data{T}, name::term_t, spec::term_t, ctx::control_t{T}
)::foreign_t where {T}
    pool = ld.cur_pred_enums
    ctl = PL_foreign_control(ctx)
    if ctl == FRG_CUTTED                                    # e = ForeignContextPtr(h); freeTableEnum(e)
        free_foreign_state!(pool, PL_foreign_context_address(ctx))
        return FTRUE
    end

    gd = _query_gd(ld)
    functor = PL_new_term_ref(ld)
    ok, mi = PL_strip_module_nocreate(gd, ld, spec, functor)
    ok || return FFALSE
    m = gd.modules[mi]

    n = PL_get_atom(ld, name)
    if n === nothing
        PL_is_variable(ld, name) || return FFALSE           # n = NULL_ATOM
    end
    f = _cp_get_functor(ld, functor)
    if f === nothing
        PL_is_variable(ld, functor) || return FFALSE        # f = 0
    end

    if ctl == FRG_FIRST_CALL
        if f !== nothing
            isCurrentProcedure(sym_key(f[1]), f[2], m) === nothing && return FFALSE
            return PL_unify_atom(ld, name, f[1]) ? FTRUE : FFALSE   # PL_unify_atom(name, nameFunctor(f))
        end
        idx = alloc_foreign_state!(pool)                    # e = newTableEnumWP(m->procedures)
        e = pool.states[idx]
        resize!(e.keys, 0)
        append!(e.keys, keys(m.procedures))
        e.next = 1
    else                                                    # FRG_REDO: e = ForeignContextPtr(h)
        idx = PL_foreign_context_address(ctx)
        e = pool.states[idx]
    end

    while e.next <= length(e.keys)                          # advanceTableEnum(e, NULL, &tv)
        key = e.keys[e.next]
        e.next += 1
        proc = get(m.procedures, key, nothing)
        proc === nothing && continue
        fname = proc.definition.name                        # fdef->name
        (n !== nothing && sym_key(n) != sym_key(fname)) && continue
        PL_unify_atom(ld, name, fname) || continue
        PL_unify_functor(ld, functor, fname, proc.definition.arity) || continue
        return PL_retry_address(idx)                        # ForeignRedoPtr(e)
    end

    free_foreign_state!(pool, idx)                          # freeTableEnum(e)
    return FFALSE
end

# ORIGINAL (PR1): the `clean:` label of pl-proc.c `current_predicate`, on a pool record: the table and module enumerations,
# the acquired module, and the state itself. Every exit of the kernel's function after the record is made passes here.
"Free what the `cur_enum` at index `idx` of `ld.cur_enums` holds, and the record itself."
function _cur_enum_clean!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, idx::Int
)::Nothing where {T}
    pool = ld.cur_enums
    e = pool.states[idx]
    e.emod != 0 && freeModuleEnum(gd, ld, e.emod)           # if ( e->emod ) freeModuleEnum(e->emod)
    if e.module_ != 0 && e.macq                             # if ( e->module && e->macq ) releaseModule(e->module)
        releaseModule(gd, ld, gd.modules[e.module_])
    end
    free_foreign_state!(pool, idx)                          # freeForeignState(e, sizeof(*e))
    return nothing
end

# PORT: pl-proc.c current_predicate as pl_current_predicate1_va
# (PRED_IMPL("current_predicate", 1, current_predicate, PL_FA_TRANSPARENT|PL_FA_NONDETERMINISTIC|PL_FA_ISO))
# DIVERGES: the state is a record of the local data's pool (`ld.cur_enums`), its index the `REDO_PTR` context, made at the
# start of the module set-up (upstream builds `e0` on the C stack and copies it at the end) and freed at every exit that follows
# (upstream's `return false` after a first `advanceModuleEnum` or `acquireModule` that finds no module returns before its
# `clean:`; here the module enumeration is freed); the procedure table is the keys at the moment a module's turn comes, in its
# order (upstream's hash order), each looked up again when its turn comes. The database is the query's (`_query_gd`); the
# modules are indices into its table.
"`current_predicate(:PredicateIndicator)`: the predicates that are defined and visible, one per answer (pl-proc.c)."
function pl_current_predicate1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    pool = ld.cur_enums
    ctl = PL_foreign_control(PL__ctx)
    gd = _query_gd(ld)
    spec = PL__t0
    mt = 0                                                  # term_t mt = 0: module-term
    nt = 0                                                  # name-term
    at = 0                                                  # arity-term
    aextra = 0

    if ctl != FRG_CUTTED
        pi = PL_copy_term_ref(ld, spec)
        nt = PL_new_term_ref(ld)
        at = PL_new_term_ref(ld)

        colon = mk_sym(T, :(:))
        while PL_is_functor(ld, pi, colon, 2)
            mt == 0 && (mt = PL_new_term_ref(ld))
            _PL_get_arg(ld, 1, pi, mt)
            _PL_get_arg(ld, 2, pi, pi)
        end

        if PL_is_functor(ld, pi, mk_sym(T, :/), 2)
            _PL_get_arg(ld, 1, pi, nt)
            _PL_get_arg(ld, 2, pi, at)
        elseif PL_is_functor(ld, pi, mk_sym(T, Symbol("//")), 2)
            _PL_get_arg(ld, 1, pi, nt)
            _PL_get_arg(ld, 2, pi, at)
            aextra = 2
        elseif PL_is_variable(ld, pi)
            a = PL_new_term_ref(ld)
            fdiv = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :/)), 2)
            (a != 0 && PL_cons_functor(ld, a, fdiv, nt, at) && PL_unify(ld, pi, a)) ||
                return FFALSE
        else
            PL_error(ld, ERR_TYPE, mk_sym(T, :predicate_indicator), spec)
            return FFALSE
        end
    end

    if ctl == FRG_FIRST_CALL
        ename = PL_get_atom(ld, nt)
        if ename === nothing && !PL_is_variable(ld, nt)
            PL_error(ld, ERR_TYPE, mk_sym(T, :predicate_indicator), spec)
            return FFALSE
        end
        earity = PL_get_integer(ld, at)
        if earity !== nothing
            if earity < 0
                PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), at)
                return FFALSE
            end
            earity += aextra
        else
            if !PL_is_variable(ld, at)
                PL_error(ld, ERR_TYPE, mk_sym(T, :predicate_indicator), spec)
                return FFALSE
            end
            earity = -1
        end

        idx = alloc_foreign_state!(pool)                    # e = allocForeignState; every field is set again
        e = pool.states[idx]
        e.name = ename
        e.arity = earity
        e.has_functor = ename !== nothing && earity >= 0    # e->functor = PL_new_functor(e->name, e->arity)
        e.macq = false
        e.module_ = 0
        e.super = 0
        e.has_epred = false
        resize!(e.epred_keys, 0)
        e.epred_next = 1
        e.emod = 0

        if mt != 0
            if PL_is_variable(ld, mt)
                e.emod = newModuleEnum(ld, 0)
                mm = advanceModuleEnum(gd, ld, ld.module_enums.states[e.emod])
                if mm === nothing
                    _cur_enum_clean!(gd, ld, idx)
                    return FFALSE
                end
                e.module_ = mm.index
            else
                mname = PL_get_atom_ex(ld, mt)
                mm = mname === nothing ? nothing : acquireModule(gd, mname)
                if mm === nothing
                    _cur_enum_clean!(gd, ld, idx)
                    return FFALSE
                end
                e.module_ = mm.index
                e.macq = true
            end
        else
            e.module_ = if ld.environment_frame != 0
                contextModule(gd, ld, ld.environment_frame)
            else
                MODULE_user(gd).index
            end
            e.super = e.module_
        end

        if e.has_functor
            if e.emod == 0                                  # fully specified
                rval =
                    visibleProcedure(gd, e.name::T, e.arity, gd.modules[e.module_]) !==
                    nothing
                _cur_enum_clean!(gd, ld, idx)
                return rval ? FTRUE : FFALSE
            end
        else
            e.has_epred = true                              # e->epred = newTableEnumWP(e->module->procedures)
            append!(e.epred_keys, keys(gd.modules[e.module_].procedures))
        end
    elseif ctl == FRG_REDO
        idx = PL_foreign_context_address(PL__ctx)           # e = CTX_PTR
        e = pool.states[idx]
    else                                                    # FRG_CUTTED
        _cur_enum_clean!(gd, ld, PL_foreign_context_address(PL__ctx))
        return FTRUE
    end

    system = sym_key(mk_sym(T, :system))
    while true
        mod = gd.modules[e.module_]
        if e.has_functor                                    # _M:foo/2
            if visibleProcedure(gd, e.name::T, e.arity, mod) !== nothing
                PL_unify_atom(ld, mt, mod.atom)

                mm = advanceModuleEnum(gd, ld, ld.module_enums.states[e.emod])
                if mm !== nothing
                    e.module_ = mm.index
                    return PL_retry_address(idx)            # ForeignRedoPtr(e)
                else
                    _cur_enum_clean!(gd, ld, idx)
                    return FTRUE
                end
            end
        else
            # e->epred enumerates the table of `e->super` once the walk moved to a super module (else of `e->module`)
            tmod = e.super != 0 ? gd.modules[e.super] : mod
            while e.epred_next <= length(e.epred_keys)      # advanceTableEnum(e->epred, &tk, &tv)
                proc = get(tmod.procedures, e.epred_keys[e.epred_next], nothing)
                e.epred_next += 1
                proc === nothing && continue
                fdname = proc.definition.name               # fd = valueFunctor(f)
                fdarity = proc.definition.arity

                if (e.name === nothing || sym_key(e.name::T) == sym_key(fdname)) &&
                    (e.arity < 0 || e.arity == fdarity) &&
                    fdarity >= aextra &&
                    isDefinedProcedure(gd, proc)
                    mt != 0 && PL_unify_atom(ld, mt, mod.atom)
                    e.name === nothing && PL_unify_atom(ld, nt, fdname)
                    e.arity < 0 && PL_unify_integer(ld, at, fdarity - aextra)

                    return PL_retry_address(idx)            # ForeignRedoPtr(e)
                end
            end
        end

        if e.emod != 0                                      # enumerate all modules
            mm = advanceModuleEnum(gd, ld, ld.module_enums.states[e.emod])
            while mm !== nothing                            # skip hidden modules
                (SYSTEM_MODE(ld) || mm.name == system || sym_key(mm.class) != system) &&
                    break
                mm = advanceModuleEnum(gd, ld, ld.module_enums.states[e.emod])
            end
            if mm !== nothing
                e.super = e.module_ = mm.index
            else
                break
            end
        elseif !e.has_functor && e.super != 0
            supers = @atomic :acquire gd.modules[e.super].supers    # read once: another thread may give the module new ones
            isempty(supers) && break                        # finished all modules
            e.super = supers[1]                             # advance to user-modules
        # TBD upstream: handle multiple supers
        else
            break                                           # finished all modules
        end

        if !e.has_functor
            resize!(e.epred_keys, 0)                        # freeTableEnum; newTableEnumWP(e->super->procedures)
            append!(e.epred_keys, keys(gd.modules[e.super].procedures))
            e.epred_next = 1
        end
    end

    _cur_enum_clean!(gd, ld, idx)
    return FFALSE
end

# PORT: pl-proc.c unify_meta_argument
# DIVERGES: the database's atoms are terms of the type `T` (`mk_sym`); `ld` is an argument.
"Unify argument `i` (from 0) of the term `head` with the meta-argument specifier of `def`'s argument `i` (pl-proc.c)."
function unify_meta_argument(
    ld::PL_local_data{T}, head::term_t, def::Definition{T}, i::Int
)::Bool where {T}
    arg = PL_new_term_ref(ld)
    m = (def.impl_clauses.args::Vector{arg_info})[i + 1].meta

    _PL_get_arg(ld, i + 1, head, arg)
    if m < 10
        return PL_unify_integer(ld, arg, Int(m))
    else
        a = if m == MA_META
            Symbol(":")
        elseif m == MA_VAR
            Symbol("-")
        elseif m == MA_ANY
            Symbol("?")
        elseif m == MA_NONVAR
            Symbol("+")
        elseif m == MA_HAT
            Symbol("^")
        elseif m == MA_DCG
            Symbol("//")
        else
            error("unify_meta_argument: meta specifier $m")      # assert(0)
        end
        return PL_unify_atom(ld, arg, mk_sym(T, a))
    end
end

# PORT: pl-proc.c unify_meta_pattern
"Unify `head` with the meta-predicate pattern of `proc`, e.g. `maplist(2, ?, ?)` (pl-proc.c)."
function unify_meta_pattern(
    ld::PL_local_data{T}, proc::Procedure{T}, head::term_t
)::Bool where {T}
    def = proc.definition
    if PL_unify_functor(ld, head, def.name, def.arity)
        for i in 0:(def.arity - 1)
            unify_meta_argument(ld, head, def, i) || return false
        end
        return true
    end
    return false
end

# PORT: pl-proc.c num_visible_clauses
# DIVERGES: the database is an argument and `rules` is `key == ATOM_number_of_rules`. `LD->reload.generation` is the
# calling thread's: `_reload_generation` in the method that has the database only, `ld.reload_generation` in the other.
"The number of clauses (or of rules) of `def` the current generation sees (pl-proc.c)."
function num_visible_clauses(
    gd::PL_global_data{T}, def::Definition{T}, rules::Bool
)::Int where {T}
    count = Int(
        rules ? def.impl_clauses.number_of_rules : def.impl_clauses.number_of_clauses
    )

    if count > 0 && (_reload_generation(gd) != GEN_INVALID || (def.flags & P_DYNAMIC) != 0)
        gen = current_generation(gd, def)

        count = 0
        c = def.impl_clauses.first_clause
        while c !== nothing
            cl = c.clause::Clause{T}
            if !(rules && (cl.flags & UNIT_CLAUSE) != 0) &&
                visibleClause(cl, gen, _reload_generation(gd))
                count += 1
            end
            c = c.next
        end
    end

    return count
end
"`num_visible_clauses` for the local data `ld`: the transaction's generation inside a transaction (pl-proc.c)."
function num_visible_clauses(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, rules::Bool
)::Int where {T}
    count = Int(
        rules ? def.impl_clauses.number_of_rules : def.impl_clauses.number_of_clauses
    )

    if count > 0 && (ld.reload_generation != GEN_INVALID || (def.flags & P_DYNAMIC) != 0)
        gen = current_generation(gd, ld, def)

        count = 0
        c = def.impl_clauses.first_clause
        while c !== nothing
            cl = c.clause::Clause{T}
            if !(rules && (cl.flags & UNIT_CLAUSE) != 0) && visibleClause(ld, cl, gen)
                count += 1
            end
            c = c.next
        end
    end

    return count
end

# PORT: pl-proc.c sizeof_predicate
# DIVERGES: the numbers are upstream's `sizeof`s on a 64-bit build, not this kernel's struct sizes (as `SIZEOF_PROC`); a word is 8 bytes.
# No `acquire_def`: a clause stays while it is reachable.
"The size in bytes of `def`, its supervisor, its clauses and its clause indexes (pl-proc.c)."
function sizeof_predicate(def::Definition{T})::Int where {T}
    size = SIZEOF_DEFINITION                                # sizeof(*def)

    size += sizeof_supervisor(def.code_data, def.codes)     # sizeof_supervisor(def->codes): 0 for a shared block

    if (def.flags & P_FOREIGN) == 0
        c = def.impl_clauses.first_clause
        while c !== nothing
            cl = c.clause::Clause{T}
            size += 8 * (sizeofClause(length(cl.codes)) + SIZEOF_CREF_CLAUSE)
            c = c.next
        end

        size += sizeofClauseIndexes(def)
    end

    return size
end

# PORT: pl-proc.c sizeof_erased_clauses
# DIVERGES (PIN1, D-0447 item 4): upstream's function is this sum (the erased clauses still in the definition's list, `sizeofClause(code_size)`
# plus `SIZEOF_CREF_CLAUSE` each) between `acquire_def` and `release_def` (the `O_PLMT` lock, none here); `GD->clauses.erased_size`
# is the running total of the same sizes (`considerClauseGC!`), and this per-definition sum is the piece of `_statistics_erased`. The size is in the kernel's bytes: 8 a word of `sizeofClause`, over the kernel's own code words.
"The size in bytes of the erased clauses `def` still lists, those clause GC has not yet unlinked (pl-proc.c)."
function sizeof_erased_clauses(def::Definition{T})::Int where {T}
    size = 0
    c = def.impl_clauses.first_clause
    while c !== nothing
        cl = c.clause::Clause{T}
        if (cl.flags & CL_ERASED) != 0
            size += 8 * (sizeofClause(length(cl.codes)) + SIZEOF_CREF_CLAUSE)
        end
        c = c.next
    end
    return size
end

# PORT: pl-proc.c $get_predicate_attribute as pl_get_predicate_attribute3_va
# (PRED_IMPL("$get_predicate_attribute", 3, get_predicate_attribute, PL_FA_TRANSPARENT))
# DIVERGES: `last_modified_generation` is `def.last_modified` (pl-proc.c:3690-3699; since THR-A29, `setLastModifiedPredicate!` writes it);
# the tabling keys (`tbl_is_predicate_attribute`) are `tbl_get_predicate_attribute`'s (src/pl-tabling.jl), which fails for a
# definition without `tabling` properties, as upstream does.
# Since THR-T15 `number_of_clauses`, `last_modified_generation`, `number_of_rules`, `size` and `erased_clauses`/`erased_clause_space` read
# `getProcDefinition(proc)` (the thread's instance of a thread-local predicate), as upstream does; the other keys read the shared definition.
"`'\$get_predicate_attribute'(:Head, +Key, -Value)`: a property of the predicate `Head` names (pl-proc.c)."
function pl_get_predicate_attribute3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    pred, what, value = PL__t0, PL__t0 + 1, PL__t0 + 2
    head = PL_new_term_ref(ld)

    ok, mi = PL_strip_module(gd, ld, pred, 0, head)
    ok || return FFALSE
    module_ = gd.modules[mi]
    fd = _cp_get_functor(ld, head)
    fd === nothing && return FFALSE
    proc = visibleProcedure(gd, fd[1], fd[2], module_)
    if proc === nothing
        proc = isCurrentProcedure(sym_key(fd[1]), fd[2], module_)
        proc === nothing && return FFALSE
    end
    def = proc.definition

    key = PL_get_atom(ld, what)
    if key === nothing
        PL_error(ld, ERR_TYPE, mk_sym(T, :atom), what)
        return FFALSE
    end
    k = sym_key(key)
    clist = def.impl_clauses

    if k == sym_key(mk_sym(T, :imported))
        module_.index == def.module_ && return FFALSE
        return PL_unify_atom(ld, value, gd.modules[def.module_].atom) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :indexed))
        idef = getProcDefinition(gd, ld, proc)     # unify_index_pattern(proc, value)
        return unify_index_pattern(ld, idef, value) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :meta_predicate))
        (def.flags & P_META) == 0 && return FFALSE
        return unify_meta_pattern(ld, proc, value) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :exported))
        return if PL_unify_integer(ld, value, isPublicModule(module_, proc) ? 1 : 0)
            FTRUE
        else
            FFALSE
        end
    elseif k == sym_key(mk_sym(T, :defined))
        d = isDefinedProcedure(gd, proc) ? 1 : 0
        return PL_unify_integer(ld, value, d) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :line_count)) || k == sym_key(mk_sym(T, :file))
        rc = false
        if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0
            if clist.first_clause !== nothing
                clause = clist.first_clause.clause::Clause{T}
                line = Int(clause.line_no)
                if line != 0
                    if k == sym_key(mk_sym(T, :line_count))
                        rc = PL_unify_integer(ld, value, line)
                    else
                        sf = indexToSourceFile(gd, clause.source_no)
                        sf === nothing || (rc = PL_unify_atom(ld, value, sf.name))
                    end
                end
            end
        end
        return rc ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :foreign))
        return if PL_unify_integer(ld, value, (def.flags & P_FOREIGN) != 0 ? 1 : 0)
            FTRUE
        else
            FFALSE
        end
    elseif k == sym_key(mk_sym(T, :number_of_clauses))
        (def.flags & P_FOREIGN) != 0 && return FFALSE
        def = getProcDefinition(gd, ld, proc)                   # THR-T15: the calling thread's instance
        num_clauses = num_visible_clauses(gd, ld, def, false)
        num_clauses == 0 && (def.flags & P_DYNAMIC) == 0 && return FFALSE
        return PL_unify_int64(ld, value, num_clauses) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :last_modified_generation))
        (def.flags & P_FOREIGN) != 0 && return FFALSE
        def = getProcDefinition(gd, ld, proc)
        g = if (def.flags & P_TRANSACT) != 0 && ld.transaction.generation != 0     # pl-proc.c:3696-3697
            Int(
                transaction_last_modified_predicate(ld, def, def.last_modified)
            )
        else
            Int(def.last_modified)
        end
        return PL_unify_int64(ld, value, g) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :number_of_rules))
        (def.flags & P_FOREIGN) != 0 && return FFALSE
        def = getProcDefinition(gd, ld, proc)
        def.impl_clauses.number_of_clauses == 0 && (def.flags & P_DYNAMIC) == 0 &&
            return FFALSE
        return if PL_unify_integer(ld, value, num_visible_clauses(gd, ld, def, true))
            FTRUE
        else
            FFALSE
        end
    elseif k == sym_key(mk_sym(T, :size))
        def = getProcDefinition(gd, ld, proc)
        return PL_unify_integer(ld, value, sizeof_predicate(def)) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :erased_clauses)) ||
        k == sym_key(mk_sym(T, :erased_clause_space))
        (def.flags & P_FOREIGN) != 0 && return FFALSE
        def = getProcDefinition(gd, ld, proc)
        clist = def.impl_clauses
        clist.erased_clauses == 0 && return FFALSE
        if k == sym_key(mk_sym(T, :erased_clauses))
            return PL_unify_int64(ld, value, Int(clist.erased_clauses)) ? FTRUE : FFALSE
        end
        return PL_unify_int64(ld, value, sizeof_erased_clauses(def)) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :primary_index))
        if !clist.pindex_verified
            PL_LOCK(gd, L_PREDICATE)                    # LOCKDEF(def) (pl-proc.c:3726-3728)
            try
                update_primary_index!(gd, def, ld.reload_generation, gd.clause_index)
            finally
                PL_UNLOCK(gd, L_PREDICATE)
            end
        end
        if !clist.unindexed
            return if PL_unify_integer(ld, value, Int(clist.primary_index) + 1)
                FTRUE
            else
                FFALSE
            end
        end
        return FFALSE
    elseif _tbl_is_predicate_attribute(T, k)
        return tbl_get_predicate_attribute(ld, def, key, value) ? FTRUE : FFALSE
    else
        att = attribute_mask(ld, key)
        att == 0 && return FFALSE
        return PL_unify_integer(ld, value, (def.flags & att) != 0 ? 1 : 0) ? FTRUE : FFALSE
    end
end

# PORT: pl-tabling.c tbl_is_predicate_attribute as _tbl_is_predicate_attribute
# (pl-tabling.c:11494-11508 at the pin, declared in pl-tabling.h)
# DIVERGES: the key is the atom's `sym_key` (a `UInt64`) and the term type comes first, `mk_sym` interns the eleven names; the
# eleven attributes and the answer are those of upstream's `||` chain.
"Whether `k` (an atom's `sym_key`) is a tabling attribute of a predicate (pl-tabling.c)."
function _tbl_is_predicate_attribute(::Type{T}, k::UInt64)::Bool where {T}
    return k in (
        sym_key(mk_sym(T, :abstract)), sym_key(mk_sym(T, :subgoal_abstract)),
        sym_key(mk_sym(T, :answer_abstract)), sym_key(mk_sym(T, :max_answers)),
        sym_key(mk_sym(T, :monotonic)), sym_key(mk_sym(T, :incremental)),
        sym_key(mk_sym(T, :tshared)), sym_key(mk_sym(T, :opaque)),
        sym_key(mk_sym(T, :lazy)),
        sym_key(mk_sym(T, :tabled)), sym_key(mk_sym(T, :tabled_variant))
    )
end

# PORT: pl-proc.c get_predicate_attribute as _predicate_number_of_clauses
# (swipl-devel cbf4e189, src/pl-proc.c:3648-3657, the ATOM_number_of_clauses branch of PRED_IMPL
# `'$get_predicate_attribute'`/3 :3577)
# DIVERGES: that one key, as a function of the definition (the T1 reader of src/boot_image.jl calls it); the predicate
# itself is not registered here.
"The `number_of_clauses` attribute of `def`, or `nothing` where upstream's attribute fails (pl-proc.c:3648-3658)."
function _predicate_number_of_clauses(
    gd::PL_global_data{T}, def::Definition{T}
)::Union{Nothing, Int} where {T}
    (def.flags & P_FOREIGN) != 0 && return nothing
    n = num_visible_clauses(gd, def, false)
    (n == 0 && (def.flags & P_DYNAMIC) == 0) && return nothing
    return n
end

# PORT: pl-index.c $set_candidate_indexes as pl_set_candidate_indexes2_va
# (PRED_IMPL("$set_candidate_indexes", 2, set_candidate_indexes, PL_FA_TRANSPARENT); pl-index.c:3538-3553 at the pin)
# Here and not in src/pl-index.jl because `PL_local_data` is defined after that file. `set_candidate_indexes!` takes no lock (no threads).
# DIVERGES: when `Max` is negative upstream names `A3` in `PL_domain_error` — a term reference past the two arguments of
# this predicate (swipl 10.1.20 raises an API error there); the culprit here is `A2`, the `Max` given.
# DIVERGES: a foreign definition's clause list is its (empty) `impl_clauses` here; upstream reads the `impl` union of such a
# definition as a clause list (swipl 10.1.20 stops with a fatal error on `'$set_candidate_indexes'(write/1, 10)`).
"`'\$set_candidate_indexes'(:PI, +Max)` (pl-index.c): set at most `Max` candidate indexes of the predicate, realised on first use."
function pl_set_candidate_indexes2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1
    proc = get_procedure(gd, ld, A1, GP_RESOLVE | GP_NAMEARITY)     # get_procedure(A1, &proc, 0, GP_RESOLVE|GP_NAMEARITY)
    proc === nothing && return FFALSE
    def = proc.definition
    maxn = PL_get_integer_ex(ld, A2)
    maxn === nothing && return FFALSE
    if maxn < 0
        PL_domain_error(ld, "not_less_than_zero", A2)       # (A3 upstream: see the DIVERGES above)
        return FFALSE
    end
    made = set_candidate_indexes!(gd, def, def.impl_clauses, maxn, true, gd.clause_index)
    return made ? FTRUE : FFALSE
end

# PORT: pl-index.c init_dict_keys
# DIVERGES: upstream fills the static atom globals `i_keys[4]`, `i_tag_hash_info` and `i_tag_arg_info` once (`if ( !i_tag_arg_info )`); the
# atoms are terms of the term type here (`mk_sym(T, name)`, interned by name), so they are made on each call and returned, the keys
# `speedup, ln_buckets, list, arguments` in `keys` as `i_keys[0..3]`. Under a second thread: nothing is shared, each call builds its own
# values (upstream's one-time fill is a benign race on equal atoms). Under GC: the atoms' lifetime belongs to the term layer; upstream's
# atoms are never unregistered, here nothing is registered until PL_put_dict's `_atom_word!`.
"The atoms `\$candidate_indexes/3` builds its dicts with: `(keys, hash_info, arg_info)` (pl-index.c)."
function init_dict_keys(::Type{T}) where {T}
    keys = T[
        mk_sym(T, :speedup), mk_sym(T, :ln_buckets), mk_sym(T, :list), mk_sym(T, :arguments)
    ]
    return (keys=keys, hash_info=mk_sym(T, :hash_info), arg_info=mk_sym(T, :arg_info))
end

# PORT: pl-index.c put_args
"Make term reference `t` hold the list of the leading non-zero arguments in `args` (pl-index.c)."
function put_args(
    ld::PL_local_data{T}, t::term_t, args::NTuple{MAX_MULTI_INDEX, iarg_t}
)::Bool where {T}
    n = 0                                                   # for(ep=args; ep-args < MAX_MULTI_INDEX && *ep; ep++)
    while n < MAX_MULTI_INDEX && args[n + 1] != 0
        n += 1
    end
    PL_put_nil(ld, t)
    el = PL_new_term_ref(ld)
    el == 0 && return false
    while n > 0                                             # while( ep > args ) { ep--; ...
        (PL_put_integer(ld, el, Int(args[n])) && PL_cons_list(ld, t, el, t)) || return false
        n -= 1
    end
    PL_reset_term_refs(ld, el)

    return true
end

# PORT: pl-index.c put_hints
# DIVERGES: `hints->speedup` is a `Float32` here, widened by `Float64(..)` as the C `float` is to `double` in PL_put_float.
"Make term reference `t` hold `hash_info{speedup:S, ln_buckets:L, list:B, arguments:Args}` for `hints` (pl-index.c)."
function put_hints(ld::PL_local_data{T}, t::term_t, hints::hash_hints)::Bool where {T}
    ks = init_dict_keys(T)
    values = PL_new_term_refs(ld, 4)
    rc = (
        values != 0 &&
        PL_put_float(ld, values + 0, Float64(hints.speedup)) &&
        PL_put_integer(ld, values + 1, Int(hints.ln_buckets)) &&
        PL_put_bool(ld, values + 2, hints.list) &&
        put_args(ld, values + 3, hints.args) &&
        PL_put_dict(ld, t, ks.hash_info, 4, ks.keys, values)
    )
    if rc
        PL_reset_term_refs(ld, values)
    end

    return rc
end

# PORT: pl-index.c $candidate_indexes as pl_candidate_indexes3_va
# (PRED_IMPL("$candidate_indexes", 3, candidate_indexes, PL_FA_TRANSPARENT); pl-index.c:3608-3655 at the pin)
# Here, as `pl_set_candidate_indexes2_va`, because `PL_local_data` is defined after src/pl-index.jl.
# DIVERGES: upstream `malloc`s the `max` hints and `free`s them on every path (`PL_no_memory()` when `malloc` fails); here a Julia
# vector, no allocation failure. Under a second thread: the vector is local to the call, nothing is shared; the predicate takes no lock
# (no threads), as upstream's does not. Under GC: the vector's lifetime belongs to the GC; nothing is freed by hand.
# DIVERGES: a foreign definition's clause list is its (empty) `impl_clauses` here; upstream reads the `impl` union of such a
# definition as a clause list (as for `$set_candidate_indexes`).
"`'\$candidate_indexes'(:PI, -Indexes, +Max)` (pl-index.c): the list of at most `Max` `hash_info` dicts `candidate_indexes!` would pick, best first."
function pl_candidate_indexes3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    proc = get_procedure(gd, ld, A1, GP_RESOLVE | GP_NAMEARITY)     # get_procedure(A1, &proc, 0, GP_RESOLVE|GP_NAMEARITY)
    proc === nothing && return FFALSE
    maxn = PL_get_integer_ex(ld, A3)
    maxn === nothing && return FFALSE
    if maxn < 0
        PL_domain_error(ld, "not_less_than_zero", A3)
        return FFALSE
    end

    hints = [hash_hints() for _ in 1:maxn]                  # malloc(sizeof(*hints)*max)
    def = proc.definition
    ac = def.arity > MAXINDEXARG ? MAXINDEXARG : def.arity
    ctx = index_context{T}(
        gen_t(0), def, nothing, 0, _TOP_POSITION, false, GEN_INVALID, nothing,
        gd.clause_index
    )   # as in set_candidate_indexes!
    _, n = candidate_indexes!(gd, ac, def.impl_clauses, hints, maxn, ctx)

    tail = PL_copy_term_ref(ld, A2)
    head = PL_new_term_ref(ld)
    tmp = PL_new_term_ref(ld)

    rc = true
    for i in 1:n
        if !put_hints(ld, tmp, hints[i]) ||
            !PL_unify_list(ld, tail, head, tail) ||
            !PL_unify(ld, head, tmp)
            rc = false
            break
        end
    end
    rc = rc && PL_unify_nil(ld, tail)

    return rc ? FTRUE : FFALSE
end

# PORT: pl-index.c BeginPredDefs as PL_predicates_from_index
# DIVERGES: the table is here and not in src/pl-index.jl (see its functions above); every entry takes the variable-argument
# convention; `META` is `PL_FA_TRANSPARENT`.
"pl-index.c's registration table (`BeginPredDefs(index)`, pl-index.c:4136-4139)."
const PL_predicates_from_index = (
    PL_extension(
        "\$candidate_indexes", 3, pl_candidate_indexes3_va,
        PL_FA_VARARGS | PL_FA_TRANSPARENT
    ),
    PL_extension(
        "\$set_candidate_indexes", 2, pl_set_candidate_indexes2_va,
        PL_FA_VARARGS | PL_FA_TRANSPARENT
    )
)

# PORT: pl-proc.c activePredicate
# DIVERGES: the NULL-terminated array is a vector (its end is its length), `nothing` for a
# NULL array.
"Whether `def` is one of `defs`, the definitions an operation is active on (pl-proc.c)."
function activePredicate(
    defs::Union{Nothing, Vector{Definition{T}}}, def::Definition{T}
)::Bool where {T}
    if defs !== nothing
        for d in defs
            d === def && return true
        end
    end
    return false
end

# PORT: pl-proc.c $local_definitions as pl_local_definitions2_va
# (PRED_IMPL("$local_definitions", 2, local_definitions, PL_FA_TRANSPARENT), pl-proc.c:4232-4290 at the pin; O_ENGINES; THR-T14)
# DIVERGES: the block walk reads the atomic slots of `local_definitions` (src/pl-incl.jl); `PL_unify_term(pair, PL_FUNCTOR, FUNCTOR_minus2, ...)` is
# `_message_term` and `PL_unify`; a predicate that has no `local_` vector (every predicate until THR-T15) answers `[]`.
"`'\$local_definitions'(:Head, -List)`: `ThreadId-ClauseCount` for every thread that has a localised instance of the thread-local predicate `Head` with clauses (pl-proc.c)."
function pl_local_definitions2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)
    head = PL_new_term_ref(ld)

    ok, mi = PL_strip_module(gd, ld, A1, 0, head)
    ok || return FFALSE
    module_ = gd.modules[mi]
    fd = _cp_get_functor(ld, head)
    fd === nothing && return FFALSE
    proc = visibleProcedure(gd, fd[1], fd[2], module_)
    if proc === nothing
        proc = isCurrentProcedure(sym_key(fd[1]), fd[2], module_)
        proc === nothing && return FFALSE
    end
    def = proc.definition
    (def.flags & P_THREAD_LOCAL) == 0 && return FFALSE

    tit = PL_new_term_ref(ld)
    pair = PL_new_term_ref(ld)
    list = PL_copy_term_ref(ld, A2)

    ldefs = def.local_
    if ldefs !== nothing
        for b in 0:(MAX_BLOCKS - 1)
            d0 = @atomic :acquire ldefs.blocks[b + 1].v
            d0 === nothing && continue
            bs = 1 << b
            for tid in bs:(2 * bs - 1)
                d0[tid - bs + 1] === nothing && continue
                rc = true
                PL_LOCK(gd, L_THREAD)
                ldef = d0[tid - bs + 1]
                if ldef !== nothing
                    cc = Int(ldef.impl_clauses.number_of_clauses)
                    if cc != 0 && (rc = PL_unify_list(ld, list, pair, list))
                        info = gd.thread.infos[tid]::PL_thread_info{T}
                        rc =
                            PL_put_variable(ld, tit) && unify_thread_id(ld, tit, info) &&
                            PL_unify(ld, pair, _message_term(ld, :-, tit, _err_int(ld, cc)))
                    end
                end
                PL_UNLOCK(gd, L_THREAD)
                rc || return FFALSE
            end
        end
    end
    return PL_unify_nil(ld, list) ? FTRUE : FFALSE
end

# PORT: pl-proc.c $cgc_params as pl_cgc_params6_va
# (PRED_IMPL("$cgc_params", 6, cgc_params, 0); pl-proc.c:2333-2343 at the pin 18168e62)
# DIVERGES: the three factors are `gd.clauses_cgc_space_factor` / `_stack_factor` / `_clause_factor` (upstream: `GD->clauses.cgc_*`,
# set by pl-setup.c:180-182), which `considerClauseGC!` reads. As upstream the new values are stored one by one as they are read: a type error in A5 leaves A4's
# value stored. `PL_get_integer_ex` raises `representation_error(int)` beyond 32 bits, as upstream's `int *`.
"`'\$cgc_params'(-OldSpace, -OldStack, -OldClause, +NewSpace, +NewStack, +NewClause)` (pl-proc.c): query and set the clause GC parameters."
function pl_cgc_params6_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    PL_unify_integer(ld, PL__t0, gd.clauses_cgc_space_factor) || return FFALSE
    PL_unify_float(ld, PL__t0 + 1, gd.clauses_cgc_stack_factor) || return FFALSE
    PL_unify_float(ld, PL__t0 + 2, gd.clauses_cgc_clause_factor) || return FFALSE
    v = PL_get_integer_ex(ld, PL__t0 + 3)
    v === nothing && return FFALSE
    gd.clauses_cgc_space_factor = v
    f = PL_get_float_ex(ld, PL__t0 + 4)
    f === nothing && return FFALSE
    gd.clauses_cgc_stack_factor = f
    f = PL_get_float_ex(ld, PL__t0 + 5)
    f === nothing && return FFALSE
    gd.clauses_cgc_clause_factor = f
    return FTRUE
end

# PORT: pl-proc.c $foreign_predicate_source as pl_foreign_predicate_source2_va
# (PRED_IMPL("\$foreign_predicate_source", 2, foreign_predicate_source, PL_FA_TRANSPARENT))
# DIVERGES: a foreign function of the kernel is a Julia function, `impl_foreign_function`
# its index in the dispatch table; `addr2line` (src/os/pl-cstack.jl) has no C symbol to
# describe and answers `nothing`, which is upstream's silent failure
# ("there is no support to fetch the description"), so the predicate fails for every
# predicate.
"`'\$foreign_predicate_source'(:Pred, -Text)`: the `addr2line` text of `Pred` (pl-proc.c)."
function pl_foreign_predicate_source2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    head = PL_new_term_ref(ld)
    ok, mi = PL_strip_module(gd, ld, PL__t0, 0, head)
    ok || return FFALSE
    fd = _cp_get_functor(ld, head)
    fd === nothing && return FFALSE
    proc = visibleProcedure(gd, fd[1], fd[2], gd.modules[mi])
    proc === nothing && return FFALSE

    def = getProcDefinition(gd, ld, proc)
    if (def.flags & P_FOREIGN) != 0
        buf = addr2line(def.impl_foreign_function)
        if buf !== nothing
            return PL_unify_atomic(ld, PL__t0 + 1, mk_gnd(T, buf)) ? FTRUE : FFALSE
        end
    end
    return FFALSE
end

# PORT: pl-proc.c $addr2line as pl_addr2line2_va
# (PRED_IMPL("\$addr2line", 2, addr2line, 0))
# DIVERGES: as `pl_foreign_predicate_source2_va`: `addr2line` has no C address to describe,
# so a valid size fails; `PL_get_size_ex` raises `type_error(integer, X)` or
# `domain_error(not_less_than_zero, X)` as upstream does.
"`'\$addr2line'(+Address, -Text)`: the `addr2line` text of `Address` (pl-proc.c)."
function pl_addr2line2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    addr = PL_get_size_ex(ld, PL__t0)
    if addr !== nothing
        buf = addr2line(addr)
        if buf !== nothing
            return PL_unify_atomic(ld, PL__t0 + 1, mk_gnd(T, buf)) ? FTRUE : FFALSE
        end
    end
    return FFALSE
end

# PORT: pl-proc.c checkDefinition
# DIVERGES: upstream's body is under `O_MAINTENANCE`/`O_DEBUG` (not in a release oracle) and
# the predicate that calls it is not registered; no `acquire_def`; the caller holds `L_PREDICATE`;
# `@assert` is the C `assert`; `ld` is an argument.
"Check the live and erased clause counts of `def` against its clause list, and its clause indexes (pl-proc.c)."
function checkDefinition(ld::PL_local_data{T}, def::Definition{T})::Nothing where {T}
    nc = UInt32(0)
    erased = UInt32(0)
    cref = def.impl_clauses.first_clause
    while cref !== nothing
        clause = cref.clause::Clause{T}
        if (clause.flags & CL_ERASED) == 0
            nc += 0x00000001
        else
            erased += 0x00000001
        end
        cref = cref.next
    end

    @assert nc == def.impl_clauses.number_of_clauses
    @assert erased == def.impl_clauses.erased_clauses
    checkClauseIndexes(ld, def)
    return nothing
end

# PORT: pl-proc.c pl_check_procedure
# (pl-proc.c:4359-4378 at the pin) DIVERGES: as `checkDefinition`: not registered (`O_MAINTENANCE`); `gd` is the query's;
# `LOCKDEF` is a try/finally (forced: `@assert` raises where the C `assert` ends the process).
"`\$check_procedure(:PI)`: check the clause counts, failing if foreign (pl-proc.c)."
function pl_check_procedure(ld::PL_local_data{T}, desc::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    proc = get_procedure(gd, ld, desc, GP_FIND | GP_NAMEARITY)
    proc === nothing && return FFALSE
    def = getProcDefinition(gd, ld, proc)
    (def.flags & P_FOREIGN) != 0 && return FFALSE

    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def)
    try
        checkDefinition(ld, def)
    finally
        PL_UNLOCK(gd, L_PREDICATE)
    end
    return FTRUE
end

# PORT: pl-proc.c pl_check_definition
# DIVERGES: upstream's body is under `O_DEBUG` and is not registered; its mismatch messages
# (`Sdprintf`) are collected on `ld.messages` (`_qlf_Sdprintf!`); a definition it cannot
# find answers `Sdprintf`'s nonzero count, true.
"`\$check_definition(:Head)`: report an inconsistent clause or erased count (pl-proc.c)."
function pl_check_definition(ld::PL_local_data{T}, spec::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    proc = get_procedure(gd, ld, spec, GP_FIND)
    if proc === nothing
        _qlf_Sdprintf!(ld, "\$check_definition/1: can't find definition")
        return FTRUE
    end
    def = getProcDefinition(gd, ld, proc)
    (def.flags & P_FOREIGN) != 0 && return FTRUE

    nclauses = 0
    nerased = 0
    nindexable = 0
    cref = def.impl_clauses.first_clause
    while cref !== nothing
        clause = cref.clause::Clause{T}
        cref.key == 0 && (nindexable += 1)
        if (clause.flags & CL_ERASED) == 0
            nclauses += 1
        else
            nerased += 1
        end
        cref = cref.next
    end

    if nerased != def.impl_clauses.erased_clauses
        _qlf_Sdprintf!(
            ld,
            string(
                _autoload_predicate_name(gd, def), " has ", nerased,
                " erased clauses, claims ", def.impl_clauses.erased_clauses, "\n"
            )
        )
    end

    checkClauseIndexSizes(ld, def, nindexable)
    if def.impl_clauses.number_of_clauses != nclauses
        _qlf_Sdprintf!(
            ld,
            string(
                _autoload_predicate_name(gd, def), " has inconsistent number_of_clauses (",
                def.impl_clauses.number_of_clauses, ", should be ", nclauses, ")"
            )
        )
    end
    return FTRUE
end

# PORT: pl-proc.c registerRetracted
# DIVERGES: the release form only, `#define registerRetracted(cl) (void)0` (pl-proc.c:1179); the `O_DEBUG` form keeps a table of the
# retracted clauses for `MSG_CGC_CREF_TRACK`. Nothing calls it (the call sites of retract carry a comment).
"Register a retracted clause for debugging: nothing in a release build (pl-proc.c)."
registerRetracted(::Clause)::Nothing = nothing

# PORT: pl-proc.c reclaimRetracted
# DIVERGES: the release form only, `#define reclaimRetracted(cl) (void)0` (pl-proc.c:1180); see `registerRetracted`.
"Forget a reclaimed clause for debugging: nothing in a release build (pl-proc.c)."
reclaimRetracted(::Clause)::Nothing = nothing

# PORT: pl-proc.c protectCRef
# DIVERGES: the release form only, `(void)0` (the `O_DEBUG` form counts protections in a table, pl-proc.c:2557); the choice point
# search of `firstClause!`/`nextClause!` carries the comment where upstream calls it.
"Protect a clause reference from reclamation, for debugging: nothing in a release build (pl-proc.c)."
protectCRef(::ClauseRef)::Nothing = nothing

# PORT: pl-proc.c unprotectCRef
# DIVERGES: the release form only, `(void)0`; see `protectCRef`.
"Lift the protection of a clause reference, for debugging: nothing in a release build (pl-proc.c)."
unprotectCRef(::ClauseRef)::Nothing = nothing

# PORT: pl-proc.c isProtectedCRef
# DIVERGES: upstream defines it only under `O_DEBUG` (a release build declares it, `static int isProtectedCRef(ClauseRef)`,
# pl-proc.c:84, and never calls it outside `DEBUG(0, ...)`); with no table of protected references the answer is false.
"Whether a clause reference is protected: never, with no protection table (pl-proc.c)."
isProtectedCRef(::ClauseRef)::Bool = false

# PORT: pl-proc.c unallocClause
# (swipl-devel 18168e629eab, src/pl-proc.c:1731-1748)
# DIVERGES: the source-file references only. `GD->statistics.codes` counts listed clauses (see `considerClauseGC!`) and `.clauses` is a sum
# (`pl-prims.jl`, Y1), `PL_free(c)` and the `ALLOC_DEBUG` fill are Julia's garbage collector. `freeClause!` calls it.
"Give back the source-file references `assert_term!` took for the clause `c` (pl-proc.c `unallocClause`)."
function unallocClause!(gd::PL_global_data{T}, c::Clause{T})::Nothing where {T}
    if c.source_no != 0                             # set by assert_term()
        c.owner_no != c.source_no && releaseSourceFileNo(gd, c.owner_no)
        releaseSourceFileNo(gd, c.source_no)
    end
    return nothing
end

# PORT: pl-proc.c unregister_atom_clause
# DIVERGES: `ctx` (upstream's unused `void *`) is the database, whose atom table holds the counts; `ld` is the running engine
# (`GET_LD` in `unregister_atom`), an argument, `nothing` without one: its `atoms_unregistering` takes a word whose count reaches 0.
"The callback of `freeClause` that unregisters an atom of a clause: true (pl-proc.c)."
function unregister_atom_clause(a::word, ctx::PL_global_data, ld::L=nothing)::Bool where {L}
    PL_unregister_atom(ctx.atoms, a, ld)
    return true
end

# PORT: pl-proc.c register_atom_clause
# DIVERGES: as `unregister_atom_clause`, with `PL_register_atom`.
"The callback that registers an atom of a clause: true (pl-proc.c)."
function register_atom_clause(a::word, ctx::PL_global_data)::Bool
    PL_register_atom(ctx.atoms, a)
    return true
end

# PORT: pl-proc.c destroyDefinition
# (pl-proc.c:203-248 at the pin) DIVERGES: `LOCKDEF` is a try/finally; `deleteIndexesDefinition` (pl-index.c) is the
# `deleteIndexes!` that drops every index. Without a running engine the instances of a thread-local predicate are left to the garbage
# collector (`destroyLocalDefinitions` needs `ld`). `L_PREDICATE` is held over the marking of the clauses too, as the head of
# `removeClausesPredicate` asks of its caller: the clause collector lowers `erased_clauses` under that lock while the marking raises it. The
# request for a collection is made after the lock is given back.
"""
    destroyDefinition!(gd, def, ld=nothing)

Destroy the predicate `def`: reset its supervisor and drop its indexes, then erase its clauses and leave the definition to
clause GC (`P_ERASED`, module NULL), or free it at once when the clauses cannot be collected (foreign, thread-local, or
final cleanup) (pl-proc.c). `ld` is the running engine, `nothing` without one.
"""
function destroyDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    def.module_ == 0 ||
        ATOMIC_SUB(gd.modules[def.module_], Val(:code_size), SIZEOF_DEFINITION)    # if ( def->module )
    freeCodesDefinition!(gd, def, false, ld)
    if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0     # normal Prolog predicate
        PL_LOCK(gd, L_PREDICATE)
        try
            deleteIndexes!(def, def.impl_clauses, true, gd)    # deleteIndexesDefinition(def)
            gd.halt_cleaning == CLN_DATA || removeClausesPredicate!(gd, def, 0, false)
        finally
            PL_UNLOCK(gd, L_PREDICATE)
        end
        if gd.halt_cleaning != CLN_DATA
            registerDirtyDefinition!(gd, ld, def)
            def.module_ = 0                                # def->module = NULL
            set(def, P_ERASED)
            return nothing
        else
            removeClausesPredicate!(gd, ld, def, 0, false)
            free_lingering!(def, GEN_MAX, gd, ld)          # free_lingering(&def->lingering, GEN_MAX)
        end
    elseif (def.flags & P_THREAD_LOCAL) != 0 && ld !== nothing     # foreign and thread-local
        destroyLocalDefinitions(gd, ld, def)
    end
    (def.flags & P_DIRTYREG) != 0 && unregisterDirtyDefinition!(gd, def)
    unallocDefinition!(gd, def, ld)
    return nothing
end

# PORT: pl-proc.c delayedDestroyDefinition
# DIVERGES: no debug message; the assert is upstream's. Its callers are `free_ddi_symbol!` and
# `maybeUnregisterDirtyDefinition!`.
"Finish `destroyDefinition!` once clause GC left `def` no clauses (or at final cleanup), when `P_ERASED` is set (pl-proc.c)."
function delayedDestroyDefinition!(
    gd::PL_global_data{T}, def::Definition{T},
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    @assert def.module_ == 0
    if def.impl_clauses.first_clause === nothing || gd.halt_cleaning == CLN_DATA
        gd.halt_cleaning == CLN_DATA && removeClausesPredicate!(gd, ld, def, 0, false)
        unregisterDirtyDefinition!(gd, def)
        deleteIndexes!(def, def.impl_clauses, true, gd)
        unallocDefinition!(gd, def, ld)
    end
    return nothing
end

# PORT: pl-proc.c unallocProcedure
# DIVERGES: the procedure's memory (`freeHeap(proc)`) is Julia's garbage collector; the database `gd` is an argument (the
# source-file table).
"Release the procedure `proc`: destroy its definition when no other procedure shares it, give back its source file (pl-proc.c)."
function unallocProcedure!(
    gd::PL_global_data{T}, proc::Procedure{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    def = proc.definition
    if unshareDefinition(def) == 0
        def.module_ = 0                             # def->module = NULL
        destroyDefinition!(gd, def, ld)
    end
    proc.source_no != 0 && releaseSourceFileNo(gd, proc.source_no)
    return nothing
end

# PORT: pl-proc.c free_ddi_symbol
# DIVERGES: `PL_free(ddi)` is Julia's garbage collector; the database `gd` is an argument, and the entry's key and value are the
# definition and its record (upstream's `table_key_t`, `table_value_t`). The kernel's table is a `Dict` with no `free_symbol` hook:
# `cleanupProcedures!` calls this for each entry.
"The `free_symbol` of the dirty-definition table: finish destroying an erased predicate when its entry goes (pl-proc.c)."
function free_ddi_symbol!(
    gd::PL_global_data{T}, def::Definition{T}, ddi::dirty_def_info{T},
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    (def.flags & P_ERASED) != 0 && delayedDestroyDefinition!(gd, def, ld)
    return nothing
end

# PORT: pl-proc.c initProcedures
# DIVERGES: a database is made with its (empty) dirty table; this replaces it by a new empty one, as upstream's call makes the
# table. The `free_symbol` hook is `free_ddi_symbol!`, called by `cleanupProcedures!`.
"Make the table of dirty definitions, empty (pl-proc.c)."
function initProcedures!(gd::PL_global_data{T})::Nothing where {T}
    gd.procedures_dirty = Dict{Definition{T}, dirty_def_info{T}}()
    return nothing
end

# PORT: pl-proc.c cleanupProcedures
# DIVERGES: the table is emptied, not set to NULL (the field is a `Dict`); `gcClauseRefs` is not called: the kernel has no list
# of lingering clause references (a clause reference is kept alive by the table that holds it). The entries are taken in a copy,
# as `free_ddi_symbol!` may delete one from the table.
"Free the dirty-definition table during halt: each erased predicate is finished, then the table is emptied (pl-proc.c)."
function cleanupProcedures!(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    for (def, ddi) in collect(gd.procedures_dirty)
        free_ddi_symbol!(gd, def, ddi, ld)
    end
    empty!(gd.procedures_dirty)
    return nothing
end

# PORT: pl-proc.c listGenerations
# DIVERGES: upstream's body is under `O_MAINTENANCE`/`O_DEBUG`, and `$list_generations`/1 is not registered (as `checkDefinition`); the
# `Sdprintf` lines are collected on `ld.messages` (`_qlf_Sdprintf!`); the generation is a parameter, the method below takes
# it from `environment_frame`; `%p` of the clause is the address of its Julia object; the key is `keyName`'s; `%ld` of the
# generation is its signed reading, as upstream's `long`; no `acquire_def`/`release_def` (a clause stays while it is reachable).
"Report the clauses of `def` with their generations and their visibility at generation `gen` (pl-proc.c)."
function listGenerations!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, gen::gen_t
)::Nothing where {T}
    _qlf_Sdprintf!(
        ld,
        string(
            _autoload_predicate_name(gd, def), " has ", def.impl_clauses.number_of_clauses,
            " clauses at generation ", reinterpret(Int64, gen), "\n"
        )
    )
    cref = def.impl_clauses.first_clause
    i = 1
    while cref !== nothing
        clause = cref.clause::Clause{T}
        _qlf_Sdprintf!(
            ld,
            string(
                "0x", string(UInt(pointer_from_objref(clause)); base=16),
                ": [", lpad(i, 2), "] ",
                lpad(generationName(clause.generation_created), 8), "-",
                lpad(generationName(clause.generation_erased), 10),
                (clause.flags & CL_ERASED) != 0 ? " erased" : "",
                visibleClause(ld, clause, gen) ? " v " : " X ",
                keyName(ld, cref.key), "\n"
            )
        )
        cref = cref.next
        i += 1
    end
    listIndexGenerations(ld, def, gen)
    return nothing
end

# listGenerations!, second method (one marker per C name: the marker is the one above).
# This method DIVERGES: as the method above; `generationFrame(environment_frame)` is the generation of the frame the call runs in, or the
# generation of the database when the call has no frame (`ld.environment_frame` is 0, a direct call from Julia).
function listGenerations!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Nothing where {T}
    fr = ld.environment_frame
    gen = fr != 0 ? generationFrame(ld.frames[fr]) : global_generation(gd)
    return listGenerations!(gd, ld, def, gen)
end

# PORT: pl-proc.c pl_list_generations
# DIVERGES: as `pl_check_procedure`: not registered (`O_MAINTENANCE`); `gd` is the query's.
"`\$list_generations(:PI)`: report the clauses of a predicate with their generations, failing if foreign (pl-proc.c)."
function pl_list_generations(ld::PL_local_data{T}, desc::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    proc = get_procedure(gd, ld, desc, GP_FIND | GP_NAMEARITY)
    proc === nothing && return FFALSE
    def = getProcDefinition(gd, ld, proc)
    (def.flags & P_FOREIGN) != 0 && return FFALSE         # permission error

    listGenerations!(gd, ld, def)
    return FTRUE
end

# PORT: pl-proc.c BeginPredDefs as PL_predicates_from_proc
# (every entry, in upstream's order, pl-proc.c:4407-4429 at the pin; `PRED_DEF` ors in `PL_FA_VARARGS`)
"pl-proc.c's registration table (`BeginPredDefs(proc)`)."
const PL_predicates_from_proc = (
    PL_extension(
        "retractall", 1, pl_retractall1_va,
        PL_FA_NONDETERMINISTIC | PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension(
        "\$set_predicate_attribute", 3, pl_set_predicate_attribute3_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(                                   # (pl-proc.c:4369, since PR1)
        "\$get_predicate_attribute", 3, pl_get_predicate_attribute3_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(                                   # (pl-proc.c:4413, since S13BH)
        "\$default_predicate", 2, pl_default_predicate2_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(                                   # (pl-proc.c:4372, since MOD4)
        "meta_predicate", 1, pl_meta_predicate1_va, PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension("mode", 1, pl_mode1_va, PL_FA_TRANSPARENT | PL_FA_VARARGS),  # (pl-proc.c:4373)
    PL_extension("\$get_clause_attribute", 3, pl_get_clause_attribute3_va, PL_FA_VARARGS),
    PL_extension(
        "retract", 1, pl_retract1_va,
        PL_FA_TRANSPARENT | PL_FA_NONDETERMINISTIC | PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension(
        "current_predicate", 1, pl_current_predicate1_va,
        PL_FA_TRANSPARENT | PL_FA_NONDETERMINISTIC | PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension(                                   # (pl-proc.c:4421)
        "copy_predicate_clauses", 2, pl_copy_predicate_clauses2_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension("\$cgc_params", 6, pl_cgc_params6_va, PL_FA_VARARGS),  # (pl-proc.c:4422)
    PL_extension(                                   # (pl-proc.c:4423, since S13BH)
        "\$foreign_predicate_source", 2, pl_foreign_predicate_source2_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension("\$addr2line", 2, pl_addr2line2_va, PL_FA_VARARGS),    # (pl-proc.c:4425, PROC2)
    PL_extension(                                   # (pl-proc.c:4427, O_ENGINES; since THR-T14)
        "\$local_definitions", 2, pl_local_definitions2_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    )
)
