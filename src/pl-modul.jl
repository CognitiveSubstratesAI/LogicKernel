# UPSTREAM: swipl-devel src/pl-modul.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-incl.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-util.c @ b610936f1d70
# UPSTREAM: swipl-devel src/os/pl-table.h @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-incl.h: access-only (d755bdc4) ported; ATOM_RESERVE_BATCH is pl-incl.jl:460 (commit 5); the PLFLAG_EPILOG comma is no value.
# What the kernel takes from SWI-Prolog's modules (pl-modul.c): the module table and the modules in
# it — `system`, `user`, a `$`-module, any other a name asks for (MOD1; since V5c the table had only
# `system` and `user`) — looking a module up by name; the super modules (`add_import_module/3`,
# `delete_import_module/2`, `set_module/1`'s `base(M)`) and the module's class; the source module and the
# typein module (`'$set_source_module'/1`, …); `'$module_property'/2`; and what a call of an undefined
# predicate reads — the module's `unknown` flag, inherited from its super modules (since V5b, V5c). The
# module records are src/pl-incl.jl's `module_t`; the table is the database's (`PL_global_data.modules`).
# Since MOD2 the context module of an unqualified term (`stripModule_cells`; the frames' context modules are
# src/pl-wam.jl `contextModule`), `strip_module/3` and `context_module/1`.
# Since MOD5a the public table and the imports: `export/1`, `import/1`, `'$import'/2`, `'$undefined_export'/2`
# and `'$def_modules'/2`.
# Since MOD5b declaring a module (`declareModule`, `'$declare_module'/6`) and destroying a temporary one
# (`'$destroy_module'/1`, `acquireModule`/`releaseModule`).
# Since MOD6 the enumerations (on NF1's protocol): `import_module/2` and `'$current_module'/2` with the `module_enum` pool
# (`newModuleEnum`, `advanceModuleEnum`, `freeModuleEnum`).

# PORT: pl-incl.h UNKNOWN_FAIL
"The `unknown` flag's `fail`: an undefined predicate fails silently (pl-incl.h)."
const UNKNOWN_FAIL = 0x00001000
# PORT: pl-incl.h UNKNOWN_WARNING
"The `unknown` flag's `warning`: print a warning, then fail (pl-incl.h)."
const UNKNOWN_WARNING = 0x00002000
# PORT: pl-incl.h UNKNOWN_ERROR
"The `unknown` flag's `error`, the default: raise `existence_error(procedure, PI)` (pl-incl.h)."
const UNKNOWN_ERROR = 0x00004000
# PORT: pl-incl.h UNKNOWN_MASK
"The `unknown` flag's bits in a module's flags (pl-incl.h)."
const UNKNOWN_MASK = UNKNOWN_ERROR | UNKNOWN_WARNING | UNKNOWN_FAIL

# PORT: pl-incl.h ReadingSource
# DIVERGES: a function of the local data. LB2: the test is upstream's, `source_line_no >= 0` (pl-incl.h:2734)
# — it was `> 0`, which differs only at line 0, the line `'$set_source_location'(File, 0)` (init.pl:1933) sets
# and source_location/2 must then answer; every read sets a line of at least 1, or -1 on a stream without positions.
"Whether a file is being loaded: `LD->read_source` has a file and a line (pl-incl.h)."
ReadingSource(ld::PL_local_data{T}) where {T} =
    ld.read_source.position.lineno >= 0 && ld.read_source.file !== nothing

# PORT: pl-incl.h MODULE_parse
# DIVERGES: the module as an INDEX into the database's table.
"The module `op/3` and `set_module/1` work in: the source module while loading, else the typein module (pl-incl.h)."
MODULE_parse(ld::PL_local_data{T}) where {T} =
    ReadingSource(ld) ? ld.modules_source : ld.modules_typein

# ── MODULE GC ───────────────────────────────────────────────────────────────────────────────────
# SYNC: 11.1.0 77c3148da
#=
Module garbage collection (pl-modul.c, af9e2e7e)

Modules created at runtime, e.g., by call(M:G) for some new M, are never removed.  Module GC reclaims modules that are empty and
unreferenced.  It is modelled after procedure GC (see src/pl-proc.jl):

  - Kernel code may keep a module it found, as it always could. Lookups that do not count the reference, such as lookupModule and
    isCurrentModule, therefore pin the module (MG_PINNED): it is never collected.  So do PL_context(), stripModule for the context
    module, the compiler if it needs the module in the code and all other ways for foreign code to get a module.
  - Code that only needs a module for a while uses a counted reference (`gc_references`) using acquireModuleRef and releaseModuleRef.
    Module enumeration (advanceModuleEnum) does so for the current module.  A missed path pins the module, i.e., it only stops collection.
  - The meta-call (resolveVolatileModule) protects an unpinned module using the engine's hazard `ld.hazard`, which remains until the
    engine resolves the next module.  By then, the frame of the meta-call is pushed.  This frame references the module as its context
    or through its predicate, which keeps the module alive.
  - `definitions` counts the definitions that belong to the module.  These are freed by clause and procedure GC.  Lingering definitions
    (see lingerDefinition) are not counted; they are freed with the module.  An unpinned module is a candidate for collection when it is
    created, when its last definition is freed and when it is abolished using abolish_module/1 (`modules_candidates`, MG_CANDIDATE).
  - Source files that list a module (sf.modules) hold it, counted in `source_refs`.  abolish_module/1 removes these.
  - Temporary modules (see in_temporary_module/3) are pinned while they are used, but these pins are soft (MG_TEMPORARY): references to
    them are counted as if they are not pinned, and '$destroy_module'/1 abolishes the module and drops the pins of the module and its
    procedures.  See destroyTemporaryModule.
  - collectVolatileModules runs as part of the clause GC pass after procedure GC, under `clauses_cgc_active` and `modules_mutex`.  It sets
    MG_DESTROY on unreferenced empty candidates, then, for each engine, clears MG_DESTROY for the hazard, the source and typein modules,
    the context modules of the frames and the modules of lingering definitions referenced by frames.  It unlinks and frees the others.

The hazard or reference is set before checking MG_DESTROY, while the collector sets MG_DESTROY before checking the hazards and references.
A lookup that sees MG_DESTROY waits for the collector by locking the mutex and retries.

DIVERGES: the record of a collected module is not reused, only its index is (`code_gc_lists`), so a stale record keeps MG_DESTROY and a
lookup that read it retries; the test of the name in protectModule is kept.
=#

# PORT: pl-modul.c MODULE_GC_MIN_CREATED
"Volatile modules created before the collector is asked for (pl-modul.c, see `considerModuleGC`)."
const MODULE_GC_MIN_CREATED = 1000
# PORT: pl-modul.c MODULE_GC_BACKLOG
"Temporary modules destroyed before the destroying thread collects itself (pl-modul.c, see `destroyedTemporaryModule`)."
const MODULE_GC_BACKLOG = 4000

# PORT: pl-modul.c waitModuleGC
"Wait for a running module collection (pl-modul.c)."
function waitModuleGC(sync::code_gc_sync)::Nothing
    lock(sync.modules_mutex)
    unlock(sync.modules_mutex)
    return nothing
end

# PORT: pl-incl.h gcCodeLevel
"The level of the flag `gc_code` (pl-incl.h)."
gcCodeLevel(sync::code_gc_sync)::Int = @atomic sync.gc_level

# PORT: pl-modul.c moduleGCEnabled
# If it is disabled, modules are created pinned and temporary modules are not made MG_TEMPORARY, i.e., '$destroy_module'/1 only abolishes them.
"Whether module GC is enabled: the flag `gc_code` is `module` (pl-modul.c)."
moduleGCEnabled(sync::code_gc_sync)::Bool = gcCodeLevel(sync) >= GC_CODE_MODULE

# PORT: pl-modul.c isPermanentFlags
# A permanent module is pinned and not temporary.  References to it are not counted.  The pins of a temporary module are dropped by
# '$destroy_module'/1, so references to these are counted.  As a module never stops being permanent, a reference counted while the module
# was not permanent may be released after it became permanent without decrementing: this only keeps the count positive for a module that
# is never collected anyway.
"Whether the `gc_flags` are those of a permanent module (pl-modul.c)."
isPermanentFlags(flags::UInt32)::Bool = flags & (MG_PINNED | MG_TEMPORARY) == MG_PINNED

# PORT: pl-modul.c isPermanentModule
"Whether `m` is pinned and not temporary (pl-modul.c)."
isPermanentModule(m::module_t)::Bool = isPermanentFlags(@atomic m.gc_flags)

# PORT: pl-modul.c pushModuleCandidates
"Push the list from `head` to `tail` onto the candidates (pl-modul.c)."
function pushModuleCandidates(
    gc::code_gc_lists{T}, head::module_candidate{T}, tail::module_candidate{T}
)::Nothing where {T}
    while true
        o = @atomic gc.modules_candidates
        tail.next = o
        (@atomicreplace gc.modules_candidates o => head).success && return nothing
    end
end

# PORT: pl-modul.c takeModuleCandidates
"Take the list of candidates (pl-modul.c)."
takeModuleCandidates(
    gc::code_gc_lists{T}
) where {T} =
    (@atomicswap gc.modules_candidates = nothing)::Union{Nothing, module_candidate{T}}

# PORT: pl-modul.c considerModuleGC
"An unpinned module was made: ask for the collector when there are many (pl-modul.c)."
function considerModuleGC(sync::code_gc_sync, ld::PL_local_data)::Nothing
    created = @atomic sync.modules_created += 1

    if created >= MODULE_GC_MIN_CREATED &&
        created >= (@atomic sync.statistics_modules) ÷ 4 &&
        !isSignalledGCThread(ld, SIG_CLAUSE_GC)
        signalGCThread(ld, SIG_CLAUSE_GC)
    end
    return nothing
end

