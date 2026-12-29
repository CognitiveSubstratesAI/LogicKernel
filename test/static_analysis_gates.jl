# ORIGINAL: helper library for the analysis gates; no swipl-devel counterpart.
# test/static_analysis_gates.jl — the PROACTIVE type-discipline gates, as plain functions.
#
# WHY THESE EXIST (user, 2026-10-02): "we don't want to keep making type-instability kinds of issues
# and fixing them — I want these tools to block and avoid proactively, ahead." Each function below
# returns the list of violations for one rule; test/test_type_discipline.jl and
# test/test_static_analysis.jl turn them into failures, and the suite gates every commit and CI.
# Each is also run on a FIXTURE that plants the defect, so none of them can pass by seeing nothing.

"Every `Any` in the parsed code of the `.jl` files under `dir` — comments and strings are not code."
function any_uses(dir::AbstractString)::Vector{String}
    out = String[]
    for (d, _, fs) in walkdir(dir), f in sort(fs)
        endswith(f, ".jl") || continue
        p = joinpath(d, f)
        _scan_any!(out, Meta.parseall(read(p, String); filename=p), relpath(p, dir), 0)
    end
    return out
end

function _scan_any!(out::Vector{String}, ex, file::String, line::Int)::Int
    if ex === :Any
        push!(out, "$file:$line")
    elseif ex isa QuoteNode
        _scan_any!(out, ex.value, file, line)
    elseif ex isa Expr
        cur = line
        for a in ex.args
            if a isa LineNumberNode
                cur = a.line
            else
                _scan_any!(out, a, file, cur)
            end
        end
    end
    return line
end

# THE ALLOWLIST of `Any` in src/ (dispatcher ruling, LB4 b2 part 9, pending audit): `"file" => (count, reasons)`,
# one reason per site, in the pattern of test_type_discipline.jl's `_TD_UNCHECKED_ALLOWED`. A site the type system
# cannot narrow stands here with its reason; every other file keeps none. The `# allow-any:` comment at each site is
# its human-readable twin. The table is EMPTY: src/gd_template.jl keeps no `Any` (its former seven sites live in test
# code), so a new use in src/ fails the rule until it is listed here.
const ANY_ALLOWED = Dict{String, Tuple{Int, Vector{String}}}()

"""
    any_uses_beyond(dir, allowed = ANY_ALLOWED) -> Vector{String}

The violations of the no-`Any` rule under `dir` (`any_uses`) against the allowlist `allowed`: every hit in a file
the list does not name, as `"file:line"`, and `"file: n uses, the allowlist says k"` for a listed file whose count
differs from the list's in either direction (a listed file that is gone counts 0).
"""
function any_uses_beyond(
    dir::AbstractString, allowed::Dict{String, Tuple{Int, Vector{String}}}=ANY_ALLOWED
)::Vector{String}
    out = String[]
    count = Dict{String, Int}()
    for h in any_uses(dir)
        file = String(first(split(h, ':')))
        count[file] = get(count, file, 0) + 1
        haskey(allowed, file) || push!(out, h)
    end
    for file in sort!(collect(keys(allowed)))
        n, k = get(count, file, 0), allowed[file][1]
        n == k || push!(out, "$file: $n uses, the allowlist says $k")
    end
    return out
end

# THE UNCHECKED-ACCESS RULE (user, 2026-10-04, on Julia 1.13: `Pkg.test` no longer forces
# `--check-bounds=yes`, so an out-of-range index inside `@inbounds` corrupts memory silently instead
# of failing a test). Every construct that turns bounds checking off or reads/writes raw memory is
# listed, so each one stands on an allowlist with its reason — until a measured performance step
# justifies another.
const UNCHECKED_MACROS = (
    Symbol("@inbounds"), Symbol("@boundscheck"), Symbol("@propagate_inbounds")
)

"""
Every construct in the parsed code of the `.jl` files under `dir` that turns bounds checking off
or touches raw memory: the macros `@inbounds`, `@boundscheck`, `@propagate_inbounds` (bare or
`Base.`-qualified), every call of an `unsafe_*` function, and `ccall`/`@ccall`. As
`"file:line construct"`; comments and strings are not code.
"""
function unchecked_uses(dir::AbstractString)::Vector{String}
    out = String[]
    for (d, _, fs) in walkdir(dir), f in sort(fs)
        endswith(f, ".jl") || continue
        p = joinpath(d, f)
        _scan_unchecked!(
            out, Meta.parseall(read(p, String); filename=p), relpath(p, dir), 0
        )
    end
    return out
