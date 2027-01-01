# UPSTREAM: swipl-devel src/pl-dbref.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-dbref.h @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  2010-2019, VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: All rights reserved.
# allow-new-artifact: a port of upstream src/pl-dbref.c (read at the pin cbf4e189 with git show), at its mirrored path
#
# DATABASE REFERENCES (pl-dbref.c), since R2's D1 (D-0227 item 6; design evidence/r2/design/flags_rest.md
# §4 D11): a CLAUSE REFERENCE is an atom of the non-text blob type `clause` (`clause_blob`:
# `PL_BLOB_UNIQUE`), made by `lookup_clref`/`PL_unify_clref`/`PL_put_clref` and read back by
# `clause_clref`, `PL_get_dbref` and `PL_get_clref`. `assert/2`, `asserta/2`, `assertz/2`, the `Ref` of
# `'$record_clause'/4` and `erase/1` (src/pl-rec.jl) are its first users; `clause/3`, `nth_clause/3`,
# `instance/2` and the rest of pl-comp.c's `PL_unify_clref` callers come with their own steps.
#
# DIVERGES, representation only. Upstream's payload is a `clause_ref` holding the `Clause` POINTER
# (`lookup_clref`: `ref.value.clause = clause`); a Julia object has no stable address, so the
# payload is the clause's NUMBER in the database's table of referenced clauses (`gd.clause_refs`, its
# inverse `gd.clause_serials`): 8 bytes, one atom per clause (`PL_BLOB_UNIQUE`), the number given the
# first time a reference to the clause is made. The table keeps the clause alive for as long as its
# atom lives; `release_clause_blob` empties the slot and forgets the number, which is not given out again. Two clause references compare in the standard
# order by creation of the BLOB (BLOB's known difference, D-0200: upstream's order is the address).
# The written form `<clause>(0x…)` is the term interface's (`write_clause_ref`'s `%p` of the clause is
# the blob's handle there).
#
# Since R2's D2, a RECORD REFERENCE is an atom of the blob type `record` (`record_blob`: `PL_BLOB_UNIQUE`),
# made by `PL_unify_recref` and read back by `PL_get_dbref` and `PL_get_recref`, for `recorda/3`, `recordz/3`,
# `recorded/3`, `instance/2` and `erase/1` (src/pl-rec.jl). Its payload is the reference's number in
# `gd.record_refs` (`RecordRef.serial`), as the clause blob's; upstream's is the `RecordRef` pointer.
#
# STILL WITHOUT CODE (checked at cdef44bd6): `GD->clauses.db_erased_refs` (a counter nothing
# reads). `clause_blob` installs `write`, `acquire`, `save` and `load`, `record_blob` `write` and `acquire` (the writer
# calls `write`, pl-write.jl, and `lookupBlob` `acquire`; src/pl-qlf.jl calls `save` and `load`). Both have their `release`.
# The `%p` of the hooks is the number the clause or the record reference has in the database's table.

# PORT: pl-dbref.h db_ref_type as DB_REF_CLAUSE
# DIVERGES: Int constants (the repo's precedent, `when_status`: an `@enum` would need a `_enum_hash`
# entry in the static-analysis manifest for two values).
"`PL_get_dbref`'s answer: the reference names a clause (pl-dbref.h `DB_REF_CLAUSE`)."
const DB_REF_CLAUSE = 0
"`PL_get_dbref`'s answer: the reference names a record (pl-dbref.h `DB_REF_RECORD`)."
const DB_REF_RECORD = 1

# ORIGINAL (S13HOT2): upstream stores and reads the pointer itself; the two directions, with no array on the way.
"The 8 bytes of `serial`, little-endian."
function _serial_bytes(serial::Int)::Vector{UInt8}
    b = Vector{UInt8}(undef, 8)
    for i in 1:8
        b[i] = (serial >> (8 * (i - 1))) % UInt8
    end
    return b
