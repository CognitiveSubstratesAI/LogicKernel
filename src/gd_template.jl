# ORIGINAL: the template database (R2 LB4 b1, loader_boot design LD4 / H3) — upstream loads a saved state once per process; the kernel copies a booted `PL_global_data{T}` per new database.
#
# THE TEMPLATE DATABASE. Upstream boots once per process (the boot file compiled by `pl-init.c`, or the saved state
# loaded) and every thread then shares the one `GD`. The kernel's `GD` is a value, one per database, so a database made
# after the boot gets a COPY of a booted one: the boot (the 21.6k lines of boot/*.pl, LB4 b2) is paid once per process
# and term type, not once per `PL_global_data{T}()` (139 call sites in test/, three term types: H3).
#
# THE BOOT IS ON (LB4 b2-1). The registry's default `build` is `boot_global_data` (src/pl-qlf.jl: `setupProlog` and the
# boot over boot/init.pl), and `PL_global_data{T}()` (src/pl-global.jl) is `PL_global_data_from_template(T)`: every new
# database is a copy of the one booted per process and term type.
#
# THE COPY IS GENERIC. `copy_global_data` is generated from the fields of `PL_global_data`: a field appended to it
# is copied with no edit here. `GD_COPY_POLICY` lists the exceptions; every other field is DEEP-copied,
# all of them through ONE `IdDict`, so the identities that hold inside a database hold in its copy (`modules_user` is an
# entry of `modules`, the `procedures_*` are entries of the system module's table, every definition holds the one
# `code_data`, a clause its definition and the definition its clause list) and nothing the copy reaches is shared with the
# template. The alias check of that claim (`_aliased_objects`) is a helper of the H3 rows, test/db/test_gd_template.jl.

# The fields of `PL_global_data` the copy does not deep-copy, and what it does instead:
#   :streams — the stream tables (`stream_filenames`, `stream_aliases`, `stream_table`). A booted template holds no open
#              stream (the boot closes every file it opens; `boot_global_data` clears its dropped ld's three standard
#              streams, `drop_boot_std_streams!` in src/pl-qlf.jl); the copy gets EMPTY tables of the same shape (a closed
#              stream's slot in `stream_table` stays `nothing`, so a stream context keeps its index) and REFUSES a template
#              that holds a live IOSTREAM: an open file must not be shared by two databases, and an IOSTREAM wraps a Julia IO.
#              `ld_table` (the local data a wrapped stream names, R2 TOP1b E) is of the same kind: an entry stands for an open
#              wrapped stream, so the copy gets an empty table and a template with an entry is refused.
#   :reset   — the field is not the template's state but the process's start-up state: the copy gets the value `GD_COPY_RESET`
#              names for it, the value the constructor (`setupProlog`, src/pl-setup.jl) gives the field. `paths_CWDdir`: upstream sets
#              `GD->paths.CWDdir = NULL` at start (pl-os.c:989-990, initExpand) and computes it at the first
#              `PL_cwd` (cwd_unlocked: `CWDlen == 0`, pl-os.c:1827; stored at :1860-1866), so a database made after the
#              boot has no cached directory yet, and the template's (the directory the boot ran in) must not reach it.
#              `statistics_errors` and `statistics_warnings` are the others: `GD->statistics` counts the messages THIS
#              process printed (pl-error.c:1463-1467), so a new database starts both at 0, whatever the boot printed.
#              `clauses_cgc_active`: the clause GC of the source, if one runs, is not the copy's, and nothing would ever clear the flag there.
#   :names   — the field holds nothing but keys of fixed names: the copy gets what `GD_COPY_NAMES` makes, as `setupProlog` does. A key is an
#              address of the process (S13SYMKEY), so a copy of the numbers would be wrong for a database out of a package image.
# Any field not named here is :deep.
"How `copy_global_data` copies a `PL_global_data` field, when it is not a deep copy (`:streams`, `:reset`: see the comment above)."
const GD_COPY_POLICY = (
    stream_filenames=:streams,
    stream_aliases=:streams,
    stream_table=:streams,
    ld_table=:streams,
    statistics_errors=:reset,        # GD->statistics: this process's printed messages
    statistics_warnings=:reset,
    statistics_user_cputime=:reset,
    statistics_indexes_created=:reset,
    statistics_indexes_destroyed=:reset,
    statistics_clauses=:reset,       # upstream loads its boot files' clauses from the state, which does not count them (pl-qlf.c)
    clauses_cgc_count=:reset,        # GD->clauses: this process's clause GC runs (MISC3)
    clauses_cgc_reclaimed=:reset,
    clauses_cgc_time=:reset,
    clauses_cgc_active=:reset,       # no clause GC runs in a new database (S13GCT9)
    os_myhome=:reset, os_fred=:reset,    # pl-os.c expandVars: the homes this process asked for
    functors_control=:names, subclause_names=:names,
    paths_CWDdir=:reset              # pl-os.c:989, :1864-1866 at cbf4e189
)