end

function _unchecked_name(ex)::Union{Nothing, Symbol}
    ex isa Symbol && return ex
    if ex isa Expr && ex.head === :. && length(ex.args) == 2 && ex.args[2] isa QuoteNode
        v = ex.args[2].value
        return v isa Symbol ? v : nothing
    end
    return nothing
end

function _scan_unchecked!(out::Vector{String}, ex, file::String, line::Int)::Nothing
    ex isa Expr || return nothing
    if ex.head === :macrocall
        m = _unchecked_name(ex.args[1])
        if m !== nothing && (m in UNCHECKED_MACROS || m === Symbol("@ccall"))
            push!(out, "$file:$line $m")
        end
    elseif ex.head === :call || ex.head === :foreigncall
        fn = _unchecked_name(ex.args[1])
        if fn !== nothing && (startswith(String(fn), "unsafe_") || fn === :ccall)
            push!(out, "$file:$line $fn")
        end
    end
    cur = line
    for a in ex.args
        if a isa LineNumberNode
            cur = a.line
        else
            _scan_unchecked!(out, a, file, cur)
        end
    end
    return nothing
end

"A field type the compiler can store unboxed: concrete, or a Union of at most 4 concrete types."
function field_type_ok(T)::Bool
    isconcretetype(T) && return true
    T isa Union || return false
    ts = Base.uniontypes(T)
    return length(ts) <= 4 && all(isconcretetype, ts)
end

# The types whose parameters `placeholder` cannot stand for (a bound refuses it, or the parameter is a number): the arguments to
# check them with, from the module that defines them.
const FIELD_TYPE_ARGUMENTS = Dict{Symbol, Function}(
    :NAMED_PREDICATE => _ -> (typeof(identity),),
    :NAMED_PREDICATE_NONDET => _ -> (typeof(identity),),
    :PlOptionsFlag => _ -> (Int64, 2),
    :hmac_ctx => m -> (m.sha256_ctx,),
    :literal_key => m -> (m.PL_local_data{Int64},),
    :tipc_config_t => _ -> (IOBuffer, IOBuffer, IOBuffer, Nothing)
)

"""
Struct fields of `mod`'s own types that are abstractly typed (they box, and every read of them
dispatches at runtime). A parametric type is checked with each parameter set to `placeholder`, or
with its row of `FIELD_TYPE_ARGUMENTS`; a type without fields has nothing to check.
"""
function nonconcrete_fields(mod::Module; placeholder::Type=Int64)::Vector{String}
    out = String[]
    for n in sort!(names(mod; all=true))
        isdefined(mod, n) || continue
        T = getfield(mod, n)
        T isa Type || continue
        U = Base.unwrap_unionall(T)
        (
            U isa DataType && parentmodule(U) === mod && U.name.name === n &&
            isstructtype(U)
        ) || continue
        isempty(fieldnames(U)) && continue
        C = haskey(FIELD_TYPE_ARGUMENTS, n) ? T{FIELD_TYPE_ARGUMENTS[n](mod)...} : T
        try
            while C isa UnionAll
                C = C{placeholder}
            end
        catch
            push!(
                out,
                "$n: cannot instantiate its parameters with $placeholder to check its fields"
            )
            continue
        end
        for (fname, ft) in zip(fieldnames(C), fieldtypes(C))
            field_type_ok(ft) || push!(out, "$n.$fname::$ft")
        end
    end
    return out
end