end

# ORIGINAL (S13HOT2): see `_serial_bytes`.
"The number in the first 8 bytes of a blob's `name`, little-endian."
function _blob_serial(name::AbstractVector{UInt8})::Int64
    x = UInt64(0)
    for i in 1:8
        x |= UInt64(name[i]) << (8 * (i - 1))
    end
    return reinterpret(Int64, x)
end

# ORIGINAL: the payload of a clause blob (upstream: the 24 bytes of a `clause_ref` with `value.clause` set).
"The 8 bytes of a clause blob: the clause's number in `gd.clause_refs`, little-endian."
_clref_bytes(serial::Int)::Vector{UInt8} = _serial_bytes(serial)

# ORIGINAL: the payload of a record blob (upstream: the 8 bytes of a `recref`, the `RecordRef` pointer).
"The 8 bytes of a record blob: the reference's number in `gd.record_refs`, little-endian."
_recref_bytes(serial::Int)::Vector{UInt8} = _serial_bytes(serial)

# ORIGINAL: upstream's `((recref*)PL_blob_data(aref, NULL, NULL))->record` with the type test of its
# callers (`type == &record_blob`), as `clause_clref` for the clause blob.
"The record reference the blob `aref` names, or `nothing` when `aref` is no record blob."
function recref_record(
    gd::PL_global_data{T}, aref::T
)::Union{Nothing, RecordRef{T}} where {T}
    is_blob(aref) || return nothing
    at = atomValue(gd.atoms, blob_handle(aref))
    at.type === record_blob || return nothing                   # type == &record_blob
    serial = _blob_serial(at.name)
    return gd.record_refs[Int(serial)]
end

# PORT: pl-dbref.c compare_dbref
# SYNC: 10.1.21
# DIVERGES: the payload is the number that stands in for the pointer of the clause or record, so the order is that of the first reference;
# the calling form of a `compare` slot is `_blob_compare`'s (src/pl-prims.jl): two atom words.
"The order of two clause or record references, by their payload (pl-dbref.c)."
function compare_dbref(ld::PL_local_data, a1::word, a2::word)::Int
    p1 = reinterpret(Int64, view(atomValue(ld.atoms, a1).name, 1:8))[1]
    p2 = reinterpret(Int64, view(atomValue(ld.atoms, a2).name, 1:8))[1]
    return if p1 < p2
        -1
    elseif p1 > p2
        1
    else
        0
    end
end

# PORT: pl-dbref.c write_record_ref
# DIVERGES: the `%p` of `ref->record` (the
# `RecordRef` pointer) is the reference's number in `gd.record_refs` (`ref.serial`), in hex with `0x`; the blob's payload is the
# argument (`PL_blob_data`); `flags` is unused, as upstream.
"Write the record blob of `ref` as `<record>(0x…)` to `s` (pl-dbref.c `write_record_ref`); true."
function write_record_ref(s::IOSTREAM, ref::RecordRef{T}, flags::Int)::Bool where {T}
    Sfputs("<record>(0x" * string(ref.serial; base=16) * ")", s)  # Sfprintf(s, "<record>(%p)", ref->record)
    return true
end

# PORT: pl-dbref.c acquire_record
# DIVERGES: the reference is the argument (`PL_blob_data(aref, NULL, NULL)->record`); called through the slot by
# `lookupBlob` for a new atom.
"A record blob was created: mark its record as having a database reference (pl-dbref.c)."
function acquire_record(ref::RecordRef{T})::Nothing where {T}
    set(ref, R_DBREF)                                        # set(ref->record->record, R_DBREF)
    return nothing
end

"The `acquire` slot of `record_blob`: `acquire_record` of the reference (`PL_blob_data`)."
acquire_record(ref::RecordRef{T}, aref::UInt64) where {T} = acquire_record(ref)