# PORT: pl-modul.c destroyedTemporaryModule
# Temporary modules are reclaimed by the clause GC pass.  If threads destroy temporary modules faster than the gc thread can reclaim them,
# memory usage grows without bounds.  Therefore, if many temporary modules were destroyed since the last pass, the destroying thread runs
# the pass itself or waits for the running pass to complete.
"Called after destroying a temporary module (pl-modul.c)."
function destroyedTemporaryModule(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Nothing where {T}
    sync = gd.modules.gc_sync
    destroyed = @atomic sync.modules_destroyed += 1

    if destroyed >= MODULE_GC_MIN_CREATED
        isSignalledGCThread(ld, SIG_CLAUSE_GC) || signalGCThread(ld, SIG_CLAUSE_GC)
        if destroyed >= MODULE_GC_BACKLOG
            pl_garbage_collect_clauses!(gd, ld)
            while (@atomic gd.clauses_cgc_active) &&
                  (@atomic sync.modules_destroyed) >= MODULE_GC_BACKLOG
                Pause(ld, 0.0002)
            end
        end
    end
    return nothing
end

# PORT: pl-modul.c moduleGCCandidate
# Called when an unpinned module is created, when its last definition is freed and by abolish_module/1.
"Make `m` a candidate for module GC if it is not pinned (pl-modul.c)."
function moduleGCCandidate(gd::PL_global_data{T}, m::module_t{T})::Nothing where {T}
    while true
        flags = @atomic m.gc_flags
        flags & (MG_PINNED | MG_CANDIDATE) != 0 && return nothing
        (@atomicreplace m.gc_flags flags => flags | MG_CANDIDATE).success && break
    end

    cell = module_candidate{T}(m, nothing)
    pushModuleCandidates(gd.modules.gc, cell, cell)
    return nothing
end

# PORT: pl-modul.c findModule
# DIVERGES: the table is the database's `module_table`: the name's `sym_key` in its name index, where upstream's is a hash table by atom.
# Each thread's cache of its 8 most recent lookups (pl-modul.c:273-288, flushed by `GD->modules.generation`) is left out: it returns what the
# table returns, so it is representation only (D-0149 MQ2); re-open if `M:G` metacalls show the lookup above a few percent.
"The module `name` without protecting it, or `nothing`: only for pinning or protecting it (pl-modul.c)."
findModule(modules::module_table{T}, name::T) where {T} =
    get(modules.names, sym_key(name), nothing)::Union{Nothing, module_t{T}}

# PORT: pl-modul.c pinModule
"Pin `m`, found as `name`: the (possibly re-looked-up) module or `nothing` if it no longer exists (pl-modul.c)."
function pinModule(
    modules::module_table{T}, name::T, m::module_t{T}
)::Union{Nothing, module_t{T}} where {T}
    while true
        flags = @atomic m.gc_flags

        if flags & MG_PINNED != 0
            return m
        elseif flags & MG_DESTROY != 0
            waitModuleGC(modules.gc_sync)
        elseif (@atomicreplace m.gc_flags flags => flags | MG_PINNED).success
            findModule(modules, name) === m && return m
            # stale; we pinned one that was collected
        else
            continue
        end

        m1 = findModule(modules, name)
        m1 === nothing && return nothing
        m = m1
    end
end

# PORT: pl-modul.c pinModulePtr
"Pin `m`, which the caller has protected, e.g., because it is the context module of a frame (pl-modul.c)."
function pinModulePtr(m::module_t{T})::module_t{T} where {T}
    while true
        flags = @atomic m.gc_flags

        flags & MG_PINNED != 0 && return m
        if flags & MG_DESTROY != 0
            waitModuleGC(m.code_gc)
        elseif (@atomicreplace m.gc_flags flags => flags | MG_PINNED).success
            return m
        end
    end
end

# PORT: pl-modul.c MP_HAZARD
"`protectModule`: publish the module in the engine's hazard (pl-modul.c)."
const MP_HAZARD = 0
# PORT: pl-modul.c MP_REF
"`protectModule`: add a counted reference (pl-modul.c)."
const MP_REF = 1

# PORT: pl-modul.c protectModule
# DIVERGES: `protectModule_` (the slow half, split off for inlining) is part of it; `*ref` is the second value.
"""
    protectModule(modules, ld, name, how) -> (module or nothing, ref)

Find module `name` and protect it against module GC without pinning it (pl-modul.c): `MP_HAZARD` publishes it in `ld.hazard`, `MP_REF` adds a
counted reference; then the caller must call `releaseModuleRef(ref)`. Pinned modules get no reference; `ref` is `nothing` for these.
"""
function protectModule(
    modules::module_table{T}, ld::Union{Nothing, PL_local_data{T}}, name::T, how::Int
)::Tuple{Union{Nothing, module_t{T}}, Union{Nothing, module_t{T}}} where {T}
    while true
        m = findModule(modules, name)
        m === nothing && return (nothing, nothing)
        isPermanentModule(m) && return (m, nothing)
        if how == MP_HAZARD
            @atomic (ld::PL_local_data{T}).hazard = m
        else
            @atomic m.gc_references += UInt32(1)    # seq_cst; see collector
        end
        if (@atomic m.gc_flags) & MG_DESTROY == 0 && m.name == sym_key(name)
            return (m, m)
        end
        how == MP_REF && (@atomic m.gc_references -= UInt32(1))
        waitModuleGC(modules.gc_sync)
    end
end

# PORT: pl-modul.c releaseModuleRef
"Release a counted reference; `nothing` is none (pl-modul.c)."
function releaseModuleRef(ref::module_t)::Nothing
    @atomic ref.gc_references -= UInt32(1)
    return nothing
end
releaseModuleRef(::Nothing)::Nothing = nothing

# PORT: pl-modul.c allocModule
# DIVERGES: the index of the new module (the record is made by `createModule!`): one of a collected module, or the next of the table.
"An index for a new module. Collected ones are reused from the next collection onwards (pl-modul.c, see module GC)."
function allocModule(modules::module_table)::Int
    gc = modules.gc

    lock(gc.modules_free_mutex)
    try
        isempty(gc.modules_free) || return pop!(gc.modules_free)
    finally
        unlock(gc.modules_free_mutex)
    end
    return length(modules.modules) + 1
end

# PORT: pl-modul.c isCurrentModule
# SYNC: 11.1.0 77c3148da
"The module named `name` (a symbol) in `modules`, pinned, or `nothing` (pl-modul.c)."
function isCurrentModule(
    modules::module_table{T}, name::T
)::Union{Nothing, module_t{T}} where {T}
    m = findModule(modules, name)

    if m !== nothing && (@atomic m.gc_flags) & MG_PINNED == 0
        m = pinModule(modules, name, m)
    end

    return m
end

# PORT: pl-modul.c cannotSetSuperModule
# DIVERGES: the local data is an argument; `nothing` (a module being created, with the database's global
# data under construction: no query, no error term) raises a Julia error — upstream's `PL_warning("Could
# not add super-module")` of `_lookupModule`, which cannot be reached.
"Raise `permission_error(add_import, module, M)` ('would create a cycle'); false (pl-modul.c)."
function cannotSetSuperModule(
    ld::Union{Nothing, PL_local_data{T}}, m::module_t{T}, s::module_t{T}
)::Bool where {T}
    ld === nothing && error("Could not add super-module")
    t = PL_new_term_ref(ld)
    PL_put_atom(ld, t, m.atom)
    return PL_error(
        ld, "", 0, "would create a cycle", ERR_PERMISSION, mk_sym(T, :add_import),
        mk_sym(T, :module), t
    )
end

# PORT: pl-modul.c reachableModule
# DIVERGES: the super modules are indices into `modules`.
"Whether `end_` is `here` or reachable through `here`'s super modules (pl-modul.c)."
function reachableModule(
    modules::module_table{T}, here::module_t{T}, end_::module_t{T}
)::Bool where {T}
    here === end_ && return true
    for c in (@atomic :acquire here.supers)
        reachableModule(modules, modules[c], end_) && return true
    end
    return false
end

# PORT: pl-modul.c isSuperModule
# DIVERGES: the super modules are indices into `modules`.
"Whether `s` is a super module of `m`, or `m` itself (pl-modul.c)."
function isSuperModule(
    modules::module_table{T}, s::module_t{T}, m::module_t{T}
)::Bool where {T}
    while true                                      # next:
        m === s && return true
        sup = @atomic :acquire m.supers
        isempty(sup) && return false
        for i in 1:(length(sup) - 1)                # (c->next)
            isSuperModule(modules, s, modules[sup[i]]) && return true
        end
        m = modules[sup[end]]                       # m = c->value; goto next
    end
end

# PORT: pl-modul.c updateLevelModule
# DIVERGES: the super modules are indices into `modules`.
"Set the `level` of `m`, the shortest path to the root of the module tree, from its super modules' (pl-modul.c)."
function updateLevelModule(modules::module_table{T}, m::module_t{T})::Nothing where {T}
    l = -1
    for c in (@atomic :acquire m.supers)
        m2 = modules[c]
        if m2.level > l
            l = m2.level
        end
    end
    m.level = l + 1
    return nothing
end

# PORT: pl-modul.c addSuperModule_no_lock
# DIVERGES: the super modules are indices into `modules`; `where_` is a `Char`, `'A'` to prepend and
# anything else to append; the local data is an argument (see `cannotSetSuperModule`).
"Make `s` a super module of `m`, first (`'A'`) or last (`'Z'`); false with the error raised if that would make a cycle (pl-modul.c)."
function addSuperModule_no_lock(
    modules::module_table{T}, ld::Union{Nothing, PL_local_data{T}}, m::module_t{T},
    s::module_t{T}, where_::Char
)::Bool where {T}
    reachableModule(modules, s, m) && return cannotSetSuperModule(ld, m, s)
    supers = @atomic :acquire m.supers
    for c in supers
        c == s.index && return true                 # already a super-module
    end
    new = where_ == 'A' ? pushfirst!(copy(supers), s.index) : push!(copy(supers), s.index)
    @atomic :release m.supers = new                 # a reader keeps the vector it took
    updateLevelModule(modules, m)
    return true
end

# PORT: pl-modul.c addSuperModule
# DIVERGES: the database `gd` is an argument.
"As `addSuperModule_no_lock`, under `L_MODULE` (pl-modul.c)."
function addSuperModule(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, m::module_t{T},
    s::module_t{T}, where_::Char
)::Bool where {T}
    PL_LOCK(gd, L_MODULE)
    try
        return addSuperModule_no_lock(gd.modules, ld, m, s, where_)
    finally
        PL_UNLOCK(gd, L_MODULE)
    end
end

# PORT: pl-modul.c delSuperModule
# DIVERGES: the super modules are indices into `modules`.
"Remove `s` from the super modules of `m`; false if it is none (pl-modul.c)."
function delSuperModule(
    modules::module_table{T}, m::module_t{T}, s::module_t{T}
)::Bool where {T}
    supers = @atomic :acquire m.supers
    i = findfirst(==(s.index), supers)
    i === nothing && return false
    @atomic :release m.supers = deleteat!(copy(supers), i)
    updateLevelModule(modules, m)
    return true
end

# PORT: pl-modul.c clearSupersModule_no_lock
"Remove all super modules of `m` (pl-modul.c)."
function clearSupersModule_no_lock(m::module_t{T})::Nothing where {T}
    @atomic :release m.supers = Int[]
    m.level = 0
    return nothing
end

# PORT: pl-modul.c clearSupersModule
# DIVERGES: the database `gd` is an argument.
"As `clearSupersModule_no_lock`, under `L_MODULE` (pl-modul.c)."
function clearSupersModule(gd::PL_global_data{T}, m::module_t{T})::Nothing where {T}
    PL_LOCK(gd, L_MODULE)
    try
        clearSupersModule_no_lock(m)
    finally
        PL_UNLOCK(gd, L_MODULE)
    end
    return nothing
end

# PORT: pl-modul.c setSuperModule
# DIVERGES: the super modules are indices into `modules`. A module with ONE super gets the new one in
# its place, with no cycle check, as upstream's does.
"Make `s` the only super module of `m` (pl-modul.c)."
function setSuperModule(
    modules::module_table{T}, ld::Union{Nothing, PL_local_data{T}}, m::module_t{T},
    s::module_t{T}
)::Bool where {T}
    s === m && return cannotSetSuperModule(ld, m, s)
    supers = @atomic :acquire m.supers
    if length(supers) == 1                          # m->supers && !m->supers->next
        # SYNC: 11.1.0 64b11557e: also when `s` is already the import module, which happens for each (re)load of a module file
        if supers[1] != s.index
            @atomic :release m.supers = [s.index]   # m->supers->value = s
            m.level = s.level + 1
        end
        return true
    end
    clearSupersModule_no_lock(m)
    return addSuperModule_no_lock(modules, ld, m, s, 'A')
end

# PORT: pl-modul.c _lookupModule as _lookupModule!
# DIVERGES: the table (`modules`) and the database's supervisors (`cd`) are arguments: the database's
# global data is being built when its two modules are created. The new module goes at the end of the
# table's vector, its index its place, and into the name index. The module's mutex is
# made by the constructor; `GD->statistics.modules` is `_statistics_modules`. `GD->options.traditional` is an argument (false for the two modules made while the database is
# being built), and so are `GD->atoms` and the symbols of its atoms, where the name is registered; those two modules are made before
# the atom table and have built-in names, which are not counted.
"""
    _lookupModule!(modules, cd, name, traditional = false, atoms = nothing, syms = nothing) -> module_t

The module named `name` in `modules`, created and added if there is none (pl-modul.c): `system` is a
system module whose `unknown` flag is `error`; `user`'s super module is `system`; a name starting with
`\$` makes a system-class module under `system`; any other a user-class module under `user`.
"""
function _lookupModule!(
    modules::module_table{T}, cd::PL_code_data, name::T, traditional::Bool=false,
    atoms::Union{Nothing, atoms_t}=nothing, syms::Union{Nothing, atom_symbols{T}}=nothing
)::module_t{T} where {T}
    # SYNC: 11.1.0 77c3148da: if the module is being collected, we wait for the collector, which does not use L_MODULE
    m0 = isCurrentModule(modules, name)             # the loop of upstream is `pinModule`'s
    m0 === nothing || return m0
    return createModule!(
        modules, nothing, cd, name, MG_PINNED, MP_REF, traditional, atoms, syms
    )[1]
end

# PORT: pl-modul.c _lookupTemporaryModule as _lookupTemporaryModule!
# SYNC: 11.1.0 77c3148da
# DIVERGES: the arguments of `_lookupModule!`.
"""
Find or create module `name` for `set_module(name:class(temporary))` (pl-modul.c). If the module is new or not pinned, it is pinned as a
temporary module (see `destroyTemporaryModule`). Otherwise it is returned as is. Must be called with `L_MODULE` held.
"""
function _lookupTemporaryModule!(
    modules::module_table{T}, cd::PL_code_data, name::T, traditional::Bool,
    atoms::Union{Nothing, atoms_t}, syms::Union{Nothing, atom_symbols{T}}
)::module_t{T} where {T}
    moduleGCEnabled(modules.gc_sync) ||
        return _lookupModule!(modules, cd, name, traditional, atoms, syms)

    while true
        m = findModule(modules, name)
        m === nothing && break
        flags = @atomic m.gc_flags

        flags & MG_PINNED != 0 && return m
        if flags & MG_DESTROY != 0
            waitModuleGC(modules.gc_sync)
        elseif (@atomicreplace m.gc_flags flags => flags | MG_PINNED | MG_TEMPORARY).success
            return m
        end
    end

    return createModule!(
        modules, nothing, cd, name, MG_PINNED | MG_TEMPORARY, MP_REF, traditional, atoms,
        syms
    )[1]
end

# PORT: pl-modul.c createModule as createModule!
# SYNC: 11.1.0 77c3148da
# DIVERGES: the arguments of `_lookupModule!`, and `ld` for the hazard and the call of the collector (`nothing` for a pinned module);
# `*ref` is the second value. The record is new, so it need not hide behind MG_DESTROY while it is filled: no thread has it.
"""
    createModule!(modules, ld, cd, name, pinned, how, traditional, atoms, syms) -> (module, ref)

Create module `name` (pl-modul.c). Must be called with `L_MODULE` held after verifying the module does not exist. If `pinned` is 0, the
module is created unpinned and is protected as described with `protectModule`.
"""
function createModule!(
    modules::module_table{T}, ld::Union{Nothing, PL_local_data{T}}, cd::PL_code_data,
    name::T, pinned::UInt32, how::Int, traditional::Bool,
    atoms::Union{Nothing, atoms_t}, syms::Union{Nothing, atom_symbols{T}}
)::Tuple{module_t{T}, Union{Nothing, module_t{T}}} where {T}
    flags = M_CHARESCAPE                            # set(m, M_CHARESCAPE)
    if !traditional                                 # !GD->options.traditional
        flags |= DBLQ_STRING | BQ_CODES | O_RATIONAL_SYNTAX
    end
    class = mk_sym(T, :user)                        # m->class = ATOM_user
    super = nothing
    if sym_key(name) == sym_key(mk_sym(T, :user))
        super = isCurrentModule(modules, mk_sym(T, :system))
        super === nothing && error("_lookupModule: `user` before `system`")
    elseif sym_key(name) == sym_key(mk_sym(T, :system))
        flags |= M_SYSTEM | UInt32(UNKNOWN_ERROR)   # set(m, M_SYSTEM|UNKNOWN_ERROR)
        class = mk_sym(T, :system)
    elseif !is_blob(name) && sym_first_byte(name) == 0x24   # stringAtom(name)[0] == '$' (S13MODLK: a stream's is a byte of an aligned address)
        flags |= M_SYSTEM
        class = mk_sym(T, :system)
        super = isCurrentModule(modules, mk_sym(T, :system))
        super === nothing && error("_lookupModule: `\$`-module before `system`")
    else
        super = isCurrentModule(modules, mk_sym(T, :user))
        super === nothing && error("_lookupModule: a module before `user`")
    end
    index = allocModule(modules)
    m = module_t{T}(
        sym_key(name), name, index, class, 0,
        procedure_table{procedure{definition{T}}}(),
        procedure_table{procedure{definition{T}}}(), key_order{Tuple{UInt64, Int}}(),
        name_table{UInt64, Tuple{T, NTuple{3, UInt8}, NTuple{3, Int16}}}(), Int[],
        nothing, 0, 0, 0, 0, flags, 0, gen_t(0), MG_DESTROY, modules.gc_sync, cd
    )
    if super !== nothing                            # TBD: Better error-handling
        addSuperModule_no_lock(modules, nothing, m, super, 'A') ||
            error("Could not add super-module")
    end
    ref = nothing
    if pinned != 0 || flags & M_SYSTEM != 0         # if ( pinned || ison(m, M_SYSTEM) )
        @atomic m.gc_flags = MG_PINNED | (pinned & MG_TEMPORARY)
    else
        if how == MP_HAZARD
            @atomic (ld::PL_local_data{T}).hazard = m
        else
            @atomic m.gc_references += UInt32(1)
        end
        ref = m
        @atomic m.gc_flags = MG_CANDIDATE
    end

    if index > length(modules.modules)              # addNewHTableWP(GD->tables.modules, name, m)
        push!(modules.modules, m)
    else
        modules.modules[index] = m                  # the place of a collected module
    end
    modules.names[m.name] = m
    @atomic modules.gc_sync.statistics_modules += 1
    w = if atoms !== nothing && syms !== nothing
        _registered_atom_word!(atoms, syms, name)   # PL_register_atom(name)
    else
        i = findfirst(==(sym_text(name)), _BUILTIN_ATOM_IDS)    # `initModules!`: ATOM_system, ATOM_user
        i === nothing ? word(0) : MK_ATOM(UInt64(i))            # 0: a white-box call without an atom table, not enumerated
    end
    w == 0 || addHTable(modules.order, w, UInt64(index))

    if (@atomic m.gc_flags) & MG_PINNED == 0
        cell = module_candidate{T}(m, nothing)
        pushModuleCandidates(modules.gc, cell, cell)
        ld === nothing || considerModuleGC(modules.gc_sync, ld)   # nothing: `_lookupModule!`, whose module is pinned
    end

    return (m, ref)
end

# PORT: pl-modul.c lookupModule
# DIVERGES: the database `gd` is an argument. A module is created under `L_MODULE` as upstream; the search before the lock reads
# `modules.names` (a `name_table`) without a lock, as upstream's.
"The module named `name` of the database `gd`, created if there is none (pl-modul.c)."
function lookupModule(gd::PL_global_data{T}, name::T)::module_t{T} where {T}
    m = isCurrentModule(gd.modules, name)
    m === nothing || return m

    PL_LOCK(gd, L_MODULE)                               # pl-modul.c:142-144
    try
        return _lookupModule!(
            gd.modules, gd.code_data, name, gd.options.traditional, gd.atoms,
            gd.atom_symbols
        )
    finally
        PL_UNLOCK(gd, L_MODULE)
    end
end

# PORT: pl-modul.c initModules as initModules!
# DIVERGES: the table (`modules`) and the supervisors (`cd`) are arguments, and the two modules are returned (`GD->modules.system`,
# `GD->modules.user` are fields of the database built from them: src/pl-setup.jl `setupProlog`). Not kept: `PL_LOCK(L_MODULE)`
# (the database is being made: no other thread has it yet), `if ( !GD->tables.modules )` (the table is made by the caller, once per database), `initPrologThreads()` and
# `initFunctors()` (setupProlog runs `initFunctors!` itself, after the atoms), the table's `free_symbol = unallocModuleSymbol`
# (the memory is the garbage collector's: a destroyed module keeps its record, see `unallocModule`).
"Create the modules `system` and then `user` in `modules`; returns `(system, user)` (pl-modul.c)."
function initModules!(
    modules::module_table{T}, cd::PL_code_data
)::Tuple{module_t{T}, module_t{T}} where {T}
    system = _lookupModule!(modules, cd, mk_sym(T, :system))    # GD->modules.system = _lookupModule(ATOM_system)
    user = _lookupModule!(modules, cd, mk_sym(T, :user))        # GD->modules.user   = _lookupModule(ATOM_user)
    return (system, user)
end

# PORT: pl-modul.c get_module
# DIVERGES: the module, or `nothing` (with the error raised, or none by that name), where upstream
# writes it through a pointer and returns false.
"The module the atom term reference `t` names, created if `create`; `nothing` if `t` is no atom or there is none (pl-modul.c)."
function get_module(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, create::Bool
)::Union{Nothing, module_t{T}} where {T}
    name = PL_get_atom_ex(ld, t)
    name === nothing && return nothing
    create && return lookupModule(gd, name)
    return isCurrentModule(gd.modules, name)
end

# PORT: pl-modul.c stripModuleName as stripModuleName_cells
# DIVERGES: on a LOCATION (L1e e2; src/pl-prims.jl `_deref_loc`): returns `(ok, (kind, word, position), name)`
# — the plain term dereferenced, as `_deref_loc` gives it, and the innermost module's atom WORD (0: none);
# the 100-step cyclic check is `is_acyclic_cells`.
"Strip `Module:` qualifiers off the term at location `l` while each `Module` is a text atom (pl-modul.c)."
function stripModuleName_cells(
    ld::PL_local_data{T}, l::Int
)::Tuple{Bool, Tuple{UInt8, word, Int}, word} where {T}
    depth = 100
    colon2 = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :(:))), 2)
    k, w, p = _deref_loc(ld, l)                             # deRef(term)
    nm = word(0)
    while k == DU_WORD && _is_gcompound(w) && ld.gstack[valPtr(w)] == colon2   # hasFunctor(*term, FUNCTOR_colon2)
        mk, mw, _ = _deref_loc(ld, valPtr(w) + 1)           # mp = argTermP(*term, 0); deRef(mp)
        (mk == DU_WORD && isAtomW(mw) && isTextAtom(_atom_value(ld, mw))) || break   # isTextAtom(*mp)
        nm = mw
        q = valPtr(w) + 2                                   # term = argTermP(*term, 1); deRef(term)
        k, w, p = _deref_loc(ld, q)
        p = p > 0 ? p : q
        depth -= 1
        if depth == 0 && !is_acyclic_cells(ld, p)
            t = pushWordAsTermRef(ld, (k, w, p))
            PL_error(ld, ERR_TYPE, mk_sym(T, :acyclic_term), t)
            popTermRef(ld)
            return (false, (k, w, p), nm)
        end
    end
    return (true, (k, w, p), nm)
