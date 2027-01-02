# UPSTREAM: swipl-devel src/pl-srcfile.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  2014-2026, VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-srcfile.c: c6087acb already the kernel behaviour (commit 4).
# SOURCE FILES (R1f): the administration consulting a file keeps — the source-file record of each
# loaded file (`lookupSourceFile`, numbered as upstream numbers them), the procedures a file defines
# (`addProcedureSourceFile`), adding a clause on behalf of a file (`assertProcedureSource`), the
# start and end of a consult (`startConsult`, `endConsult`) and a predicate attribute set from a
# file (`setAttrProcedureSource`). Since R2 LB6a the RELOAD half is here: the reload context (`startReconsultFile`,
# `reloadContext`), the clause matching (`find_clause`, `keep_clause`, `equal_clause`, ...), the reload arms of
# `assertProcedureSource`, `setAttrProcedureSource` and `setMetapredicateSource`, and the fixes applied at the end
# (`fix_attributes`, `fix_metapredicate`, `fix_det`, `fix_ssu`, `check_ssu`). Since PORT-D1 `startConsult` starts a reload for
# a second consult and `endConsult` ends it (`endReconsult` with `delete_old_predicates`, `delete_pending_clauses`,
# `end_reconsult_proc`, `fix_module`, `registerReloadModule`, and `reconsultFinalizePredicate` in pl-proc.jl). Since R2 LB2 the
# `$source_file…`/`$start_consult`/`$end_consult` predicates are here (below). Since S13DIVQLF the last reference to an empty file destroys it.
# THREADS: upstream brackets each walk over a predicate's clauses with `acquire_def(def)`/`release_def(def)`, which keeps the clause collector from
# freeing a clause the walk is at. A walk here has the pair when it reads what a clause refers to or hands the clause out (see `acquire_def`).

# PORT: pl-srcfile.c GEN_RELOAD
# (pl-srcfile.c:894-898: `#define GEN_RELOAD (GEN_MAX-PL_thread_self())`, the threaded build's)
# DIVERGES: a function, the thread the macro reads from `LD` is that of the argument `ld`.
"The magic generation a file the thread of `ld` reloads marks the clauses it may replace with (pl-srcfile.c `GEN_RELOAD`)."
GEN_RELOAD(ld::PL_local_data)::gen_t = GEN_MAX - gen_t(PL_thread_self(ld))

# PORT: pl-srcfile.c putSourceFileArray as putSourceFileArray!
# DIVERGES: the array is a vector that grows by one (upstream's blocks of doubling size, allocated under `PL_LOCK(L_MISC)`), so a store at
# `where == length + 1` appends; `NULL` cannot be stored in a `Vector{SourceFile}`: a store of `nothing` leaves the record that sits in the
# slot, and a slot whose record's magic is not `SF_MAGIC` is a NULL slot (`indexToSourceFile`, `registerSourceFile!`: `destroySourceFile!`
# has set the magic to `SF_MAGIC_DESTROYING` before it stores `nothing`, as upstream marks the file first). Second thread and GC: the table
# is a `module_blocks`, so a reader (`indexToSourceFile`, no lock, as upstream) never meets a vector that moves; its writers hold
# `L_SRCFILE` (`lookupSourceFile`), and GC keeps a record alive for as long as the table holds it.
"Store `sf` (`nothing`: clear the slot) at index `where` of the database's file table (pl-srcfile.c)."
function putSourceFileArray!(
    gd::PL_global_data{T}, where::Integer, sf::Union{Nothing, SourceFile{T}}
)::Nothing where {T}
    sf === nothing && return nothing
    if where == length(gd.files_array) + 1
        push!(gd.files_array, sf)
    else
        gd.files_array[where] = sf
    end
    return nothing
end

# PORT: pl-srcfile.c registerSourceFile as registerSourceFile!
# DIVERGES: the files are a vector; a slot is free when its record's magic is not `SF_MAGIC` (a destroyed file, see `putSourceFileArray!`)
# and the vector is searched from `no_hole_before` as upstream searches its blocks; with no file destroyed the first free index is the
# next one. The blocks of upstream's array are one vector, so `upto` is `highest` (`length + 1`) and the append index is computed from the length.
"Give `sf` the first free index of the database's file table and enter it there (pl-srcfile.c)."
function registerSourceFile!(gd::PL_global_data{T}, sf::SourceFile{T})::Nothing where {T}
    gd.files_no_hole_before == 0 && (gd.files_no_hole_before = 1)
    index = gd.files_no_hole_before
    upto = highSourceFileIndex(gd)
    while index < upto
        if gd.files_array[index].magic != SF_MAGIC   # b[index] == NULL
            sf.index = index
            gd.files_array[index] = sf
            gd.files_no_hole_before = index + 1
            return nothing
        end
        index += 1
    end
    index = upto                                    # no hole: the first index past the last file
    gd.files_no_hole_before = index + 1
    sf.index = index
    putSourceFileArray!(gd, index, sf)
    return nothing
end

# PORT: pl-srcfile.c indexToSourceFile
# DIVERGES: a slot whose record's magic is not `SF_MAGIC` (a destroyed file) is a NULL slot: `nothing`.
"The source file with index `index`, or `nothing` (pl-srcfile.c)."
function indexToSourceFile(
    gd::PL_global_data{T}, index::Integer
)::Union{Nothing, SourceFile{T}} where {T}
    (index > 0 && index <= length(gd.files_array)) || return nothing
    sf = gd.files_array[index]
    return sf.magic == SF_MAGIC ? sf : nothing
end

# PORT: pl-srcfile.c lookupSourceFile_unlocked
# DIVERGES: the table is keyed by the name's `sym_key` and made with the database (src/pl-global.jl). Since R2 LB2 the boot session is `gd.bootsession` (pl-srcfile.c:296-311).
"The source file named `name`, created if `create`; else `nothing` (pl-srcfile.c)."
function lookupSourceFile_unlocked(
    gd::PL_global_data{T}, name::T, create::Bool
)::Union{Nothing, SourceFile{T}} where {T}
    file = get(gd.files_table, sym_key(name), nothing)
    if file === nothing && create
        boot = gd.bootsession                       # GD->bootsession&1: system, from_state, resource
        file = SourceFile{T}(
            name, 0.0, 0.0, Procedure{T}[], nothing, SF_MAGIC, 0, UInt32(0), 0, UInt32(0),
            false, boot, boot, boot, false, false, module_t{T}[], nothing,    # reload: NULL
            counting_mutex(_source_file_text(name))             # allocSimpleMutex(PL_atom_chars(name))
        )
        _registered_atom_word!(gd.atoms, gd.atom_symbols, name)     # PL_register_atom(file->name)
        registerSourceFile!(gd, file)
        gd.files_table[sym_key(name)] = file
    end
    return file
end

# PORT: pl-srcfile.c lookupSourceFile
# DIVERGES: the database is an argument; `L_SRCFILE` is given back in a `finally`, so a raise inside does not leave it held.
"The source file named `name` (created if `create`), acquired; or `nothing` (pl-srcfile.c)."
function lookupSourceFile(
    gd::PL_global_data{T}, name::T, create::Bool
)::Union{Nothing, SourceFile{T}} where {T}
    PL_LOCK(gd, L_SRCFILE)
    try
        sf = lookupSourceFile_unlocked(gd, name, create)
        sf === nothing || acquireSourceFile(sf)
        return sf
    finally
        PL_UNLOCK(gd, L_SRCFILE)
    end
end

# `acquireSourceFile_d` and `releaseSourceFile_d` are these two functions in an `O_DEBUG` build: the same bodies with the caller's file and
# line for a debug message.
# PORT: pl-srcfile.c acquireSourceFile
"Count a reference to `sf` (pl-srcfile.c)."
function acquireSourceFile(sf::SourceFile)::Nothing
    @atomic sf.references += UInt32(1)              # ATOMIC_INC(&sf->references)
    return nothing
end

# PORT: pl-srcfile.c acquireSourceFileNo
# (swipl-devel cbf4e189, src/pl-srcfile.c:353-359)
"Count a reference to the source file with index `index`, if there is one (pl-srcfile.c)."
function acquireSourceFileNo(gd::PL_global_data, index::Integer)::Nothing
    sf = indexToSourceFile(gd, index)
    sf === nothing || acquireSourceFile(sf)
    return nothing
end

# ORIGINAL: the loop of `releaseSourceFile` (pl-srcfile.c), shared by its two methods here. SYNC: 11.1.0 6db40cf64
# `Sdprintf` writes to `Serror(ld)`; without a local data the text is a Julia warning, as pl-atom.jl's.
"Drop a reference of `sf` that is not the last; false, and nothing dropped, if it is. A count of 0 is repaired with the message `Oops: ...` first."
function _drop_source_reference!(
    ld::Union{Nothing, PL_local_data}, sf::SourceFile
)::Bool
    while true                                      # for(;;): drop a reference that is not the last
        refs = @atomic sf.references                # LOAD_SEQ_CST(sf->references)

        if refs == 0
            name = _source_file_text(sf.name)
            if ld === nothing
                @warn "Oops: 0 references for source file $name"
            else
                Sdprintf(
                    Serror(ld)::IOSTREAM, "Oops: 0 references for source file %s\n", name
                )
            end
            @atomic sf.references = UInt32(0x4000000)
        elseif refs == 1
            return false                            # break
        elseif (@atomicreplace sf.references refs => refs - UInt32(1)).success  # COMPARE_AND_SWAP_UINT(&sf->references, refs, refs-1)
            return true
        end
    end
end

# ORIGINAL: `PL_atom_chars(sf->name)`: a blob, whose text the term interface refuses, is named by its type.
_source_file_text(name)::String =
    is_blob(name) ? String(blob_type(name)) : String(sym_text(name))

# PORT: pl-srcfile.c releaseSourceFile
# SYNC: 11.1.0 6db40cf64
# (pl-srcfile.c:384-434 at the target)
# DIVERGES: the database and the local data are arguments; `L_SRCFILE` is given back in a `finally`. `ld` is `nothing` when the calling task
# is attached to no engine (`GET_LD`; upstream's thread always is): `clearSourceAdmin` cannot run then, so an empty file stays, unreferenced,
# until the next release that has an engine finds it. The `DEBUG` lines are left out.
"Drop a reference to `sf`; the last one of an empty file that is no system file destroys it and clears its source administration (pl-srcfile.c)."
function releaseSourceFile(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, sf::SourceFile{T}
)::Bool where {T}
    _drop_source_reference!(ld, sf) && return true

    name = nothing                                  # the last: destroy under L_SRCFILE,
    # see acquireIndexSourceFile()
    PL_LOCK(gd, L_SRCFILE)
    try
        refs = @atomic sf.references -= UInt32(1)   # ATOMIC_DEC(&sf->references)
        if refs == 0 && ld !== nothing && !sf.system &&
            sf.current_procedure === nothing && isempty(sf.procedures) &&
            isempty(sf.modules)
            name = destroySourceFile!(gd, sf)
        end
    finally
        PL_UNLOCK(gd, L_SRCFILE)
    end

    if name !== nothing && ld !== nothing
        rc = clearSourceAdmin(gd, ld, name)
        w = _uncounted_atom_word!(gd.atoms, gd.atom_symbols, name, ld)
        PL_unregister_atom(gd.atoms, w, ld)         # PL_unregister_atom(name): the reference lookupSourceFile_unlocked took

        return rc
    end

    return true
end

# ORIGINAL: `releaseSourceFile` of a file that has a procedure or a module, which no release can destroy: the count alone
# (`UNLOCKSRCFILE(sf)`, whose callers get no database).
"Drop a reference to `sf` and nothing else."
function releaseSourceFile(sf::SourceFile)::Bool
    _drop_source_reference!(nothing, sf) || (@atomic sf.references -= UInt32(1))
    return true