# THE NAMED ALLOWLIST of abstractly typed struct fields (audit D-1282 (1)): `"struct.field" => (declared type, the cycle it
# breaks)`, exactly the fields below, no wildcard and no per-struct blanket. A struct that is concrete in every other field
# cannot name a type that is defined after it, so the cycle of concrete types is cut with the abstract supertype (Julia's
# forward reference); each read of such a field in src/ is narrowed (typeassert, `isa`, a test against `nothing`) before use.
# `ANY_ALLOWED` stays empty: this is a separate table, and no field may be typed `Any`.
const ABSTRACT_FIELD_ALLOWED = Dict{String, Tuple{String, String}}(
    "gd_profile.thread" => (
        "Union{Nothing, AbstractLocalData}",
        "cycle PL_local_data{T}.gd -> PL_global_data{T}.profile -> gd_profile -> thread -> PL_local_data{T}: PL_local_data is " *
        "defined after PL_global_data, which holds the record; the reader, src/pl-prof.jl, asserts the concrete type"
    ),
    "IOSTREAM.ld" => (
        "Union{Nothing, AbstractLocalData}",
        "cycle PL_local_data{T}.IO_streams -> IOSTREAM -> ld -> PL_local_data{T}: AbstractLocalData is defined in src/os/pl-stream.jl before IOSTREAM and PL_local_data after it; DIVERGES: upstream's freeStream reaches LD through the thread-local GLOBAL_LD, the close hook here through this field (nothing: no engine registered the stream)"
    ),
    "thread_dcell.ld" => (
        "AbstractLocalData",
        "cycle module_t.wait -> thread_wait_area -> thread_dcell -> ld -> PL_local_data{T} -> module_t"
    ),
    "PL_thread_info.thread_data" => (
        "Union{Nothing, AbstractLocalData}",
        "cycle PL_global_data{T}.thread -> thread_state -> PL_thread_info -> PL_local_data{T}.GD -> PL_global_data"
    ),
    "thread_state.main_messages" => (
        "Union{Nothing, AbstractMessageQueue}",
        "forward reference: message_queue{T} is defined in pl-thread.jl, after PL_global_data{T}.thread -> thread_state which holds it"
    ),
    "PL_local_data.thread_messages" => (
        "Union{Nothing, AbstractMessageQueue}",
        "forward reference: message_queue{T} is defined in pl-thread.jl, after PL_local_data{T} (pl-global.jl) which holds it"
    ),
    "code_gc_sync.functor_atoms" => (
        "Union{Nothing, AbstractFunctorAtoms}",
        "forward reference: functor_atoms{T} is defined in pl-funct.jl, after code_gc_sync (pl-incl.jl) which holds it; newDefinition asserts the type"
    ),
    "thread_state.gced_threads" => (
        "Union{Nothing, AbstractThreadHandle}",
        "forward reference: thread_handle{T} is defined in pl-thread.jl, after PL_global_data{T}.thread -> thread_state which holds it"
    ),
    "PL_thread_info.discarded" => (
        "Union{Nothing, AbstractThreadHandle}",
        "forward reference: thread_handle{T} is defined in pl-thread.jl, after PL_thread_info (pl-incl.jl) which holds it; the one reader that " *
        "goes into it, free_thread_info, asserts the type, the others test it against nothing"
    ),
    "qprop_enum.q" => (
        "Union{Nothing, AbstractMessageQueue}",
        "forward reference: message_queue{T} is defined in pl-thread.jl, after qprop_enum (pl-incl.jl), whose pool PL_local_data{T} holds; " *
        "message_queue_property/2 asserts the type"
    ),
    "tbl_component.owner" => (
        "Union{Nothing, AbstractTblHandles}",
        "cycle tbl_handles{T}.handles -> tbl_handle_slot{T} -> object -> tbl_component{T} -> owner -> tbl_handles{T}; it is only compared " *
        "by identity with the handles of the running thread"
    ),
    "worklist.owner" => (
        "Union{Nothing, AbstractTblHandles}",
        "cycle tbl_handles{T}.handles -> tbl_handle_slot{T} -> object -> tbl_worklist{T} -> owner -> tbl_handles{T}; it is only compared " *
        "by identity with the handles of the running thread"
    ),
    "linger_list.object" => (
        "Union{Int64, UInt64, clause_index{clause_ref{Int64, clause_list{Int64}}}, clause_ref{Int64, clause_list{Int64}}, " *
        "supervisor_table{clause_ref{Int64, clause_list{Int64}}}}",
        "the C's `void *object` (pl-alloc.h struct linger_list): the five things a definition lingers, each concrete; one more than the " *
        "four types a Union may have here. free_lingering! and the two walks for a supervisor's table narrow it with `isa`"
    ),
    "PL_global_data.resources_DB" => (
        "Union{Nothing, AbstractZipper}",
        "forward reference: zipper{LD} is defined in pl-zip.jl, after PL_global_data{T} (pl-global.jl) which holds it as resources.DB; nothing is upstream's NULL, and a reader narrows it with a test against `nothing`"
    ),
    "PL_blob_t.release" => (
        "Union{Nothing, Function}",
        "a hook the caller of PL_register_blob_type supplies: every Julia function has its own type, so no concrete type fits; nothing is upstream's NULL slot, and a reader narrows it with `isa` before the call"
    ),
    "PL_blob_t.write" => (
        "Union{Nothing, Function}",
        "a hook the caller of PL_register_blob_type supplies: every Julia function has its own type, so no concrete type fits; nothing is upstream's NULL slot, and writeAtom narrows it with `isa` before the call"
    ),
    "PL_blob_t.compare" => (
        "Union{Nothing, Function}",
        "a hook the caller of PL_register_blob_type supplies: every Julia function has its own type, so no concrete type fits; nothing is upstream's NULL slot, and compareAtoms (src/pl-prims.jl) tests it against nothing before the call"
    ),
    "PL_blob_t.acquire" => (
        "Union{Nothing, Function}",
        "a hook the caller of PL_register_blob_type supplies: every Julia function has its own type, so no concrete type fits; nothing is upstream's NULL slot, and the atom's maker (src/pl-atom.jl) tests it against nothing before the call"
    ),
    "PL_thread_attr.cancel" => (
        "Union{Nothing, Function}",
        "a hook the caller of PL_thread_attach_engine supplies (SWI-Prolog.h `int (*cancel)(int id)`): every Julia " *
        "function has its own type, so no concrete type fits; only copied into PL_thread_info.cancel"
    ),
    "PL_thread_info.cancel" => (
        "Union{Nothing, Function}",
        "the hook of PL_thread_attr.cancel (pl-thread.h `info->cancel`), or cancelGCThread; exitPrologThreads tests it against nothing " *
        "and calls it through invokelatest"
    ),
    "defer_cell.mem" => (
        "Union{Nothing, graph, literal, predicate_cloud{predicate}, triple}",
        "the C's `void *mem` (deferfree.h): the four records of rdf_db.c that are freed late, each concrete, and NULL; one more than the " *
        "four types a Union may have here. Read once, by exit_scan, as a triple's readers leave"
    ),
    "rdf_db.search_states" => (
        "rdf_state_pool",
        "cycle search_state -> rdf_db -> search_states: the element type holds the database, so it cannot be named here; the one reader, " *
        "_search_states, asserts the concrete type"
    ),
    "jpl_key_value.e" => (
        "Union{Nothing, AbstractLocalData}",
        "the thread key's value (jpl.c jpl_key): the task's local storage and the finalizer have no term type; java_thread_done only " *
        "tests it against nothing"
    ),
    "jpl_native_state_t.ldmain" => (
        "Union{Nothing, AbstractLocalData}",
        "one state per process (jpl.c's statics), made when the package is loaded, before any term type is known; _jpl_native tests it " *
        "against nothing and goes on through a function barrier"
    ),
    "sweep_state_t.ld" => (
        "Union{Nothing, AbstractLocalData}",
        "one state per process (sweep.c's statics), made when the package is loaded, before any term type is known; each reader tests it " *
        "against nothing and goes on through a function barrier"
    ),
    "swipl_module_state_t.ldmain" => (
        "Union{Nothing, AbstractLocalData}",
        "one state per process, for the entries Python calls, made when the package is loaded, before any term type is known; the entry " *
        "asserts it and goes on through a function barrier"
    ),
    "PL_blob_t.save" => (
        "Union{Nothing, Function}",
        "a hook the caller of PL_register_blob_type supplies: every Julia function has its own type, so no concrete type fits; nothing is upstream's NULL slot, and putAtom calls it through invokelatest"
    ),
    "PL_blob_t.load" => (
        "Union{Nothing, Function}",
        "a hook the caller of PL_register_blob_type supplies: every Julia function has its own type, so no concrete type fits; nothing is upstream's NULL slot, and getBlob calls it through invokelatest"
    )
)

