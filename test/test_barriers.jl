# ORIGINAL: LK-ONLY — the calls through `Base.invokelatest` that the audit let stand as barriers, each named by its file and its function
# (S13TGTMAN; a call whose callee or argument has a type that is known at run time only). A second one in a function of the list, or one of the
# list that is gone, fails; another function needs a row, that is a ruling, of its own. Only what is listed is read: the older places are not.
# No oracle: the rows are about our source text.
using Test

# (file, function, number of the calls, the C line it stands for, reason)
const NAMED_BARRIERS = (
    (
        "src/pl-idgset.jl",
        :idg_reader_exit,
        1,
        "pl-idgset.c idg_reader_exit: (*d->free)(d->ptr, d->ctx)",
        "a barrier: a deferred release is a function of any type, known at run time only"
    ),
    (
        "src/pl-thread.jl",
        :PL_set_engine,
        1,
        "pl-thread.c PL_set_engine: idleLocalSweep()",
        "a barrier: the term type of the engine the task leaves is known at run time only"
    )
)

"The name of the function a definition `ex` makes, or nothing."
function _nb_name(@nospecialize(ex))::Union{Nothing, Symbol}
    ex isa Expr && (ex.head === :function || ex.head === :(=)) || return nothing
    sig = ex.args[1]
    while sig isa Expr && (sig.head === :where || sig.head === :(::))
        sig = sig.args[1]
    end
    (sig isa Expr && sig.head === :call) || return nothing
    return sig.args[1] isa Symbol ? sig.args[1] : nothing
end

"The number of calls of `Base.invokelatest` in `ex`."
function _nb_calls(@nospecialize(ex))::Int
    ex isa Expr || return 0
    own = ex.head === :call && ex.args[1] == :(Base.invokelatest)
    return own + sum(_nb_calls, ex.args; init=0)
end

"The number of calls of `Base.invokelatest` in the functions `name` of the source `ex`."
function _nb_in(@nospecialize(ex), name::Symbol)::Int
    ex isa Expr || return 0
    _nb_name(ex) === name && return _nb_calls(ex)
    return sum(a -> _nb_in(a, name), ex.args; init=0)
end

@testset "the named barriers" begin
    @test length(NAMED_BARRIERS) == 2
    @test allunique(row[1:2] for row in NAMED_BARRIERS)
    for (file, name, n, _, reason) in NAMED_BARRIERS
        @test startswith(reason, "a barrier: ")
        text = read(joinpath(@__DIR__, "..", file), String)
        @test _nb_in(Meta.parseall(text), name) == n
    end
    # the reader itself: a call is seen in a long and in a short definition, and in no other function
    two = Meta.parseall(
        "function a(x::T) where {T}\n Base.invokelatest(f)\n Base.invokelatest(g, x)\nend\nb(x)::Int = Base.invokelatest(f)\n"
    )
    @test (_nb_in(two, :a), _nb_in(two, :b), _nb_in(two, :c)) == (2, 1, 0)
end

# ── the record pools of ANOTHER engine (S13POOLLINT; audit D-1816 item 3) ─────────────────────────────────────────────────
# `choices`, `fliframes` and `queries` grow without the engine's `scan_lock` (`_more_records!`, src/pl-gc.jl), which is sound only while
# no other engine reads them. The rule over the source, for the four pools and their counts:
#   * an engine is ANOTHER one when the value comes from the thread table or the host's list (`_PR_SOURCES`, `.thread_data`, what a
#     function returns of these, the argument of a callback of `forThreadLocalDataUnsuspended`), or is a parameter that some call
#     passes such a value to (calls are followed by name and position, into parameters that can be a local data);
#   * a field access of such a value that names `choices`, `fliframes`, `queries` or one of their counts is refused, with the lock held
#     or not: the lock does not guard them (audit D-1817). A reader that is needed one day comes with a lock of its own;
#   * one that names `frames` or `nframes` is allowed only with that engine's `scan_lock` held: inside the
#     `lock(e.scan_lock)` … `unlock(e.scan_lock)` of the block or a `lock(e.scan_lock) do`, in a callback of
#     `forThreadLocalDataUnsuspended`, or on a path where every such caller holds it.
# A field of another type with one of these names (`st.choices` of a trie, `db.queries` of semweb) is not read: its owner never comes
# from a source. What is not another engine is written down: `_PR_GET_LD` and `_PR_TAKES`.