"What makes the value of each `:names` field of `GD_COPY_POLICY` for a term type, as in `setupProlog` (src/pl-setup.jl)."
const GD_COPY_NAMES = (
    functors_control=registerControlFunctors, subclause_names=_subclause_names
)

"The start-up value of each `:reset` field of `GD_COPY_POLICY`, as `setupProlog` (src/pl-setup.jl) passes it to the constructor."
# paths_CWDdir "" = none (src/pl-setup.jl `paths.CWDdir: none until the first PL_cwd`); the message counts 0
const GD_COPY_RESET = (
    paths_CWDdir="", statistics_errors=0, statistics_warnings=0, clauses_cgc_count=0,
    clauses_cgc_reclaimed=0, clauses_cgc_time=0.0, clauses_cgc_active=false,
    statistics_user_cputime=0.0, statistics_indexes_created=0,
    statistics_indexes_destroyed=0, statistics_clauses=0, os_myhome=nothing, os_fred=nothing
)

# The copy of one stream table: empty, and the same shape. `x` is the template's field.
function _copy_stream_free(x::AbstractVector)
    for s in x
        s === nothing || error("copy_global_data: the template holds an open stream")
    end
    return copy(x)
end

# ORIGINAL: LK-ONLY — the same for a table of blocks: `copy` of it would be a `Vector`.
function _copy_stream_free(x::module_blocks{M})::module_blocks{M} where {M}
    y = module_blocks{M}()
    for s in _copy_stream_free(collect(x))          # the check of the method above
        push!(y, s)
    end
    return y
end

# ORIGINAL: LK-ONLY — the same for the table of registered engines: the copy's has a lock of its own.
_copy_stream_free(x::LDTable)::LDTable = LDTable(_copy_stream_free(collect(x)))

function _copy_stream_free(x::AbstractDict)
    isempty(x) || error("copy_global_data: the template holds an open stream")
    return typeof(x)()
end

# The record of thread 1 names the main engine once `_set_main_engine!` (src/pl-thread.jl) entered it. The engine belongs to the
# source: a copy made without this method would hold a second engine, and through its `gd` field a second database. The
# record of the copy holds none, as a new database's (`initPrologThreads!`), and the copy's own first engine is entered by the
# same function. Only the copy is written: the source is read, never changed, so a copy that throws leaves nothing to put back and
# a thread that reads the source's record meanwhile finds its engine. The value `nothing` cannot be seeded into `stay` for the
# engine instead: `Base.deepcopy_internal` asserts that the copy of an object has the object's type.
# Task slots are not touched: `GET_LD` of the copy is `nothing` in every task until the copy's first engine is made, which writes the slot and
# the record's `has_tid` and `tid` (`_TLD_set_main!`); the open count is a new main thread's, not the times the source's was attached to.
@generated function Base.deepcopy_internal(info::PL_thread_info{T}, stay::IdDict) where {T}
    fills = Expr[]
    for (f, ft) in zip(fieldnames(info), fieldtypes(info))
        # atomic: no thread reads the copy's atom table (S13T3B), and none copies from a thread of the copy (SYNC: 10.1.21)
        f in (:access_atom_table, :access_atom_bucket, :inheriting) && continue
        at = Base.isfieldatomic(info, f)
        r = if at
            :(getfield(info, $(QuoteNode(f)), :acquire))
        else
            :(getfield(info, $(QuoteNode(f))))
        end
        v = :(Base.deepcopy_internal($r, stay)::$ft)
        f === :thread_data && (v = :(info.pl_tid == 1 ? nothing : $v))
        f === :open_count && (v = :(info.pl_tid == 1 ? 1 : $v))         # nobody attached to the copy's main thread yet (S13MAINLD)
        push!(
            fills,
            if at
                :(setfield!(y, $(QuoteNode(f)), $v, :release))
            else
                :(setfield!(y, $(QuoteNode(f)), $v))
            end
        )
    end
    return quote
        haskey(stay, info) && return stay[info]::PL_thread_info{T}
        y = PL_thread_info{T}(
            info.pl_tid, 0, false, false, false, false, 0, 0, 0, nothing, nothing, nothing
        )
        stay[info] = y                                  # first: an object of the record may name the record
        $(fills...)
        return y
    end