end

# PORT: pl-srcfile.c releaseSourceFileNo
# (swipl-devel cbf4e189, src/pl-srcfile.c:407-415)
# DIVERGES: the local data is an argument; by default the one the calling task is attached with (`GET_LD`).
"Drop a reference to the source file with index `index`, if there is one (pl-srcfile.c)."
function releaseSourceFileNo(
    gd::PL_global_data{T}, index::Integer, ld::Union{Nothing, PL_local_data{T}}=GET_LD(gd)
)::Bool where {T}
    sf = indexToSourceFile(gd, index)
    sf === nothing && return true
    return releaseSourceFile(gd, ld, sf)
end

# PORT: pl-srcfile.c freeList as freeList!
# DIVERGES: MEMORY: a list is a `Vector` (upstream's `ListCell` chain, each cell `freeHeap`ed): the vector is emptied and the GC owns the elements.
# Second thread: no lock, as upstream (the caller holds the file's lock, `LOCKSRCFILE`).
"Empty the list `lp` (pl-srcfile.c)."
function freeList!(lp::Vector)::Nothing
    isempty(lp) || empty!(lp)
    return nothing
end

# PORT: pl-srcfile.c unallocSourceFile
# DIVERGES: MEMORY: `freeHeap(sf)` is the GC's: the record stays in its slot of the file table with magic 0, which `indexToSourceFile`
# reads as a NULL slot; the mutex (`freeSimpleMutex`) is the GC's too. Second thread: a thread that still holds the record (a stale `acquireSourceFile`)
# sees an empty file with magic 0, where in C it would read freed memory.
"Release what a source file in the middle of being destroyed holds (pl-srcfile.c)."
function unallocSourceFile(sf::SourceFile)::Nothing
    if sf.magic == SF_MAGIC_DESTROYING
        sf.magic = 0
        freeList!(sf.procedures)
        freeList!(sf.modules)
    end
    return nothing
end

# PORT: pl-srcfile.c freeSymbolSourceFile
# DIVERGES: the table's `free_symbol` hook receives the value only (the key is unused upstream too, `(void)name`); the hook is called by
# `cleanupSourceFiles!` for each entry (`destroyHTableWP`), the Dict has no hook.
"Free a source file the table of files is destroyed with (pl-srcfile.c)."
function freeSymbolSourceFile(sf::SourceFile)::Nothing
    sf.magic == SF_MAGIC && (sf.magic = SF_MAGIC_DESTROYING)
    unallocSourceFile(sf)
    return nothing
end

# PORT: pl-srcfile.c cleanupSourceFileArray as cleanupSourceFileArray!
# DIVERGES: MEMORY: the blocks are one vector, emptied (upstream frees each block with `PL_free`); `highest` is `length + 1`, so emptying sets it to 1
# where upstream sets 0 (an empty vector has no index 0 either way).
"Forget every slot of the database's file table (pl-srcfile.c)."
function cleanupSourceFileArray!(gd::PL_global_data)::Nothing
    empty!(gd.files_array)
    return nothing
end

# PORT: pl-srcfile.c cleanupSourceFiles as cleanupSourceFiles!
# DIVERGES: `files_table` is a field made with the database, never NULL: its entries are freed one by one (`destroyHTableWP` calls
# `free_symbol` for each) and the Dict is emptied; `no_hole_before` is reset to 1, where upstream's next `lookupSourceFile_unlocked`
# makes a new table and sets it. MEMORY: the GC frees the records. Second thread: the table is emptied without a lock, so a thread
# that looks a file up while the database is cleaned up may still get the old record (magic 0, no procedures).
"Destroy the database's table of source files and its array (pl-srcfile.c)."
function cleanupSourceFiles!(gd::PL_global_data)::Nothing
    for sf in values(gd.files_table)
        freeSymbolSourceFile(sf)
    end
    empty!(gd.files_table)
    gd.files_no_hole_before = 1

    cleanupSourceFileArray!(gd)
    return nothing
end

# PORT: pl-srcfile.c clearSourceAdmin
# DIVERGES: the database and the local data are arguments; the procedure is looked up in
# `system` on each call (`_PL_predicate` caches it in `GD->procedures.clear_source_admin1`). Second thread: runs on the calling thread's engine
# `ld`, as upstream's `GET_LD`.
"Call `system:'\$clear_source_admin'(Name)`, which updates the dynamic predicates of the source administration (pl-srcfile.c)."
function clearSourceAdmin(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf_name::T
)::Bool where {T}
    gd.halt_cleaning == CLN_DATA && return true

    pred = lookupProcedure(mk_sym(T, Symbol("\$clear_source_admin")), 1, MODULE_system(gd))
    rc = false
    fid = PL_open_foreign_frame(ld)
    if fid != 0
        name = PL_new_term_ref(ld)

        PL_put_atom(ld, name, sf_name)
        startCritical(ld)                           # block signals
        rc = PL_call_predicate(gd, ld, MODULE_system(gd), PL_Q_NODEBUG, pred, name)
        rc = endCritical(ld) && rc

        PL_discard_foreign_frame(ld, fid)
    end

    return rc
end

# PORT: pl-srcfile.c destroySourceFile as destroySourceFile!
# DIVERGES: the database is an argument; the file's atom is returned as the word `T` (upstream: `atom_t`, 0 for "not destroyed" = `nothing`);
# the slot is made NULL through the magic (`putSourceFileArray!`).
# No lock of its own, as upstream: the caller, `releaseSourceFile`, holds `L_SRCFILE`. The GC keeps
# the record alive for a thread that still holds it.
"Remove `sf` from the database's file table; its name, or `nothing` when `sf` was not live (pl-srcfile.c)."
function destroySourceFile!(
    gd::PL_global_data{T}, sf::SourceFile{T}
)::Union{Nothing, T} where {T}
    if sf.magic == SF_MAGIC
        sf.magic = SF_MAGIC_DESTROYING
        f = pop!(gd.files_table, sym_key(sf.name), nothing)     # deleteHTableWP
        @assert f !== nothing "destroySourceFile!: the file is not in the table"
        name = sf.name
        putSourceFileArray!(gd, sf.index, nothing)
        gd.files_no_hole_before > sf.index && (gd.files_no_hole_before = sf.index)
        unallocSourceFile(sf)

        return name
    end

    return nothing
end

# PORT: pl-srcfile.c LOCKSRCFILE
# As upstream's, the mutex is not recursive: a task that takes it twice gets `countingMutexLock`'s error. Every caller gives it back in a `finally`.
"Reference `sf` and take its mutex, for the time its procedures and modules are read or changed (pl-srcfile.c)."
function LOCKSRCFILE(sf::SourceFile)::Nothing
    acquireSourceFile(sf)
    countingMutexLock(sf.mutex)
    return nothing
end

# PORT: pl-srcfile.c UNLOCKSRCFILE
# DIVERGES: the database and the local data are arguments (`releaseSourceFile`, whose result is dropped, as upstream's `void` function drops it).
"Give the mutex of `sf` back and release the reference `LOCKSRCFILE` took (pl-srcfile.c)."
function UNLOCKSRCFILE(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, sf::SourceFile{T}
)::Nothing where {T}
    countingMutexUnlock(sf.mutex)
    releaseSourceFile(gd, ld, sf)
    return nothing
end

# ORIGINAL: `UNLOCKSRCFILE` where the file has a procedure or a module, so that the release cannot be the one that destroys it
# (`addProcedureSourceFile`, `addModuleSourceFile`, which get no database): the count alone.
"Give the mutex of the file `sf`, which is not empty, back and release the reference `LOCKSRCFILE` took."
function UNLOCKSRCFILE(sf::SourceFile)::Nothing
    countingMutexUnlock(sf.mutex)
    releaseSourceFile(sf)
    return nothing
end

# PORT: pl-srcfile.c hasProcedureSourceFile
"Is `proc` one of the procedures `sf` defines (pl-srcfile.c)?"
function hasProcedureSourceFile(sf::SourceFile{T}, proc::Procedure{T})::Bool where {T}
    if (proc.definition.flags & FILE_ASSIGNED) != 0
        for p in sf.procedures
            p === proc && return true
        end
    end
    return false
end

# PORT: pl-srcfile.c addProcedureSourceFile
# (swipl-devel cbf4e189, src/pl-srcfile.c:436-457)
# DIVERGES (representation only): `source_no` is a `UInt32`, so `COMPARE_AND_SWAP_SIZE` is `COMPARE_AND_SWAP_UINT`.
"Associate `proc` with the source file `sf` (pl-srcfile.c); a procedure may have several."
function addProcedureSourceFile(sf::SourceFile{T}, proc::Procedure{T})::Nothing where {T}
    if !(sf.index == proc.source_no && sf.reload === nothing)
        LOCKSRCFILE(sf)
        try
            if !hasProcedureSourceFile(sf, proc)
                push!(sf.procedures, proc)
                set(proc.definition, FILE_ASSIGNED)
                # atomic: the lock is the file's, and another file may take `proc` at the same time
                if COMPARE_AND_SWAP_UINT(
                    proc, Val(:source_no), UInt32(0), UInt32(sf.index)
                )
                    acquireSourceFile(sf)
                else
                    @atomic proc.flags |= PROC_MULTISOURCE
                end
            end
        finally
            UNLOCKSRCFILE(sf)
        end
    end
    return nothing
end

# ── reconsult: the clause-matching leaf functions (R2 LB6a; pl-srcfile.c:955-1062) ─────────────────
# ORIGINAL: upstream's own function of this name in pl-srcfile.c after our target (11.1.4, 160ced419), taken with the repair it belongs to.
# SYNC: 11.1.4 160ced419
"Mark `sf` partially loaded, or not: it was (re)loaded in a transaction that was rolled back (pl-srcfile.c)."
function setOutdatedSourceFile(sf::SourceFile{T}, outdated::Bool)::Nothing where {T}
    LOCKSRCFILE(sf)
    sf.outdated = outdated
    UNLOCKSRCFILE(sf)
    return nothing
end

# ORIGINAL: upstream's own function of this name in pl-srcfile.c after our target (11.1.4, 160ced419), taken with the repair it belongs to.
# SYNC: 11.1.4 160ced419
"Add a clause from `sf`, recording that `sf` must be reloaded if the transaction that adds it is rolled back (pl-srcfile.c)."
function assert_source_clause(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::Union{Nothing, SourceFile{T}},
    proc::Procedure{T}, clause::Clause{T}, before::Union{Nothing, ClauseRef{T}}
)::Union{Nothing, ClauseRef{T}} where {T}
    if sf !== nothing && transactional_reload(ld, proc.definition)
        transaction_changed_source(ld, sf)
    end
    return if before === nothing
        assertProcedure!(gd, ld, proc, clause, CL_END)
    else
        assertProcedure!(gd, ld, proc, clause, before)
    end
end

# ORIGINAL: upstream's own function of this name in pl-srcfile.c after our target (11.1.4, b71f5a8e4), taken with the repair it belongs to.
# SYNC: 11.1.4 b71f5a8e4
# DIVERGES: the database and the local data are arguments (`releaseSourceFile`).
"Drop the back-reference `addProcedureSourceFile` acquired: `proc`, unloaded from `sf`, no longer names it (pl-srcfile.c). The caller holds a reference to `sf`."
function unlinkProcedureSource(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T}, proc::Procedure{T}
)::Nothing where {T}
    if (proc.definition.flags & P_MULTIFILE) == 0 &&
        COMPARE_AND_SWAP_UINT(proc, Val(:source_no), UInt32(sf.index), UInt32(0))
        releaseSourceFile(gd, ld, sf)
    end
    return nothing
end