# PORT: pl-dbref.c release_record
# DIVERGES: called through the slot (the method below `write_record_ref`'s); the reference is the argument; `unallocRecordRef` frees nothing (Julia's GC; the
# reference of a removed record keeps `record === nothing`, src/pl-rec.jl `freeRecordRef`).
"A record blob is released: its record has no database reference any more (pl-dbref.c)."
function release_record(ref::RecordRef{T})::Bool where {T}
    if ref.record !== nothing                                   # if ( ref->record->record )
        clear(ref, R_DBREF)                                   #   clear(ref->record->record, R_DBREF)
    else
        unallocRecordRef(ref)                                   # else unallocRecordRef(ref->record)
    end
    return true
end

# PORT: pl-dbref.c initDBRef
# DIVERGES: the database's atom table is the argument; the types' name atoms are the built-in
# `ATOM_record` and `ATOM_clause`, no new atom. Called by the database's constructor where pl-setup.c:146
# calls it, so the types exist before the first reference is made and their ranks in the standard order
# are upstream's (stream < clause < record < mutex, measured on swipl 10.1.19: the later a type is
# registered, the lower its rank, `blob_registration`; audit D-0230 item 2): `record_blob` FIRST, as
# upstream. A lazily registered type would rank by first use.
"Register the database blob types of pl-dbref.c in `atoms` (pl-dbref.c)."
function initDBRef!(atoms::atoms_t)::Nothing
    PL_register_blob_type(atoms, record_blob, builtin_atom("record"))
    PL_register_blob_type(atoms, clause_blob, builtin_atom("clause"))
    return nothing
end

# PORT: pl-dbref.c acquire_clause_blob
# DIVERGES: the clause blob is the argument (`PL_blob_data(aref, NULL, NULL)->value.clause`); called by
# `lookup_clref` for an atom it has just created, where upstream's `lookupBlob` calls the hook.
"A clause blob was created: mark its clause as having a database reference (pl-dbref.c)."
function acquire_clause_blob(gd::PL_global_data{T}, aref::T)::Nothing where {T}
    return acquire_clause_blob(clause_clref(gd, aref)::Clause{T}, blob_handle(aref))
end

"The `acquire` slot of `clause_blob`: mark the clause as referenced (`PL_blob_data` is the clause)."
function acquire_clause_blob(clause::Clause, aref::UInt64)::Nothing
    ATOMIC_OR(clause, Val(:flags), DBREF_CLAUSE)            # set(ref->value.clause, DBREF_CLAUSE)
    return nothing
end

# PORT: pl-dbref.c release_clause_blob
# SYNC: 10.1.21: DBREF_CLAUSE is cleared with a compare and swap, against `freeClause`, which tests it and sets
# DBREF_ERASED_CLAUSE. One of the two sees the bit of the other, so the clause is released exactly once.
# DIVERGES: called through the slot (the method below it); the clause is the argument (`PL_blob_data(aref, NULL, NULL)->value.clause`);
# `GD->clauses.db_erased_refs` is without code (see the file header); `unallocClause!` gives the source files back, the memory is Julia's.
"A clause blob is released: its clause has no database reference any more (pl-dbref.c)."
function release_clause_blob(gd::PL_global_data{T}, clause::Clause{T})::Bool where {T}
    flags = clause.flags
    while !COMPARE_AND_SWAP_UINT(clause, Val(:flags), flags, flags & ~DBREF_CLAUSE)
        flags = clause.flags
    end
    if (flags & DBREF_ERASED_CLAUSE) != 0
        unallocClause!(gd, clause)
    end
    return true
end