const _PR_POOLS = (
    :frames, :choices, :fliframes, :queries, :nframes, :nchoices, :nfliframes, :nqueries
)
const _PR_SOURCES = (:_acquire_ldata, :_thread_ld, :_host_engines)
# `GET_LD` spelled as a function: what they return is the engine the calling task runs in (in a task with none, thread 1's).
const _PR_GET_LD = (:_callback_ld, :_database_ld, :_locale_engine)
# (function, callee) or (function, local name) pairs, `:*` for every call of the function: not followed, because the calling task makes that engine its own, or no
# task runs it any more or yet. What `copy_local_data!` calls is not followed; its own accesses are checked.
const _PR_TAKES = Dict{Tuple{Symbol, Symbol}, String}(
    (:start_thread, :*) => "the new thread's own engine, in that thread",
    (:initialise_thread, :*) => "the new thread's own engine, in that thread",
    (:freePrologThread!, :*) => "the thread has ended: no task runs in the engine",
    (:free_thread_info, :free_prolog_thread) => "the thread has ended",
    (:reinit_threads_after_fork, :freePrologThread!) => "after fork only this thread is left",
    (:_set_main_engine!, :TLD_set_LD) => "the engine becomes the calling task's",
    (:activate_interactor, :TLD_set_LD) => "the interactor's engine, taken under its mutex",
    (:destroy_interactor!, :*) => "the interactor's engine, held by the caller",
    (:PL_thread_attach_engine, :PL_call_predicate) => "the engine just made and attached",
    (:PL_thread_attach_engine, :aliasThread!) => "the engine just made and attached",
    (:PL_thread_attach_engine, :ldnew) => "the engine being made: no task runs in it yet",
    (:copy_local_data!, :*) => "it copies settings, flags and streams of the engine copied from; its own accesses are read",
    (:interactor_post_answer_nolock, :eld) => "the interactor's engine, held under its mutex",
    (:PL_thread_attach_engine, :setPrologRunMode!) => "the engine just made and attached",
    (:PL_thread_attach_engine, :updateAlerted) => "the engine just made and attached"
)

struct _PRDef
    file::String
    name::Symbol
    params::Vector{Tuple{Symbol, Any}}      # the positional parameters: name, annotation or nothing
    body::Any
end

_pr_bare(@nospecialize(x)) =
    x isa Expr && x.head in (:(::), :(...), :kw) ? _pr_bare(x.args[1]) : x

function _pr_param(@nospecialize(p))::Tuple{Symbol, Any}
    p isa Expr && p.head === :macrocall && return _pr_param(p.args[end])
    p isa Expr && p.head in (:kw, :(...)) && return _pr_param(p.args[1])
    p isa Expr && p.head === :(::) &&
        return if length(p.args) == 2
            (p.args[1] isa Symbol ? p.args[1] : :_, p.args[2])
        else
            (:_, p.args[1])
        end
    return (p isa Symbol ? p : :_, nothing)
end

function _pr_callee(@nospecialize(f))::Union{Nothing, Symbol}
    f isa Symbol && return f
    f isa Expr && f.head === :curly && return _pr_callee(f.args[1])
    f isa Expr && f.head === :. && f.args[2] isa QuoteNode && return f.args[2].value
    return nothing
end

function _pr_defs!(out::Vector{_PRDef}, file::String, @nospecialize(ex))::Nothing
    ex isa Expr || return nothing
    if ex.head === :function || ex.head === :(=)
        sig = ex.args[1]
        while sig isa Expr && (sig.head === :where || sig.head === :(::))
            sig = sig.args[1]
        end
        if sig isa Expr && sig.head === :call && length(ex.args) == 2
            name = _pr_callee(sig.args[1])
            if name !== nothing
                params = [
                    _pr_param(p) for p in sig.args[2:end] if
                    !(p isa Expr && p.head === :parameters)
                ]
                push!(out, _PRDef(file, name, params, ex.args[2]))
                return nothing
            end
        end
    end
    foreach(a -> _pr_defs!(out, file, a), ex.args)
    return nothing