"""
    abstract_fields_beyond(mod, allowed = ABSTRACT_FIELD_ALLOWED; placeholder = Int64) -> Vector{String}

The violations of the abstract-field rule in `mod` against the named allowlist `allowed`, found through the same extractor
`nonconcrete_fields` finds them with: `"abstract field: struct.field::T"` for an abstract field the list does not name, a line
for a listed field whose declared type differs from the list's, and `"struct.field: listed, but not an abstract field of the
module"` for a listed entry whose field is gone or no longer abstract (a stale entry is a guard that cannot fail).
"""
function abstract_fields_beyond(
    mod::Module, allowed::Dict{String, Tuple{String, String}}=ABSTRACT_FIELD_ALLOWED;
    placeholder::Type=Int64
)::Vector{String}
    out = String[]
    found = Dict{String, String}()
    for b in nonconcrete_fields(mod; placeholder)
        parts = split(b, "::"; limit=2)
        if length(parts) != 2                      # "T: cannot instantiate ...": not a field line, never allowed
            push!(out, "abstract field: $b")
            continue
        end
        key, ty = String(parts[1]), replace(String(parts[2]), string(mod) * "." => "")
        found[key] = ty
        haskey(allowed, key) || push!(out, "abstract field: $key::$ty")
    end
    for key in sort!(collect(keys(allowed)))
        if !haskey(found, key)
            push!(out, "$key: listed, but not an abstract field of the module")
        elseif found[key] != allowed[key][1]
            push!(
                out,
                "$key: declared $(found[key]), the allowlist says $(allowed[key][1])"
            )
        end
    end
    return out