end

"Whether `info` is the record of the collector thread of the thread table `ts`: starting, running, or ended and not yet joined."
function _is_collector(ts::thread_state{T}, info::PL_thread_info{T})::Bool where {T}
    info.pl_tid > 1 || return false
    (info.pl_tid == ts.gc_id || info.cancel === cancelGCThread) && return true
    ts.gc_starting || return false
    for th in ts.handles                                # GCmain attaches as `gc` before it sets `gc_id`
        th === nothing && continue
        h = th::thread_handle{T}
        h.info === info || continue
        alias = h.alias
        alias !== nothing && _atom_name(alias::T) == "gc" && return true
    end
    return false
end

"Enter an UNUSED record in `stay` for the collector's record of `ts`; the records entered."
function _stand_in_collector!(
    ts::thread_state{T}, stay::IdDict
)::Vector{PL_thread_info{T}} where {T}
    gone = PL_thread_info{T}[]
    for info in ts.infos
        if info !== nothing && _is_collector(ts, info)
            stand = PL_thread_info{T}(
                info.pl_tid, 0, false, false, false, false, 0, PL_THREAD_UNUSED, 0,
                nothing, nothing, nothing
            )
            stay[info] = stand
            push!(gone, stand)
        end
    end
    return gone
end

"Take the records `gone` out of the thread table `y`: the slot, which is free for the next thread, the alias, the handle's link and `highest_id`, as `free_thread_info` does."
function _drop_collector!(
    y::thread_state{T}, gone::Vector{PL_thread_info{T}}
)::Nothing where {T}
    for stand in gone
        y.infos[stand.pl_tid] = nothing
        push!(y.free, stand.pl_tid)                 # GD->thread.free
        for th in y.handles
            th === nothing && continue
            h = th::thread_handle{T}
            h.info === stand || continue
            h.info = nothing
            alias = h.alias
            alias === nothing && continue
            delete!(y.thread_table, sym_key(alias::T))
            h.alias = nothing
        end
    end
    isempty(gone) && return nothing
    while y.highest_id > 1 && y.infos[y.highest_id] === nothing
        y.highest_id -= 1
    end
    return nothing
end

# A COPY STARTS WITHOUT A COLLECTOR THREAD (S13GCT9). `GCmain` runs one task on one database; the copy has no such task, so it must not say
# it has one: a `gc_id` or a `gc_starting` taken over would send every later request to a thread that is not there. The copy gets
# its own request mutex and condition, no request, no id, and what `free_thread_info` leaves of an ended thread: an empty slot in the free list, no
# alias, `highest_id` lowered. The collector's local data names the source database, so its record must not be copied: it is entered in
# `stay` as an UNUSED record without data, which stands for it wherever the copy names it, and the thread handles let go of it. The local
# data that awaits its free (`ld_free_list`) and the engines of the host (`host_engines`) are the source's for the same reason. A collector that waits for a request holds none of the
# locks; as with every other thread, the caller must not copy a database that a thread is changing.
# The constant fields are filled in place (first the objects enter `stay`: the queue table's hook names `queue_refs`), the others set.
@generated function Base.deepcopy_internal(ts::thread_state{T}, stay::IdDict) where {T}
    seeds = Expr[]
    fills = Expr[]
    for i in 1:fieldcount(ts)
        f = fieldname(ts, i)::Symbol
        ft = fieldtype(ts, i)
        q = QuoteNode(f)
        if isconst(ts, f)
            push!(seeds, :(stay[getfield(ts, $q)] = getfield(y, $q)))
            f in (:ld_free_list, :host_engines) && continue
            if ft <: Union{Vector, module_blocks}
                push!(
                    fills,
                    quote
                        empty!(getfield(y, $q))
                        for x in getfield(ts, $q)
                            push!(
                                getfield(y, $q),
                                Base.deepcopy_internal(x, stay)::$(eltype(ft))
                            )
                        end
                    end
                )
            elseif ft <: Union{Dict, name_table}
                isbitstype(valtype(ft)) || valtype(ft) === Symbol ||
                    error("deepcopy_internal(thread_state): the values of $f are not plain")
                push!(
                    fills,
                    quote
                        for (k, v) in getfield(ts, $q)      # plain keys and values
                            getfield(y, $q)[k] = v
                        end
                    end
                )
            end                                             # a lock or a condition: the new one stays
        elseif Base.isfieldatomic(ts, f)
            push!(fills, :(setfield!(y, $q, getfield(ts, $q, :acquire)::$ft, :release)))
            isbitstype(ft) ||
                error("deepcopy_internal(thread_state): the @atomic $f is not plain")
        elseif !(f in (:gc_id, :gc_starting, :gc_initialized, :gc_requests))
            push!(
                fills,
                :(setfield!(y, $q, Base.deepcopy_internal(getfield(ts, $q), stay)::$ft))
            )
        end
    end
    return quote
        haskey(stay, ts) && return stay[ts]::thread_state{T}
        y = thread_state{T}()
        stay[ts] = y
        $(seeds...)
        gone = _stand_in_collector!(ts, stay)
        $(fills...)
        _drop_collector!(y, gone)
        return y
    end
