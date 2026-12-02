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
# THE COPY IS GENERIC. `copy_global_data` is generated from the fields of `PL_global_data`: a field a later step appends
# (G1, D2, F1b, O1B) is copied with no edit here. `GD_COPY_POLICY` lists the exceptions; every other field is DEEP-copied,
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
#              names for it, the value the constructor (`setupProlog`, src/pl-setup.jl) gives the field. `thread_queues` (the queue of each thread by its `pl_tid`: a copy has no engine, and a stale entry would hand the next engine of that tid the old messages; QUEUES) is one; `paths_CWDdir`: upstream sets
#              `GD->paths.CWDdir = NULL` at start (pl-os.c:989-990, initExpand) and computes it at the first
#              `PL_cwd` (cwd_unlocked: `CWDlen == 0`, pl-os.c:1827; stored at :1860-1866), so a database made after the
#              boot has no cached directory yet, and the template's (the directory the boot ran in) must not reach it.
#              `statistics_errors` and `statistics_warnings` are the others: `GD->statistics` counts the messages THIS
#              process printed (pl-error.c:1463-1467), so a new database starts both at 0, whatever the boot printed.
#   :main_thread — a copied database starts with no engine (the handles name local data of the template's process; TH1 engines): the
#              copy gets a fresh `thread_state` that holds only a copy of the template's main-thread handle (`register_main_thread!`)
#              and its `thread_table` entry, and a template with any other handle or a thread record is REFUSED. The handle is copied
#              through the shared `IdDict`, not made again after the copy: a term made then would hold the term type's one shared
#              empty child vector, which the template's terms hold too.
# Any field not named here is :deep.
"How `copy_global_data` copies a `PL_global_data` field, when it is not a deep copy (`:streams`, `:reset`, `:main_thread`: see the comment above)."
const GD_COPY_POLICY = (
    stream_filenames=:streams,
    stream_aliases=:streams,
    stream_table=:streams,
    ld_table=:streams,
    statistics_errors=:reset,        # GD->statistics: this process's printed messages
    statistics_warnings=:reset,
    paths_CWDdir=:reset,             # pl-os.c:989, :1864-1866 at cbf4e189
    thread=:main_thread,             # only the main thread's handle is copied (`_copy_main_thread`; TH1 engines)
    thread_queues=:reset             # the queue of each thread, by its `pl_tid`: a copy has no engine, and a stale entry would hand the next engine of that tid the old messages (QUEUES)
)

"The start-up value of each `:reset` field of `GD_COPY_POLICY`, as `setupProlog` (src/pl-setup.jl) passes it to the constructor."
# paths_CWDdir "" = none (src/pl-setup.jl `paths.CWDdir: none until the first PL_cwd`); the message counts 0.
# `thread` is no :reset field: it is `:main_thread` (`_copy_main_thread`), so it has no entry here.
# `thread_queues` is an Expr, evaluated in the body of `copy_global_data` (`T` is its type parameter): a fresh empty table, as the constructor gives it
# (a mutable value must not be one literal shared by every copy); the `message_queues` of the user queues are database state, DEEP like `mutexes`.
const GD_COPY_RESET = (paths_CWDdir="", statistics_errors=0, statistics_warnings=0, thread_queues=:(Dict{Int, message_queue{T}}()))

# The copy of one stream table: empty, and the same shape. `x` is the template's field.
function _copy_stream_free(x::AbstractVector)
    for s in x
        s === nothing || error("copy_global_data: the template holds an open stream")
    end
    return copy(x)
end

function _copy_stream_free(x::AbstractDict)
    isempty(x) || error("copy_global_data: the template holds an open stream")
    return typeof(x)()
end

# The thread state of a copy (policy `:main_thread`): `stay` is the one dictionary of the whole copy.
function _copy_main_thread(
    state::thread_state{T}, stay::IdDict
)::thread_state{T} where {T}
    length(state.handles) == 1 && all(isnothing, state.infos) ||
        error("copy_global_data: the template holds a thread or engine handle")
    main = Base.deepcopy_internal(state.handles[1], stay)::thread_handle{T}
    copied = thread_state{T}()
    push!(copied.handles, main)
    for (alias, serial) in state.thread_table
        serial == main.serial ||
            error("copy_global_data: the template's thread table names another handle")
        copied.thread_table[alias] = serial
    end
    return copied
end

"""
    copy_global_data(gd) -> PL_global_data

A copy of the database state `gd`, sharing no mutable object with it (see the comment at the top of
src/gd_template.jl and `GD_COPY_POLICY`). Generated from the fields of `PL_global_data`: the call lists every
field in the struct's order, each by its policy, so the copy follows the struct.
"""
@generated function copy_global_data(gd::PL_global_data{T}) where {T}
    names = fieldnames(gd)
    types = fieldtypes(gd)
    args = Expr[]
    for (i, (f, ft)) in enumerate(zip(names, types))
        policy = get(GD_COPY_POLICY, f, :deep)
        # an `@atomic` field (THR-LS1c: `_generation`) is read with an explicit order
        field_read = Base.isfieldatomic(gd, i) ? :(getfield(gd, $(QuoteNode(f)), :acquire)) :
            :(getfield(gd, $(QuoteNode(f))))
        if policy === :streams
            push!(args, :(_copy_stream_free($field_read)::$ft))
        elseif policy === :reset
            push!(args, :($(getfield(GD_COPY_RESET, f))::$ft))     # the start-up value, a literal of the field's type
        elseif policy === :main_thread
            push!(args, :(_copy_main_thread($field_read, stay)::$ft))
        elseif policy === :deep
            push!(args, :(Base.deepcopy_internal($field_read, stay)::$ft))
        else
            error("copy_global_data: field $f has the unknown policy $policy")
        end
    end
    return quote
        stay = IdDict()   # deepcopy_internal's own stack-dict type (`deepcopy` makes it so)
        PL_global_data{T}($(args...))
    end
end

# ── the registry: one template per process and term type ─────────────────────────────────────────
# ORIGINAL: upstream has one process-wide GD; the kernel allows no module-level mutable state
# (tools/lint_globals.jl), and this registry is the one place a database outlives its caller: it is
# allowlisted there. It holds BOOTED TEMPLATES only; a database made from one is a copy the caller owns.
"The templates of a process: a booted `PL_global_data{T}` per term type `T`, built at the first request (src/gd_template.jl)."
mutable struct gd_template_registry
    const lock::ReentrantLock
    const templates::Dict{DataType, PL_global_data}
end

# a registry per process, allowlisted in tools/lint_globals.jl (a comment: a docstring would keep a second binding to the value)
const _GD_TEMPLATES = gd_template_registry(
    ReentrantLock(), Dict{DataType, PL_global_data}()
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

gd_template(::Type{T}) where {T} = gd_template(T, () -> boot_global_data(T))

"""
    PL_global_data_from_template(T, build) -> PL_global_data{T}
    PL_global_data_from_template(T)

A new database state: a copy of the template of `T` (`gd_template`), which this builds if it is the first request.
"""
PL_global_data_from_template(::Type{T}, build::F) where {T, F} =
    copy_global_data(gd_template(T, build))

PL_global_data_from_template(::Type{T}) where {T} = copy_global_data(gd_template(T))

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
            (def.module_ == m.index || p.flags != 0) && continue
            vis::Union{Nothing, Procedure{T}} = nothing
            for s in m.supers                                      # autoImport's search, in its order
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
            m.procedures[k] = p                                    # the same procedure object, its own definition
            unshareDefinition(odef)
            n += 1
        end
    end
    return n
end