end

# whether a parameter annotated `t` can be a local data: no annotation, one that names it, or a type variable
_pr_can_be_ld(@nospecialize(t)) =
    t === nothing || occursin(r"LocalData|PL_local_data|^L$|^LD$|^Any$", string(t))

mutable struct _PRState
    const defs::Vector{_PRDef}
    const byname::Dict{Symbol, Vector{Int}}
    const taint::Dict{Tuple{Int, Int}, Bool}        # (definition, parameter) => the lock is held on every path seen
    const returns::Dict{Symbol, Bool}               # functions that return another engine => locked
    const reads::Set{Tuple{String, Symbol, Symbol, Bool}}    # file, function, field, locked
    changed::Bool
end

# `env`: the local names that are another engine => whether its lock is held
function _pr_foreign(
    st::_PRState, env::Dict{Symbol, Bool}, held::Set{Symbol}, @nospecialize(x)
)::Union{Nothing, Bool}
    if x isa Symbol
        haskey(env, x) || return nothing
        return env[x] || x in held
    end
    x isa Expr || return nothing
    x.head === :(::) && return _pr_foreign(st, env, held, x.args[1])
    x.head === :. && x.args[2] == QuoteNode(:thread_data) && return false
    if x.head === :call
        f = _pr_callee(x.args[1])
        f in _PR_SOURCES && return false
        return f === nothing ? nothing : get(st.returns, f, nothing)
    end
    if x.head in (:if, :elseif, :&&, :||, :block, :(=))
        from = if x.head === :block
            length(x.args)
        elseif x.head in (:&&, :||)
            1
        else
            2
        end
        found = nothing
        for a in x.args[from:end]
            v = _pr_foreign(st, env, held, a)
            v === nothing || (found = found === nothing ? v : found & v)
        end
        return found
    end
    return nothing
end

function _pr_taint!(st::_PRState, name::Symbol, pos::Int, locked::Bool)::Nothing
    for d in get(st.byname, name, Int[])
        ps = st.defs[d].params
        (pos <= length(ps) && _pr_can_be_ld(ps[pos][2])) || continue
        old = get(st.taint, (d, pos), nothing)
        new = old === nothing ? locked : old & locked
        if old !== new
            st.taint[(d, pos)] = new
            st.changed = true
        end
    end
    return nothing
end

_pr_lock_of(@nospecialize(x), f::Symbol) =
    if x isa Expr && x.head === :call && x.args[1] === f && length(x.args) == 2 &&
        x.args[2] isa Expr && x.args[2].head === :. &&
        x.args[2].args[2] == QuoteNode(:scan_lock) && x.args[2].args[1] isa Symbol
        x.args[2].args[1]
    else
        nothing
    end

function _pr_bind!(
    env, held, st, d::_PRDef, @nospecialize(lhs), @nospecialize(rhs)
)::Nothing
    name = _pr_bare(lhs)
    (name isa Symbol && !haskey(_PR_TAKES, (d.name, name))) || return nothing
    v = _pr_foreign(st, env, held, rhs)
    v === nothing || (env[name] = get(env, name, true) & v)
    return nothing
end