# ORIGINAL: upstream's own function of this name in pl-srcfile.c after our target (11.1.4, 356ec9cfc), taken with the repair it belongs to.
# SYNC: 11.1.4 356ec9cfc
# DIVERGES: the database and the local data are arguments; no `acquire_def`/`release_def` (Julia's memory); `sf.procedures` is a vector.
"""
`proc` is about to be abolished because another file redefines it: remove it from the file with number `index`, so that unloading or
reloading that file leaves the new definition alone (pl-srcfile.c).
"""
function unlinkRedefinedProcedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}, index::Int
)::Nothing where {T}
    index == 0 && return nothing
    sf = acquireIndexSourceFile(gd, index)
    sf === nothing && return nothing
    def = proc.definition

    LOCKSRCFILE(sf)
    try
        i = findfirst(p -> p === proc, sf.procedures)
        i === nothing || deleteat!(sf.procedures, i)

        if sf.reload === nothing                    # else set by endReconsult()
            count = 0
            c = def.impl_clauses.first_clause
            while c !== nothing
                cl = c.clause::Clause{T}
                if cl.owner_no == index && (cl.flags & CL_ERASED) == 0
                    count += 1
                end
                c = c.next
            end
            sf.number_of_clauses -= UInt32(min(count, Int(sf.number_of_clauses)))
        end
    finally
        UNLOCKSRCFILE(sf)
    end

    unlinkProcedureSource(gd, ld, sf, proc)
    releaseSourceFile(gd, ld, sf)
    return nothing
end

# ORIGINAL: upstream's own function of this name in pl-srcfile.c after our target (11.1.4, ba6496011), taken with the repair it belongs to.
# SYNC: 11.1.4 ba6496011
"Whether the reload may keep or replace clause `cl`: at a transaction generation, one it hid for `sf` (pl-srcfile.c)."
function reload_candidate(
    ld::PL_local_data{T}, sf::SourceFile{T}, cl::Clause{T}, gen::gen_t
)::Bool where {T}
    if gen >= GEN_TRANSACTION_BASE
        pending = ld.transaction.reload_pending
        return pending !== nothing && get(pending, cl, 0) == sf.index
    end
    return GLOBALLY_VISIBLE_CLAUSE(cl, gen) && (cl.flags & CL_ERASED) == 0
end

# PORT: pl-srcfile.c find_clause
# SYNC: 11.1.4 ba6496011
# (swipl-devel cbf4e189, src/pl-srcfile.c:955-964)
# DIVERGES: `nothing` is upstream's NULL; the local data is an argument.
"The first clause reference from `cref` on whose clause the reload may match; with `after`, in a transaction, also the first visible one (pl-srcfile.c)."
function find_clause(
    ld::PL_local_data{T}, sf::SourceFile{T}, cref::Union{Nothing, ClauseRef{T}},
    generation::gen_t, after::Bool
)::Union{Nothing, ClauseRef{T}} where {T}
    while cref !== nothing
        cl = cref.clause::Clause{T}
        reload_candidate(ld, sf, cl, generation) && break
        # Once in the file's run, retain a following assertz/1 clause as the insertion point, never as a candidate for replacement.
        after && generation >= GEN_TRANSACTION_BASE && visibleClause(ld, cl, generation) &&
            break
        cref = cref.next
    end
    return cref
end

# PORT: pl-srcfile.c copy_clause_source
# (swipl-devel cbf4e189, src/pl-srcfile.c:983-999)
# DIVERGES: the database and the local data are arguments (the source-file table, `releaseSourceFileNo`).
"Give clause `dest` the source position and files of clause `src`, moving the file references (pl-srcfile.c)."
function copy_clause_source(
    gd::PL_global_data{T}, dest::Clause{T}, src::Clause{T},
    ld::Union{Nothing, PL_local_data{T}}=GET_LD(gd)
)::Nothing where {T}
    if dest.line_no != src.line_no                      # SYNC: 11.1.4 ba6496011
        dest.line_no = src.line_no
    end
    if dest.source_no != src.source_no || dest.owner_no != src.owner_no
        acquireSourceFileNo(gd, src.owner_no)
        src.source_no != src.owner_no && acquireSourceFileNo(gd, src.source_no)
        releaseSourceFileNo(gd, dest.owner_no, ld)
        dest.source_no != dest.owner_no && releaseSourceFileNo(gd, dest.source_no, ld)
        dest.source_no = src.source_no
        dest.owner_no = src.owner_no
    end
    return nothing
end

# PORT: pl-srcfile.c keep_clause
# SYNC: 11.1.4 14f77da11
# SYNC: 11.1.4 ba6496011
# (swipl-devel cbf4e189, src/pl-srcfile.c:1001-1013)
# DIVERGES: the database and the local data are arguments; `nothing` is upstream's NULL (`assertProcedure!`).
"Keep the old clause `r.current_clause` for the equal new `clause`: it is live again, takes the new source position; the new one is freed (pl-srcfile.c)."
function keep_clause(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T}, r::p_reload{T},
    clause::Clause{T}
)::Union{Nothing, ClauseRef{T}} where {T}
    cref = r.current_clause::ClauseRef{T}
    keep = cref.clause::Clause{T}

    acquire_def(ld, r.predicate)
    r.current_clause = find_clause(ld, sf, cref.next, r.generation, true)
    release_def(ld)

    if r.generation >= GEN_TRANSACTION_BASE
        # A line or include change must not mutate the original clause while the transaction can still be rolled back.
        if keep.line_no != clause.line_no || keep.source_no != clause.source_no
            return assert_source_clause(
                gd, ld, sf, sf.current_procedure::Procedure{T}, clause, cref
            )   # SYNC: 11.1.4 160ced419
        end
        delete!(ld.transaction.reload_pending::IdDict{Clause{T}, Int}, keep)
    else
        keep.generation_erased = GEN_MAX
    end
    copy_clause_source(gd, keep, clause, ld)
    # The compiler or the QLF reader charged the module for the new copy, which never enters the predicate.
    ATOMIC_SUB(
        gd.modules[r.predicate.module_], Val(:code_size),
        8 * (sizeofClause(length(clause.codes)) + SIZEOF_CREF_CLAUSE)
    )
    freeClause!(gd, clause, ld)
    return cref
end

# PORT: pl-srcfile.c equal_clause
# (swipl-devel cbf4e189, src/pl-srcfile.c:1015-1026)
# DIVERGES (representation): upstream compares the code words with `memcmp`, and these words hold the atoms and functors
# (by handle), the numbers and strings (inline, by their bytes) and the procedures the clause refers to. A kernel clause's code words
# index its `literals` and `procedures` tables, so the clauses are equal when the code vectors are equal, the literal tables are equal
# element by element by IDENTITY (`atomic_compare`: atoms and functors by key, strings by content, integers by value, floats by their
# bits: `1` and `1.0` differ, `0.0` and `-0.0` differ, a NaN equals a NaN of the same bits), and the procedure tables hold the same
# procedures. Not the standard order. Equal codes with different literals: not equal.
"Do the clauses `cl1` and `cl2` hold the same code (pl-srcfile.c)?"
function equal_clause(cl1::Clause{T}, cl2::Clause{T})::Bool where {T}
    length(cl1.codes) == length(cl2.codes) || return false
    cl1.codes == cl2.codes || return false
    length(cl1.literals) == length(cl2.literals) || return false
    for i in eachindex(cl1.literals)
        atomic_compare(cl1.literals[i], cl2.literals[i]) == 0 || return false
    end
    length(cl1.procedures) == length(cl2.procedures) || return false
    for i in eachindex(cl1.procedures)
        cl1.procedures[i] === cl2.procedures[i] || return false
    end
    return true
end

# PORT: pl-srcfile.c reloadHasClauses
# (swipl-devel cbf4e189, src/pl-srcfile.c:1027-1038)
# DIVERGES: the reload's procedure table is an `IdDict` (see `sf_reload`).
"Has the reload of `sf` seen a clause of `proc` so far (pl-srcfile.c)?"
function reloadHasClauses(sf::SourceFile{T}, proc::Procedure{T})::Bool where {T}
    rl = sf.reload
    if rl !== nothing
        reload = get(rl.procedures, proc, nothing)
        reload === nothing || return reload.number_of_clauses > 0
    end
    return false
end

# PORT: pl-srcfile.c isRedefinedProcedure
# (swipl-devel cbf4e189, src/pl-srcfile.c:1044-1062)
# No `acquire_def`/`release_def`: see THREADS in the header.
"True if `proc` has at least one clause globally visible in generation `gen` (pl-srcfile.c)."
function isRedefinedProcedure(proc::Procedure{T}, gen::gen_t)::Bool where {T}
    c = proc.definition.impl_clauses.first_clause
    while c !== nothing
        GLOBALLY_VISIBLE_CLAUSE(c.clause::Clause{T}, gen) && return true
        c = c.next
    end
    return false
end

# A reconsult normally sets the erased generation of the old clauses to GEN_RELOAD and publishes the changes at endReconsult(). For a
# transactional predicate this file's clauses are hidden in the reloading engine instead (11.1.4, ba6496011).
# ORIGINAL: upstream's own macro of this name in pl-srcfile.c after our target (11.1.4, ba6496011), taken with the repair it belongs to.
# SYNC: 11.1.4 ba6496011
"Whether the reload of `def` goes through the running transaction (pl-srcfile.c)."
function transactional_reload(ld::PL_local_data{T}, def::Definition{T})::Bool where {T}
    return ld.transaction.generation != 0 && (def.flags & P_TRANSACT) != 0 &&
           (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0
end

# ORIGINAL: upstream's own function of this name in pl-srcfile.c after our target (11.1.4, ba6496011), taken with the repair it belongs to.
# SYNC: 11.1.4 ba6496011
"Hide the clauses of `def` that `sf` owns and the transaction sees (pl-srcfile.c)."
function hide_transaction_clauses(
    ld::PL_local_data{T}, sf::SourceFile{T}, def::Definition{T}
)::Nothing where {T}
    tr = ld.transaction
    acquire_def(ld, def)
    c = def.impl_clauses.first_clause
    while c !== nothing
        cl = c.clause::Clause{T}
        if cl.owner_no == sf.index && visibleClause(ld, cl, tr.generation)
            pending = tr.reload_pending
            if pending === nothing
                pending = IdDict{Clause{T}, Int}()
                tr.reload_pending = pending
            end
            pending[cl] = sf.index
        end
        c = c.next
    end
    release_def(ld)
    return nothing
end

# PORT: pl-srcfile.c startReconsultFile
# SYNC: 11.1.4 ba6496011
# (swipl-devel cbf4e189, src/pl-srcfile.c:900-953)
# DIVERGES: no allocation failure (`PL_no_memory`); the database and the local data are arguments. `startConsult` calls it
# on a second consult.
"Start reloading `sf`: its clauses are marked erased at the reload generation, a reload context is made (pl-srcfile.c)."
function startReconsultFile(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T}
)::Bool where {T}
    r = sf_reload{T}(
        IdDict{Procedure{T}, p_reload{T}}(), GEN_RELOAD(ld), popNPredicateAccess!(ld, 0),
        IdDict{module_t{T}, m_reload{T}}(), UInt32(0)
    )
    sf.reload = r

    ld.reload_generation = r.reload_gen
    ld.reload_nesting += 1

    for proc in sf.procedures
        def = proc.definition

        if transactional_reload(ld, def)
            hide_transaction_clauses(ld, sf, def)
        elseif (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0
            c = def.impl_clauses.first_clause
            while c !== nothing
                cl = c.clause::Clause{T}
                if GLOBALLY_VISIBLE_CLAUSE(cl, global_generation(gd)) &&
                    (cl.flags & CL_ERASED) == 0 &&
                    !((def.flags & P_MULTIFILE) != 0 && cl.owner_no != sf.index) &&
                    !((def.flags & P_DYNAMIC) != 0 && cl.owner_no == 0)
                    cl.generation_erased = r.reload_gen
                end
                c = c.next
            end
            set(def, P_RELOADING)
            clear(def, P_DISCONTIGUOUS)                   # will be reinstantiated
        end
        if (def.flags & P_AUTOLOAD) != 0
            clear(def, P_AUTOLOAD)                        # should be be more selective?
        end
    end

    return true
end

# PORT: pl-srcfile.c reloadContext
# SYNC: 11.1.4 ba6496011
# (swipl-devel cbf4e189, src/pl-srcfile.c:1065-1104)
# DIVERGES: the table is an `IdDict` (see `sf_reload`); the failure upstream reports as `PL_no_memory()` does not occur; `nothing` is the
# NULL of a refused `pushPredicateAccessObj!`. The debug messages are not kept.
"The reload record of `proc` in the reload of `sf`, made on first use; `nothing` with an error pending when `proc` cannot be referenced (pl-srcfile.c)."
function reloadContext(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T}, proc::Procedure{T}
)::Union{Nothing, p_reload{T}} where {T}
    rl = sf.reload::sf_reload{T}
    reload = get(rl.procedures, proc, nothing)
    if reload === nothing
        def = proc.definition
        reload = p_reload{T}(def, gen_t(0), nothing, nothing, UInt64(0), UInt32(0))
        if (def.flags & (P_THREAD_LOCAL | P_FOREIGN)) != 0
            reload.flags |= P_NO_CLAUSES
        elseif transactional_reload(ld, def) ||
            isRedefinedProcedure(proc, global_generation(gd))
            dref = pushPredicateAccessObj!(ld, gd, def)
            dref.predicate === nothing && return nothing    # freeHeap(reload); return NULL
            reload.generation = dref.generation
            acquire_def(ld, def)
            reload.current_clause = find_clause(
                ld, sf, def.impl_clauses.first_clause, reload.generation, false
            )
            release_def(ld)
        else
            reload.flags |= P_NEW
        end
        rl.procedures[proc] = reload
    end
    return reload