# DIVERGES (the slot): the clause is found by the blob's number; its slot of `gd.clause_refs` is emptied and its key of `gd.clause_serials`
# deleted where upstream's bytes go with the atom. A live clause stays in its predicate; `lookup_clref` gives it a new blob when one is asked for.
"The `release` slot of `clause_blob`: `release_clause_blob` of the clause the atom word `aref` names, which is then forgotten; true."
function release_clause_blob(ld::PL_local_data{T}, aref::word)::Bool where {T}
    gd = _query_gd(ld)
    serial = Int(_blob_serial(atomValue(gd.atoms, aref).name))
    clause = gd.clause_refs[serial]
    clause === nothing && return true                           # released before
    release_clause_blob(gd, clause)
    lock(gd.clause_refs.lock)
    try
        delete!(gd.clause_serials, clause)
    finally
        unlock(gd.clause_refs.lock)
    end
    gd.clause_refs[serial] = nothing                            # the blob's bytes are freed with the atom
    return true
end

# PORT: pl-dbref.c write_clause_ref
# DIVERGES: the `%p` of the clause is its number in `gd.clause_serials` (the payload of the blob), in hex with `0x` as `%p` prints; `s` is the
# output stream (`Sfprintf` is `Sfputs`); `flags` is unused, as upstream. A clause with no number (no reference was ever made) is
# a caller error: the lookup raises a KeyError.
"Write the clause blob `aref` as `<clause>(0x…)` to `s` (pl-dbref.c `write_clause_ref`); true."
function write_clause_ref(
    s::IOSTREAM, gd::PL_global_data{T}, aref::T, flags::Int
)::Bool where {T}
    clause = clause_clref(gd, aref)::Clause{T}                  # ref->value.clause
    Sfputs("<clause>(0x" * string(clause_serial(gd, clause); base=16) * ")", s)
    return true
end

# PORT: pl-dbref.c save_clause_ref
# DIVERGES: `fd` is unused and left out, as upstream; `%p` is the clause's
# number (hex, `0x`). The warning is `PL_warningX`'s (the text is built by the caller).
"Refuse to save the clause blob `aref`: a warning, and false (pl-dbref.c `save_clause_ref`)."
function save_clause_ref(
    gd::PL_global_data{T}, ld::PL_local_data{T}, aref::T
)::Bool where {T}
    clause = clause_clref(gd, aref)::Clause{T}
    return PL_warningX(
        gd, ld,
        "Cannot save reference to <clause>(0x" *
        string(clause_serial(gd, clause); base=16) * ")"
    )
end

# PORT: pl-dbref.c load_clause_ref
# DIVERGES: the local data is an argument (`PL_new_atom` needs the table); `fd` is not read, as upstream. The reader of a qlf file calls the slot (src/pl-qlf.jl).
"The atom a loaded clause blob becomes: `<saved-clause-ref>` (pl-dbref.c `load_clause_ref`)."
function load_clause_ref(ld::PL_local_data, fd::IOSTREAM)::word
    return lookupAtom(_query_gd(ld).atoms, Vector{UInt8}(codeunits("<saved-clause-ref>")))   # PL_new_atom
end

# ORIGINAL: the hooks above in the form of the `write` and `save` slots of `PL_blob_t` (`(ld, out, aref, flags)`,
# `(ld, aref, fd)`, `aref` the atom word): upstream's C functions have that signature themselves.
"The `write` slot of `clause_blob`: `write_clause_ref` of the atom word `aref`."
function write_clause_ref(
    ld::PL_local_data{T}, out::IOSTREAM, aref::word, flags::Int
)::Bool where {T}
    gd = _query_gd(ld)
    return write_clause_ref(out, gd, _blob_term!(gd.atoms, gd.atom_symbols, T, aref), flags)
end

"The `save` slot of `clause_blob`: `save_clause_ref` of the atom word `aref`."
function save_clause_ref(ld::PL_local_data{T}, aref::word, fd::IOSTREAM)::Bool where {T}
    gd = _query_gd(ld)
    return save_clause_ref(gd, ld, _blob_term!(gd.atoms, gd.atom_symbols, T, aref))
end