end

# `statistics(threads)` is `threads_created` less `threads_finished`: a collector that runs in the source is, for the copy, a thread that ended.
"Count the collector `gd` runs, which its copy `y` left out, as ended in `y`; `y`."
function _collector_left_out!(
    gd::PL_global_data{T}, y::PL_global_data{T}
)::PL_global_data{T} where {T}
    ts = gd.thread
    for info in ts.infos
        if info !== nothing && _is_collector(ts, info) && info.thread_data !== nothing
            y.statistics_threads_finished += 1
        end
    end
    return y
end

"""
    copy_global_data(gd) -> PL_global_data

A copy of the database state `gd`, sharing no mutable object with it (see the comment at the top of
src/gd_template.jl and `GD_COPY_POLICY`). Generated from the fields of `PL_global_data`: the call lists every
field in the struct's order, each by its policy, so the copy follows the struct.
"""
@generated function copy_global_data(gd::PL_global_data{T}) where {T}
    args = Expr[]
    # by index: `enumerate(zip(fieldnames, fieldtypes))` compiles for the tuple of every field's name (S13START3)
    for i in 1:fieldcount(gd)
        f = fieldname(gd, i)::Symbol
        ft = fieldtype(gd, i)
        policy = get(GD_COPY_POLICY, f, :deep)
        # an `@atomic` field (THR-LS1c: `_generation`) is read with an explicit order
        field_read = if Base.isfieldatomic(gd, i)
            :(getfield(gd, $(QuoteNode(f)), :acquire))
        else
            :(getfield(gd, $(QuoteNode(f))))
        end
        if policy === :streams
            push!(args, :(_copy_stream_free($field_read)::$ft))
        elseif policy === :reset
            push!(args, :($(getfield(GD_COPY_RESET, f))::$ft))     # the start-up value, a literal of the field's type
        elseif policy === :names
            push!(args, :($(getfield(GD_COPY_NAMES, f))(T)::$ft))
        elseif policy === :deep
            push!(args, :(Base.deepcopy_internal($field_read, stay)::$ft))
        else
            error("copy_global_data: field $f has the unknown policy $policy")
        end
    end
    return quote
        stay = IdDict()   # deepcopy_internal's own stack-dict type (`deepcopy` makes it so)
        _collector_left_out!(gd, PL_global_data{T}($(args...)))
    end
end

# ── the registry: one template per process and term type ─────────────────────────────────────────
# ORIGINAL: upstream has one process-wide GD; the kernel allows no module-level mutable state
# (tools/lint_globals.jl), and this registry is the one place a database outlives its caller: it is
# allowlisted there. It holds BOOTED TEMPLATES only; a database made from one is a copy the caller owns.
"The templates of a process: a booted `PL_global_data{T}` per term type `T`, built at the first request (src/gd_template.jl)."
struct boot_state{T}
    gd::PL_global_data{T}                                   # a copy of the template, never changed
    home::String                                            # the home it was booted from
    files::Vector{Tuple{String, Float64, Int64}}            # its source files: path, modification time, size
    var_counter::UInt64                                     # no variable of `gd` is numbered at or above this