end

"""
Every method `mod` defines — its own functions AND its methods on functions it does not own (Base
`show`, `==`, `hash`, …) — found by walking the global method table, so none can be missed by a
hand-written list. Excluded, because they are not call sites anyone writes: compiler-generated
`#…` methods (closures, keyword sorters), constructors, and type-level methods on functions `mod`
does NOT own (what `@enum` generates: `typemin(::Type{Kind})`, `instances(::Type{Kind})`, …).
⚠️ A type-level method of a function `mod` DOES own — `mk_var(::Type{Term{G}}, key)` — is a real
call site and stays in.
"""
function owned_methods(mod::Module)::Vector{Method}
    ms = Method[]
    _istype(t) = (u=Base.unwrap_unionall(t); u isa DataType && u.name === Type.body.name)
    Base.visit(Core.methodtable) do m
        m isa Method && m.module === mod || return nothing
        # only methods CURRENT in this world: since Julia 1.12 a redefined method stays in the table
        # with its world range closed (Revise redefines hundreds in a warm daemon — measured
        # 2026-10-04: 445 replaced beside 482 current, each "NOT CHECKED" by mistake)
        _current_method(m) || return nothing
        startswith(String(m.name), "#") && return nothing
        m.name === :kwcall && return nothing
        sig = Base.unwrap_unionall(m.sig)
        ft = sig.parameters[1]
        _istype(ft) && return nothing                                         # a constructor
        f_owned =
            ft isa DataType && isdefined(ft, :instance) && parentmodule(ft.instance) === mod
        !f_owned && length(sig.parameters) >= 2 && _istype(sig.parameters[2]) &&
            return nothing
        push!(ms, m)
    end
    # The sort key is computed ONCE per method: `sort!(ms; by = m -> (String(m.name), string(m.sig)))` recomputed
    # `string(m.sig)` at every comparison (n log n calls; measured 584 s vs 12 s on 5596 methods, which alone ran
    # the preflight's `format_port_check` stage past the client's 1800 s limit). `sortperm` is stable like `sort!`.
    sort_keys = [(String(m.name), string(m.sig)) for m in ms]
    return ms[sortperm(sort_keys)]
end

"""
True when `m` is live in the current world — not one a redefinition replaced or Revise deleted.

MEASURED 2026-10-14 (L1a-1): the rule was `which(m.sig) === m`, with ANY exception read as "an
ambiguous signature: keep it". But the OLD signature of a re-signed function is a method Revise has
DELETED, and nothing else matches it, so `which` throws "no method" — and the deleted method counted
as live: every re-sign read "NOT CHECKED for dispatch" until the daemon was restarted (two lost
preflights). The current world's matches (`Base._methods_by_ftype`, ambiguous ones included) never
hold a deleted or replaced method.
"""
_current_method(m::Method)::Bool =
    any(mm -> mm.method === m, Base._methods_by_ftype(m.sig, -1, Base.get_world_counter()))