end

# PORT: pl-incl.h SM_NOCREATE
"Flag of `stripModule_cells`: do not create modules (pl-incl.h)."
const SM_NOCREATE = 1
# PORT: pl-incl.h SM_VOLATILE
# SYNC: 11.1.0 77c3148da
"Flag of `stripModule_cells`: a meta-call; do not pin the module (pl-incl.h)."
const SM_VOLATILE = 2

# PORT: pl-modul.c stripModule as stripModule_cells
# DIVERGES: on a location, as `stripModuleName_cells`; returns `(ok, plain, module)`, the module as its
# index into `gd`'s table. A term with no qualifier gets the context module of the environment frame,
# or `user` outside one (since MOD2; pl-modul.c:834-835: `*module = (environment_frame ?
# contextModule(environment_frame) : MODULE_user);`). A qualifier names its module, which `lookupModule`
# creates (since MOD1), or, with `SM_NOCREATE` in `flags`, must exist: `ok` is false (upstream's NULL) when it does not.
"The plain term under the qualifiers at location `l` (`(kind, word, position)`) and the module it names (pl-modul.c)."
function stripModule_cells(
    gd::PL_global_data{T}, ld::PL_local_data{T}, l::Int, flags::Int=0
)::Tuple{Bool, Tuple{UInt8, word, Int}, Int} where {T}
    ok, rc, nm = stripModuleName_cells(ld, l)
    m = MODULE_user(gd).index
    if ok
        if nm != 0                                  # if ( mname )
            if (flags & SM_NOCREATE) != 0
                cm = isCurrentModule(gd.modules, _atom_value(ld, nm))
                cm === nothing && return (false, rc, 0)         # return NULL
                m = cm.index
            elseif (flags & SM_VOLATILE) != 0       # (SYNC: 11.1.0 77c3148da, as the pin below)
                m = resolveVolatileModule(gd, ld, _atom_value(ld, nm)).index
            else
                m = lookupModule(gd, _atom_value(ld, nm)).index # *module = lookupModule(mname)
            end
        elseif ld.environment_frame != 0            # environment_frame ? contextModule(…) : MODULE_user
            m = contextModule(gd, ld, ld.environment_frame)
            (flags & SM_VOLATILE) == 0 && pinModulePtr(gd.modules[m])   # see module GC
        end
    end
    return (ok, rc, m)
end

# PORT: pl-modul.c stripModuleRef as stripModuleRef_cells
# SYNC: 11.1.0 77c3148da
# DIVERGES: as `stripModule_cells`; `*ref` is the fourth value.
"""
    stripModuleRef_cells(gd, ld, l, flags) -> (ok, plain, module, ref)

As `stripModule_cells`, but do not pin the module (pl-modul.c). If the module is not pinned, `ref` is the module and the caller must call
`releaseModuleRef(ref)` when done. Otherwise `ref` is `nothing`. The context module needs no reference as it is protected by the frame.
"""
function stripModuleRef_cells(
    gd::PL_global_data{T}, ld::PL_local_data{T}, l::Int, flags::Int=0
)::Tuple{Bool, Tuple{UInt8, word, Int}, Int, Union{Nothing, module_t{T}}} where {T}
    ok, rc, nm = stripModuleName_cells(ld, l)
    ok || return (false, rc, 0, nothing)
    if nm != 0                                      # if ( mname )
        if (flags & SM_NOCREATE) != 0
            cm, ref = acquireModuleRef(gd, _atom_value(ld, nm))
            cm === nothing && return (false, rc, 0, nothing)    # return NULL
            return (true, rc, cm.index, ref)
        end
        m, ref = lookupModuleRef(gd, ld, _atom_value(ld, nm))
        return (true, rc, m.index, ref)
    elseif ld.environment_frame != 0
        return (true, rc, contextModule(gd, ld, ld.environment_frame), nothing)
    end
    return (true, rc, MODULE_user(gd).index, nothing)
end

# PORT: pl-modul.c inheritUnknown
# DIVERGES: the super modules are indices into the database's module table.
"The `unknown` bits of module `m` or, if it sets none, of its first super module that does (pl-modul.c)."
function inheritUnknown(gd::PL_global_data{T}, m::module_t{T})::UInt32 where {T}
    u = m.flags & UInt32(UNKNOWN_MASK)
    u != 0 && return u
    for s in (@atomic :acquire m.supers)
        u = getUnknownModule(gd, gd.modules[s])
        u != 0 && return u
    end
    return UInt32(0)
end

# PORT: pl-modul.c getUnknownModule
# DIVERGES: the super modules are found in the database `gd`.
"The `unknown` flag in force for module `m` (pl-modul.c): its own or inherited, else `UNKNOWN_ERROR`."
function getUnknownModule(gd::PL_global_data{T}, m::module_t{T})::UInt32 where {T}
    u = inheritUnknown(gd, m)
    if u == 0
        u = UInt32(UNKNOWN_ERROR)
    end
    return u
end

# ── the Prolog connection (pl-modul.c) ──────────────────────────────────────────────────────────

# PORT: pl-modul.c hasProceduresModule
# SYNC: 11.1.0 77c3148da
"Whether `m` has defined procedures. A destroyed temporary module only has undefined (abolished) procedures (pl-modul.c)."
function hasProceduresModule(gd::PL_global_data{T}, m::module_t{T})::Bool where {T}
    for proc in values(m.procedures)
        !isVolatileProcedure(proc) && isDefinedProcedure(gd, proc) && return true
    end
    return false
end

# PORT: pl-modul.c isTemporaryClassProperty
# SYNC: 11.1.0 77c3148da
"Whether the term `prop` is `class(temporary)` (pl-modul.c)."
function isTemporaryClassProperty(ld::PL_local_data{T}, prop::term_t)::Bool where {T}
    na = PL_get_name_arity(ld, prop)
    (na === nothing || na[2] != 1 || sym_key(na[1]) != sym_key(mk_sym(T, :class))) &&
        return false
    arg = PL_new_term_ref(ld)
    _PL_get_arg(ld, 1, prop, arg)
    a = PL_get_atom(ld, arg)
    return a !== nothing && sym_key(a) == sym_key(mk_sym(T, :temporary))
end

# PORT: pl-modul.c set_module
# DIVERGES: the database and the local data are arguments.
"""
    set_module(gd, ld, m, prop) -> Bool

Set the property `prop` (`base(M)`, `class(C)`, `program_space(N)`) of module `m` (pl-modul.c); false
with the error raised.
"""
function set_module(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, prop::term_t
)::Bool where {T}
    na = PL_get_name_arity(ld, prop)
    if na !== nothing && na[2] == 1
        pname = na[1]
        arg = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, prop, arg)

        if sym_key(pname) == sym_key(mk_sym(T, :base))
            mname = PL_get_atom_ex(ld, arg)
            mname === nothing && return false
            smod = _lookupModule!(                       # `L_MODULE` is held (pl_set_module1_va)
                gd.modules, gd.code_data, mname, gd.options.traditional, gd.atoms,
                gd.atom_symbols
            )
            return setSuperModule(gd.modules, ld, m, smod)
        elseif sym_key(pname) == sym_key(mk_sym(T, :class))
            class = PL_get_atom_ex(ld, arg)
            class === nothing && return false
            if sym_key(class) == sym_key(mk_sym(T, :user)) ||
                sym_key(class) == sym_key(mk_sym(T, :system)) ||
                sym_key(class) == sym_key(mk_sym(T, :library)) ||
                sym_key(class) == sym_key(mk_sym(T, :test)) ||
                sym_key(class) == sym_key(mk_sym(T, :development))
                m.class = class
                return true
            elseif sym_key(class) == sym_key(mk_sym(T, :temporary))
                if (
                    sym_key(m.class) == sym_key(mk_sym(T, :user)) ||
                    sym_key(m.class) == sym_key(mk_sym(T, :temporary))  # destroyed, not collected
                ) && !hasProceduresModule(gd, m)                        # (SYNC: 11.1.0 77c3148da)
                    m.class = class
                else
                    return PL_error(
                        ld, "", 0,
                        if sym_key(m.class) != sym_key(mk_sym(T, :user))
                            "Not a user module"
                        else
                            "module is not empty"
                        end,
                        ERR_PERMISSION, mk_sym(T, :module_property), mk_sym(T, :class), arg
                    )
                end
                return true
            else
                return PL_error(ld, ERR_DOMAIN, mk_sym(T, :module_class), arg)
            end
        elseif sym_key(pname) == sym_key(mk_sym(T, :program_space))
            limit = _get_size_bits(ld, arg)
            limit === nothing && return false
            if limit != 0 && limit % UInt < m.code_size % UInt    # limit && limit < m->code_size (size_t)
                ex = PL_new_term_ref(ld)
                PL_put_atom(ld, ex, m.atom)
                return PL_error(
                    ld, "", 0, "Used exceeds limit", ERR_PERMISSION,
                    mk_sym(T, :limit), mk_sym(T, :program_space), ex
                )
            end
            m.code_limit = limit
            return true
        else
            return PL_error(ld, ERR_DOMAIN, mk_sym(T, :module_property), prop)
        end
    else
        return PL_error(ld, ERR_TYPE, mk_sym(T, :module_property), prop)
    end
end

# PORT: pl-modul.c set_module as pl_set_module1_va
# (PRED_IMPL("set_module", 1, set_module, PL_FA_TRANSPARENT))
# (an unqualified `set_module/1` works on `MODULE_parse`, as upstream's: pl-modul.c:739)
"`set_module(:Property)`: set a property of a module (pl-modul.c)."
function pl_set_module1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1 = PL__t0
    prop = PL_new_term_ref(ld)

    ok, loc, mname = stripModuleName_cells(ld, -(A1 + 1))   # stripModuleName(valTermRef(A1), &mname)
    ok || return FFALSE
    _slot_link_loc!(ld, prop + 1, loc)                      # *valTermRef(prop) = linkValNoG(p)

    PL_LOCK(gd, L_MODULE)                               # pl-modul.c set_module/1
    try
        m = if mname == 0
            gd.modules[MODULE_parse(ld)]
        elseif isTemporaryClassProperty(ld, prop)       # (SYNC: 11.1.0 77c3148da)
            _lookupTemporaryModule!(
                gd.modules, gd.code_data, _atom_value(ld, mname),
                gd.options.traditional,
                gd.atoms, gd.atom_symbols
            )
        else
            _lookupModule!(
                gd.modules, gd.code_data, _atom_value(ld, mname),
                gd.options.traditional,
                gd.atoms, gd.atom_symbols
            )
        end
        return set_module(gd, ld, m, prop) ? FTRUE : FFALSE
    finally
        PL_UNLOCK(gd, L_MODULE)
    end
end

# PORT: pl-modul.c import_module as pl_import_module2_va
# (PRED_IMPL("import_module", 2, import_module, PL_FA_NONDETERMINISTIC)) — pl-modul.c:876-918; `ForeignRedoInt(i+1)` is
# `PL_retry(i + 1)`. The supers are walked by position in the vector taken at the call, as upstream's
# integers, which survive a change of the list.
# DIVERGES: the list `m->supers` is `m.supers`, a vector of module indices that is never changed in place. Effect: one call sees the list
# of one moment, where the C follows the links while another thread may change them (pl-modul.c:1834-1847 at af9e2e7e). Between two
# answers both go on by position. Pinned in test/core_lang/test_s13supers_wb.jl and test/core_lang/test_s13ruled1_wb.jl.
"`import_module(+Module, ?Import)`: the super modules of `Module`, in order; a module never seen is made (pl-modul.c)."
function pl_import_module2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1

    ctl = PL_foreign_control(PL__ctx)
    if ctl == FRG_FIRST_CALL
        i = 0
    elseif ctl == FRG_REDO
        i = PL_foreign_context(PL__ctx)                 # (int)ForeignContextInt(PL__ctx)
    else
        return FTRUE                                    # FRG_CUTTED: succeed
    end

    m = get_module(gd, ld, A1, true)
    m === nothing && return FFALSE

    supers = @atomic :acquire m.supers
    for n in 0:(length(supers) - 1)                     # for(n=0, c=m->supers; c; c=c->next, n++)
        s = gd.modules.modules[supers[n + 1]]
        if n == i
            ndet = n + 1 < length(supers) && PL_is_variable(ld, A2)     # c->next != NULL && PL_is_variable(A2)

            if PL_unify_atom(ld, A2, s.atom)
                ndet && return PL_retry(i + 1)          # ForeignRedoInt(i+1)
                return FTRUE
            end
        end
    end

    return FFALSE
end

# PORT: pl-modul.c add_import_module as pl_add_import_module3_va
# (PRED_IMPL("add_import_module", 3, add_import_module, 0))
"`add_import_module(+Module, +Import, +StartOrEnd)`: add `Import` as a super module of `Module` (pl-modul.c)."
function pl_add_import_module3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2

    me = get_module(gd, ld, A1, true)
    me === nothing && return FFALSE
    super = get_module(gd, ld, A2, true)
    super === nothing && return FFALSE
    at = PL_get_atom_ex(ld, A3)
    at === nothing && return FFALSE

    start = sym_key(at) == sym_key(mk_sym(T, :start))
    return addSuperModule(gd, ld, me, super, start ? 'A' : 'Z') ? FTRUE : FFALSE
end

# PORT: pl-modul.c delete_import_module as pl_delete_import_module2_va
# (PRED_IMPL("delete_import_module", 2, delete_import_module, 0))
"`delete_import_module(+Module, +Import)`: remove `Import` from the super modules of `Module` (pl-modul.c)."
function pl_delete_import_module2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1

    me = get_module(gd, ld, A1, true)
    me === nothing && return FFALSE
    super = get_module(gd, ld, A2, true)
    super === nothing && return FFALSE

    PL_LOCK(gd, L_MODULE)                               # pl-modul.c delete_import_module
    try
        return delSuperModule(gd.modules, me, super) ? FTRUE : FFALSE
    finally
        PL_UNLOCK(gd, L_MODULE)
    end