end

mutable struct gd_template_registry
    const lock::ReentrantLock
    const templates::Dict{DataType, PL_global_data}
    const traditional::Dict{DataType, PL_global_data}       # those of `--traditional`
    const states::Dict{DataType, boot_state}                # those kept in the package image (`keep_boot_state!`)
end

# a registry per process, allowlisted in tools/lint_globals.jl (a comment: a docstring would keep a second binding to the value)
const _GD_TEMPLATES = gd_template_registry(
    ReentrantLock(), Dict{DataType, PL_global_data}(), Dict{DataType, PL_global_data}(),
    Dict{DataType, boot_state}()
)

"""
    gd_template(T, build) -> PL_global_data{T}
    gd_template(T)

The template database of term type `T`: `build()` is called ONCE per process and type, under a lock, and the result is
kept. `build` makes a booted `PL_global_data{T}`; the one-argument form builds with the constructor
`boot_global_data(T)` (the booted database, src/pl-qlf.jl). The caller must not change the template: databases are
made by `PL_global_data_from_template`.
"""
function gd_template(::Type{T}, build::F)::PL_global_data{T} where {T, F}
    reg = _GD_TEMPLATES
    lock(reg.lock)
    try
        t = get(reg.templates, T, nothing)
        if t === nothing
            t = build()::PL_global_data{T}
            reg.templates[T] = t
        end
        return t::PL_global_data{T}
    finally
        unlock(reg.lock)
    end
end

gd_template(::Type{T}) where {T} = gd_template(T, () -> _state_or_boot(T))

# ── the state kept in the package image ──────────────────────────────────────────────────────────
# ORIGINAL (S13START2): upstream's process runs `setupProlog` and then loads the SAVED STATE, compiled once when the system was
# built (pl-init.c `openResourceDB`, pl-qlf.c `loadWicFromStream`); it does not compile boot/*.pl at a start. Here the
# precompile workload keeps a booted database in the package image, and a process takes a copy of it: the keys of its symbols are made
# again (`adopt_global_data`), and the values `setupProlog` reads from the process are set again (`_init_process_values!`,
# src/pl-setup.jl). A state whose home is not this one, or one of whose source files changed, is not used: the database is then
# booted from the sources, as before.
#
# THE KEYS (S13SYMKEY). An `atom_t` of upstream is an index into the atom table of the process (pl-atom.h). A saved state holds no `atom_t`: the
# writer gives each atom a number of the file and writes its text once, and the loader looks the text up and has a table from the number to
# this process's `atom_t` (pl-qlf.c saveXR, loadXR `XR_ATOM`, `pushXrIdQlf`). The atom words of a database here ARE indices into the atom
# table, which is in the state too, so they hold. What does not hold is `sym_key`, the address of the interned `Symbol` of a process: it plays the
# part of the number of the file. A copy of a term or a definition makes it from the name (`Base.deepcopy_internal`, src/default_term.jl,
# src/pl-incl.jl); a table that is keyed by it names no symbol, and is made again here with a table from the old key to the new one.

"Enter in `keys` the key of the symbol `s` as the key its copy has in this process."
function _note_symbol!(keys::Dict{UInt64, UInt64}, s::T, stay::IdDict)::Nothing where {T}
    kind(s) === SYM || return nothing
    old = sym_key(s)
    new = sym_key(Base.deepcopy_internal(s, stay)::T)
    get!(keys, old, new) == new ||
        error("adopt_global_data: the key $(repr(old)) is of two symbols")
    return nothing
end

"The key in this process of each symbol `gd` names, by the key `gd` has for it (pl-qlf.c `loadXR`'s table of a file's atoms)."
function _symbol_keys(gd::PL_global_data{T})::Dict{UInt64, UInt64} where {T}
    keys = Dict{UInt64, UInt64}()
    stay = IdDict()
    for i in 1:length(gd.atom_symbols.blocks)               # each atom that has a word
        b = @atomic gd.atom_symbols.blocks[i]
        b === nothing && continue
        for s in b
            s === nothing || _note_symbol!(keys, s::T, stay)
        end
    end
    for m in gd.modules                                     # and those a table may name without one
        _note_symbol!(keys, m.atom, stay)
        for p in values(m.procedures)
            _note_symbol!(keys, p.definition.name, stay)
        end
        for op in values(m.operators)
            _note_symbol!(keys, op[1], stay)
        end
    end
    for sf in values(gd.files_table)
        _note_symbol!(keys, sf.name, stay)
    end
    return keys