"""
    manifest_uncovered(mod, manifest, exempt) -> (; uncovered, stale_exempt)

`manifest` holds `(f, argtypes, noalloc)` entries, `exempt` holds `(f, argtypes) => reason` pairs.
`uncovered`: methods of `mod` that no entry (or exemption) dispatches to. `stale_exempt`: exemptions
naming no method of `mod`, or with an empty reason — a stale entry would pre-approve whatever later
lands there.
"""
function manifest_uncovered(mod::Module, manifest, exempt; owned=owned_methods(mod))
    covered = Set{Method}()
    for (f, tt, _) in manifest
        push!(covered, which(f, tt))
    end
    stale = String[]
    for ((f, tt), why) in exempt
        m = try
            which(f, tt)
        catch
            nothing
        end
        if m === nothing || m.module !== mod || isempty(strip(why))
            push!(
                stale,
                "$f$(tt): $(m === nothing ? "no such method" : isempty(strip(why)) ? "no reason" : "not a method of $mod")"
            )
        else
            push!(covered, m)
        end
    end
    uncovered = [
        "$(m.name) $(m.sig)  ($(m.file):$(m.line))" for
        m in owned if !(m in covered)
    ]
    return (; uncovered, stale_exempt=stale)
end

# ── the term-type rule (R1c) ─────────────────────────────────────────────────────────────────────
# A method that BUILDS terms on its type parameter `T` (`mk_sym(T, …)`, `T[…]`, …) must bind `T`
# from something that names the term type EXACTLY: `Type{T}`, or an invariant parametric type
# (`PL_local_data{T}`, `read_data{T}`, `Vector{T}`, …). A `T` bound only by a term argument
# (`x::T`), a `Union` or a covariant `Tuple` is the argument's own concrete type — under the
# alternative term types a SUBTYPE (`AltSym`), which cannot build. It broke AltTerm three times
# (the last in R1b: `atomToOperatorType(atom::T)`); a prose rule did not hold, so this is a gate.

"The calls that build a term on their first argument, the term type."
const TERM_BUILDERS = (
    :mk_sym, :mk_expr, :mk_gnd, :mk_nil, :mk_var, :mk_reserved_symbol, :put_number,
    :_atom_from_text, :_text_atom, :_text_term
)

"`file:line name` of every method in `dir` that builds terms on a `T` bound only by term arguments."
function term_type_from_term_arg_uses(dir::AbstractString)::Vector{String}
    out = String[]
    for (d, _, fs) in walkdir(dir), f in sort(fs)
        endswith(f, ".jl") || continue
        p = joinpath(d, f)
        _scan_term_type!(
            out, Meta.parseall(read(p, String); filename=p), relpath(p, dir), 0
        )
    end
    return out
end

# The where-variables and the argument types of a signature, and its name; `nothing` if not one.
function _tt_signature(sig)
    wh = Symbol[]
    while sig isa Expr && sig.head === :where
        for v in sig.args[2:end]
            v isa Symbol && push!(wh, v)
            v isa Expr && v.head === :(<:) && v.args[1] isa Symbol && push!(wh, v.args[1])
        end
        sig = sig.args[1]
    end
    if sig isa Expr && sig.head === :(::) && length(sig.args) == 2
        # the short form `f(…)::R where {T} = …` parses as `f(…)::(R where {T})`
        rt = sig.args[2]
        while rt isa Expr && rt.head === :where
            for v in rt.args[2:end]
                v isa Symbol && push!(wh, v)
                v isa Expr && v.head === :(<:) && v.args[1] isa Symbol &&
                    push!(wh, v.args[1])
            end
            rt = rt.args[1]
        end
        sig = sig.args[1]
    end
    (sig isa Expr && sig.head === :call) || return nothing
    types = Any[]
    for a in sig.args[2:end]
        a isa Expr && a.head === :parameters && continue
        a isa Expr && a.head === :kw && (a = a.args[1])
        a isa Expr && a.head === :(::) && push!(types, a.args[end])
    end
    return (wh, types, sig.args[1])