"The `write` slot of `record_blob`: `write_record_ref` of the reference the atom word `aref` names."
function write_record_ref(
    ld::PL_local_data{T}, out::IOSTREAM, aref::word, flags::Int
)::Bool where {T}
    gd = _query_gd(ld)
    serial = _blob_serial(atomValue(gd.atoms, aref).name)
    return write_record_ref(out, gd.record_refs[Int(serial)]::RecordRef{T}, flags)
end

# DIVERGES (the slot): the reference is found by the blob's number, whose slot of `gd.record_refs` is emptied where upstream's bytes go with the
# atom; the number is not given out again. The record of a live reference stays in its list; `PL_unify_recref` gives it a new blob when
# one is asked for (upstream: `lookupBlob` makes a new atom of the same pointer). No object keeps the atom.
# SYNC: 10.1.21: `freeRecordRef` runs under L_RECORD, and we may run with L_REHASH_ATOMS held, so we must not wait for L_RECORD.
"""
The `release` slot of `record_blob`: `release_record` of the reference the atom word `aref` names, which is then forgotten. False when L_RECORD is
busy: the hook is called again later.
"""
function release_record(ld::PL_local_data{T}, aref::word)::Bool where {T}
    gd = _query_gd(ld)
    serial = Int(_blob_serial(atomValue(gd.atoms, aref).name))
    ref = gd.record_refs[serial]
    ref === nothing && return true                              # released before
    PL_TRYLOCK(gd, L_RECORD) || return false
    try
        release_record(ref)
    finally
        PL_UNLOCK(gd, L_RECORD)
    end
    lock(gd.record_refs.lock)
    try
        ref.serial = 0
    finally
        unlock(gd.record_refs.lock)
    end
    gd.record_refs[serial] = nothing                            # the blob's bytes are freed with the atom
    return true
end

# PORT: pl-dbref.c clause_blob
# SYNC: 10.1.21 (`compare`, `PL_BLOB_LOCAL`). DIVERGES: no `PL_BLOB_NOCOPY`: the payload is the number that stands for the pointer, so it is the bytes
# that are compared and not the identity of the object.
"The blob type of a clause reference (pl-dbref.c `clause_blob`): unique by payload, non-text, named `clause`."
const clause_blob = PL_blob_t(
    PL_BLOB_UNIQUE | PL_BLOB_LOCAL,
    "clause",
    release_clause_blob,
    compare_dbref,
    write_clause_ref,
    acquire_clause_blob,
    save_clause_ref,
    load_clause_ref
)

# PORT: pl-dbref.c record_blob
# `save` and `load` are NULL upstream as here. SYNC: 10.1.21 (`compare`, `PL_BLOB_LOCAL`). DIVERGES: no `PL_BLOB_NOCOPY`, as `clause_blob`.
"The blob type of a record reference (pl-dbref.c `record_blob`): unique by payload, non-text, named `record`."
const record_blob = PL_blob_t(
    PL_BLOB_UNIQUE | PL_BLOB_LOCAL,
    "record",
    release_record,
    compare_dbref,
    write_record_ref,
    acquire_record,
    nothing,
    nothing
)

# ORIGINAL: the number of a clause stands in for its pointer. Two threads that ask for the first reference of one clause must get one
# number: the search and the add are one step under the lock of `gd.clause_refs`, which also guards `gd.clause_serials` (an `IdDict`
# may not be read while it grows). No atom function is called under the lock: `lookupBlob` may wait for a release, which takes it.
"The number of `clause` in `gd.clause_refs`, given out if it has none."
function _clause_serial!(gd::PL_global_data{T}, clause::Clause{T})::Int where {T}
    lock(gd.clause_refs.lock)
    try
        serial = get(gd.clause_serials, clause, 0)
        if serial == 0 || gd.clause_refs[serial] !== clause     # none, or a released one
            push!(gd.clause_refs, clause)
            serial = length(gd.clause_refs)
            gd.clause_serials[clause] = serial
        end
        return serial
    finally
        unlock(gd.clause_refs.lock)
    end