function _pr_walk!(
    st::_PRState, d::_PRDef, env::Dict{Symbol, Bool}, held::Set{Symbol}, @nospecialize(x)
)::Nothing
    x isa Expr || return nothing
    walk(a) = _pr_walk!(st, d, env, held, a)
    if x.head === :block
        held = copy(held)
        for a in x.args
            l = _pr_lock_of(a, :lock)
            l === nothing || push!(held, l)
            _pr_walk!(st, d, env, held, a)
            u = _pr_lock_of(a, :unlock)
            u === nothing || delete!(held, u)
        end
        return nothing
    elseif x.head === :do && x.args[1] isa Expr
        call, lam = x.args[1], x.args[2]
        l = _pr_lock_of(call, :lock)
        l === nothing || return _pr_walk!(st, d, env, union(held, [l]), lam.args[2])
    elseif x.head === :(=)
        _pr_bind!(env, held, st, d, x.args[1], x.args[2])
    elseif x.head === :for
        iters = x.args[1].head === :block ? x.args[1].args : Any[x.args[1]]
        foreach(i -> _pr_bind!(env, held, st, d, i.args[1], i.args[2]), iters)
    elseif x.head === :. && x.args[2] isa QuoteNode && x.args[2].value in _PR_POOLS
        v = _pr_foreign(st, env, held, x.args[1])
        v === nothing || push!(st.reads, (d.file, d.name, x.args[2].value, v))
    elseif x.head === :return
        v = d.name in _PR_GET_LD ? nothing : _pr_foreign(st, env, held, x.args[1])
        old = get(st.returns, d.name, nothing)
        if v !== nothing && old !== (old === nothing ? v : old & v)
            st.returns[d.name] = old === nothing ? v : old & v
            st.changed = true
        end
    elseif x.head === :call
        f = _pr_callee(x.args[1])
        args = [a for a in x.args[2:end] if !(a isa Expr && a.head === :parameters)]
        if f === :forThreadLocalDataUnsuspended && length(args) >= 2
            cb = args[2]
            if cb isa Expr && cb.head === :->
                ps = if cb.args[1] isa Expr && cb.args[1].head === :tuple
                    cb.args[1].args
                else
                    Any[cb.args[1]]
                end
                inner = copy(env)
                inner[_pr_param(ps[1])[1]] = true
                _pr_walk!(st, d, inner, held, cb.args[2])
                return nothing
            elseif _pr_callee(cb) !== nothing
                _pr_taint!(st, _pr_callee(cb), 1, true)
            end
        elseif f !== nothing
            for (pos, a) in enumerate(args)
                v = _pr_foreign(st, env, held, a)
                v === nothing || haskey(_PR_TAKES, (d.name, f)) ||
                    haskey(_PR_TAKES, (d.name, :*)) ||
                    _pr_taint!(st, f, pos, v)
            end
        end
    end
    foreach(walk, x.args)
    return nothing
end

# every name `ex` mentions: what a definition can take an engine from without being passed one
function _pr_names!(out::Set{Symbol}, @nospecialize(ex))::Set{Symbol}
    ex isa Symbol && push!(out, ex)
    ex isa QuoteNode && ex.value isa Symbol && push!(out, ex.value)
    ex isa Expr && foreach(a -> _pr_names!(out, a), ex.args)
    return out
end

"The accesses of a record pool of another engine in the sources `files` (path => text): (file, function, field, lock held)."
function _pr_reads(files)::Set{Tuple{String, Symbol, Symbol, Bool}}
    defs = _PRDef[]
    for (file, text) in files
        _pr_defs!(defs, file, Meta.parseall(text; filename=file))
    end
    byname = Dict{Symbol, Vector{Int}}()
    for (i, d) in enumerate(defs)
        push!(get!(byname, d.name, Int[]), i)
    end
    st = _PRState(defs, byname, Dict(), Dict(), Set(), true)
    names = [_pr_names!(Set{Symbol}(), d.body) for d in defs]
    direct = Set((:thread_data, :forThreadLocalDataUnsuspended, _PR_SOURCES...))
    while st.changed
        st.changed = false
        empty!(st.reads)
        for (i, d) in enumerate(defs)
            any(p -> haskey(st.taint, (i, p)), eachindex(d.params)) ||
                !isdisjoint(names[i], direct) ||
                !isdisjoint(names[i], keys(st.returns)) || continue
            env = Dict{Symbol, Bool}()
            for (pos, (name, _)) in enumerate(d.params)
                v = get(st.taint, (i, pos), nothing)
                v === nothing || (env[name] = v)
            end
            _pr_walk!(st, d, env, Set{Symbol}(), d.body)
        end
    end
    return st.reads
end

function _pr_sources()::Vector{Pair{String, String}}
    root = normpath(@__DIR__, "..")
    out = Pair{String, String}[]
    for top in ("src", "packages"), (dir, _, names) in walkdir(joinpath(root, top))
        startswith(relpath(dir, root), joinpath("packages", "xpce")) && continue
        for n in names
            endswith(n, ".jl") || continue
            p = joinpath(dir, n)
            push!(out, replace(relpath(p, root), '\\' => '/') => read(p, String))
        end
    end
    return out