end

_tt_mentions(ex, T::Symbol)::Bool =
    ex === T || (ex isa Expr && any(a -> _tt_mentions(a, T), ex.args))

# Does the type expression `ty` bind `T` exactly: `Type{T}`, or an invariant parametric type?
function _tt_binds_exactly(ty, T::Symbol)::Bool
    (ty isa Expr && ty.head === :curly) || return false
    head = ty.args[1]
    if head === :Union || head === :Tuple || head === :NTuple || head === :Vararg
        return any(p -> _tt_binds_exactly(p, T), ty.args[2:end])
    end
    return any(p -> _tt_mentions(p, T), ty.args[2:end])
end

# Does `body` build a term on `T`?
function _tt_builds_on(ex, T::Symbol)::Bool
    ex isa Expr || return false
    if ex.head === :call && length(ex.args) >= 2 && ex.args[2] === T
        f = _unchecked_name(ex.args[1])
        f !== nothing && f in TERM_BUILDERS && return true
    end
    ex.head === :ref && !isempty(ex.args) && ex.args[1] === T && return true     # T[…]
    return any(a -> _tt_builds_on(a, T), ex.args)
end

function _scan_term_type!(out::Vector{String}, ex, file::String, line::Int)::Nothing
    ex isa Expr || return nothing
    if (ex.head === :function || ex.head === :(=)) && length(ex.args) == 2
        s = _tt_signature(ex.args[1])
        if s !== nothing
            wh, types, name = s
            for T in wh
                bytermsonly =
                    any(ty -> _tt_mentions(ty, T), types) &&
                    !any(ty -> _tt_binds_exactly(ty, T), types)
                bytermsonly && _tt_builds_on(ex.args[2], T) &&
                    push!(out, "$file:$line $name")
            end
        end
    end
    cur = line
    for a in ex.args
        if a isa LineNumberNode
            cur = a.line
        else
            _scan_term_type!(out, a, file, cur)
        end
    end
    return nothing
end

# ── the span callees (D-0142, 2026-10-24) ────────────────────────────────────────────────────────
# AllocCheck reports a site in a callee with SEVERAL call sites once, its static backtrace cut at
# "multiple call sites" (AllocCheck's static_backtrace.jl), so it carries no frame of the caller: a
# span check that attributes sites to the caller's lines cannot see an allocation in a non-inlined
# callee. MEASURED 2026-10-24 (NF1): a planted `string(FR)` in `foreign_redo` left the span checks
# green; 1449 of the run loop's 1555 sites carried no run-loop frame. These read the CALLER's
# optimized code instead: every call it does not inline, from a line in a span, off the throw paths.

# ── the payload rule (S13PAYLOAD) ───────────────────────────────────────────────────────────────
# Julia compiles the kernel once per process for each term type, and a CI group runs many test files in one
# process: more than 300 files asked for a payload they did not need, and each group compiled the kernel for it.
# So `lk_term_type` takes the usual payload, or the reason stands at the call.

"The payload of a test file that needs no other (test/term_under_test.jl)."
const USUAL_PAYLOAD = Set([:Int64, :Float64, :String, :BigInt, :(Rational{BigInt})])

"""
`file:line` of every call `lk_term_type(P)` in the .jl files below `dir` whose `P` is not written as the usual
payload and that has no `# payload: <reason>` on its line, nor as the whole line above. `line` is the line of the
statement. With `reasons=false` the calls that give a reason are listed too.
"""
function unreasoned_payloads(dir::AbstractString; reasons::Bool=true)::Vector{String}
    out = String[]
    for (d, _, fs) in walkdir(dir), f in sort(fs)
        endswith(f, ".jl") || continue
        p = joinpath(d, f)
        text = read(p, String)
        occursin("lk_term_type(", text) || continue
        lines = reasons ? split(text, '\n') : SubString{String}[]
        _scan_payload!(out, Meta.parseall(text; filename=p), lines, relpath(p, dir), 0)
    end
    return out
end

_usual_payload(a)::Bool =
    a isa Expr && a.head === :curly && a.args[1] === :Union &&
    Set(a.args[2:end]) == USUAL_PAYLOAD