end

"The number of `clause`, which has one (a KeyError otherwise)."
function clause_serial(gd::PL_global_data{T}, clause::Clause{T})::Int where {T}
    lock(gd.clause_refs.lock)
    try
        return gd.clause_serials[clause]
    finally
        unlock(gd.clause_refs.lock)
    end
end

# PORT: pl-dbref.c lookup_clref
# DIVERGES: the database and its tables are the arguments; the clause gets its number on its first
# reference (the payload, see the file header); returns the blob TERM of type `T` (`_blob_term!`), where
# upstream returns the `atom_t`. A collection may release the clause's old atom between the number and `lookupBlob` (which waits for the
# release to end): the slot of the number is empty then, and the clause gets a new number. Once the atom is counted its slot stays.
# SYNC: 10.1.21: with the engine `ld` a new reference is a local atom (`PL_BLOB_LOCAL`); without it the atom is shared, and a local one is promoted.
"The clause blob of `clause`: one atom per clause, made if there is none (pl-dbref.c)."
function lookup_clref(
    gd::PL_global_data{T}, clause::Clause{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::T where {T}
    while true
        serial = _clause_serial!(gd, clause)
        bytes = _clref_bytes(serial)
        w, _ = lookupBlob(gd.atoms, bytes, length(bytes), clause_blob, clause, ld)
        gd.clause_refs[serial] === clause &&
            return _blob_term!(gd.atoms, gd.atom_symbols, T, w)
        PL_unregister_atom(gd.atoms, w, ld)                     # the number was released meanwhile
    end
end

# PORT: pl-dbref.c lookup_shared_clref
# SYNC: 10.1.21
"As `lookup_clref`, for a reference kept in data that other threads may access (pl-dbref.c)."
function lookup_shared_clref(
    gd::PL_global_data{T}, clause::Clause{T}, ld::Union{Nothing, PL_local_data{T}}=nothing
)::T where {T}
    a = lookup_clref(gd, clause, ld)

    promoteAtomIfLocal(gd.atoms, blob_handle(a), ld)
    return a
end

# PORT: pl-dbref.c foreignLocalClause
# SYNC: 10.1.21
# DIVERGES: the database and the local data are arguments; the module is the definition's index into `gd.modules`.
"""
Whether `cl` is a clause of a thread-local predicate of another thread (pl-dbref.c). Only the owner may access such a clause; other
threads that get hold of a reference to it get a permission error.
"""
function foreignLocalClause(
    gd::PL_global_data{T}, ld::PL_local_data{T}, cl::Clause{T}
)::Bool where {T}
    def = cl.predicate
    (def.flags & P_LOCALISED) == 0 && return false
    proc = isCurrentProcedure(sym_key(def.name), def.arity, gd.modules[def.module_])
    return proc === nothing ||
           getProcDefinitionForThread(proc.definition, ld.thread_info.pl_tid) !== def
end

# PORT: pl-dbref.c foreign_local_clause_error
# SYNC: 10.1.21
"Raise `permission_error(access, thread_local_clause, Ref)`; false (pl-dbref.c)."
foreign_local_clause_error(ld::PL_local_data{T}, ref::term_t) where {T} = PL_error(
    ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :access), mk_sym(T, :thread_local_clause),
    ref
)

# PORT: pl-dbref.c clause_dbref
# SYNC: 10.1.21
# DIVERGES: the database is an argument. Note that the clause may be erased.
"The clause the clause reference `aref` names, or `nothing` when `aref` is none (pl-dbref.c)."
function clause_dbref(gd::PL_global_data{T}, aref::T)::Union{Nothing, Clause{T}} where {T}
    is_blob(aref) || return nothing
    return clause_of_word(gd, blob_handle(aref))
end

# ORIGINAL: the name `clause_dbref` had before 10.1.21, for its callers in other files.
"`clause_dbref` under its earlier name."
clause_clref(gd::PL_global_data{T}, aref::T) where {T} = clause_dbref(gd, aref)

# ORIGINAL: `clause_clref` of an atom word, as the queues of a monotonic dependency hold it (src/pl-tabling.jl).
"The clause the atom word `w` names, or `nothing` when `w` is no clause blob."
function clause_of_word(gd::PL_global_data{T}, w::word)::Union{Nothing, Clause{T}} where {T}
    at = atomValue(gd.atoms, w)
    at.type === clause_blob || return nothing                   # type == &clause_blob
    serial = reinterpret(Int64, view(at.name, 1:8))[1]
    return gd.clause_refs[Int(serial)]
end

# PORT: pl-dbref.c PL_unify_clref
# DIVERGES: the database and the local data are arguments.
"Unify the term reference `t` with the reference to `clause` (pl-dbref.c)."
function PL_unify_clref(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, clause::Clause{T}
)::Bool where {T}
    a = lookup_clref(gd, clause, ld)
    rc = PL_unify_atomic(ld, t, a)
    PL_unregister_atom(ld, a)               # lookup_clref's lookupBlob took it
    return rc
end

# PORT: pl-dbref.c PL_put_clref
# DIVERGES: as `PL_unify_clref`.
"Make the term reference `t` hold the reference to `clause` (pl-dbref.c)."
function PL_put_clref(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, clause::Clause{T}
)::Bool where {T}
    a = lookup_clref(gd, clause, ld)
    PL_put_atom(ld, t, a)                                       # _PL_put_atomic(t, a)
    PL_unregister_atom(ld, a)                                   # PL_unregister_atom(a)
    return true
end

# ORIGINAL: the `lookupBlob` of `PL_unify_recref`, with the number that stands in for the pointer: as `_clause_serial!` and `lookup_clref`,
# the lock is the one of `gd.record_refs`, which also guards `RecordRef.serial`.
"The atom word of the record reference `r`, with one reference for the caller."
function _lookup_recref(
    gd::PL_global_data{T}, ld::PL_local_data{T}, r::RecordRef{T}
)::word where {T}
    while true
        serial = _record_serial!(gd, r)
        bytes = _recref_bytes(serial)
        w, _ = lookupBlob(gd.atoms, bytes, length(bytes), record_blob, r, ld)
        gd.record_refs[serial] === r && return w
        PL_unregister_atom(gd.atoms, w, ld)                     # the number was released meanwhile
    end
end

"The number of `r` in `gd.record_refs`, given out if it has none."
function _record_serial!(gd::PL_global_data{T}, r::RecordRef{T})::Int where {T}
    lock(gd.record_refs.lock)
    try
        if r.serial == 0 || gd.record_refs[r.serial] !== r      # none, or a released one
            push!(gd.record_refs, r)
            r.serial = length(gd.record_refs)
        end
        return r.serial
    finally
        unlock(gd.record_refs.lock)
    end
end

# PORT: pl-dbref.c PL_unify_recref
# DIVERGES: the database and the local data are arguments; the reference gets its number on its first blob
# (the payload, see the file header); `lookupBlob` calls `record_blob`'s `acquire` hook for a new atom.
"Unify the term reference `t` with the reference to the record `r` (pl-dbref.c)."
function PL_unify_recref(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, r::RecordRef{T}
)::Bool where {T}
    w = _lookup_recref(gd, ld, r)           # ref.record = r; PL_unify_blob(t, &ref, sizeof(ref), &record_blob)
    a = _blob_term!(gd.atoms, gd.atom_symbols, T, w)
    rc = PL_unify_atomic(ld, t, a)
    PL_unregister_atom(gd.atoms, w, ld)     # PL_unify_blob: PL_unregister_atom(a), lookupBlob's reference
    return rc
end

# PORT: pl-dbref.c PL_is_dbref
"Whether the term reference `t` holds a database reference (pl-dbref.c)."
function PL_is_dbref(gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t)::Bool where {T}
    a = PL_get_atom(ld, t)
    a === nothing && return false
    return clause_clref(gd, a) !== nothing ||                   # type == &clause_blob ||
           recref_record(gd, a) !== nothing                     # type == &record_blob
end

# PORT: pl-dbref.c PL_get_dbref
# DIVERGES: returns `(type, clause)` or `(type, record reference)` where upstream returns the `ClauseRef` or
# the `RecordRef` and writes `*type_ptr`; `nothing` is NULL, with the error raised when `t` is no database
# reference (`type_error(db_reference, T)`) and WITHOUT one when the clause or the record is erased (erase/1
# of an erased reference fails).
"The database reference in `t`: `(DB_REF_CLAUSE, clause)` or `(DB_REF_RECORD, ref)`; `nothing` for an erased one or after the error (pl-dbref.c)."
function PL_get_dbref(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Tuple{Int, Clause{T}}, Tuple{Int, RecordRef{T}}} where {T}
    a = PL_get_atom(ld, t)
    clause = a === nothing ? nothing : clause_clref(gd, a)
    if clause !== nothing                                       # type == &clause_blob
        if (clause.flags & CL_ERASED) == 0
            if foreignLocalClause(gd, ld, clause)               # SYNC: 10.1.21
                foreign_local_clause_error(ld, t)
                return nothing
            end
            return (DB_REF_CLAUSE, clause)
        end
        return nothing
    end
    ref = a === nothing ? nothing : recref_record(gd, a)
    if ref !== nothing                                          # type == &record_blob
        if ref.record !== nothing && (ref.flags & R_ERASED) == 0   # ref->record->record && isoff(…, R_ERASED)
            return (DB_REF_RECORD, ref)
        end
        return nothing
    end
    PL_error(ld, ERR_TYPE, mk_sym(T, :db_reference), t)         # no blob, or one of another type: goto error
    return nothing
end

# PORT: pl-dbref.c PL_get_clref
# DIVERGES: returns `(rc, clause)`: `rc` is upstream's return value (0 false: the error is raised, 1 true:
# an existing clause, -1: an erased clause) and `clause` its `*cl`, `nothing` after the error.
"The clause reference in `t`: `(1, clause)`, `(-1, clause)` when it is erased, `(0, nothing)` after the error (pl-dbref.c)."
function PL_get_clref(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t
)::Tuple{Int, Union{Nothing, Clause{T}}} where {T}
    a = PL_get_atom(ld, t)
    clause = a === nothing ? nothing : clause_clref(gd, a)
    if clause === nothing
        PL_error(ld, ERR_TYPE, mk_sym(T, :db_reference), t)
        return (0, nothing)
    end
    (clause.flags & CL_ERASED) != 0 && return (-1, clause)
    if foreignLocalClause(gd, ld, clause)                       # SYNC: 10.1.21
        foreign_local_clause_error(ld, t)
        return (0, nothing)
    end
    return (1, clause)
end

# PORT: pl-dbref.c PL_get_recref
# DIVERGES: returns the reference or `nothing`, where upstream writes `*rec` and returns a Bool; `nothing`
# after the error (`t` is no record reference) and, WITHOUT one, for an erased record.
"The record reference in `t`, or `nothing`: an erased record, or the error raised (pl-dbref.c)."
function PL_get_recref(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, RecordRef{T}} where {T}
    a = PL_get_atom(ld, t)
    ref = a === nothing ? nothing : recref_record(gd, a)
    if ref === nothing                                          # !PL_get_blob(…) || type != &record_blob
        PL_error(ld, ERR_TYPE, mk_sym(T, :db_reference), t)
        return nothing
    end
    if ref.record !== nothing && (ref.flags & R_ERASED) == 0    # ref->record->record && isoff(…, R_ERASED)
        return ref
    end
    return nothing
end