end

# PORT: pl-srcfile.c fix_det
# (swipl-devel cbf4e189, src/pl-srcfile.c:1302-1310)
# DIVERGES: the database is an argument (`freeCodesDefinition!`).
"At the first clause of a reload: a predicate that was `det` and is not declared so again loses `P_DET` and its supervisor (pl-srcfile.c)."
function fix_det(gd::PL_global_data{T}, r::p_reload{T})::Nothing where {T}
    def = r.predicate
    if (def.flags & P_DET) != 0 && (r.flags & P_DET) == 0
        clear(def, P_DET)
        freeCodesDefinition!(gd, def, true)
    end
    return nothing
end

# PORT: pl-srcfile.c fix_ssu
# (swipl-devel cbf4e189, src/pl-srcfile.c:1313-1330)
"At the first clause of a reload: the SSU-ness of the predicate follows the new first clause, `P_CHECK_SSU` records a change (pl-srcfile.c)."
function fix_ssu(r::p_reload{T}, clause::Clause{T})::Nothing where {T}
    def = r.predicate
    if (def.flags & (P_DYNAMIC | P_MULTIFILE)) == 0
        if (clause.flags & (SSU_COMMIT_CLAUSE | SSU_CHOICE_CLAUSE)) != 0
            if (def.flags & P_SSU_DET) == 0
                set(def, P_SSU_DET)
                r.flags |= P_CHECK_SSU
            end
        else
            if (def.flags & P_SSU_DET) != 0
                clear(def, P_SSU_DET)
                r.flags |= P_CHECK_SSU
            end
        end
    end
    return nothing
end

# PORT: pl-srcfile.c assertProcedureSource
# SYNC: 11.1.4 160ced419
# SYNC: 11.1.4 ba6496011
# (swipl-devel cbf4e189, src/pl-srcfile.c:1108-1204)
# DIVERGES: `nothing` is upstream's NULL (since SSU1: `assertProcedure!` refused a clause that mixes SSU and normal clauses, its error
# raised in `ld`, which is an argument for it), and the database is an argument; the debug messages (`DEBUG(MSG_RECONSULT_CLAUSE, ...)`,
# and the loop upstream runs over the deleted clauses only to print them) are not kept.
"Add `clause` to `proc` on behalf of the source file `sf` (pl-srcfile.c); during a reload it is matched with the old clauses; `nothing` when refused."
function assertProcedureSource(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::Union{Nothing, SourceFile{T}},
    proc::Procedure{T}, clause::Clause{T}
)::Union{Nothing, ClauseRef{T}} where {T}
    if sf !== nothing && sf.reload !== nothing
        rl = sf.reload::sf_reload{T}
        def = proc.definition

        @assert proc === sf.current_procedure "assertProcedureSource: not the procedure being loaded"

        rl.number_of_clauses += UInt32(1)

        reload = reloadContext(gd, ld, sf, proc)
        if reload === nothing
            freeClause!(gd, clause, ld)
            return nothing
        end

        isfirst = reload.number_of_clauses == 0                   # reload->number_of_clauses++ == 0
        reload.number_of_clauses += UInt32(1)
        if isfirst
            fix_det(gd, reload)
            fix_ssu(reload, clause)
        end

        if (reload.flags & (P_NEW | P_NO_CLAUSES)) != 0
            return assert_source_clause(gd, ld, sf, proc, clause, nothing)
        end

        cref = reload.current_clause
        if cref !== nothing
            if reload_candidate(ld, sf, cref.clause::Clause{T}, reload.generation) &&
                equal_clause(cref.clause::Clause{T}, clause)
                return keep_clause(gd, ld, sf, reload, clause)
            end

            reload.flags |= P_MODIFIED

            acquire_def(ld, def)
            cref2 = cref.next
            while cref2 !== nothing
                c2 = cref2.clause::Clause{T}
                if reload_candidate(ld, sf, c2, reload.generation) &&
                    !((def.flags & P_MULTIFILE) != 0 && c2.owner_no != sf.index) &&
                    equal_clause(c2, clause)
                    # the clauses from `cref` up to `cref2` stay at GEN_RELOAD: `endReconsult` deletes them
                    release_def(ld)

                    reload.current_clause = cref2
                    return keep_clause(gd, ld, sf, reload, clause)
                end
                cref2 = cref2.next
            end
            release_def(ld)

        else
            reload.flags |= P_MODIFIED                          # added at the end
        end
        # assertProcedure!() already assigned a transaction generation and recorded the new clause. Only ordinary reloads need a fixup.
        cref3 = assert_source_clause(gd, ld, sf, proc, clause, cref)   # inserted before the current clause
        if cref3 !== nothing && reload.generation < GEN_TRANSACTION_BASE
            (cref3.clause::Clause{T}).generation_created = rl.reload_gen
        end
        return cref3
    elseif sf !== nothing
        sf.number_of_clauses += UInt32(1)
    end

    return assert_source_clause(gd, ld, sf, proc, clause, nothing)
end

# PORT: pl-srcfile.c associateSource
# (pl-srcfile.c:1206-1229)
# DIVERGES: `ld` is an argument (`SYSTEM_MODE` and `truePrologFlag` read it); the `DEBUG` line is left out.
"Associate `proc` with `sf` if no file holds it yet (pl-srcfile.c); in system mode the predicate is locked."
function associateSource(
    ld::PL_local_data{T}, sf::SourceFile{T}, proc::Procedure{T}
)::Nothing where {T}
    def = proc.definition
    if (def.flags & FILE_ASSIGNED) == 0
        addProcedureSourceFile(sf, proc)
        if SYSTEM_MODE(ld)
            set(def, P_LOCKED | HIDE_CHILDS)
        elseif truePrologFlag(ld, PLFLAG_DEBUGINFO)
            clear(def, HIDE_CHILDS)
        else
            set(def, HIDE_CHILDS)
        end
    end
    return nothing
end

# PORT: pl-srcfile.c P_ATEND
# (swipl-devel cbf4e189, src/pl-srcfile.c:1230)
"The attributes `fix_attributes` copies from a reload to the definition at its end (`P_ATEND`, pl-srcfile.c)."
const P_ATEND = P_VOLATILE | P_PUBLIC | P_ISO | P_NOPROFILE | P_NON_TERMINAL

# PORT: pl-srcfile.c setAttrProcedureSource
# (swipl-devel cbf4e189, src/pl-srcfile.c:1232-1255)
# DIVERGES: the database and `ld` are arguments (see `associateSource`).
"Set (or clear) attribute `attr` of `proc` while loading the source file `sf` (pl-srcfile.c); during a reload it is recorded in the reload."
function setAttrProcedureSource(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T}, proc::Procedure{T},
    attr::UInt64, val::Bool
)::Bool where {T}
    val && (attr & PROC_DEFINED) != 0 && associateSource(ld, sf, proc)

    if sf.reload !== nothing
        reload = reloadContext(gd, ld, sf, proc)
        reload === nothing && return false

        if val
            reload.flags |= attr
        else
            reload.flags &= ~attr
        end

        (attr & (P_ATEND | P_TRANSPARENT)) != 0 && return true
    end

    return setAttrDefinition(ld, proc.definition, attr, val)
end

# PORT: pl-srcfile.c check_ssu
# (swipl-devel cbf4e189, src/pl-srcfile.c:1256-1288)
# DIVERGES: the database and `ld` are arguments; `Sdprintf` is `_qlf_Sdprintf!` (the error stream, and
# kept on the local data's `messages`), and `predicateName` is `_autoload_predicate_name`. No `acquire_def`/`release_def`.
"After a reload: print an error when the live clauses of `r`'s predicate mix SSU (`=>`) and normal (`:-`) clauses (pl-srcfile.c)."
function check_ssu(
    gd::PL_global_data{T}, ld::PL_local_data{T}, r::p_reload{T}
)::Nothing where {T}
    def = r.predicate
    errors = 0

    cref = def.impl_clauses.first_clause
    while cref !== nothing && errors == 0
        cl = cref.clause::Clause{T}

        if (cl.flags & CL_ERASED) == 0
            if (def.flags & P_SSU_DET) != 0 &&
                (cl.flags & (SSU_COMMIT_CLAUSE | SSU_CHOICE_CLAUSE)) == 0
                errors += 1
            end
            if (def.flags & P_SSU_DET) == 0 &&
                (cl.flags & (SSU_COMMIT_CLAUSE | SSU_CHOICE_CLAUSE)) != 0
                errors += 1
            end
        end
        cref = cref.next
    end

    if errors != 0
        _qlf_Sdprintf!(
            ld,
            "ERROR: Mixed SSU (=> and :-) clauses in $(_autoload_predicate_name(gd, def))\n"
        )
    end
    return nothing
end

# PORT: pl-srcfile.c fix_attributes
# (swipl-devel cbf4e189, src/pl-srcfile.c:1290-1299)
# DIVERGES: the database is an argument (`fix_metapredicate`); `sf` is unused, as upstream.
"At the end of a reload: copy the attributes the reload recorded (`P_ATEND`) to the definition, then its meta-predicate declaration (pl-srcfile.c)."
function fix_attributes(
    gd::PL_global_data{T}, sf::SourceFile{T}, def::Definition{T}, r::p_reload{T}
)::Nothing where {T}
    if (def.flags & P_MULTIFILE) == 0
        def.flags = (def.flags & ~P_ATEND) | (r.flags & P_ATEND)
    else
        def.flags |= (r.flags & P_ATEND)
    end

    fix_metapredicate(gd, r)
    return nothing
end