_payload_reason(lines, line::Int)::Bool =
    (checkbounds(Bool, lines, line) && occursin(r"# payload: \S", lines[line])) ||
    (checkbounds(Bool, lines, line - 1) && occursin(r"^\s*# payload: \S", lines[line - 1]))

# The line of the last `LineNumberNode` is handed on: it is the statement's.
function _scan_payload!(out::Vector{String}, ex, lines, file::String, line::Int)::Int
    ex isa LineNumberNode && return ex.line
    ex isa Expr || return line
    if ex.head === :call && ex.args[1] === :lk_term_type && length(ex.args) == 2
        a = ex.args[2]
        definition = a isa Expr && a.head === :(::)
        definition || _usual_payload(a) || _payload_reason(lines, line) ||
            push!(out, "$file:$line")
    end
    for a in ex.args
        line = _scan_payload!(out, a, lines, file, line)
    end
    return line
end

"The `@label` spans of the function whose body starts at the line `header` in `lines`: label → (first, last line)."
function label_spans(lines::Vector{String}, header::String)::Dict{String, Tuple{Int, Int}}
    f0 = findfirst(l -> startswith(l, header), lines)
    f0 === nothing && error("label_spans: no line starts with $(repr(header))")
    fend = findnext(==("end"), lines, f0)
    labels = Tuple{Int, String}[]
    for i in (f0 + 1):(fend - 1)
        m = match(r"^\s*@label (\w+)", lines[i])
        m === nothing || push!(labels, (i, String(m[1])))
    end
    return Dict(
        n => (l, k < length(labels) ? labels[k + 1][1] - 1 : fend)
        for (k, (l, n)) in enumerate(labels)
    )
end

"The blocks of `ir` from which every path ends in `unreachable` (a throw) — those AllocCheck's `ignore_throw` skips."
function throw_only_blocks(ir)::BitVector
    blocks = ir.cfg.blocks
    t = falses(length(blocks))
    changed = true
    while changed
        changed = false
        for b in eachindex(blocks)
            t[b] && continue
            term = ir.stmts[last(blocks[b].stmts)][:stmt]
            unreachable = term isa Core.ReturnNode && !isdefined(term, :val)
            if unreachable ||
                (
                !(term isa Core.ReturnNode) && !isempty(blocks[b].succs) &&
                all(s -> t[s], blocks[b].succs)
            )
                t[b] = changed = true
            end
        end
    end
    return t
end

"""
    span_callees(f, tt, file, spans) -> Dict{Core.MethodInstance, Vector{Int}}

The method instances `f(::tt...)`'s optimized code calls without inlining (`:invoke`) from a line of
the file named `file` (its outermost frame: the caller's own line, not an inlined callee's) that lies
in one of `spans`, off the throw paths — each with the lines it is called from.
"""
function span_callees(f, tt, file::String, spans)::Dict{Core.MethodInstance, Vector{Int}}
    ir, _ = only(Base.code_ircode(f, tt))
    thr = throw_only_blocks(ir)
    out = Dict{Core.MethodInstance, Vector{Int}}()
    for i in 1:length(ir.stmts)
        st = ir.stmts[i][:stmt]
        (st isa Expr && st.head === :invoke) || continue
        thr[Core.Compiler.block_for_inst(ir.cfg, i)] && continue
        sc = Base.IRShow.buildLineInfoNode(ir.debuginfo, nothing, i)
        (isempty(sc) || basename(string(sc[1].file)) != file) && continue
        l = Int(sc[1].line)
        any(s -> s[1] <= l <= s[2], spans) || continue
        x = st.args[1]
        mi = x isa Core.CodeInstance ? x.def : x
        push!(get!(out, mi, Int[]), l)
    end
    return out
end

"A method instance as a call `(function, argument types)`, or `nothing` when it is not one call (a `Vararg`, an `Any`)."
function callee_call(mi::Core.MethodInstance)
    Base.isdispatchtuple(mi.specTypes) || return nothing
    F = mi.specTypes.parameters[1]
    f = isdefined(F, :instance) ? F.instance : (F <: Type ? F.parameters[1] : nothing)
    f === nothing && return nothing
    return (f, Tuple(mi.specTypes.parameters[2:end]))
end