end

# PORT: pl-modul.c get_existing_source_file
# DIVERGES: the file or `nothing` (a file term that is no atom: `*sfp = NULL`, success) comes with `ok`: returns `(ok, sf)`, where
# upstream writes `*sfp` through a pointer.
"The source file the atom term reference `file` names, acquired; `(false, nothing)` for a name that is no source file (pl-modul.c)."
function get_existing_source_file(
    gd::PL_global_data{T}, ld::PL_local_data{T}, file::term_t
)::Tuple{Bool, Union{Nothing, SourceFile{T}}} where {T}
    a = PL_get_atom(ld, file)
    if a !== nothing
        sf = lookupSourceFile(gd, a, false)
        sf === nothing && return (false, nothing)
        return (true, sf)
    end

    return (true, nothing)                              # *sfp = NULL
end

# PORT: pl-modul.c $current_module as pl_current_module2_va
# (PRED_IMPL("$current_module", 2, current_module, PL_FA_NONDETERMINISTIC)) — pl-modul.c:983-1075. The state is a record of
# `ld.module_enums` (`newModuleEnum`), its index the `REDO_PTR` context (`PL_retry_address`); `FRG_CUTTED` frees it.
# ORDER (S13ORDER2): the walk of `module_table.order`, a table of upstream's size, hash and keys; a module named by an atom outside src/ATOMS may
# come at another place than in swipl (the atom's number differs).
"""
    pl_current_module2_va(ld, A1, 2, ctx)

`'\$current_module'(?Module, ?File)`: the module of a file or the file of a module (the list of the modules when the file has several),
or the enumeration of the modules and their files; a temporary module is not listed, and the `system` class modules, other than
`system`, only in system mode (pl-modul.c).
"""
function pl_current_module2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    module_, file = PL__t0, PL__t0 + 1                  # term_t module = A1; term_t file = A2
    pool = ld.module_enums

    ctl = PL_foreign_control(PL__ctx)
    if ctl == FRG_FIRST_CALL
        # deterministic case: module --> file
        name = PL_get_atom(ld, module_)
        if name !== nothing
            cm, ref = acquireModuleRef(gd, name)        # SYNC: 11.1.0 77c3148da
            if cm !== nothing
                f = cm.file == 0 ? mk_nil(T) : gd.files_array[cm.file].name   # !m->file ? ATOM_nil : m->file->name
                releaseModuleRef(ref)
                return PL_unify_atom(ld, file, f) ? FTRUE : FFALSE
            end

            return FFALSE
        end

        ok, sf = get_existing_source_file(gd, ld, file)
        ok || return FFALSE                             # given, but non-existing file

        if sf !== nothing
            rc = false

            if !isempty(sf.modules)
                PL_LOCK(gd, L_PREDICATE)                # pl-modul.c:1014-1034
                try
                    if length(sf.modules) > 1
                        tail = PL_copy_term_ref(ld, module_)
                        head = PL_new_term_ref(ld)

                        rc = true
                        for sm in sf.modules
                            if !(
                                PL_unify_list(ld, tail, head, tail) &&
                                PL_unify_atom(ld, head, sm.atom)
                            )
                                rc = false                  # goto out
                                break
                            end
                        end
                        rc && (rc = PL_unify_nil(ld, tail))
                    else
                        rc = PL_unify_atom(ld, module_, sf.modules[1].atom)
                    end
                finally
                    PL_UNLOCK(gd, L_PREDICATE)          # out:
                end
            end
            releaseSourceFile(gd, ld, sf)

            return rc ? FTRUE : FFALSE                  # source-file has no modules
        end

        k = newModuleEnum(ld, 0)
    elseif ctl == FRG_REDO
        k = PL_foreign_context_address(PL__ctx)         # e = CTX_PTR
    elseif ctl == FRG_CUTTED
        k = PL_foreign_context_address(PL__ctx)
        freeModuleEnum(gd, ld, k)
        return FTRUE
    else
        @assert false "\$current_module/2: control $ctl"
        return FFALSE
    end

    # mode (-,-)
    e = pool.states[k]
    system = sym_key(mk_sym(T, :system))
    while true
        m = advanceModuleEnum(gd, ld, e)
        m === nothing && break
        f = m.file == 0 ? mk_nil(T) : gd.files_array[m.file].name

        if sym_key(m.class) == system && m.name != system &&
            !SYSTEM_MODE(ld) && PL_is_variable(ld, module_)
            continue
        end

        if PL_unify_atom(ld, module_, m.atom) && PL_unify_atom(ld, file, f)
            return PL_retry_address(k)                  # ForeignRedoPtr(e)
        end

        break                                           # must be an error
    end

    freeModuleEnum(gd, ld, k)
    return FFALSE
end

# PORT: pl-modul.c current_typein_module as pl_current_typein_module1_va
# (PRED_IMPL("$current_typein_module", 1, current_typein_module, 0))
"`'\$current_typein_module'(-Module)` (pl-modul.c)."
function pl_current_typein_module1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    return PL_unify_atom(ld, PL__t0, gd.modules[ld.modules_typein].atom) ? FTRUE : FFALSE
end

# PORT: pl-modul.c set_typein_module as pl_set_typein_module1_va
# (PRED_IMPL("$set_typein_module", 1, set_typein_module, 0))
"`'\$set_typein_module'(+Module)`: make `Module` the typein module, creating it (pl-modul.c)."
function pl_set_typein_module1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    name = PL_get_atom_ex(ld, PL__t0)
    name === nothing && return FFALSE

    ld.modules_typein = lookupModule(gd, name).index
    return FTRUE
end

# PORT: pl-modul.c current_source_module as pl_current_source_module1_va
# (PRED_IMPL("$current_source_module", 1, current_source_module, 0))
"`'\$current_source_module'(-Module)` (pl-modul.c)."
function pl_current_source_module1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    return PL_unify_atom(ld, PL__t0, gd.modules[ld.modules_source].atom) ? FTRUE : FFALSE
end

# PORT: pl-modul.c set_source_module as pl_set_source_module1_va
# (PRED_IMPL("$set_source_module", 1, set_source_module, 0))
"`'\$set_source_module'(+Module)`: make `Module` the source module, creating it (pl-modul.c)."
function pl_set_source_module1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    name = PL_get_atom_ex(ld, PL__t0)
    name === nothing && return FFALSE

    ld.modules_source = lookupModule(gd, name).index
    return FTRUE
end