# PORT: pl-srcfile.c setMetapredicateSource
# (swipl-devel cbf4e189, src/pl-srcfile.c:1333-1361)
# DIVERGES: the database and `ld` are arguments (see `associateSource`); the reload's `args` is a fresh vector of `arg_info()` where upstream's
# `allocHeapOrHalt` memory is filled below, for every argument.
"Set the meta-argument masks `args` of `proc` while loading the source file `sf` (pl-srcfile.c); during a reload they are recorded in the reload."
function setMetapredicateSource(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T}, proc::Procedure{T},
    args::Vector{arg_info}
)::Bool where {T}
    associateSource(ld, sf, proc)

    if sf.reload !== nothing
        arity = proc.definition.arity

        reload = reloadContext(gd, ld, sf, proc)
        reload === nothing && return false

        if reload.args === nothing
            reload.args = [arg_info() for _ in 1:arity]
        end
        rargs = reload.args::Vector{arg_info}
        for i in 1:arity
            rargs[i].meta = args[i].meta
        end

        if isTransparentMetamask(proc.definition, args)
            reload.flags |= P_TRANSPARENT
        else
            reload.flags &= ~P_TRANSPARENT
        end
        reload.flags |= P_META
    else
        setMetapredicateMask(proc.definition, args)
    end

    return true
end

# PORT: pl-srcfile.c equal_meta
# (swipl-devel cbf4e189, src/pl-srcfile.c:1363-1377)
# DIVERGES: `args` is `nothing` for NULL (a predicate of arity 0 has no `args` in either).
"Do the meta-argument masks of `def` equal `args` (pl-srcfile.c)? False when either is missing."
function equal_meta(
    def::Definition{T}, args::Union{Nothing, Vector{arg_info}}
)::Bool where {T}
    dargs = @atomic :acquire def.impl_clauses.args
    if dargs !== nothing && args !== nothing
        for i in 1:def.arity
            dargs[i].meta != args[i].meta && return false
        end
        return true
    end
    return false
end

# PORT: pl-srcfile.c fix_metapredicate
# (swipl-devel cbf4e189, src/pl-srcfile.c:1379-1404)
# DIVERGES: the database is an argument (`freeCodesDefinition!`).
"At the end of a reload: make the definition's meta-predicate declaration (and `P_TRANSPARENT`) the one the reload recorded (pl-srcfile.c)."
function fix_metapredicate(gd::PL_global_data{T}, r::p_reload{T})::Nothing where {T}
    def = r.predicate

    if (def.flags & P_MULTIFILE) == 0
        mfmask = P_META | P_TRANSPARENT

        if (def.flags & mfmask) != (r.flags & mfmask) || !equal_meta(def, r.args)
            if (def.flags & P_META) != 0 && (r.flags & P_META) == 0
                clear_meta_declaration(def)
            elseif (r.flags & P_META) != 0
                setMetapredicateMask(def, r.args::Vector{arg_info})
            end
            clear(def, P_TRANSPARENT)
            set(def, r.flags & P_TRANSPARENT)

            freeCodesDefinition!(gd, def, true)
        end
    elseif (r.flags & P_META) != 0
        setMetapredicateMask(def, r.args::Vector{arg_info})
        freeCodesDefinition!(gd, def, true)
    elseif (r.flags & P_TRANSPARENT) != 0
        set(def, P_TRANSPARENT)
    end
    return nothing
end

# PORT: pl-srcfile.c registerReloadModule
# (swipl-devel 18168e62, src/pl-srcfile.c:1406-1423)
# DIVERGES: the module table is an `IdDict`, and the module's new public table a `Dict` with the keys in the order added (see `m_reload`),
# both made with the reload; no lock.
"During a reload of `sf`, record that `module_` is being redefined: the exports it makes are collected anew (pl-srcfile.c)."
function registerReloadModule(sf::SourceFile{T}, module_::module_t{T})::Nothing where {T}
    rl = sf.reload
    if rl !== nothing
        haskey(rl.modules, module_) || (
            rl.modules[module_] = m_reload{T}(
                module_, Dict{Tuple{UInt64, Int}, Procedure{T}}(), Tuple{UInt64, Int}[]
            )
        )
    end
    return nothing
end

# PORT: pl-srcfile.c fix_module
# (swipl-devel 18168e62, src/pl-srcfile.c:1441-1455)
# DIVERGES: the public table is a `name_table` plus its keys in order (`public_order`), so the lock of the table is held too; the debug message is left out.
"At the end of a reload: drop from the exports of module `m` those the reloaded file did not export again (pl-srcfile.c)."
function fix_module(m::module_t{T}, r::m_reload{T})::Nothing where {T}
    LOCKMODULE(m)                                       # pl-srcfile.c:1445-1454
    lock(m.public_.lock)
    try
        for key in m.public_order
            haskey(r.public_, key) || delete!(m.public_, key)
        end
        filter!(key -> haskey(m.public_, key), m.public_order)
    finally
        unlock(m.public_.lock)
        UNLOCKMODULE(m)
    end
    return nothing
end

# PORT: pl-srcfile.c exportProcedureSource
# (swipl-devel 18168e62, src/pl-srcfile.c:1426-1438)
# DIVERGES: the new public table of the reload is a `Dict` plus the keys in the order added (`updateHTableWP` keeps the place of an old key).
"Export `proc` from module `m` while loading the source file `sf` (pl-srcfile.c); during a reload the export is recorded in the reload."
function exportProcedureSource(
    sf::SourceFile{T}, m::module_t{T}, proc::Procedure{T}
)::Bool where {T}
    rl = sf.reload
    if rl !== nothing
        r = get(rl.modules, m, nothing)
        if r !== nothing
            key = (proc.definition.functor_name, proc.definition.arity)
            haskey(r.public_, key) || push!(r.public_order, key)
            r.public_[key] = proc
        end
    end
    return exportProcedure(m, proc)
end

# PORT: pl-srcfile.c delete_old_predicate
# (swipl-devel 18168e62, src/pl-srcfile.c:1458-1497)
# DIVERGES: the database and the local data are arguments; the debug message is left out;
# `removeClausesPredicate!` takes `gd` first (src/pl-proc.jl). `'\$tabled'/2` is tested by `isTabled2Definition` (src/pl-tabling.jl).
"Remove the clauses a predicate had from `sf`, at the end of a reload that did not define it again (pl-srcfile.c)."
function delete_old_predicate(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T}, proc::Procedure{T}
)::Nothing where {T}
    def = proc.definition

    untable_definition_clauses(gd, ld, def)             # the loop over the visible clauses of `'$tabled'/2`

    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (SYNC: 11.1.0)
    try
        removeClausesPredicate!(
            gd, ld, def, (def.flags & P_MULTIFILE) != 0 ? sf.index : 0, true
        )
    finally
        PL_UNLOCK(gd, L_PREDICATE)
    end

    if (def.flags & P_MULTIFILE) == 0
        clear(def, FILE_ASSIGNED)
        clear_meta_declaration(def)
        freeCodesDefinition!(gd, def, true)
    end
    return nothing
end

# PORT: pl-srcfile.c delete_old_predicates
# SYNC: 11.1.4 ba6496011 (an omitted dynamic predicate may regain its clauses on rollback: it keeps its source link)
# SYNC: 11.1.4 b71f5a8e4
# (swipl-devel 18168e62, src/pl-srcfile.c:1500-1524)
# DIVERGES: `sf.procedures` is a vector (see `unloadFile`): the procedures the reload did not meet are removed from it with `filter!`.
"Delete the clauses of the predicates `sf` had and the reload did not define again, and drop them from the file's procedures (pl-srcfile.c)."
function delete_old_predicates(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T}
)::Nothing where {T}
    rl = sf.reload::sf_reload{T}
    # upstream walks the list newest first, and `sf.procedures` has the newest LAST
    old = copy(sf.procedures)
    for proc in Iterators.reverse(old)
        if (proc.definition.flags & P_FOREIGN) == 0 &&
            !transactional_reload(ld, proc.definition) && !haskey(rl.procedures, proc)
            delete_old_predicate(gd, ld, sf, proc)
            unlinkProcedureSource(gd, ld, sf, proc)         # SYNC: 11.1.4 b71f5a8e4
        end
    end
    filter!(
        proc ->
            (proc.definition.flags & P_FOREIGN) != 0 ||
            transactional_reload(ld, proc.definition) || haskey(rl.procedures, proc),
        sf.procedures
    )
    return nothing
end

# ORIGINAL: upstream's own function of this name in pl-srcfile.c after our target (11.1.4, ba6496011), taken with the repair it belongs to.
# SYNC: 11.1.4 ba6496011
"""
Retract, through the transaction, the clauses still hidden for `sf` (of `def` only, unless `nothing`): those `keep_clause` did not take out.
False when a retract raised (pl-srcfile.c).
"""
function retract_pending(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T},
    def::Union{Nothing, Definition{T}}
)::Bool where {T}
    pending = ld.transaction.reload_pending
    rc = true
    if pending !== nothing && !isempty(pending)
        for (cl, index) in collect(pending)
            if index == sf.index && (def === nothing || cl.predicate === def)
                delete!(pending, cl)
                transaction_changed_source(ld, sf)          # SYNC: 11.1.4 160ced419
                if rc && !retractClauseDefinition!(gd, ld, cl.predicate, cl, true)
                    rc = false
                end
            end
        end
    end
    return rc
end

# PORT: pl-srcfile.c delete_pending_clauses
# (swipl-devel 18168e62, src/pl-srcfile.c:1527-1554)
# DIVERGES: the database and the local data are arguments; the debug message is left out.
"The clauses of the old definition the reload did not meet again (from its current clause on) are marked erased at the reload generation (pl-srcfile.c)."
function delete_pending_clauses(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T}, def::Definition{T},
    r::p_reload{T}
)::Nothing where {T}
    rl = sf.reload::sf_reload{T}
    acquire_def(ld, def)
    cref = r.current_clause
    while cref !== nothing
        c = cref.clause::Clause{T}
        cref = cref.next

        if !GLOBALLY_VISIBLE_CLAUSE(c, r.generation) || (c.flags & CL_ERASED) != 0
            continue
        end
        if (r.predicate.flags & (P_MULTIFILE | P_DYNAMIC)) != 0 && c.owner_no != sf.index
            continue
        end

        isTabled2Definition(def) && _walk_untable(gd, ld, c)

        r.flags |= P_MODIFIED
        c.generation_erased = rl.reload_gen
    end
    release_def(ld)
    return nothing
end

# PORT: pl-srcfile.c end_reconsult_proc
# SYNC: 11.1.4 ba6496011
# (swipl-devel 18168e62, src/pl-srcfile.c:1557-1585)
# DIVERGES: the database and the local data are arguments; no memory to free (`r.args`, `r`); the debug message is left out.
"Finish the reload of one predicate; 1 when it held no predicate reference of the reload (pl-srcfile.c)."
function end_reconsult_proc(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T}, proc::Procedure{T},
    r::p_reload{T}
)::Int where {T}
    dropped_access = 0

    if (r.flags & (P_NEW | P_NO_CLAUSES)) == 0
        def = proc.definition

        r.generation < GEN_TRANSACTION_BASE && delete_pending_clauses(gd, ld, sf, def, r)
        fix_attributes(gd, sf, def, r)
        if r.generation < GEN_TRANSACTION_BASE
            reconsultFinalizePredicate(gd, ld, sf.reload::sf_reload{T}, def, r)
        end
        if (r.flags & P_CHECK_SSU) != 0
            check_ssu(gd, ld, r)
        end
    else
        dropped_access += 1
        if (r.flags & P_NO_CLAUSES) != 0
            def = proc.definition
            fix_attributes(gd, sf, def, r)
        end
    end
    return dropped_access
end