end

"The new key of `key`. A table with the key of a symbol the database does not name is refused: nothing would be found under it."
_new_key(keys::Dict{UInt64, UInt64}, key::UInt64)::UInt64 =
    get(
        () -> error("adopt_global_data: the key $(repr(key)) is of no known symbol"),
        keys,
        key
    )
_new_key(keys::Dict{UInt64, UInt64}, key::Tuple{UInt64, Int})::Tuple{UInt64, Int} =
    (_new_key(keys, key[1]), key[2])

"Enter every value of the table `t` under the new key of its name."
function _rekey!(
    t::Union{name_table{K, P}, Dict{K, P}}, keys::Dict{UInt64, UInt64}
)::Nothing where {K, P}
    entries = Tuple{K, P}[(_new_key(keys, k), v) for (k, v) in t]
    empty!(t)
    for (k, v) in entries
        t[k] = v
    end
    return nothing
end

function _rekey!(o::key_order{K}, keys::Dict{UInt64, UInt64})::Nothing where {K}
    names = K[_new_key(keys, k) for k in o]
    empty!(o)
    foreach(k -> push!(o, k), names)
    return nothing
end

# `clearHTable` would call the table's `free_symbol` hook, which releases what the values name: the table gets an empty map instead.
function _rekey!(t::Table, keys::Dict{UInt64, UInt64})::Nothing
    entries = Tuple{UInt64, UInt64}[]
    e = newTableEnum(t)
    while true
        found, name, value = advanceTableEnum(e)
        found || break
        push!(entries, (_new_key(keys, name), value))
    end
    freeTableEnum(e)
    @atomic t.kvs = htable_alloc_kvs((@atomic t.kvs).len)
    @atomic t.size = 0
    for (name, value) in entries
        addHTable(t, name, value)
    end
    return nothing
end

"Give the modules `ms` and their tables the new keys of their names."
function _rekey_modules!(ms::module_table{T}, keys::Dict{UInt64, UInt64})::Nothing where {T}
    for m in ms
        m.name = sym_key(m.atom)
        _rekey!(m.procedures, keys)
        _rekey!(m.public_, keys)
        _rekey!(m.public_order, keys)
        _rekey!(m.operators, keys)
    end
    _rekey!(ms.names, keys)
    return nothing
end

"""
    adopt_global_data(gd) -> PL_global_data

A copy of the database `gd` (`copy_global_data`) that any process can use, also when `gd` comes out of a package image: whatever is
keyed by a symbol has the key of this process. `gd` is not changed. Refused with an error when a table has a key that no symbol of `gd` has.
"""
function adopt_global_data(gd::PL_global_data{T})::PL_global_data{T} where {T}
    keys = _symbol_keys(gd)
    y = copy_global_data(gd)
    _rekey_modules!(y.modules, keys)
    _rekey!(y.files_table, keys)
    ts = y.thread
    _rekey!(ts.thread_table, keys)
    _rekey!(ts.debug_classes, keys)
    qt = ts.queue_table
    qt === nothing || _rekey!(qt, keys)
    mt = ts.mutex_table
    mt === nothing || _rekey!(mt, keys)
    cleanupOperators(y)                                     # op_names: a bit is taken from the key
    for m in y.modules
        foreach(k -> addOperatorName(y, k), Base.keys(m.operators))
    end
    return y
end

"""
    keep_boot_state!(T) -> Nothing

Keep a copy of the booted template of `T` as the state of this process; called while the package precompiles, so the
package image holds it. Nothing when no template of `T` was built. The copy is made by `adopt_global_data`: a database
that could not be taken over is refused here, not at every start.
"""
function keep_boot_state!(::Type{T})::Nothing where {T}
    reg = _GD_TEMPLATES
    lock(reg.lock)
    try
        template = get(reg.templates, T, nothing)
        template === nothing && return nothing
        gd = adopt_global_data(template::PL_global_data{T})
        files = Tuple{String, Float64, Int64}[]
        for row in boot_image_source_files(gd)
            isfile(row.name) &&
                push!(files, (row.name, mtime(row.name), Int64(filesize(row.name))))
        end
        reg.states[T] = boot_state{T}(gd, _plhome(), files, _KERNEL_VAR_COUNTER[])
    finally
        unlock(reg.lock)
    end
    return nothing