end

# (file, function, field) => why the access is allowed without the lock
const _PR_ALLOWED = Dict(
    ("src/pl-trace.jl", :debugmode, :queries) => "read only with DBG_ALL; every caller with another engine passes 0"
)

const _PR_GUARDED = (:frames, :nframes)     # the pool `scan_lock` guards
const _PR_WHY =
    "reads a record pool of another engine: `frames` needs that engine's scan_lock; choices, fliframes and queries grow without it " *
    "(who may hold L_TABLE takes no scan_lock, src/pl-gcdriver.jl enterGC), so no lock makes the read sound"

_pr_refused(reads) = sort!([
    r[1:3] for
    r in reads if !(r[4] && r[3] in _PR_GUARDED) && !haskey(_PR_ALLOWED, r[1:3])
])

# every 4th argument (the flags) of the calls of `debugmode` in `ex`
function _pr_debug_flags!(out::Vector{Any}, @nospecialize(ex))::Vector{Any}
    ex isa Expr || return out
    ex.head === :call && ex.args[1] === :debugmode && length(ex.args) >= 5 &&
        push!(out, ex.args[5])
    foreach(a -> _pr_debug_flags!(out, a), ex.args)
    return out
end

@testset "of the record pools of another engine only its frames are read, under its scan_lock" begin
    reads = _pr_reads(_pr_sources())
    refused = _pr_refused(reads)
    foreach(v -> println(stderr, "  ", v[1], " ", v[2], " .", v[3], " ", _PR_WHY), refused)
    @test refused == []
    # not empty: the same extractor finds the scanners' readers of `frames`, and each holds the lock
    for (file, name) in (
        ("src/pl-gc.jl", :markPredicatesInEnvironments!),
        ("src/pl-modul.jl", :markVolatileModules),
        ("src/pl-proc.jl", :markVolatileProcedures)
    )
        @test (file, name, :frames, true) in reads
    end
    @test all(k -> any(r -> r[1:3] == k, reads), keys(_PR_ALLOWED))     # no stale row
    thread = Meta.parseall(read(joinpath(@__DIR__, "..", "src", "pl-thread.jl"), String))
    flags = _pr_debug_flags!(Any[], thread)
    @test !isempty(flags) && all(==(:(UInt32(0))), flags)
    # planted readers: of `choices` it is refused without the lock and with it, of `frames` without it only; an engine's own is not read
    plant(body) = _pr_refused(
        _pr_reads([
            "planted.jl" => """
function _planted_scan(ld::PL_local_data, info)
    tld = _acquire_ldata(ld, info)
    $body
end
_planted_count(e::PL_local_data) = length(e.choices) + e.nqueries
_planted_own(ld::PL_local_data) = length(ld.fliframes)
_planted_frames(e::PL_local_data) = length(e.frames)
"""
        ])
    )
    red = [("planted.jl", :_planted_count, f) for f in (:choices, :nqueries)]
    @test plant("return _planted_count(tld)") == red
    held(call) = "lock(tld.scan_lock)\n try\n $call\n finally\n unlock(tld.scan_lock)\n end"
    @test plant(held("_planted_count(tld)")) == red
    @test plant("lock(tld.scan_lock) do\n _planted_count(tld)\n end") == red
    @test plant("forThreadLocalDataUnsuspended(ld, (e, _) -> e.nchoices, nothing)") ==
        [("planted.jl", :_planted_scan, :nchoices)]
    frames = [("planted.jl", :_planted_frames, :frames)]
    @test plant("return _planted_frames(tld)") == frames
    @test plant(held("_planted_frames(tld)")) == []
    @test plant("lock(tld.scan_lock) do\n _planted_frames(tld)\n end") == []
    @test plant("lock(tld.scan_lock)\n unlock(tld.scan_lock)\n _planted_frames(tld)") ==
        frames
    @test plant("forThreadLocalDataUnsuspended(ld, (e, _) -> e.nframes, nothing)") == []
    @test plant("for e in _host_engines(info)\n e.fliframes\n end") ==
        [("planted.jl", :_planted_scan, :fliframes)]
end