# PORT: pl-srcfile.c endReconsult
# SYNC: 11.1.4 ba6496011
# (swipl-devel 18168e62, src/pl-srcfile.c:1595-1644)
# DIVERGES: the database and the local data are arguments; the reload's procedures are an `IdDict`, walked in the order of its hash (upstream's
# table is hashed by address too); the result of
# `pl_garbage_collect_clauses` is ignored, as upstream; a listener that raised makes the result false.
"Finish a reload of `sf`: delete what the file no longer defines, make the new definitions visible, apply the attributes recorded (pl-srcfile.c)."
function endReconsult(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T}
)::Bool where {T}
    reload = sf.reload
    rc = true
    if reload !== nothing
        rc = retract_pending(gd, ld, sf, nothing)
        accessed_preds = length(reload.procedures)

        delayEvents(ld)
        delete_old_predicates(gd, ld, sf)

        for (proc, r) in reload.procedures
            accessed_preds -= end_reconsult_proc(gd, ld, sf, proc, r)
        end

        popNPredicateAccess!(ld, accessed_preds)
        @assert reload.pred_access_count == popNPredicateAccess!(ld, 0) "endReconsult: predicate references left"

        for (m, r) in reload.modules
            fix_module(m, r)
        end

        sf.number_of_clauses = reload.number_of_clauses
        sf.recount = ld.transaction.generation != 0
        sf.reload = nothing

        if (ld.reload_nesting -= 1) == 0
            ld.reload_generation = GEN_INVALID
            pending = ld.transaction.reload_pending
            if pending !== nothing
                @assert isempty(pending) "endReconsult: hidden clauses left"
                ld.transaction.reload_pending = nothing
            end
        end

        pl_garbage_collect_clauses!(gd, ld)
        sendDelayedEvents(gd, ld, true) >= 0 || return false
    end
    return rc
end

# PORT: pl-srcfile.c startConsult
# SYNC: 11.1.4 160ced419
# (swipl-devel 18168e62, src/pl-srcfile.c:1706-1719)
# DIVERGES: the database and the local data are arguments (`startReconsultFile`).
"Start consulting the source file `sf`; a second consult starts a reload (pl-srcfile.c)."
function startConsult(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T}
)::Bool where {T}
    acquireSourceFile(sf)
    sf.ltime = WallTime(ld)
    setOutdatedSourceFile(sf, false)                # SYNC: 11.1.4 160ced419
    if (sf.count += 1) > 1                          # This is a re-consult
        if !startReconsultFile(gd, ld, sf)
            releaseSourceFile(gd, ld, sf)
            return false
        end
    end
    sf.current_procedure = nothing
    return true
end

# PORT: pl-srcfile.c endConsult
# (swipl-devel 18168e62, src/pl-srcfile.c:1759-1768)
# DIVERGES: the database and the local data are arguments (`endReconsult`).
"End consulting the source file `sf` (pl-srcfile.c)."
function endConsult(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T}
)::Bool where {T}
    sf.current_procedure = nothing
    rc = endReconsult(gd, ld, sf)
    releaseSourceFile(gd, ld, sf)
    return rc
end

# ── the source-file predicates (pl-srcfile.c, R2 LB2) ────────────────────────────────────────────

# PORT: pl-srcfile.c highSourceFileIndex
# DIVERGES: the table is a vector with no hole, so the highest index is one past its length.
"One past the highest source-file index in use (pl-srcfile.c)."
highSourceFileIndex(gd::PL_global_data)::Int = length(gd.files_array) + 1

# PORT: pl-srcfile.c acquireIndexSourceFile
# SYNC: 11.1.0 6db40cf64
# DIVERGES: the database `gd` is an argument.
"The source file with number `index` with a reference to it, or `nothing` if there is none or it is being destroyed (pl-srcfile.c)."
function acquireIndexSourceFile(
    gd::PL_global_data{T}, index::Int
)::Union{Nothing, SourceFile{T}} where {T}
    PL_LOCK(gd, L_SRCFILE)
    try
        sf = indexToSourceFile(gd, index)
        (sf === nothing || sf.magic != SF_MAGIC) && return nothing
        acquireSourceFile(sf)
        return sf
    finally
        PL_UNLOCK(gd, L_SRCFILE)
    end
end

# PORT: pl-srcfile.c addModuleSourceFile
# DIVERGES: `modules` is a vector (src/pl-incl.jl); no allocation failure.
"Add module `m` to the modules of `sf`, at the END, if it is not there yet (pl-srcfile.c:465)."
function addModuleSourceFile(sf::SourceFile{T}, m::module_t{T})::Bool where {T}
    LOCKSRCFILE(sf)
    try
        if !any(x -> x === m, sf.modules)
            push!(sf.modules, m)
            @atomic m.source_refs += UInt32(1)      # see module GC (SYNC: 11.1.0 77c3148da)
        end
    finally
        UNLOCKSRCFILE(sf)
    end
    return true
end

# PORT: pl-srcfile.c delModuleSourceFile
# DIVERGES: the database and the local data are arguments (`UNLOCKSRCFILE`); `modules` is a vector; no `freeHeap`.
"Remove module `m` from the modules of `sf`; whether it was there (pl-srcfile.c)."
function delModuleSourceFile(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T}, m::module_t{T}
)::Bool where {T}
    LOCKSRCFILE(sf)
    try
        i = findfirst(x -> x === m, sf.modules)
        i === nothing && return false
        deleteat!(sf.modules, i)
        @atomic m.source_refs -= UInt32(1)          # SYNC: 11.1.0 77c3148da
        return true
    finally
        UNLOCKSRCFILE(gd, ld, sf)
    end
end

# PORT: pl-srcfile.c delAllModulesSourceFile__unlocked
# DIVERGES: the database `gd` is an argument; `modules` is a vector; no `freeHeap`. `clearHTableWP(m->public)` is the module's public table and its
# key order (src/pl-modul.jl clears both).
"Detach every module of `sf`: those whose file is `sf` forget it and their exports (pl-srcfile.c)."
function delAllModulesSourceFile__unlocked(
    gd::PL_global_data{T}, sf::SourceFile{T}
)::Nothing where {T}
    mods = copy(sf.modules)
    empty!(sf.modules)

    for m in mods
        @atomic m.source_refs -= UInt32(1)          # SYNC: 11.1.0 77c3148da
        if m.file == sf.index                       # m->file == sf
            PL_LOCK(gd, L_MODULE)                   # pl-srcfile.c:523-527
            try
                m.file = 0                          # m->file = NULL
                m.line_no = 0
                _clear_public!(m)                   # clearHTableWP(m->public)
            finally
                PL_UNLOCK(gd, L_MODULE)
            end
        end
    end

    return nothing
end

# PORT: pl-srcfile.c unloadFile
# SYNC: 11.1.4 ba6496011
# DIVERGES: the database and the local data are arguments (`delayEvents`, `sendDelayedEvents`); `DEBUG(MSG_UNLOAD, …)` is left out;
# `removeClausesPredicate!` takes `gd` first (src/pl-proc.jl); `sf.procedures` is a vector with the newest LAST (`addProcedureSourceFile` conses
# onto the front of upstream's list), so it is walked in reverse: the generation of each predicate's erased clauses follows upstream's order.
"Remove all clauses `sf` defined and detach its procedures and modules (pl-srcfile.c); false when an event listener raised."
function unloadFile(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T}
)::Bool where {T}
    deleted = 0

    delayEvents(ld)
    LOCKSRCFILE(sf)
    try
        # remove the clauses
        for proc in Iterators.reverse(sf.procedures)
            def = proc.definition

            if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0
                PL_LOCK(gd, L_PREDICATE)                # LOCKDEF(def) (SYNC: 11.1.0)
                try
                    deleted += removeClausesPredicate!(
                        gd, ld, def, (def.flags & P_MULTIFILE) != 0 ? sf.index : 0, true
                    )
                finally
                    PL_UNLOCK(gd, L_PREDICATE)
                end
            end

            if (def.flags & P_MULTIFILE) == 0
                unlinkProcedureSource(gd, ld, sf, proc)     # SYNC: 11.1.4 b71f5a8e4
                clear(def, FILE_ASSIGNED)
                clear_meta_declaration(def)
            end
        end
        if sf.recount                                   # the cached count may be smaller
            sf.number_of_clauses = UInt32(0)
            sf.recount = false
        else
            sf.number_of_clauses -= UInt32(deleted)
        end

        empty!(sf.procedures)                           # freeList(&sf->procedures)
        delAllModulesSourceFile__unlocked(gd, sf)
        sf.isfile = false
    finally
        UNLOCKSRCFILE(gd, ld, sf)
    end

    return sendDelayedEvents(gd, ld, true) >= 0
end

# PORT: pl-srcfile.c hasClausesFromSourceFile
# SYNC: 11.1.0 77c3148da
# DIVERGES: no `acquire_def`/`release_def`: a clause reference stays readable while it is reachable (Julia's memory).
"Whether `def` has a clause from `sf` that is not erased (pl-srcfile.c). The caller holds `LOCKSRCFILE(sf)`."
function hasClausesFromSourceFile(def::Definition{T}, sf::SourceFile{T})::Bool where {T}
    (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) != 0 && return false

    c = def.impl_clauses.first_clause
    while c !== nothing
        cl = c.clause::Clause{T}

        cl.owner_no == sf.index && (cl.flags & CL_ERASED) == 0 && return true
        c = c.next
    end
    return false
end

# PORT: pl-srcfile.c unlinkSourceFileModule
# (pl-srcfile.c:539-579)
# DIVERGES: the database and the local data are arguments; `PROCEDURE_dinit_goal` is looked up in `system` (`$init_goal/3`; no such
# procedure: no procedure of the file is it); the `DEBUG` lines are left out.
"""
Remove all links from `sf` to module `m`: the procedures of `m` and `m` from the modules of `sf` (pl-srcfile.c). If `sf` no longer belongs to any
module, we also drop the links to procedures of other modules for which `sf` no longer has clauses, e.g., the `system:'\$load_context_module'/3`
clause that is retracted when a temporary module is destroyed. Otherwise these links would keep `sf`. If `sf` becomes empty, it is deleted when
it is released for the last time.
"""
function unlinkSourceFileModule(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, sf::SourceFile{T},
    m::module_t{T}
)::Nothing where {T}
    dinit = isCurrentProcedure(
        sym_key(mk_sym(T, Symbol("\$init_goal"))), 3, MODULE_system(gd)
    )
    LOCKSRCFILE(sf)
    try
        i = findfirst(x -> x === m, sf.modules)         # SYNC: 11.1.0 77c3148da
        if i !== nothing
            deleteat!(sf.modules, i)
            @atomic m.source_refs -= UInt32(1)          # see module GC
        end

        filter!(sf.procedures) do proc
            def = proc.definition
            if get(m.procedures, (def.functor_name, def.arity), nothing) === proc ||
                (dinit !== nothing && dinit.definition === def) ||  # see (*) upstream
                (isempty(sf.modules) && !hasClausesFromSourceFile(def, sf))
                sf.current_procedure === proc && (sf.current_procedure = nothing)
                return false
            end
            return true
        end
    finally
        UNLOCKSRCFILE(gd, ld, sf)
    end
    return nothing
end

# Is the atom `a` the atom named `s`?
_atom_is(ld::PL_local_data{T}, a, s::Symbol) where {T} = sym_key(a) == sym_key(mk_sym(T, s))   # (`a`'s own type may be a subtype of `T`: an AltSym)

# PORT: pl-srcfile.c unify_src_file_time
"Unify `t` with the modification time of `f`, or 0 if it is no real file (pl-srcfile.c)."
function unify_src_file_time(
    ld::PL_local_data{T}, t::term_t, f::SourceFile{T}
)::Bool where {T}
    f.isfile && return PL_unify_float(ld, t, f.mtime)
    return PL_unify_integer(ld, t, 0)