end

"Whether the state `state` is what a boot from the sources of the home `home` would give: that home, and every source file unchanged."
function _state_current(state::boot_state, home::String)::Bool
    state.home == home || return false
    for (path, time, size) in state.files
        (isfile(path) && mtime(path) == time && filesize(path) == size) || return false
    end
    return true
end

# The state is COPIED, never changed: its keys are those of the process that made the image, and a later template of this process (after
# `reset_gd_templates!`) is a copy of the same state.
"The template of `T` for this process: a copy of the state of the package image, with this process's keys and values, where the state is current, else a boot."
function _state_or_boot(::Type{T})::PL_global_data{T} where {T}
    state = get(_GD_TEMPLATES.states, T, nothing)::Union{Nothing, boot_state{T}}   # the caller holds the registry's lock
    if state !== nothing && _state_current(state, _plhome())
        return _state_database(state)
    end
    return boot_global_data(T)
end

"A copy of the kept state `state` for this process: its keys (`adopt_global_data`) and its values (`_init_process_values!`)."
function _state_database(state::boot_state{T})::PL_global_data{T} where {T}
    Threads.atomic_max!(_KERNEL_VAR_COUNTER, state.var_counter)
    gd = adopt_global_data(state.gd)
    _init_process_values!(gd)
    return gd
end

# ORIGINAL (S13START4): upstream's process has one database, and its state is loaded into it once (pl-init.c:1653
# `loadWicFromStream`). `PL_global_data{T}()` copies a template that is itself a copy of the state: two copies of the whole database,
# each 130-500 ms (measured 1 January 2027). The command's process makes one database, so it takes the copy of the state itself.
"""
    process_global_data(T) -> PL_global_data{T}

The database of the command's one program: one copy of the kept state, where it is current and no template of `T` is built; else
`PL_global_data{T}()`. No template is made, so a later `PL_global_data{T}()` copies the state again.
"""
function process_global_data(::Type{T})::PL_global_data{T} where {T}
    reg = _GD_TEMPLATES
    lock(reg.lock)
    try
        state = get(reg.states, T, nothing)::Union{Nothing, boot_state{T}}
        if !haskey(reg.templates, T) && state !== nothing &&
            _state_current(state, _plhome())
            return _init_encoding_flag!(_state_database(state), process_encoding())
        end
    finally
        unlock(reg.lock)
    end
    return PL_global_data{T}()
end

"""
    PL_global_data_from_template(T, build) -> PL_global_data{T}
    PL_global_data_from_template(T)

A new database state: a copy of the template of `T` (`gd_template`), which this builds if it is the first request.
"""
PL_global_data_from_template(::Type{T}, build::F) where {T, F} =
    copy_global_data(gd_template(T, build))

PL_global_data_from_template(::Type{T}) where {T} =
    _init_encoding_flag!(copy_global_data(gd_template(T)), process_encoding())

# ORIGINAL: pl-prologflag.c:2778 (initPrologFlags) defines the flag `encoding` in every process from `LD->encoding`, which follows the
# locale. The template's is the `utf8` of the engine that booted it, so a copy gets the process's when that is another.
"Set the flag `encoding` of the new database `gd` to the name of `enc`, the default encoding of the process."
function _init_encoding_flag!(
    gd::PL_global_data{T}, enc::IOENC
)::PL_global_data{T} where {T}
    enc == ENC_UTF8 || setPrologFlag(gd, "encoding", FT_ATOM, encoding_name(enc))
    return gd
end

# ORIGINAL: upstream reads `--traditional` before it makes its one `GD` (pl-init.c:1194, before setupProlog), so the option is a property
# of the database. Here the two kinds have a template each; this one is booted at its first request only.
"A new database of term type `T` as `swipl --traditional` makes it: a copy of the traditional template."
function traditional_global_data(::Type{T})::PL_global_data{T} where {T}
    reg = _GD_TEMPLATES
    lock(reg.lock)
    t = try
        get!(() -> boot_global_data(T, true), reg.traditional, T)::PL_global_data{T}
    finally
        unlock(reg.lock)
    end
    return _init_encoding_flag!(copy_global_data(t), process_encoding())