# ORIGINAL (S13ORDER2): `FOR_TABLE(m->public, name, value)`: the exports go, in the order they were made, into a table of upstream's start size by
# their functors, and are read back in its order. That is upstream's order for functors with upstream's words, as long as no export was
# taken back (upstream keeps the bucket of a deleted key until the table grows).
"The exported procedures of module `m`, in the order of upstream's table."
function _public_in_order(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Vector{Procedure{T}} where {T}
    procs = Procedure{T}[]
    ht = newHTable(PUBLICHASHSIZE)
    for key in m.public_order
        proc = get(m.public_, key, nothing)
        proc === nothing && continue                    # (another thread took it off the table)
        push!(procs, proc)
        def = proc.definition
        w = _uncounted_atom_word!(gd.atoms, gd.atom_symbols, def.name, ld)
        addHTable(
            ht, lookupFunctorDef(gd.functors, w, def.arity, ld), UInt64(length(procs))
        )
    end
    out = Procedure{T}[]
    e = newTableEnum(ht)
    while true
        more, _, i = advanceTableEnum(e)
        more || break
        push!(out, procs[Int(i)])
    end
    freeTableEnum(e)
    return out
end

# PORT: pl-modul.c unify_export_list
# DIVERGES: `public` (a Julia keyword since 1.11) is `pub`; the public table is walked by `_public_in_order`.
"Unify the term reference `pub` with the list of `Name/Arity` of module `m`'s public predicates (pl-modul.c)."
function unify_export_list(
    ld::PL_local_data{T}, pub::term_t, m::module_t{T}
)::Bool where {T}
    head = PL_new_term_ref(ld)
    list = PL_copy_term_ref(ld, pub)
    for proc in _public_in_order(_query_gd(ld), ld, m)
        if !(
            PL_unify_list(ld, list, head, list) &&
            unify_functor(ld, head, proc.definition, GP_NAMEARITY)
        )
            return false
        end
    end
    return PL_unify_nil(ld, list)
end

# ── export and import (pl-modul.c; MOD5a) ──────────────────────────────────────────────────────

# PORT: pl-modul.c isPublicModule
# DIVERGES: the database is not an argument (`module_t` holds its table); the key is the functor's parts.
"Whether `proc`'s predicate is in the public table of module `m` (pl-modul.c)."
isPublicModule(m::module_t, proc::Procedure)::Bool =
    haskey(m.public_, (proc.definition.functor_name, proc.definition.arity))

# PORT: pl-modul.c exportProcedure
# DIVERGES: `public_order` (no upstream field) gets the key when it is new; an existing key keeps its place, as
# `updateHTableWP` updates in place. LOCK (S13MODLK): upstream takes none, `updateHTableWP` is safe by itself; here the lock of the
# table makes the entry and its place in `public_order` one step.
"Put `proc` in the public table of module `m` (pl-modul.c)."
function exportProcedure(m::module_t{T}, proc::Procedure{T})::Bool where {T}
    key = (proc.definition.functor_name, proc.definition.arity)
    lock(m.public_.lock)
    try
        haskey(m.public_, key) || push!(m.public_order, key)
        m.public_[key] = proc
    finally
        unlock(m.public_.lock)
    end
    return true
end

# ORIGINAL (S13MODLK): `clearHTableWP(m->public)` (pl-modul.c:1341, pl-srcfile.c:526 and :870) on our two fields, one step for a writer.
"Take every predicate off the public table of module `m`."
function _clear_public!(m::module_t)::Nothing
    lock(m.public_.lock)
    try
        empty!(m.public_)
        empty!(m.public_order)
    finally
        unlock(m.public_.lock)
    end
    return nothing
end

# PORT: pl-modul.c export_pi1
# DIVERGES: the module is an index (0: the context module); the database `gd` is an argument. `ReadingSource` and
# the source file are the local data's (`ld.read_source`).
"Export the `Name/Arity` (or `M:Name/Arity`) in `pi` from module `m` (pl-modul.c)."
function export_pi1(
    gd::PL_global_data{T}, ld::PL_local_data{T}, pi::term_t, m::Int
)::Bool where {T}
    name, arity, mi = get_functor(gd, ld, pi, m, 0, GF_PROCEDURE | GF_NAMEARITY)
    arity < 0 && return false
    sp = isStaticSystemProcedure(gd, ld, sym_key(name), arity)
    if sp !== nothing && (sp.definition.flags & P_ISO) != 0     # an ISO system predicate is skipped
        return true
    end
    mod = gd.modules[mi]
    proc = lookupProcedure(name, arity, mod)
    if ReadingSource(ld)
        sf = lookupSourceFile(gd, ld.read_source.file::T, true)::SourceFile{T}
        rc = exportProcedureSource(sf, mod, proc)
        releaseSourceFile(gd, ld, sf)
        return rc
    else
        return exportProcedure(mod, proc)
    end
end

# PORT: pl-modul.c export_pi
"Export the comma list of predicate indicators in `pi` from module `m` (pl-modul.c)."
function export_pi(
    gd::PL_global_data{T}, ld::PL_local_data{T}, pi::term_t, m::Int, depth::Int
)::Bool where {T}
    ok, m = PL_strip_module(gd, ld, pi, m, pi)
    ok || return false
    while PL_is_functor(ld, pi, mk_sym(T, Symbol(",")), 2)
        a1 = PL_new_term_ref(ld)
        depth += 1
        if depth == 100 && !is_acyclic_cells(ld, -(pi + 1))
            return PL_error(ld, ERR_TYPE, mk_sym(T, :acyclic_term), pi)
        end
        _PL_get_arg(ld, 1, pi, a1)
        export_pi(gd, ld, a1, m, depth) || return false
        PL_reset_term_refs(ld, a1)
        _PL_get_arg(ld, 2, pi, pi)
    end
    return export_pi1(gd, ld, pi, m)
end

# PORT: pl-modul.c export as pl_export1_va
# (PRED_IMPL("export", 1, export, PL_FA_TRANSPARENT))
"`export(+PIs)`: export the predicate indicators from the context module (pl-modul.c)."
function pl_export1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    return export_pi(gd, ld, PL__t0, 0, 0) ? FTRUE : FFALSE     # Module module = NULL
end

# PORT: pl-modul.c undefined_export as pl_undefined_export2_va
# (PRED_IMPL("$undefined_export", 2, undefined_export, 0))
# DIVERGES: the public table is walked in the order its keys were added (`public_order`), where upstream's follows
# its hash table (D-0149 item 1).
"`'\$undefined_export'(+Module, -UndefExport)`: the exported predicates of `Module` that nothing defines (pl-modul.c)."
function pl_undefined_export2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1
    mname = PL_get_atom_ex(ld, A1)
    mname === nothing && return FFALSE
    module_ = isCurrentModule(gd.modules, mname)
    if module_ === nothing
        return PL_error(ld, ERR_EXISTENCE, mk_sym(T, :module), A1) ? FTRUE : FFALSE
    end
    tail = PL_copy_term_ref(ld, A2)
    head = PL_new_term_ref(ld)
    for proc in _public_in_order(gd, ld, module_)
        def = proc.definition
        if !isDefinedProcedure(gd, proc) &&             # not defined
            def.module_ == module_.index &&             # not imported
            autoImport(gd, def.name, def.arity, module_, ld) === nothing
            if !(
                PL_unify_list(ld, tail, head, tail) &&
                unify_definition(
                    gd, ld, MODULE_user(gd), head, proc.definition, 0,
                    GP_QUALIFY | GP_NAMEARITY
                )
            )
                return FFALSE
            end
        end
    end
    return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
end

# PORT: pl-modul.c fixExportModule
# DIVERGES: the database `gd` is an argument (STRUCT-D: `lingerDefinition` reads the definition's module in its
# module table).
"Make every procedure of module `m` that has the definition `old` share `new` (pl-modul.c)."
function fixExportModule(
    gd::PL_global_data{T}, m::module_t{T}, old::Definition{T}, new::Definition{T}
)::Nothing where {T}
    LOCKMODULE(m)
    try
        for proc in values(m.procedures)
            if proc.definition === old
                shareDefinition(new)
                proc.definition = new
                if unshareDefinition(old) == 0
                    lingerDefinition(gd, old)
                end
            end
        end
    finally
        UNLOCKMODULE(m)
    end
    return nothing
end

# PORT: pl-modul.c fixExport
# SYNC: 11.1.0 77c3148da
# DIVERGES: the database `gd` is an argument; a collected module is not in upstream's table: here its record says MG_DESTROY.
"Patch the definition `old` to `new` in every module (pl-modul.c)."
function fixExport(
    gd::PL_global_data{T}, old::Definition{T}, new::Definition{T}
)::Nothing where {T}
    PL_LOCK(gd, L_MODULE)                               # Otherwise tmp modules may disappear
    try
        for m in gd.modules
            if isPermanentModule(m)
                fixExportModule(gd, m, old, new)
            else                                        # see module GC
                @atomic m.gc_references += UInt32(1)
                (@atomic m.gc_flags) & MG_DESTROY == 0 && fixExportModule(gd, m, old, new)
                @atomic m.gc_references -= UInt32(1)
            end
        end
    finally
        PL_UNLOCK(gd, L_MODULE)
    end
    return nothing
end

# PORT: pl-modul.c atomToImportStrength
"The procedure flag of the import strength `a`: `weak` is `PROC_WEAK`, `strong` 0, else -1 (pl-modul.c)."
function atomToImportStrength(::Type{T}, a)::Int where {T}
    sym_key(a) == sym_key(mk_sym(T, :weak)) && return Int(PROC_WEAK)
    sym_key(a) == sym_key(mk_sym(T, :strong)) && return 0
    return -1
end

# PORT: pl-modul.c import as import_
# DIVERGES: the database `gd` is an argument; modules are indices (`strength` 0: upstream's NULL). `sysError` ("Unknown problem
# importing") is an `error`. `goto retry` when another thread added the table entry first is upstream's
# (S13PTAB: `addHTable` of src/pl-incl.jl).
"Import the predicate `pred` names into the context module with strength `strength` (0: strong) (pl-modul.c)."
function import_(
    gd::PL_global_data{T}, ld::PL_local_data{T}, pred::term_t, strength::term_t
)::Bool where {T}
    desti = contextModule(gd, ld, ld.environment_frame)     # Module destination = contextModule(environment_frame)
    destination = gd.modules[desti]
    name, arity, srci = get_functor(gd, ld, pred, 0, 0, GF_PROCEDURE)
    arity < 0 && return false
    source = gd.modules[srci]
    pflags = UInt32(0)
    if strength != 0
        a = PL_get_atom_ex(ld, strength)
        a === nothing && return false
        pf = atomToImportStrength(T, a)
        pf < 0 && return PL_error(ld, ERR_DOMAIN, mk_sym(T, :import_type), strength)
        pflags = UInt32(pf)
    end

    proc = lookupProcedure(name, arity, source)

    if !isDefinedProcedure(gd, proc)
        autoImport(gd, name, arity, gd.modules[proc.definition.module_], ld)
    end

    @label retry
    old = pinCurrentProcedure(
        proc.definition.functor_name, proc.definition.arity, destination
    )
    if old !== nothing
        odef = old.definition
        linked = fixup = false
        odefm = 0
        LOCKMODULE(destination)                                 # pl-modul.c:1703-1760
        try
            old.definition === proc.definition && return true   # already done this!

            if !isDefinedProcedure(gd, old)
                odef = old.definition
                old.definition = proc.definition
                shareDefinition(proc.definition)
                if unshareDefinition(odef) > 0
                    fixup = true                                # delay to avoid a deadlock
                else
                    lingerDefinition(gd, odef)
                end
                @atomic old.flags |= pflags | PROC_IMPORTED     # set(old, pflags|PROC_IMPORTED)
                linked = true
            end
            odefm = old.definition.module_                      # (read under the lock, as upstream's two tests below)
        finally
            UNLOCKMODULE(destination)
        end
        if linked
            fixup && fixExport(gd, odef, proc.definition)
            return true
        end

        if odefm == desti                                       # old->definition->module == destination
            if (pflags & PROC_WEAK) != 0
                if truePrologFlag(ld, PLFLAG_WARN_OVERRIDE_IMPLICIT_IMPORT)
                    pi = PL_new_term_ref(ld)
                    unify_definition(
                        gd, ld, MODULE_user(gd), pi, proc.definition, 0, GP_NAMEARITY
                    ) || return false                           # PL_unify_predicate(pi, proc, GP_NAMEARITY)
                    printMessage(
                        ld, :warning,
                        _message_term(
                            ld, :ignored_weak_import, _err_atom(ld, destination.atom), pi
                        )
                    ) || return false
                end
                return true
            else
                return PL_error(
                    ld, "import", 1, "name clash", ERR_IMPORT_PROC, proc, destination.atom,
                    nothing
                )
            end
        end

        if odefm != srci                                        # already imported
            return PL_error(
                ld, "import", 1, "", ERR_IMPORT_PROC, proc, destination.atom,
                gd.modules[odefm].atom
            )
        end

        return sysError(
            gd, ld,
            "Unknown problem importing $(name)/$(arity) into module $(destination.atom)"
        )
    end

    if !isPublicModule(source, proc)
        pi = PL_new_term_ref(ld)
        unify_definition(
            gd, ld, MODULE_user(gd), pi, proc.definition, 0, GP_NAMEARITY
        ) || return false
        printMessage(
            ld, :warning,
            _message_term(ld, :import_private, _err_atom(ld, destination.atom), pi)
        ) || return false
    end

    nproc = Procedure{T}(proc.definition, pflags | PROC_PINNED, UInt32(0))  # nproc->flags = pflags|PROC_PINNED; source_no = 0
    shareDefinition(proc.definition)
    old = addHTable(
        destination.procedures,
        (proc.definition.functor_name, proc.definition.arity),
        nproc
    )
    if old !== nproc                                            # another thread added one first
        unshareDefinition(proc.definition)
        @goto retry
    end
    return true
end

# PORT: pl-modul.c import as pl_import1_va
# (PRED_IMPL("import", 1, import, PL_FA_TRANSPARENT))
"`import(+PI)`: import the predicate into the context module (pl-modul.c)."
function pl_import1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return import_(_query_gd(ld), ld, PL__t0, 0) ? FTRUE : FFALSE
end

# PORT: pl-modul.c $import as pl_import2_va
# (PRED_IMPL("\$import", 2, import, PL_FA_TRANSPARENT))
"`'\$import'(+PI, +Strength)`: import with strength `weak` or `strong` (pl-modul.c)."
function pl_import2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return import_(_query_gd(ld), ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

# PORT: pl-modul.c MAX_TARGETS
"The most predicate indicators `'\$def_modules'/2` takes (pl-modul.c)."
const MAX_TARGETS = 10

# PORT: pl-modul.c find_modules_with_defs
# DIVERGES: the targets are `(name key, arity, PI term)` tuples (upstream's `defm_target`: `functor`, `pi`); `tmp` is the first
# of the three term references; `mhead` and `plist` hold the list cell and the fresh variable `plist`, which lives in a
# global cell here (`PL_put_variable`), so `PL_cons_functor` with it as an argument is upstream's `PL_unify_term(PL_TERM, plist)`
# (a reference to the variable's cell, linkValG). 
"Add to `mlist` the pair `Module-PIs` of each module among `m` and its default modules that defines one of `targets` (pl-modul.c)."
function find_modules_with_defs(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T},
    targets::Vector{Tuple{UInt64, Int, term_t}}, tmp::term_t, mlist::term_t, l::Int
)::Bool where {T}
    found = false
    mhead = tmp + 0
    plist = tmp + 1
    phead = tmp + 2

    l < 0 && return sysError(gd, ld, "OOPS loop in default modules???\n")

    for (key, arity, pi) in targets
        proc = isCurrentProcedure(key, arity, m)
        if proc !== nothing && _impl_any_defined(proc.definition)
            if !found
                found = true
                PL_put_variable(ld, plist)
                PL_unify_list(ld, mlist, mhead, mlist) || return false
                pair = _message_term(ld, :-, _err_atom(ld, m.atom), plist)
                PL_unify(ld, mhead, pair) || return false   # PL_unify_term(mhead, PL_FUNCTOR, FUNCTOR_minus2, …)
            end

            PL_unify_list(ld, plist, phead, plist) || return false
            PL_unify(ld, phead, pi) || return false
        end
    end
    found && !PL_unify_nil(ld, plist) && return false

    for c in (@atomic :acquire m.supers)
        s = gd.modules[c]
        find_modules_with_defs(gd, ld, s, targets, tmp, mlist, l - 1) || return false
    end

    return true
end

# PORT: pl-modul.c $def_modules as pl_def_modules2_va
# (PRED_IMPL("\$def_modules", 2, def_modules, PL_FA_TRANSPARENT))
# DIVERGES: the starting module is `gd.modules[ld.modules_source]` (`LD->modules.source`); the qualifier's atom is resolved with
# `isCurrentModule` (a name of no module: `system` if it starts with `$`, else `user`, as upstream); the targets are a vector of
# at most `MAX_TARGETS`, the term `pi` of each is the list element's own reference (`PL_copy_term_ref`).
"`'\$def_modules'(:List, -Pairs)`: the `Module-PIs` pairs of the modules defining some predicate of `List` (pl-modul.c)."
function pl_def_modules2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1
    m = gd.modules[ld.modules_source]
    targets = Tuple{UInt64, Int, term_t}[]
    ttail = PL_new_term_ref(ld)
    tmp = PL_new_term_refs(ld, 3)
    tail = PL_copy_term_ref(ld, A2)
    thead = tmp + 0

    ok, loc, mname = stripModuleName_cells(ld, -(A1 + 1))   # stripModuleName(valTermRef(A1), &mname)
    ok || return FFALSE
    _slot_link_loc!(ld, ttail + 1, loc)                     # *valTermRef(ttail) = linkValNoG(mp)

    if mname != 0
        nm = _atom_value(ld, mname)
        m2 = isCurrentModule(gd.modules, nm)
        if m2 !== nothing
            m = m2
        elseif sym_first_byte(nm) == 0x24                   # stringAtom(mname)[0] == '$'
            m = MODULE_system(gd)
        else
            m = MODULE_user(gd)
        end
    end

    while PL_get_list_ex(ld, ttail, thead, ttail)
        if length(targets) >= MAX_TARGETS
            PL_resource_error(ld, "target_predicates")
            return FFALSE
        end
        name, arity, _ = get_functor(gd, ld, thead, 0, 0, GF_PROCEDURE | GP_NOT_QUALIFIED)
        arity < 0 && return FFALSE
        push!(targets, (sym_key(name), arity, PL_copy_term_ref(ld, thead)))
    end
    PL_get_nil_ex(ld, ttail) || return FFALSE

    find_modules_with_defs(gd, ld, m, targets, tmp, tail, 100) || return FFALSE

    return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
end

# PORT: pl-modul.c acquireModuleRef
# SYNC: 11.1.0 77c3148da
"""
    acquireModuleRef(gd, name) -> (module or nothing, ref)

Find module `name`, adding a counted reference if it is not pinned (pl-modul.c). The caller must call `releaseModuleRef(ref)`. Does not
create the module.
"""
acquireModuleRef(gd::PL_global_data{T}, name::T) where {T} =
    protectModule(gd.modules, nothing, name, MP_REF)

# PORT: pl-modul.c volatileModule
# SYNC: 11.1.0 77c3148da
"Find or create module `name` without pinning it, protected as described with `protectModule`: `(module, ref)` (pl-modul.c)."
function volatileModule(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, how::Int
)::Tuple{module_t{T}, Union{Nothing, module_t{T}}} where {T}
    while true
        m, ref = protectModule(gd.modules, ld, name, how)
        m === nothing || return (m, ref)

        PL_LOCK(gd, L_MODULE)
        try
            if findModule(gd.modules, name) === nothing
                return createModule!(
                    gd.modules, ld, gd.code_data, name,
                    moduleGCEnabled(gd.modules.gc_sync) ? UInt32(0) : MG_PINNED, how,
                    gd.options.traditional, gd.atoms, gd.atom_symbols
                )
            end
        finally
            PL_UNLOCK(gd, L_MODULE)
        end
    end
end

# PORT: pl-modul.c resolveVolatileModule
# SYNC: 11.1.0 77c3148da
# Representation: the first look of `volatileModule` is made here: its pair (module, ref) is an allocation, the C's `*ref` is none
# (test/core_lang/test_zero_exports.jl counts them).
"""
Find or create module `name` for the meta-call (pl-modul.c). An unpinned module is protected by the engine's hazard until the engine
resolves the next module. The caller must push a frame that refers to the module before that.
"""
function resolveVolatileModule(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T
)::module_t{T} where {T}
    m, _ = @inline protectModule(gd.modules, ld, name, MP_HAZARD)
    return m === nothing ? volatileModule(gd, ld, name, MP_HAZARD)[1] : m
end

# PORT: pl-modul.c lookupModuleRef
# SYNC: 11.1.0 77c3148da
"As `lookupModule`, but an unpinned module gets a counted reference: `(module, ref)`, the caller calls `releaseModuleRef(ref)` (pl-modul.c)."
lookupModuleRef(gd::PL_global_data{T}, ld::PL_local_data{T}, name::T) where {T} =
    volatileModule(gd, ld, name, MP_REF)

# PORT: pl-modul.c acquireModule
# SYNC: 11.1.0 77c3148da
# DIVERGES: the database `gd` is an argument.
"""
The module named `name`, or `nothing`, protected for a while against module GC, including temporary modules that are destroyed using
`'\$destroy_module'/1` (pl-modul.c). Must be balanced by `releaseModule`. Unlike `lookupModule`, this does not create the module.
"""
acquireModule(gd::PL_global_data{T}, name::T) where {T} = acquireModuleRef(gd, name)[1]

# PORT: pl-modul.c acquireModulePtr
# SYNC: 11.1.0 77c3148da: also used for the modules in the code of clauses, e.g., from I_CONTEXT and I_CALLM.
# DIVERGES: the database `gd` is an argument its callers pass; it is not used.
"Protect `m`, which the caller already protects; balanced by `releaseModule` (pl-modul.c)."
function acquireModulePtr(gd::PL_global_data{T}, m::module_t{T})::Nothing where {T}
    isPermanentModule(m) || (@atomic m.gc_references += UInt32(1))
    return nothing
end

# PORT: pl-modul.c releaseModule
# SYNC: 11.1.0 77c3148da
# DIVERGES: the database and the local data are arguments its callers pass; they are not used.
"Release the reference of `acquireModule` or `acquireModulePtr` (pl-modul.c)."
function releaseModule(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, m::module_t{T}
)::Nothing where {T}
    isPermanentModule(m) || (@atomic m.gc_references -= UInt32(1))
    return nothing
end

# PORT: pl-modul.c releaseModuleCodeRef
# SYNC: 11.1.0 77c3148da
# DIVERGES: no test for `CLN_DATA`: a module that was freed before a clause which refers to it is still a readable record.
"Release the reference of a clause to `m` (pl-modul.c)."
releaseModuleCodeRef(gd::PL_global_data{T}, m::module_t{T}) where {T} =
    releaseModule(gd, nothing, m)

# PORT: pl-modul.c freeLingeringDefinitions
# DIVERGES: MEMORY: `freeHeap(c, sizeof(*c))` of each cell is the garbage collector's (the caller drops the list). The database is an
# argument (`unallocDefinition!`), and `ld` the running engine, `nothing` without one.
# SYNC 11.0.4: d6b2849fc
"""
Unallocate every definition of the lingering list `c` of a destroyed module (pl-modul.c). A lingering definition may still be referenced from
clauses that are kept by a clause reference (see `releaseDefinition!`). Module GC does not collect the module in that case, so we only get here
with such a definition while cleaning up at halt. We detach it from the module and leave it to the last of these clauses to free it.
"""
function freeLingeringDefinitions(
    gd::PL_global_data{T}, c::Union{Nothing, list_cell{Definition{T}}},
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    while c !== nothing                                 # for(; c; c=n)
        def = c.value
        if LOAD_SEQ_CST(def, Val(:clause_refs)) > 1
            def.module_ = 0                             # not counted; see lingerDefinition()
            releaseDefinition!(gd, def, ld)
        else
            if (def.flags & P_LOCALISED) == 0           # see lingerDefinition() (SYNC: 11.1.0 77c3148da)
                dm = _definition_module(gd, def)
                dm === nothing || (@atomic dm.definitions += 1)
            end
            unallocDefinition!(gd, def, ld)
        end
        c = c.next                                      # n = c->next
    end
    return nothing
end

# PORT: pl-modul.c hasReferencedLingeringDefinition
# SYNC 11.0.4: d6b2849fc
"""
True if a clause that is kept by a clause reference points at a lingering definition of `m` (pl-modul.c). The clause is used to find its
predicate and module, so we must keep both. The module remains a candidate for module GC, which collects it after the last of these clauses is
freed.
"""
function hasReferencedLingeringDefinition(m::module_t)::Bool
    l = m.lingering
    while l !== nothing
        LOAD_SEQ_CST(l.value, Val(:clause_refs)) > 1 && return true
        l = l.next
    end

    return false
end

# PORT: pl-modul.c unallocModule
# (pl-modul.c:349-377 at the pin) The tables are destroyed in upstream's order; destroying the procedure table releases each procedure
# (its hook `unallocProcedureSymbol`): a definition nothing else shares loses its module, its clauses are erased and clause GC ends it.
# DIVERGES: the record itself stays, empty, with its index (upstream: `freeHeap(m)`): a definition of `m` that another module
# imported holds the index (D-0149 M2, H3), where upstream's holds a pointer to the freed module. `m->mutex` is the record's.
"Free a destroyed module: its tables, procedures and lingering definitions go; the source and typein modules that are `m` become `user` (pl-modul.c)."
function unallocModule(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    user = MODULE_user(gd)
    ld.modules_source == m.index && (ld.modules_source = user.index)
    ld.modules_typein == m.index && (ld.modules_typein = user.index)

    _clear_public!(m)                                   # if ( m->public ) destroyHTableWP(m->public)
    purgeProcedureCandidates(gd, m)                     # (SYNC: 11.1.0 ff01f74d8)
    procedures = collect(m.procedures)                  # if ( m->procedures ) destroyHTableWP(m->procedures)
    empty!(m.procedures)
    for (name, proc) in procedures
        unallocProcedureSymbol(gd, name, proc, ld)
    end
    empty!(m.operators)                                 # if ( m->operators ) destroyHTableWP(m->operators)
    m.operator_names = nothing
    @atomic :release m.supers = Int[]                   # if ( m->supers ) unallocList(m->supers): a reader keeps the vector it took
    if m.wait !== nothing                               # if ( m->wait ) free_wait_area(m->wait)
        free_wait_area(m.wait::thread_wait_area)
        m.wait = nothing
    end
    if m.lingering !== nothing                          # if ( m->lingering ) freeLingeringDefinitions(m->lingering)
        freeLingeringDefinitions(gd, m.lingering, ld)
        m.lingering = nothing
    end
    return nothing
end

# `pl_set_prolog_hook` (`set_prolog_hook/3`) is NOT PORTED either: the whole function, its entry in pl-ext.c, `Module.hook` and the hook call in
# pl-comp.c (`assert_term`) are inside `#ifdef O_PROLOG_HOOK`, which nothing defines at the pin 18168e62 (`git grep O_PROLOG_HOOK`: only
# `#ifdef` lines), so the C build does not contain it.

# PORT: pl-modul.c unallocModuleSymbol
# DIVERGES: the hook of the table's `free_symbol` takes the key and the value (the key is `(void)name`); here the value, the module, and the
# table has no hook field: `cleanupModules!` calls it (through `empty_module`) for each entry, `initModules!` does not install it.
# Second thread: as `unallocModule`.
"The `free_symbol` hook of the module table: free the module `m` (pl-modul.c)."
function unallocModuleSymbol(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    unallocModule(gd, ld, m)
    return nothing
end

# PORT: pl-modul.c empty_module
# DIVERGES: as `unallocModuleSymbol` (the hook `cleanupModules!` installs on the table it is destroying).
"The `free_symbol` hook of the module table while it is cleaned up: free the module `m` (pl-modul.c)."
function empty_module(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    unallocModule(gd, ld, m)
    return nothing
end

# PORT: pl-modul.c cleanupModules as cleanupModules!
# DIVERGES: the table is a field made with the database, never NULL: "no table" is an empty one (`initModules` of upstream makes a table when
# `GD->tables.modules` is NULL; `initModules!` here is called on an empty one). The names go first (upstream sets the table to
# NULL before `destroyHTableWP`), then each module is freed by `empty_module`. The records go last: a definition names its module by index
# where upstream has the pointer (`def->module->code_size`, `destroyDefinition`), so the index must answer until every procedure table is
# freed. `GD->modules.system` and `GD->modules.user` keep the old records, as
# upstream's dangling pointers do, so a source or typein module reset by `unallocModule` names the old `user` index. MEMORY: the GC frees
# the records. Second thread: the table is emptied without a lock (upstream has none either: this runs at halt), so a thread that looks a
# module up meanwhile finds none.
"Destroy the database's module table: every module is freed and the table is left empty (pl-modul.c)."
function cleanupModules!(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    t = gd.modules
    if !isempty(t.modules)                              # if ( (t=GD->tables.modules) )
        empty!(t.names)                                 # GD->tables.modules = NULL: no name finds a module
        # t->free_symbol = empty_module; destroyHTableWP(t)
        for m in collect(t.modules)
            # (a collected module is not in upstream's table)
            (@atomic m.gc_flags) & MG_DESTROY == 0 && empty_module(gd, ld, m)
        end
        empty!(t.modules)
    end
    cleanupModuleGC(gd)                                 # SYNC: 11.1.0 77c3148da
    return nothing
end

# PORT: pl-modul.c unallocList
# DIVERGES: `m->supers` is a `Vector{Int}` of super module indices, not a list of cells: freeing the cells (`freeHeap` of each, the heap is Julia's)
# is emptying the vector, so the list is no longer readable through `c` afterwards, as upstream's cells are no longer readable. `unallocModule`
# gives the module a new empty vector instead: a reader of another thread may be walking the old one.
"Free the cells of the super list `c`, leaving it empty (pl-modul.c `unallocList`)."
function unallocList(c::Vector{Int})::Nothing
    empty!(c)                                           # for(; c; c=n) { n = c->next; freeHeap(c, sizeof(*c)); }
    return nothing
end

# PORT: pl-modul.c unallocProcedureSymbol
# DIVERGES: the kernel's procedure table is a `Dict` with no `free_symbol` field: the hook is a function of the database, the key
# (`name`, a functor; upstream's `table_key_t`) and the procedure (upstream's `table_value_t`); no debug message.
"The `free_symbol` hook of a module's procedure table: release the procedure `proc` (pl-modul.c `unallocProcedureSymbol`)."
function unallocProcedureSymbol(
    gd::PL_global_data{T}, name, proc::Procedure{T},
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    unallocProcedure!(gd, proc, ld)                     # unallocProcedure(val2ptr(value))
    return nothing
end

# PORT: pl-modul.c markSourceFilesProcedure
# DIVERGES: the bit vector is a `BitVector` indexed from 0 (element `i + 1`).
"Mark the source files `proc` was defined in: its one file, or all when it has several (pl-modul.c)."
function markSourceFilesProcedure(proc::Procedure{T}, v::BitVector)::Nothing where {T}
    no = Int(proc.source_no)

    if (@atomic proc.flags) & PROC_MULTISOURCE == 0 && no < length(v)   # SYNC: 11.1.0 77c3148da
        v[no + 1] = true
    else
        fill!(v, true)
    end
    return nothing
end

# PORT: pl-modul.c unlinkSourceFilesModule
# SYNC: 11.1.0 77c3148da 4f52c2a1c
# DIVERGES: the database and the local data are arguments.
"""
Remove the source-file administration's links to `m`, and release the file `m` was declared in (pl-modul.c). As the files' lists of modules
hold `m`, module GC does not collect modules that are listed by a source file (`source_refs`). A source file may be registered after `high`
was computed; in that case all files are marked.
"""
function unlinkSourceFilesModule(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    high = highSourceFileIndex(gd)
    vec = falses(high + 1)
    for (name, proc) in m.procedures
        if acquireTableProcedure(m, name, proc)
            markSourceFilesProcedure(proc, vec)
            releaseProcedureRef(proc)
        end
    end
    for i in 1:high
        if vec[i + 1]
            sf = acquireIndexSourceFile(gd, i)
            if sf !== nothing
                unlinkSourceFileModule(gd, ld, sf, m)
                releaseSourceFile(gd, ld, sf)
            end
        end
    end
    # files without procedures for m
    for i in 1:high
        (@atomic m.source_refs) > 0 || break
        sf = acquireIndexSourceFile(gd, i)
        if sf !== nothing
            isempty(sf.modules) || unlinkSourceFileModule(gd, ld, sf, m)
            releaseSourceFile(gd, ld, sf)
        end
    end

    if m.file != 0
        sf = gd.files_array[m.file]
        m.file = 0
        releaseSourceFile(gd, ld, sf)
    end
    return nothing
end

# PORT: pl-modul.c AM_LOCAL
# SYNC 11.0.4: 029dff8fd
"Flag of `abolishModule`: abolish thread-local predicates that no other thread or engine uses (pl-modul.c)."
const AM_LOCAL = 0x1
# PORT: pl-modul.c AM_UNPIN
# SYNC 11.0.4: 029dff8fd
"Flag of `abolishModule`: unpin the procedures (pl-modul.c)."
const AM_UNPIN = 0x2

# PORT: pl-modul.c abolishProceduresModule
# SYNC: 11.1.0 534ec274c 4f52c2a1c
# SYNC 11.0.4: 029dff8fd
"Abolish the procedures of `m` as `how` says (`AM_LOCAL`, `AM_UNPIN`; pl-modul.c)."
function abolishProceduresModule(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, how::UInt8
)::Nothing where {T}
    for (name, proc) in m.procedures
        (isVolatileProcedure(proc) || !acquireTableProcedure(m, name, proc)) && continue
        def = proc.definition
        if !(def.module_ == m.index && (def.flags & P_THREAD_LOCAL) != 0)
            how & AM_UNPIN != 0 && unpinProcedure(gd, proc, m)
            abolishProcedure!(gd, ld, proc, m)
        elseif how & AM_LOCAL != 0
            abolishThreadLocalProcedure(gd, ld, proc, m, how & AM_UNPIN != 0)
        end
        releaseProcedureRef(proc)
    end
    return nothing
end

# PORT: pl-modul.c MODULE_RESET_FLAGS
# SYNC: 11.1.0 534ec274c
"The module flags `abolishModule` keeps (pl-modul.c)."
const MODULE_RESET_FLAGS = M_WAITED_FOR

# PORT: pl-modul.c abolishModule
# SYNC: 11.1.0 534ec274c
# DIVERGES: the database and the local data are arguments; no debug message; no `hook` (see `unallocModule`).
"""
    abolishModule(gd, ld, m, how) -> Bool

abolish_module/1 (pl-modul.c): reset the module to the state of a new module.

  - All predicates are abolished. Their clauses are reclaimed by clause GC, and unpinned procedures by procedure GC. Predicates imported
    into other modules become undefined.
  - Exports and local operators are removed.
  - The import modules are reset to `user`.
  - Links from source files are removed.
  - Class and flags are reset.

The module keeps its identity. This is safe while code of the module is running and if clauses of other modules refer to its predicates.
Thread-local predicates are not abolished (see below). `'\$destroy_module'/1` for a temporary module passes `how`: `AM_LOCAL`, also abolish
thread-local predicates that no other thread or engine uses (see `abolishThreadLocalProcedure`), and `AM_UNPIN`, also drop the pins of the
procedures (see `unpinProcedure`; SYNC 11.0.4: 029dff8fd).
"""
function abolishModule(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, how::UInt8
)::Bool where {T}
    unlinkSourceFilesModule(gd, ld, m)                  # before procedure GC may
    abolishProceduresModule(gd, ld, m, how)             # collect the procedures
    _clear_public!(m)                                   # clearHTableWP(m->public)
    clearOperatorsModule(gd, m)

    PL_LOCK(gd, L_MODULE)
    try
        m.line_no = 0
        if sym_key(m.class) != sym_key(mk_sym(T, :temporary))
            m.class = mk_sym(T, :user)
        end
        flags = (m.flags & MODULE_RESET_FLAGS) | M_CHARESCAPE
        if !gd.options.traditional
            flags |= DBLQ_STRING | BQ_CODES | O_RATIONAL_SYNTAX
        end
        m.flags = flags
        m.var_prefix = 0
        rc = setSuperModule(gd.modules, ld, m, MODULE_user(gd))
        m.last_modified = global_generation(gd)
        return rc
    finally
        PL_UNLOCK(gd, L_MODULE)
    end
end

# PORT: pl-modul.c isEmptyModule
# SYNC: 11.1.0 77c3148da
# DIVERGES: no `hook` (see `unallocModule`).
"""
Whether the unpinned module `m` is in the state of a new module, so we can collect it (pl-modul.c). Most of these properties can only be
changed through paths that pin the module. Lingering definitions (see `lingerDefinition`) are not counted in `definitions` and are freed
with the module.
"""
function isEmptyModule(gd::PL_global_data{T}, m::module_t{T})::Bool where {T}
    supers = @atomic :acquire m.supers
    return (@atomic m.definitions) == 0 &&
           isempty(m.procedures) &&
           isempty(m.public_) &&
           !hasOperatorsModule(m) &&
           m.file == 0 &&
           (@atomic m.source_refs) == 0 &&
           m.wait === nothing &&
           (
               sym_key(m.class) == sym_key(mk_sym(T, :user)) ||
               sym_key(m.class) == sym_key(mk_sym(T, :temporary))
           ) &&
           (m.flags & M_SYSTEM) == 0 &&
           length(supers) == 1 &&
           supers[1] == MODULE_user(gd).index
end

# ORIGINAL: upstream's `marking` is one table from a pointer, a module or a definition, to the candidate; here one table for each.
"The marked candidates of module GC by module index, and by lingering definition."
struct module_marking{T}
    modules::Dict{Int, module_candidate{T}}
    definitions::IdDict{Definition{T}, module_candidate{T}}
end

# PORT: pl-modul.c keepVolatileModule
# SYNC: 11.1.0 77c3148da
"Clear MG_DESTROY of the candidate `c` (pl-modul.c)."
function keepVolatileModule(c::Union{Nothing, module_candidate})::Nothing
    c === nothing || (@atomic c.module_.gc_flags &= ~MG_DESTROY)
    return nothing
end

# PORT: pl-modul.c markVolatileModules
# SYNC: 11.1.0 77c3148da
# DIVERGES: walks the live frame records where upstream scans every word of the local stack for a frame, as `markPredicatesInEnvironments!`;
# `fr.context` is read only where FR_CONTEXT says it is set.
"""
Clear MG_DESTROY for the modules that `ld` may use (pl-modul.c): its hazard, its source and typein modules, the context modules of its
frames and the modules of lingering definitions referenced by its frames and predicate references. The hazard must be scanned before the
stack.
"""
function markVolatileModules(
    ld::PL_local_data{T}, marking::module_marking{T}
)::Nothing where {T}
    (@atomic ld.magic) == 0 && return nothing           # thread is exiting

    hazard = @atomic ld.hazard
    hazard === nothing ||
        keepVolatileModule(get(marking.modules, hazard.index, nothing))
    keepVolatileModule(get(marking.modules, ld.modules_source, nothing))
    keepVolatileModule(get(marking.modules, ld.modules_typein, nothing))

    for i in 1:ld.nframes
        fr = ld.frames[i]
        if isFrame(fr)
            (fr.flags & FR_CONTEXT) != 0 &&
                keepVolatileModule(get(marking.modules, fr.context, nothing))
            def = fr.predicate
            is_pointer_like(def) &&
                keepVolatileModule(get(marking.definitions, def::Definition{T}, nothing))
        end
    end

    for_predicate_references(ld) do def
        keepVolatileModule(get(marking.definitions, def, nothing))
    end
    return nothing
end

# PORT: pl-modul.c destroyVolatileModule
# SYNC: 11.1.0 77c3148da
# DIVERGES: the tables, the mutex and the record are Julia's collector's; `GD->modules.generation` is not raised (see `findModule`). The
# record keeps MG_DESTROY for a thread that still holds it; its index is reused from the next collection onwards.
"Unlink `m` and free its resources (pl-modul.c)."
function destroyVolatileModule(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    @assert findModule(gd.modules, m.atom) === m
    delete!(gd.modules.names, m.name)                   # deleteHTableWP(GD->tables.modules, m->name)
    deleteHTable(
        gd.modules.order, _uncounted_atom_word!(gd.atoms, gd.atom_symbols, m.atom, ld)
    )

    @assert isempty(m.procedures)                       # so no procedure candidates
    empty!(m.operators)                                 # only cleared entries
    m.operator_names = nothing
    @atomic :release m.supers = Int[]                   # unallocList(m->supers)
    if m.lingering !== nothing
        freeLingeringDefinitions(gd, m.lingering, ld)
        m.lingering = nothing
    end
    @atomic gd.modules.gc_sync.statistics_modules -= 1
    PL_unregister_atom(ld, m.atom)                      # taken by createModule!

    push!(gd.modules.gc.modules_pending, m.index)
    return nothing
end

# PORT: pl-modul.c keepReferencedModule
# SYNC: 11.1.0 77c3148da
# SYNC 11.0.4: d6b2849fc
"""
After setting MG_DESTROY, check that no counted reference exists (pl-modul.c). This pairs with `protectModule`, which increments the
references before checking MG_DESTROY. We also keep the module if a clause still uses one of its lingering definitions. If we keep it, clear
MG_DESTROY.
"""
function keepReferencedModule(m::module_t)::Bool
    if (@atomic m.gc_references) > 0 || hasReferencedLingeringDefinition(m)
        @atomic m.gc_flags &= ~MG_DESTROY
        return true
    end

    return false
end

# PORT: pl-modul.c collectVolatileModules
# SYNC: 11.1.0 77c3148da
# DIVERGES: the database and the local data are arguments. The engines the host made share a thread record, so they are asked too
# (`_host_engines`, as in `collectFunctors`). No debug message.
"""
    collectVolatileModules(gd, ld) -> Int

Collect the modules that are empty and unreferenced (pl-modul.c). Called from `pl_garbage_collect_clauses!` after procedure GC while
holding `clauses_cgc_active`. Returns the number of collected modules.

Candidates that are pinned or have definitions are dropped. If the last definition is freed, the module becomes a candidate again (see
`unallocDefinition!`). (*) If another thread freed it after we checked, that thread saw MG_CANDIDATE, so we re-add the module. Candidates
that are not empty for other reasons can only become empty using abolish_module/1, which makes them a candidate again. Candidates that are
referenced are kept.

(**) A thread may have added a procedure or definition to the module after we tested `isEmptyModule` and before we set MG_DESTROY, while
holding a hazard or reference that it released before we checked them. For example, a meta-call creates an undefined procedure and assertz/1
adds a clause. Its update precedes its release, so we see it by testing again after marking. Updates by threads that still hold a hazard or
reference clear MG_DESTROY.
"""
function collectVolatileModules(gd::PL_global_data{T}, ld::PL_local_data{T})::Int where {T}
    sync = gd.modules.gc_sync
    gc = gd.modules.gc
    collected = 0
    keep = nothing
    keep_tail = nothing
    marked = module_candidate{T}[]

    @atomic sync.modules_destroyed = 0
    ((@atomic gc.modules_candidates) === nothing || !moduleGCEnabled(sync)) && return 0

    lock(sync.modules_mutex)
    try
        @atomic sync.modules_created = 0
        if !isempty(gc.modules_pending)                 # make pending available
            lock(gc.modules_free_mutex)
            try
                append!(gc.modules_free, gc.modules_pending)
            finally
                unlock(gc.modules_free_mutex)
            end
            empty!(gc.modules_pending)
        end

        marking = module_marking{T}(
            Dict{Int, module_candidate{T}}(), IdDict{Definition{T}, module_candidate{T}}()
        )
        c = takeModuleCandidates(gc)
        while c !== nothing
            m = c.module_
            next = c.next
            flags = @atomic m.gc_flags

            if flags & MG_PINNED == 0 &&
                (@atomic m.gc_references) == 0 &&
                isEmptyModule(gd, m) &&
                (@atomicreplace m.gc_flags flags => flags | MG_DESTROY).success &&
                !keepReferencedModule(m)
                marking.modules[m.index] = c
                l = m.lingering
                while l !== nothing
                    marking.definitions[l.value] = c
                    l = l.next
                end
                push!(marked, c)
            else
                flags = @atomic m.gc_flags
                if (
                    flags & MG_PINNED != 0 || (@atomic m.definitions) > 0 ||
                    !isEmptyModule(gd, m)
                ) && (@atomicreplace m.gc_flags flags => flags & ~MG_CANDIDATE).success
                    # pinned or not empty
                    isEmptyModule(gd, m) && moduleGCCandidate(gd, m)    # last definition was freed (*)
                else
                    keep_tail === nothing && (keep_tail = c)
                    c.next = keep
                    keep = c
                end
            end
            c = next
        end

        if !isempty(marked)
            Threads.atomic_fence()                      # MEMORY_BARRIER()
            markVolatileModules(ld, marking)
            forThreadLocalDataUnsuspended(ld, markVolatileModules, marking)
            for e in _host_engines(gd)                  # see DIVERGES
                markVolatileModules(e, marking)
            end

            for c in Iterators.reverse(marked)          # upstream's list has the last one first
                m = c.module_
                if (@atomic m.gc_flags) & MG_DESTROY != 0 && isEmptyModule(gd, m)   # see (**)
                    destroyVolatileModule(gd, ld, m)
                    collected += 1
                else
                    @atomic m.gc_flags &= ~MG_DESTROY
                    keep_tail === nothing && (keep_tail = c)
                    c.next = keep
                    keep = c
                end
            end
        end

        keep === nothing || pushModuleCandidates(gc, keep, keep_tail::module_candidate{T})

        sync.modules_collected += collected
    finally
        unlock(sync.modules_mutex)
    end

    return collected
end

# PORT: pl-modul.c cleanupModuleGC
# SYNC: 11.1.0 77c3148da
"Called by `cleanupModules!` at halt: drop the candidates and the free lists (pl-modul.c)."
function cleanupModuleGC(gd::PL_global_data)::Nothing
    gc = gd.modules.gc
    takeModuleCandidates(gc)
    empty!(gc.modules_pending)
    empty!(gc.modules_free)
    return nothing
end

# ORIGINAL: `GD->statistics.modules` (SYNC: 11.1.0 77c3148da: counted as upstream, in `createModule!` and `destroyVolatileModule`).
"The number of modules of the database that are not freed."
_statistics_modules(gd::PL_global_data)::Int = @atomic gd.modules.gc_sync.statistics_modules

# PORT: pl-modul.c newModuleEnum
# DIVERGES: the state is a record of `ld.module_enums` and the result its index (`alloc_foreign_state!`), where upstream `malloc`s
# it and returns NULL when it cannot (`PL_no_memory()` in the caller: not reachable here); the first `advanceModuleEnum` makes `tenum`.
"A state for an enumeration of the module table, `flags` `MENUM_TEMP` or 0: its index in the pool (pl-modul.c)."
function newModuleEnum(ld::PL_local_data, flags::Int)::Int
    pool = ld.module_enums
    k = alloc_foreign_state!(pool)                      # malloc(sizeof(*en)); newTableEnumWP(GD->tables.modules)
    en = pool.states[k]
    en.tenum = nothing
    en.gc_ref = 0                                       # en->gc_ref = NULL
    en.flags = flags
    return k
end

# PORT: pl-modul.c advanceModuleEnum
# DIVERGES: the table walked is `module_table.order`, whose values are module indices; a record whose name is
# not mapped back to its index is a collected module (`destroyVolatileModule` took the name out) and is not in the table, as upstream's
# deleted entry is not enumerated.
# SYNC: 11.1.0 77c3148da
"The next module of the table, or `nothing`; a temporary one only with `MENUM_TEMP`; one that is not permanent is referenced (pl-modul.c)."
function advanceModuleEnum(
    gd::PL_global_data{T}, ld::PL_local_data{T}, en::module_enum
)::Union{Nothing, module_t{T}} where {T}
    table = gd.modules
    temporary = sym_key(mk_sym(T, :temporary))
    en.tenum === nothing && (en.tenum = newTableEnum(table.order))
    tenum = en.tenum::TableEnum{Nothing, Nothing}
    PL_LOCK(gd, L_MODULE)
    try
        while true
            i = 0                                       # advanceTableEnum(en->tenum, NULL, &v)
            while i == 0
                found, _, v = advanceTableEnum(tenum)
                found || break
                c = table.modules[Int(v)]
                get(table.names, c.name, nothing) === c && (i = c.index)
            end
            i == 0 && return nothing                    # m = NULL
            m = table.modules[i]

            sym_key(m.class) == temporary && (en.flags & MENUM_TEMP) == 0 && continue
            # see module GC
            if !isPermanentModule(m)
                @atomic m.gc_references += UInt32(1)
                if (@atomic m.gc_flags) & MG_DESTROY != 0
                    @atomic m.gc_references -= UInt32(1)
                    continue
                end
                en.gc_ref != 0 && releaseModuleRef(table.modules[en.gc_ref])
                en.gc_ref = m.index
            end
            return m
        end
    finally
        PL_UNLOCK(gd, L_MODULE)
    end
end

# PORT: pl-modul.c freeModuleEnum
# DIVERGES: the state goes back to the pool of `ld` (`free_foreign_state!`), where upstream frees the table enumeration and `en`. As upstream,
# the module is released without `L_MODULE` here.
"Release the module an enumeration holds and give its state at index `k` back (pl-modul.c)."
function freeModuleEnum(
    gd::PL_global_data{T}, ld::PL_local_data{T}, k::Int
)::Nothing where {T}
    pool = ld.module_enums
    en = pool.states[k]
    if en.gc_ref != 0
        releaseModuleRef(gd.modules.modules[en.gc_ref])
        en.gc_ref = 0
    end
    freeTableEnum(en.tenum)                             # freeTableEnum(en->tenum)
    en.tenum = nothing
    free_foreign_state!(pool, k)                        # free(en)
    return nothing
end

# PORT: pl-modul.c destroyTemporaryModule
# SYNC: 11.1.0 77c3148da
"""
    destroyTemporaryModule(gd, ld, m) -> Bool

`'\$destroy_module'/1`, which is used by in_temporary_module/3 (pl-modul.c). It abolishes the module (see `abolishModule`) and leaves it to
procedure and module GC to reclaim the procedures and the module when they are no longer referenced.

A temporary module and its procedures are pinned as usual while the module is used, e.g., while loading code into it. If the module was a
new or unpinned module when it became temporary (MG_TEMPORARY, see set_module/1), references to it are counted as if it is not pinned and
destroying it drops the pins of the module and its procedures. This assumes that, after it is destroyed, the module is no longer used
through a pointer obtained by a path that pins it. Pins after destroying the module are permanent. Clauses that refer to the module hold a
counted reference (see acquireClauseModule()).
"""
function destroyTemporaryModule(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Bool where {T}
    soft = (@atomic m.gc_flags) & MG_TEMPORARY != 0
    rc = abolishModule(gd, ld, m, soft ? AM_LOCAL | AM_UNPIN : AM_LOCAL)

    if soft
        @atomic m.gc_flags &= ~(MG_PINNED | MG_TEMPORARY)
        moduleGCCandidate(gd, m)
        destroyedTemporaryModule(gd, ld)
    end

    return rc
end

# PORT: pl-modul.c destroy_module as pl_destroy_module1_va
# (PRED_IMPL("\$destroy_module", 1, destroy_module, 0))
"`'\$destroy_module'(+Module)`: destroy a temporary module; no module of that name succeeds (pl-modul.c)."
function pl_destroy_module1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    name = PL_get_atom_ex(ld, PL__t0)
    name === nothing && return FFALSE

    m = acquireModule(gd, name)
    if m !== nothing
        if sym_key(m.class) == sym_key(mk_sym(T, :temporary))
            rc = destroyTemporaryModule(gd, ld, m)

            releaseModule(gd, ld, m)
            return rc ? FTRUE : FFALSE
        else
            releaseModule(gd, ld, m)
            return if PL_error(
                ld, "", 0, "module is not temporary", ERR_PERMISSION, mk_sym(T, :destroy),
                mk_sym(T, :module), PL__t0
            )
                FTRUE
            else
                FFALSE
            end
        end
    end

    return FTRUE                                        # non-existing
end

# PORT: pl-modul.c abolish_module as pl_abolish_module1_va
# SYNC: 11.1.0 534ec274c
# (PRED_IMPL("\$abolish_module", 1, abolish_module, 0))
"`'\$abolish_module'(+Module)`: abolish a module (see `abolishModule`); does nothing if the module does not exist (pl-modul.c)."
function pl_abolish_module1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    name = PL_get_atom_ex(ld, PL__t0)
    name === nothing && return FFALSE

    m, ref = acquireModuleRef(gd, name)
    m === nothing && return FTRUE
    if sym_key(name) == sym_key(mk_sym(T, :user)) ||
        sym_key(name) == sym_key(mk_sym(T, :system)) ||
        (m.flags & M_SYSTEM) != 0 ||
        sym_key(m.class) == sym_key(mk_sym(T, :system))
        releaseModuleRef(ref)
        PL_error(
            ld, "abolish_module", 1, "system module", ERR_PERMISSION, mk_sym(T, :abolish),
            mk_sym(T, :module), PL__t0
        )
        return FFALSE
    end

    rc = abolishModule(gd, ld, m, 0x00)
    moduleGCCandidate(gd, m)
    releaseModuleRef(ref)

    return rc ? FTRUE : FFALSE
end

# PORT: pl-util.c text_summary as _text_summary
# (pl-util.c:63 at the pin 18168e62; pl-util.c is this file's second UPSTREAM header: its other rows are in src/pl-proc.jl)
# DIVERGES: the result is a Julia `String` of `s`'s characters (upstream returns a `BUF_STACK` buffer of UTF-8, `s` itself when it
# is ISO-Latin-1 ASCII; here a fresh `String` either way); the quoting argument `q` is a `Char` or `nothing` (upstream's `char`, 0 for
# none; `string_summary` passes `"`); `maxlen` is an `Int`, upstream's is unsigned (so a `maxlen` below 6 would wrap there; the
# callers pass 30, 50 and 100). MEMORY: a fresh `String` per call, upstream's buffer is
# reused by the next call; a second thread has its own and no GC moves it.
"`s` itself when it is ASCII and shorter than `maxlen` (and `q` is none); else `q`, its first characters, `...`, its last three and `q` (pl-util.c)."
function _text_summary(
    s::AbstractString, maxlen::Int, q::Union{Char, Nothing}=nothing
)::String
    chars = collect(s)
    n = length(chars)
    if n < maxlen && q === nothing && all(c -> UInt32(c) < 0x80, chars)
        return String(chars)
    end
    io = IOBuffer()
    if q !== nothing
        maxlen -= 2                                     # if ( q ) { maxlen -= 2;
        print(io, q)                                    #            addBuffer(b, q, char); }
    end
    i = 0
    while i < n
        print(io, chars[i + 1])
        if i == maxlen - 6
            print(io, "...")
            i = n - 4
            maxlen = typemax(Int)                       # make sure not to trap again
        end
        i += 1
    end
    q === nothing || print(io, q)                       # if ( q ) addBuffer(b, q, char)
    return String(take!(io))
end

# ORIGINAL: the text of an atom where upstream prints `stringAtom(a)` or `PL_atom_chars(a)` in a message with `%s`. A blob without a text
# is `<blob>`, as `atom_summary` has it: upstream prints the bytes of the blob's data up to the first 0, which no answer can depend on.
"The text of the atom `a` for a message: `<blob>` for a blob without a text."
_message_text(a::T) where {T} = (is_blob(a) ? "<blob>" : sym_text(a))::String

# PORT: pl-util.c atom_summary
# (pl-util.c:105 at the pin 18168e62)
# DIVERGES: the atom is a term `name` (upstream's `atom_t`): a text atom (and SWI-7's `[]`, whose text is `[]`) is summarised by
# `_text_summary`; a blob that has no text is `<blob>`, as upstream's `get_atom_text` failing and `!isNil(name)`. The result is a
# `String` (upstream's `const char *` into a `BUF_STACK` buffer). MEMORY: as `_text_summary`.
"The text of atom `name` for a message, at most about `maxlen` characters: `[]` for SWI-7's nil, `<blob>` for a blob without text (pl-util.c)."
function atom_summary(name::T, maxlen::Int)::String where {T}
    is_blob(name) && return "<blob>"                    # !get_atom_text(): `if ( isNil(name) ) return "[]"; return "<blob>"`
    return _text_summary(sym_text(name), maxlen)        # `[]` has the text "[]": the same answer as upstream's isNil branch
end

# PORT: pl-util.c string_summary
# (pl-util.c:120 at the pin 18168e62)
# DIVERGES: the string is a term `str` (upstream's `word string` of a string): `nothing` where upstream returns NULL (`get_string_text()`
# fails: it is not a string); the result is a `String` (upstream's `const char *` into a `BUF_STACK` buffer). MEMORY: as `_text_summary`.
"The text of the string `str` quoted with `\"` for a message, at most about `maxlen` characters; `nothing` when it is no string (pl-util.c)."
function string_summary(str::T, maxlen::Int)::Union{Nothing, String} where {T}
    isString(str) || return nothing                     # !get_string_text(string, &txt)
    return _text_summary(string_value(str), maxlen, '"')
end

# PORT: pl-modul.c declareModule
# DIVERGES: `class` and `super` are atoms, or `nothing` for NULL_ATOM (`'$declare_module'/6` gets atoms with `PL_get_atom_ex`; pl-qlf.c `loadPart` passes NULL_ATOM for both and the module keeps its class and its supers); the module's file is the source file's INDEX (0: none); the
# procedures are walked in the order of the module's table (Julia's), where upstream's follows its hash table (D-0149 item 1); the
# procedures are abolished by `abolishProcedure!` (pl-proc.jl; PR1), as upstream's `abolishProcedure(proc, module)` (pl-modul.c:1338),
# its result ignored there too; the warning `declare_module(M, abolish(PIs))` below names those that had clauses.
"""
    declareModule(gd, ld, name, class, super, sf, line, allow_newfile) -> Bool

Declare `name` a module of class `class`, defined in the source file `sf` at `line` (pl-modul.c): the module becomes the source module; one
already loaded from another file is a `permission_error(redefine, module, name)` unless `allow_newfile`; the public table is cleared
and the procedures it has are abolished; `super` becomes its one super module.
"""
function declareModule(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, class::Union{Nothing, T},
    super::Union{Nothing, T}, sf::SourceFile{T}, line::Int, allow_newfile::Bool
)::Bool where {T}
    module_ = lookupModule(gd, name)
    tmp = rdef = rtail = 0
    rc = true

    oldfile = 0                                         # (the other file, when that is an error)
    PL_LOCK(gd, L_MODULE)                               # pl-modul.c:1295-1346
    try
        if class !== nothing                                # if ( class )
            module_.class = class
        end

        if !allow_newfile && module_.file != 0 && module_.file != sf.index
            oldfile = module_.file
        else
            if module_.file != sf.index
                module_.file = sf.index
                addModuleSourceFile(sf, module_)
            end
            module_.line_no = line
            ld.modules_source = module_.index

            if sf.reload !== nothing
                registerReloadModule(sf, module_)
            else
                for (pname, proc) in module_.procedures
                    # SYNC: 11.1.0 ff01f74d8
                    (
                        isVolatileProcedure(proc) ||
                        !acquireTableProcedure(module_, pname, proc)
                    ) && continue
                    def = proc.definition

                    if (def.flags & (P_DYNAMIC | P_MULTIFILE | P_FOREIGN)) == 0
                        if def.module_ == module_.index &&
                            hasClausesDefinition(gd, def) !== nothing
                            if rdef == 0
                                rdef = PL_new_term_ref(ld)
                                rtail = PL_copy_term_ref(ld, rdef)
                                tmp = PL_new_term_ref(ld)
                            end

                            PL_unify_list(ld, rtail, tmp, rtail)
                            unify_definition(
                                gd, ld, MODULE_user(gd), tmp, def, 0, GP_NAMEARITY
                            )
                        end
                        abolishProcedure!(gd, ld, proc, module_)
                    end
                    releaseProcedureRef(proc)
                end
                _clear_public!(module_)                         # clearHTableWP(module->public)
            end
            if super !== nothing                                # if ( super )
                smod = _lookupModule!(                          # `L_MODULE` is held
                    gd.modules, gd.code_data, super, gd.options.traditional, gd.atoms,
                    gd.atom_symbols
                )
                rc = setSuperModule(gd.modules, ld, module_, smod)
            end
        end
    finally
        PL_UNLOCK(gd, L_MODULE)
    end
    if oldfile != 0
        obj = PL_new_term_ref(ld)
        PL_put_atom(ld, obj, name)
        msg = "Already loaded from " * atom_summary(gd.files_array[oldfile].name, 100)
        return PL_error(
            ld, "module", 2, msg, ERR_PERMISSION, mk_sym(T, :redefine), mk_sym(T, :module),
            obj
        )
    end

    if rdef != 0
        PL_unify_nil(ld, rtail) || return false

        if rc
            rc = printMessage(
                ld, :warning,
                _message_term(
                    ld,
                    :declare_module,
                    _err_atom(ld, name),
                    _message_term(ld, :abolish, rdef)
                )
            )
        end
    end

    return rc
end

# PORT: pl-modul.c declare_module as pl_declare_module6_va
# (PRED_IMPL("\$declare_module", 6, declare_module, 0))
"`'\$declare_module'(+Module, +Class, +Super, +File, +Line, +Redefine)`: start a new (source-)module (pl-modul.c)."
function pl_declare_module6_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3, A4, A5, A6 = PL__t0,
    PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4,
    PL__t0 + 5

    mname = PL_get_atom_ex(ld, A1)
    mname === nothing && return FFALSE
    cname = PL_get_atom_ex(ld, A2)
    cname === nothing && return FFALSE
    sname = PL_get_atom_ex(ld, A3)
    sname === nothing && return FFALSE
    fname = PL_get_atom_ex(ld, A4)
    fname === nothing && return FFALSE
    line_no = PL_get_integer_ex(ld, A5)
    line_no === nothing && return FFALSE
    rdef = PL_get_stdbool_ex(ld, A6)
    rdef === nothing && return FFALSE

    sf = lookupSourceFile(gd, fname, true)::SourceFile{T}
    return declareModule(gd, ld, mname, cname, sname, sf, line_no, rdef) ? FTRUE : FFALSE
end

"`sizeof(struct module)` on a 64-bit build (pl-incl.h): 144 (SYNC: 11.1.0 77c3148da)."
const SIZEOF_MODULE = 144
# PORT: pl-incl.h PROCEDUREHASHSIZE
"The places the procedure table of modules `user` and `system` is made with (pl-incl.h)."
const PROCEDUREHASHSIZE = 1024
# PORT: pl-incl.h MODULEPROCEDUREHASHSIZE
"The places the procedure table of any other module is made with (pl-incl.h)."
const MODULEPROCEDUREHASHSIZE = 16
# PORT: pl-incl.h PUBLICHASHSIZE
"The places the export table of a module is made with (pl-incl.h)."
const PUBLICHASHSIZE = 8

# PORT: pl-table.h sizeofTableWP as _sizeof_tableWP
# (os/pl-table.c sizeofTable)
# DIVERGES: upstream's is `sizeof(struct table) + sizeof(struct kvs) + ht->kvs->len * sizeof(struct symbol)`. Our tables have no `kvs->len`: it is
# computed from the `n` entries and the size `len` the table was made with. `htable_resize` (os/pl-table.c:260-300) is called when
# a key finds no free place and multiplies a table at least half full by four; swipl 10.1.20 keeps 16 places for 16
# procedures and has 64 for 17, 256 for 65. A big table may grow a little earlier there (more than `10 + len/4` probes).
"The bytes a hash table of `n` entries takes that was made with `len` places (pl-table.h)."
function _sizeof_tableWP(n::Int, len::Int)::Int
    while n > len
        len <<= 2
    end
    return SIZEOF_TABLE + SIZEOF_KVS + len * SIZEOF_SYMBOL
end

# PORT: pl-modul.c sizeof_module
# DIVERGES: the numbers are upstream's `sizeof`s on a 64-bit build, not this kernel's struct sizes (as `SIZEOF_PROC`); the database and the
# local data are arguments. An empty operator table is upstream's NULL (`newOperatorTable(8)` with the first operator).
"The size in bytes of module `m` and what it defines (pl-modul.c)."
function sizeof_module(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Int where {T}
    size = SIZEOF_MODULE

    named = m.index == MODULE_user(gd).index || m.index == MODULE_system(gd).index
    size += _sizeof_tableWP(length(m.public_), PUBLICHASHSIZE)
    size += _sizeof_tableWP(
        length(m.procedures), named ? PROCEDUREHASHSIZE : MODULEPROCEDUREHASHSIZE
    )
    if length(m.operators) != 0
        size += _sizeof_tableWP(
            length(m.operators), m.index == MODULE_system(gd).index ? 128 : 8
        )
    end

    for (name, proc) in m.procedures
        size += SIZEOF_PROC - SIZEOF_DEFINITION             # sizeof(*proc)
        # SYNC: 11.1.0 ff01f74d8
        (isVolatileProcedure(proc) || !acquireTableProcedure(m, name, proc)) && continue
        def = proc.definition

        if def.module_ == m.index && (def.flags & P_FOREIGN) == 0
            size += sizeof_predicate(getProcDefinition(gd, ld, proc))
        end
        releaseProcedureRef(proc)
    end

    return size
end

# PORT: pl-modul.c $module_property as pl_module_property2_va
# (PRED_IMPL("$module_property", 2, module_property, 0))
# DIVERGES: `exports(L)` lists the public table in the order added. `program_size(_)` is
# `m.code_size`, and `program_space(_)` the limit `set_module/1` stored (fails without one), as upstream. `file(_)` is the module's source file's name.
"`'\$module_property'(+Module, ?Property)`: a property of an existing module, deterministically (pl-modul.c)."
function pl_module_property2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1
    a = PL_new_term_ref(ld)

    m = get_module(gd, ld, A1, false)
    m === nothing && return FFALSE

    na = PL_get_name_arity(ld, A2)
    if na === nothing || na[2] != 1
        return PL_error(ld, ERR_TYPE, mk_sym(T, :module_property), A2) ? FTRUE : FFALSE
    end
    pname = na[1]

    _PL_get_arg(ld, 1, A2, a)

    if sym_key(pname) == sym_key(mk_sym(T, :line_count))
        m.line_no > 0 || return FFALSE
        return PL_unify_integer(ld, a, m.line_no) ? FTRUE : FFALSE
    elseif sym_key(pname) == sym_key(mk_sym(T, :file))
        m.file != 0 || return FFALSE
        return PL_unify_atom(ld, a, gd.files_array[m.file].name) ? FTRUE : FFALSE
    elseif sym_key(pname) == sym_key(mk_sym(T, :exports))
        return unify_export_list(ld, a, m) ? FTRUE : FFALSE
    elseif sym_key(pname) == sym_key(mk_sym(T, :class))
        return PL_unify_atom(ld, a, m.class) ? FTRUE : FFALSE
    elseif sym_key(pname) == sym_key(mk_sym(T, :size))
        return PL_unify_int64(ld, a, sizeof_module(gd, ld, m)) ? FTRUE : FFALSE
    elseif sym_key(pname) == sym_key(mk_sym(T, :program_size))
        return PL_unify_int64(ld, a, m.code_size) ? FTRUE : FFALSE
    elseif sym_key(pname) == sym_key(mk_sym(T, :last_modified_generation))
        return PL_unify_int64(ld, a, Int(m.last_modified)) ? FTRUE : FFALSE
    elseif sym_key(pname) == sym_key(mk_sym(T, :program_space))
        m.code_limit != 0 || return FFALSE
        return PL_unify_int64(ld, a, m.code_limit) ? FTRUE : FFALSE
    else
        return PL_error(ld, ERR_DOMAIN, mk_sym(T, :module_property), A2) ? FTRUE : FFALSE
    end
end

# PORT: pl-modul.c strip_module as pl_strip_module3_va
# (PRED_IMPL("strip_module", 3, strip_module, PL_FA_TRANSPARENT), pl-modul.c:1077-1089 at the pin:
#     if ( (plain = PL_new_term_ref()) &&
#          PL_strip_module(A1, &m, plain) &&
#          PL_unify_atom(A2, m->name) &&
#          PL_unify(A3, plain) )
#       succeed;
#     fail;                                                                      MOD2)
# DIVERGES: the module is an index into `gd`'s table (0 for upstream's NULL `m`).
"`strip_module(+Term, -Module, -Plain)`: `Term`'s atom qualifiers off, the module they or the context name (pl-modul.c)."
function pl_strip_module3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    plain = PL_new_term_ref(ld)
    ok, m = PL_strip_module(gd, ld, A1, 0, plain)  # Module m = NULL; PL_strip_module(A1, &m, plain)
    ok || return FFALSE
    return if PL_unify_atom(ld, A2, gd.modules[m].atom) && PL_unify(ld, A3, plain)
        FTRUE
    else
        FFALSE
    end
end

# PORT: pl-modul.c pl_context_module
# (FRG("context_module", 1, pl_context_module, META), pl-ext.c:161; pl-modul.c:1613-1617 at the pin:
#     return PL_unify_atom(module, contextModule(environment_frame)->name);       MOD2)
# DIVERGES: the database is the query's (`_query_gd`); the module an index into its table.
"`context_module(-Module)`: the context module of the calling frame (pl-modul.c); `context_module/1` is transparent."
function pl_context_module(ld::PL_local_data{T}, module_::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    m = contextModule(gd, ld, ld.environment_frame)
    return PL_unify_atom(ld, module_, gd.modules[m].atom) ? FTRUE : FFALSE
end

# PORT: pl-modul.c BeginPredDefs as PL_predicates_from_module
# DIVERGES: the entries of the predicates the kernel has ported, in upstream's order (MOD1: the table, the
# supers, the source and typein modules, `'$module_property'/2`); `PRED_DEF` ors in `PL_FA_VARARGS`.
# Since MOD2 `strip_module/3`, since MOD5a `'$def_modules'/2`, `import/1`, `'$import'/2`, `export/1` and
# `'$undefined_export'/2`, since MOD5b `'$declare_module'/6` and `'$destroy_module'/1`, since MOD6 the non-deterministic
# `import_module/2` and `'$current_module'/2`.
"pl-modul.c's registration table (`BeginPredDefs(module)`): the ported entries."
const PL_predicates_from_module = (
    PL_extension(
        "import_module", 2, pl_import_module2_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension(
        "\$def_modules", 2, pl_def_modules2_va, PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension("\$declare_module", 6, pl_declare_module6_va, PL_FA_VARARGS),
    PL_extension("add_import_module", 3, pl_add_import_module3_va, PL_FA_VARARGS),
    PL_extension("delete_import_module", 2, pl_delete_import_module2_va, PL_FA_VARARGS),
    PL_extension("set_module", 1, pl_set_module1_va, PL_FA_TRANSPARENT | PL_FA_VARARGS),
    PL_extension(
        "\$current_module", 2, pl_current_module2_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("\$module_property", 2, pl_module_property2_va, PL_FA_VARARGS),
    PL_extension("strip_module", 3, pl_strip_module3_va, PL_FA_TRANSPARENT | PL_FA_VARARGS),
    PL_extension("import", 1, pl_import1_va, PL_FA_TRANSPARENT | PL_FA_VARARGS),
    PL_extension("\$import", 2, pl_import2_va, PL_FA_TRANSPARENT | PL_FA_VARARGS),
    PL_extension("export", 1, pl_export1_va, PL_FA_TRANSPARENT | PL_FA_VARARGS),
    PL_extension("\$undefined_export", 2, pl_undefined_export2_va, PL_FA_VARARGS),
    PL_extension("\$destroy_module", 1, pl_destroy_module1_va, PL_FA_VARARGS),
    PL_extension("\$abolish_module", 1, pl_abolish_module1_va, PL_FA_VARARGS),
    PL_extension(
        "\$current_source_module", 1, pl_current_source_module1_va, PL_FA_VARARGS
    ),
    PL_extension("\$set_source_module", 1, pl_set_source_module1_va, PL_FA_VARARGS),
    PL_extension(
        "\$current_typein_module", 1, pl_current_typein_module1_va, PL_FA_VARARGS
    ),
    PL_extension("\$set_typein_module", 1, pl_set_typein_module1_va, PL_FA_VARARGS)
)