end

# PORT: pl-srcfile.c $source_file as pl_source_file2_va
# (PRED_IMPL("$source_file", 2, source_file, PL_FA_TRANSPARENT); the TABLE says 0 — `PRED_DEF`'s flags
# win over `PRED_IMPL`'s, so the predicate is NOT transparent: an unqualified head is looked up in
# `system`, measured on the oracle.) pl-srcfile.c:586-605
# SYNC: 11.1.4 b71f5a8e4
"`'\$source_file'(:Head, -File)` (pl-srcfile.c): the file that defines the predicate of `Head`."
function pl_source_file2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    descr, file = PL__t0, PL__t0 + 1
    proc = get_procedure(gd, ld, descr, GP_FINDHERE)
    if proc !== nothing && isDefinedProcedure(gd, proc)
        index = LOAD_SEQ_CST(proc, Val(:source_no))
        if index != 0
            sf = acquireIndexSourceFile(gd, Int(index))
            if sf !== nothing
                rc =
                    LOAD_SEQ_CST(proc, Val(:source_no)) == index && sf.count > 0 &&
                    PL_unify_atom(ld, file, sf.name)
                releaseSourceFile(gd, ld, sf)
                return rc ? FTRUE : FFALSE
            end
        end
    end
    return FFALSE
end

# PORT: pl-srcfile.c $source_file_predicates as pl_source_file_predicates2_va
# (PRED_IMPL("$source_file_predicates", 2, source_file_predicates, 0)) — pl-srcfile.c:608-641
# DIVERGES: upstream's `sf->procedures` is a list with the NEWEST procedure first
# (`addProcedureSourceFile` conses at the head); the kernel's is a vector with the newest LAST, so it
# is walked in reverse: the answer is in the same order. A head already bound by the caller's partial list goes
# through `unify_definition`'s bound-head branch (landed with D1), as upstream's.
"`'\$source_file_predicates'(+File, -Heads)` (pl-srcfile.c): the predicates `File` defines, `user`-qualified."
function pl_source_file_predicates2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    file, A2 = PL__t0, PL__t0 + 1
    rc = false
    name = PL_get_atom_ex(ld, file)
    name === nothing && return FFALSE
    sf = lookupSourceFile(gd, name, false)
    if sf !== nothing
        if sf.count > 0
            tail = PL_copy_term_ref(ld, A2)
            head = PL_new_term_ref(ld)
            rc = true
            LOCKSRCFILE(sf)
            try
                for proc in Iterators.reverse(sf.procedures)
                    rc || break
                    rc = PL_unify_list(ld, tail, head, tail)
                    rc && (
                        rc = unify_definition(
                            gd, ld, MODULE_user(gd), head, proc.definition, 0,
                            GP_QUALIFY
                        )
                    )
                end
                rc = rc && PL_unify_nil(ld, tail)
            finally
                UNLOCKSRCFILE(gd, ld, sf)
            end
        end
        releaseSourceFile(gd, ld, sf)
    end
    return rc ? FTRUE : FFALSE
end

# PORT: pl-srcfile.c $time_source_file as pl_time_source_file3_va
# SYNC: 11.1.0 6db40cf64
# (PRED_IMPL("$time_source_file", 3, time_source_file, PL_FA_NONDETERMINISTIC)) — pl-srcfile.c:655-699;
# `ForeignRedoInt(index+1)` is `PL_retry(index + 1)` after closing the frame.
"`'\$time_source_file'(?File, ?Time, ?Type)` (pl-srcfile.c): the loaded files, their modification time and `user`/`system`."
function pl_time_source_file3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    mx = highSourceFileIndex(gd)
    file, time_, type = PL__t0, PL__t0 + 1, PL__t0 + 2
    ctl = PL_foreign_control(PL__ctx)
    if ctl == FRG_FIRST_CALL
        index = 0
    elseif ctl == FRG_REDO
        index = PL_foreign_context(PL__ctx)
    else
        return FTRUE                                    # FRG_CUTTED
    end
    fid = PL_open_foreign_frame(ld)
    while index < mx
        f = acquireIndexSourceFile(gd, index)
        if f !== nothing
            rc =
                f.count > 0 &&
                PL_unify_atom(ld, file, f.name) &&
                unify_src_file_time(ld, time_, f) &&
                PL_unify_atom(ld, type, mk_sym(T, f.system ? :system : :user))
            releaseSourceFile(gd, ld, f)
            if rc
                PL_close_foreign_frame(ld, fid)
                return PL_retry(index + 1)
            end
            PL_rewind_foreign_frame(ld, fid)
        end
        index += 1
    end
    PL_close_foreign_frame(ld, fid)
    return FFALSE
end

# ORIGINAL: upstream's own function of this name in pl-srcfile.c after our target (11.1.4, ba6496011), taken with the repair it belongs to.
# SYNC: 11.1.4 ba6496011
"""
The number of clauses of `sf`: the loader's count, but after a transactional reconsult the clauses the caller sees, until the next regular load
(pl-srcfile.c).
"""
function source_clause_count(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T}
)::Int where {T}
    sf.recount || return Int(sf.number_of_clauses)

    count = 0
    LOCKSRCFILE(sf)
    try
        for proc in sf.procedures
            def = proc.definition
            if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0
                gen = current_generation(gd, ld, def)
                acquire_def(ld, def)
                c = def.impl_clauses.first_clause
                while c !== nothing
                    cl = c.clause::Clause{T}
                    cl.owner_no == sf.index && visibleClause(ld, cl, gen) && (count += 1)
                    c = c.next
                end
                release_def(ld)
            end
        end
    finally
        UNLOCKSRCFILE(sf)
    end
    return count
end

# PORT: pl-srcfile.c $source_file_property as pl_source_file_property3_va
# SYNC: 11.1.4 160ced419
# (PRED_IMPL("$source_file_property", 3, source_file_property, 0)) — pl-srcfile.c:702-733
# `reloading` reads `sf.reload` (upstream `sf ? sf->reload != NULL : 0`). `loaded` of a file that is not known: c6087acb (swipl 10.1.20,
# `sf && sf->ltime != 0.0 ? unify : false`) fails there, as does `sf === nothing || sf.ltime == 0.0` here (H10, 10.1.19 read
# through the NULL `sf`; rows f22/f23 of test_source_file_swipl.jl).
"`'\$source_file_property'(+File, +Property, -Value)` (pl-srcfile.c)."
function pl_source_file_property3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    filename = PL_get_atom_ex(ld, A1)
    filename === nothing && return FFALSE
    property = PL_get_atom_ex(ld, A2)
    property === nothing && return FFALSE
    sf = lookupSourceFile(gd, filename, false)
    if _atom_is(ld, property, :load_count)
        rc = PL_unify_integer(ld, A3, sf === nothing ? 0 : sf.count)
    elseif _atom_is(ld, property, :reloading)
        rc = PL_unify_bool(ld, A3, sf === nothing ? false : sf.reload !== nothing)   # sf ? sf->reload != NULL : 0
    elseif _atom_is(ld, property, :outdated)                # SYNC: 11.1.4 160ced419
        rc = PL_unify_bool(ld, A3, sf !== nothing && sf.outdated)
    elseif _atom_is(ld, property, :number_of_clauses)
        rc = PL_unify_integer(ld, A3, sf === nothing ? 0 : source_clause_count(gd, ld, sf))     # SYNC: 11.1.4 ba6496011
    elseif _atom_is(ld, property, :resource)
        rc = PL_unify_bool(ld, A3, sf === nothing ? false : sf.resource)
    elseif _atom_is(ld, property, :from_state)
        rc = PL_unify_bool(ld, A3, sf === nothing ? false : sf.from_state)
    elseif _atom_is(ld, property, :loaded)
        rc = (sf === nothing || sf.ltime == 0.0) ? false : PL_unify_float(ld, A3, sf.ltime)
    else
        rc = PL_domain_error(ld, "source_file_property", A2)
    end
    sf === nothing || releaseSourceFile(gd, ld, sf)
    return rc ? FTRUE : FFALSE
end

# PORT: pl-srcfile.c $set_source_file as pl_set_source_file3_va
# (PRED_IMPL("$set_source_file", 3, set_source_file, 0)) — pl-srcfile.c:736-766
"`'\$set_source_file'(+File, +Property, +Value)` (pl-srcfile.c): only `resource` can be set."
function pl_set_source_file3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    filename = PL_get_atom_ex(ld, A1)
    filename === nothing && return FFALSE
    property = PL_get_atom_ex(ld, A2)
    property === nothing && return FFALSE
    sf = lookupSourceFile(gd, filename, false)
    if sf !== nothing
        if _atom_is(ld, property, :resource)
            v = PL_get_bool_ex(ld, A3)
            if v === nothing
                rc = false
            else
                sf.resource = v                         # (unsigned)v&0x1
                rc = true
            end
        else
            rc = PL_domain_error(ld, "source_file_property", A2)
        end
        releaseSourceFile(gd, ld, sf)
        return rc ? FTRUE : FFALSE
    end
    return PL_error(ld, ERR_EXISTENCE, mk_sym(T, :source_file), A1) ? FTRUE : FFALSE
end

# PORT: pl-srcfile.c $set_source_files as pl_set_source_files1_va
# (PRED_IMPL("$set_source_files", 1, set_source_files, 0)) — pl-srcfile.c:767-790 at the pin; qsave.pl's lock_files/1 calls it
# DIVERGES: `L_SRCFILE` is given back in a `finally`; the loop reads the file vector through
# `indexToSourceFile` (a destroyed slot is `nothing`, the C's NULL), `n` is `highSourceFileIndex(gd)`.
"`'\$set_source_files'(+Property)` (pl-srcfile.c): `system` marks every source file `system` and `from_state`, `from_state` marks every one `from_state`."
function pl_set_source_files1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1 = PL__t0
    prop = PL_get_atom_ex(ld, A1)
    prop === nothing && return FFALSE
    is_system = _atom_is(ld, prop, :system)
    if is_system || _atom_is(ld, prop, :from_state)
        PL_LOCK(gd, L_SRCFILE)
        try
            n = highSourceFileIndex(gd)                 # n = highSourceFileIndex()
            for i in 1:(n - 1)                          # for(i=1; i<n; i++)
                f = indexToSourceFile(gd, i)
                if f !== nothing
                    is_system && (f.system = true)      # if ( prop == ATOM_system ) f->system = true
                    f.from_state = true
                end
            end
        finally
            PL_UNLOCK(gd, L_SRCFILE)
        end
        return FTRUE
    end
    return PL_domain_error(ld, "source_property", A1) ? FTRUE : FFALSE
end