end

"Whether the template of term type `T` has been built in this process (`gd_template`)."
function gd_template_built(::Type{T})::Bool where {T}
    reg = _GD_TEMPLATES
    lock(reg.lock)
    try
        return haskey(reg.templates, T)
    finally
        unlock(reg.lock)
    end
end

"Forget every template of this process, so the next request builds again (for tests; a copy already made is unaffected)."
function reset_gd_templates!()::Nothing
    reg = _GD_TEMPLATES
    lock(reg.lock)
    try
        empty!(reg.templates)
        empty!(reg.traditional)
    finally
        unlock(reg.lock)
    end
    return nothing
end

# ── the boot session's autoImport links ─────────────────────────────────────────────────────────
# ORIGINAL (R2 LB4 b2, dispatcher ruling R-A, audit D-0377 item 1): the template keeps none of the boot session's
# autoImport links, as `drop_boot_std_streams!` (src/pl-qlf.jl) keeps none of its streams. A started swipl loads the
# saved state, and autoImport links made while compiling the boot files are run-time resolution, not saved state.
# Upstream (swipl-devel cbf4e189; the state writer is pl-qlf.c at the pin, init.pl:4777 still calls it pl-wic.c): the
# writer records a procedure reference by its DEFINITION's functor and module (saveXRProc, src/pl-qlf.c:2646-2648), so a
# procedure whose definition another module's procedure shares is written as that module's; and the loader resolves
# each reference afresh, `lookupProcedure(f, m)` (XR_PRED, src/pl-qlf.c:771-777), a procedure with its own definition
# that autoImport (pl-proc.c:2870-2903) links at its first call. The only links the state carries are its 'I' records
# (importWic, src/pl-qlf.c:3257-3271, written by `'$import_wic'` from init.pl:3794; replayed by loadImport,
# src/pl-qlf.c:1771-1779, through importDefinitionModule, which gives the procedure the import's strength flags, and
# PROC_IMPORTED when it links an existing undefined one: pl-modul.c:1720, :1782). So a procedure with no import flag whose definition is the one its module's supers make
# visible (autoImport's own search) gets, in place, the fresh definition the loader's `lookupProcedure` makes; it is
# linked again at its first call (trapUndefined -> autoImport). Measured on the first boot: 96 such links, in user
# (the one compileFileList's last call makes, pl-qlf.c:4811-4812) and ten boot modules; system's 139 links all carry
# PROC_WEAK (its imports). The procedure stays in its module's table (code that names it keeps naming it). A strong
# import (flags 0) of the very definition the supers make visible would be reset too: the boot makes none (its files'
# only module-level import directive is tabling.pl:119's autoload/2, which links nothing).
"""
    drop_boot_autoimports!(gd) -> Int

Give every procedure the boot session linked by autoImport (no import flag, the definition its module's supers make
visible) a fresh definition of its own, as the state loader's `lookupProcedure` makes (pl-qlf.c:771-779); the number of
procedures reset. Called by `boot_global_data` before the template is kept.
"""
function drop_boot_autoimports!(gd::PL_global_data{T})::Int where {T}
    n = 0
    for m in gd.modules
        m === nothing && continue
        links = Tuple{UInt64, Int}[]
        for (k, p) in m.procedures
            def = p.definition
            (def.module_ == m.index || (@atomic p.flags) & ~PROC_PINNED != 0) && continue
            vis::Union{Nothing, Procedure{T}} = nothing
            for s in (@atomic :acquire m.supers)                                      # autoImport's search, in its order
                vis = visibleProcedure(gd, def.name, def.arity, gd.modules[s])
                vis !== nothing && break                           # goto found
            end
            (vis !== nothing && vis.definition === def) && push!(links, k)
        end
        for k in links
            p = m.procedures[k]
            odef = p.definition
            delete!(m.procedures, k)
            p.definition = lookupProcedure(odef.name, odef.arity, m).definition   # the loader's fresh resolution
            m.code_size -= SIZEOF_PROC - SIZEOF_DEFINITION         # the procedure was counted when it was first made
            m.procedures[k] = p                                    # the same procedure object, its own definition
            unshareDefinition(odef)
            n += 1
        end
    end
    return n
end