# PORT: pl-srcfile.c $clause_from_source as pl_clause_from_source4_va
# (PRED_IMPL("$clause_from_source", 4, clause_from_source, 0)) — pl-srcfile.c:1820-1903
# DIVERGES: `sf->procedures` is a vector with the newest LAST (see
# `pl_source_file_predicates2_va`), so it is walked in reverse for upstream's order (clauses of one line are returned in the order the
# walk finds them); the buffer is a `Vector`. As upstream, the answer's `rc` after the loop is that of `PL_unify_nil(tail)` alone: a
# `PL_unify_list` or `PL_unify_clref` that failed (`rc = false; break`) is overwritten by it.
"`'\$clause_from_source'(+Owner, +File, +Line, -Clauses)` (pl-srcfile.c): the clauses of `Owner` that start on the last line at or before `Line` in `File`."
function pl_clause_from_source4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    owner, file, line, clauses = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    owner_name = PL_get_atom_ex(ld, owner)
    owner_name === nothing && return FFALSE
    file_name = PL_get_atom_ex(ld, file)
    file_name === nothing && return FFALSE
    ln = PL_get_integer_ex(ld, line)
    ln === nothing && return FFALSE
    of = lookupSourceFile(gd, owner_name, false)
    of === nothing && return FFALSE

    rc = false
    sf = nothing
    buf = Clause{T}[]
    c = nothing                                         # Clause c = NULL
    found = true
    source_no = 0
    if sym_key(file_name) == sym_key(owner_name)
        source_no = of.index
    else
        sf = lookupSourceFile(gd, file_name, false)
        if sf === nothing
            found = false                               # goto out
        else
            source_no = sf.index
        end
    end

    if found
        LOCKSRCFILE(of)
        try
            for proc in Iterators.reverse(of.procedures)
                def = getProcDefinition(gd, ld, proc)       # the thread's instance of a thread-local predicate
                if (def.flags & P_FOREIGN) == 0
                    acquire_def(ld, def)
                    cref = def.impl_clauses.first_clause
                    while cref !== nothing
                        cl = cref.clause::Clause{T}
                        if cl.source_no == source_no && ln >= Int(cl.line_no)
                            if c === nothing || c.line_no < cl.line_no
                                c = cl
                                empty!(buf)                 # emptyBuffer(&buf, 512)
                                push!(buf, cl)
                            elseif c !== nothing && c.line_no == cl.line_no
                                push!(buf, cl)
                            end
                        end
                        cref = cref.next
                    end
                    release_def(ld)
                end
            end
        finally
            UNLOCKSRCFILE(gd, ld, of)
        end

        if !isempty(buf)
            tail = PL_copy_term_ref(ld, clauses)
            head = PL_new_term_ref(ld)
            for cl in buf
                if !PL_unify_list(ld, tail, head, tail) || !PL_unify_clref(gd, ld, head, cl)
                    rc = false
                    break
                end
            end
            rc = PL_unify_nil(ld, tail)
        end
    end

    releaseSourceFile(gd, ld, of)
    sf === nothing || releaseSourceFile(gd, ld, sf)
    return rc ? FTRUE : FFALSE
end

# PORT: pl-srcfile.c $unload_file as pl_unload_file1_va
# (PRED_IMPL("$unload_file", 1, unload_file, 0)) — pl-srcfile.c:845-885
# DIVERGES: `sf->modules` is already empty when the loop after `unloadFile` runs (`delAllModulesSourceFile__unlocked` cleared it), as in upstream:
# the loop is ported as written and does nothing. A file that is not known is not an error: true.
"`'\$unload_file'(+Name)`: remove all traces of a loaded file; a system file is a permission error (pl-srcfile.c)."
function pl_unload_file1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1 = PL__t0

    name = PL_get_atom_ex(ld, A1)
    name === nothing && return FFALSE

    sf = lookupSourceFile(gd, name, false)
    if sf !== nothing
        if sf.system
            rc = PL_error(
                ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :unload), mk_sym(T, :file), A1
            )
        else
            if unloadFile(gd, ld, sf)
                for m in copy(sf.modules)
                    LOCKMODULE(m)                   # pl-srcfile.c:866-872
                    try
                        m.file = 0                  # m->file = NULL
                        m.line_no = 0
                        delModuleSourceFile(gd, ld, sf, m)
                        _clear_public!(m)           # clearHTableWP(m->public)
                        setSuperModule(gd.modules, ld, m, MODULE_user(gd))
                    finally
                        UNLOCKMODULE(m)
                    end
                end
                rc = true
            else
                rc = false
            end
        end

        releaseSourceFile(gd, ld, sf)
        return rc ? FTRUE : FFALSE
    end

    return FTRUE
end

# PORT: pl-srcfile.c $start_consult as pl_start_consult2_va
# (PRED_IMPL("$start_consult", 2, start_consult, 0)) — pl-srcfile.c:1726-1757
"`'\$start_consult'(+Id, +Modified)` (pl-srcfile.c): start consulting `Id`; `Modified` is 0 or the file's time."
function pl_start_consult2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    file, modified = PL__t0, PL__t0 + 1
    name = PL_get_atom_ex(ld, file)
    name === nothing && return FFALSE
    i = PL_get_integer(ld, modified)
    if i !== nothing && i == 0
        isfile = false
        mtime = 0.0
    else
        m = PL_get_float_ex(ld, modified)
        m === nothing && return FFALSE
        isfile = true
        mtime = m
    end
    sf = lookupSourceFile(gd, name, true)::SourceFile{T}
    sf.mtime = mtime
    sf.isfile = isfile
    startConsult(gd, ld, sf)
    releaseSourceFile(gd, ld, sf)
    return FTRUE
end

# PORT: pl-srcfile.c $fixup_reconsult as pl_fixup_reconsult1_va
# (PRED_IMPL("$fixup_reconsult", 1, fixup_reconsult, 0)) — pl-srcfile.c:1772-1790
# DIVERGES: `current_procedure` is cleared AFTER the release, as upstream writes it.
"`'\$fixup_reconsult'(+Id)` (pl-srcfile.c): finish the reload of `Id` (nothing to do without a reload)."
function pl_fixup_reconsult1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    rc = false
    name = PL_get_atom_ex(ld, PL__t0)
    if name !== nothing
        sf = lookupSourceFile(gd, name, false)
        if sf !== nothing
            rc = endReconsult(gd, ld, sf)
            releaseSourceFile(gd, ld, sf)
            sf.current_procedure = nothing
        end
    end
    return rc ? FTRUE : FFALSE
end

# PORT: pl-srcfile.c $end_consult as pl_end_consult1_va
# (PRED_IMPL("$end_consult", 1, end_consult, 0)) — pl-srcfile.c:1792-1808; `endConsult` releases the
# reference `startConsult` took, this the one the lookup took.
"`'\$end_consult'(+Id)` (pl-srcfile.c): end consulting `Id`."
function pl_end_consult1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    rc = false
    name = PL_get_atom_ex(ld, PL__t0)
    if name !== nothing
        sf = lookupSourceFile(gd, name, false)
        if sf !== nothing
            rc = endConsult(gd, ld, sf)
            releaseSourceFile(gd, ld, sf)
        end
    end
    return rc ? FTRUE : FFALSE
end

# PORT: pl-srcfile.c flush_procedure as flush_procedure!
# (swipl-devel 18168e62, src/pl-srcfile.c:1661-1684)
# DIVERGES: the database and the local data are arguments (`delete_pending_clauses`, `reloadContext`).
"Finalize the definition of `proc` with respect to the file `sf` being reloaded (pl-srcfile.c)."
function flush_procedure!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::SourceFile{T}, proc::Procedure{T}
)::Bool where {T}
    reload = sf.reload
    if reload !== nothing
        r = get(reload.procedures, proc, nothing)
        if transactional_reload(ld, proc.definition)        # SYNC: 11.1.4 ba6496011
            r === nothing || (r.current_clause = nothing)
            return retract_pending(gd, ld, sf, proc.definition)
        end
        if r !== nothing
            if (r.flags & (P_NEW | P_NO_CLAUSES)) == 0
                def = proc.definition

                delete_pending_clauses(gd, ld, sf, def, r)
                fix_attributes(gd, sf, def, r)
                reconsultFinalizePredicate(gd, ld, reload, def, r)
            end
        else
            delete_old_predicate(gd, ld, sf, proc)
            reloadContext(gd, ld, sf, proc)
        end
    end
    return true
end

# PORT: pl-srcfile.c flush_predicate
# DIVERGES: the module `LD->modules.source` is an index; the database is an argument.
"Flush the predicate indicator `pred` with respect to the file being read, if any (pl-srcfile.c)."
function flush_predicate(ld::PL_local_data{T}, pred::term_t)::Bool where {T}
    gd = _query_gd(ld)
    ReadingSource(ld) || return true                    # not reading source; nothing to flush
    sf = lookupSourceFile(gd, ld.read_source.file::T, true)::SourceFile{T}
    rc = false
    name, arity, mi = get_functor(gd, ld, pred, ld.modules_source, 0, GF_PROCEDURE)
    if arity >= 0
        proc = isCurrentProcedure(sym_key(name), arity, gd.modules[mi])
        proc === nothing || (rc = flush_procedure!(gd, ld, sf, proc))
    end
    releaseSourceFile(gd, ld, sf)
    return rc
end

# PORT: pl-srcfile.c $flush_predicate as pl_flush_predicate1_va
# (PRED_IMPL("$flush_predicate", 1, flush_predicate, 0)) — pl-srcfile.c:1943-1948
"`'\$flush_predicate'(+Predicate, +File)` (pl-srcfile.c): finalize the definition of `Predicate` wrt. the file being read."
function pl_flush_predicate1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return flush_predicate(ld, PL__t0) ? FTRUE : FFALSE
end

# PORT: pl-srcfile.c $flushed_predicate as pl_flushed_predicate1_va
# (PRED_IMPL("$flushed_predicate", 1, flushed_predicate, 0)) — pl-srcfile.c:1957-1983
"`'\$flushed_predicate'(:Head)` (pl-srcfile.c): true when the finalized definition of `Head` is defined."
function pl_flushed_predicate1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1 = PL__t0
    head = PL_new_term_ref(ld)
    ok, mi = PL_strip_module(gd, ld, A1, ld.modules_source, head)
    ok || return FFALSE
    nf = PL_get_functor(ld, head)
    if nf === nothing
        return PL_type_error(ld, "callable", A1) ? FTRUE : FFALSE
    end
    proc = isCurrentProcedure(sym_key(nf[1]), nf[2], gd.modules[mi])
    proc === nothing && return FFALSE
    ReadingSource(ld) || return isDefinedProcedure(gd, proc) ? FTRUE : FFALSE
    sf = lookupSourceFile(gd, ld.read_source.file::T, true)::SourceFile{T}
    flush_procedure!(gd, ld, sf, proc)
    rc = isDefinedProcedure(gd, proc)
    releaseSourceFile(gd, ld, sf)
    return rc ? FTRUE : FFALSE
end

# PORT: pl-srcfile.c BeginPredDefs as PL_predicates_from_srcfile
# DIVERGES: the entries of the predicates the kernel has ported, in upstream's order (pl-srcfile.c:1987-1999);
# `PRED_DEF` ors in `PL_FA_VARARGS`.
"pl-srcfile.c's registration table (`BeginPredDefs(srcfile)`): the ported entries."
const PL_predicates_from_srcfile = (
    PL_extension("\$source_file", 2, pl_source_file2_va, PL_FA_VARARGS),
    PL_extension(
        "\$source_file_predicates", 2, pl_source_file_predicates2_va, PL_FA_VARARGS
    ),
    PL_extension(
        "\$time_source_file", 3, pl_time_source_file3_va,
        PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("\$source_file_property", 3, pl_source_file_property3_va, PL_FA_VARARGS),
    PL_extension("\$set_source_file", 3, pl_set_source_file3_va, PL_FA_VARARGS),
    PL_extension("\$unload_file", 1, pl_unload_file1_va, PL_FA_VARARGS),
    PL_extension("\$clause_from_source", 4, pl_clause_from_source4_va, PL_FA_VARARGS),
    PL_extension("\$start_consult", 2, pl_start_consult2_va, PL_FA_VARARGS),
    PL_extension("\$end_consult", 1, pl_end_consult1_va, PL_FA_VARARGS),
    PL_extension("\$fixup_reconsult", 1, pl_fixup_reconsult1_va, PL_FA_VARARGS),
    PL_extension("\$set_source_files", 1, pl_set_source_files1_va, PL_FA_VARARGS),
    PL_extension("\$flush_predicate", 1, pl_flush_predicate1_va, PL_FA_VARARGS),
    PL_extension("\$flushed_predicate", 1, pl_flushed_predicate1_va, PL_FA_VARARGS)
)
