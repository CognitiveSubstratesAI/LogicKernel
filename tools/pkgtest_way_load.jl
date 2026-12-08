# ORIGINAL: the load step of tools/pkgtest_way.jl, with the pkgdir guard (audit D-0249 item 1, 2026-10-29) — no
# swipl-devel counterpart.
#
# `Revise.stale_load` loads the MOST RECENT loadable precompile cache of ANY checkout of the package. A Pkg.test-way run
# in checkout B could therefore execute checkout A's code (MOD2, 2026-10-29: a run in lk-mod2 ran lk-s1's code, stack
# frames in lk-s1/src, 39 rows failed). tools/warm_session.jl refuses a package loaded from another directory than its
# checkout; here the refusal is followed by the way out: the run is started again in a fresh process that loads
# normally (NO_STALE), where Julia builds THIS checkout's own cache (a cache of another source path is stale for it).
# LOGICKERNEL_PKGTEST_WAY_NO_STALE=1 stays the explicit override: no stale load at all. The same way out follows a
# `stale_load` that throws AFTER the package is loaded (D-1311 (6), 2026-12-08: the catch answered `:normal` with the old
# module still loaded, and the caller's `using` bound it).
#
#   include("pkgtest_way_load.jl"); pkgtest_way_load("LogicKernel", root, :_no_children, @__FILE__, ARGS)
#
# `probe` names a function of the package whose methods are defined in the package's own src/: a cache can load with the
# right package directory recorded and still carry another checkout's method sources, so the methods' files are judged
# too.

"""
    pkgtest_way_foreign(mod, root, probe) -> Union{Nothing, String}

Why the loaded `mod` does NOT come from the checkout `root` (a sentence), or `nothing` when it does: its package
directory is `root`, and every method of `mod.probe` is defined in `root/src`.
"""
function pkgtest_way_foreign(mod::Module, root::AbstractString, probe::Symbol)
    r = realpath(root)
    d = pkgdir(mod)
    d === nothing && return "the package directory of $(nameof(mod)) is unknown"
    realpath(d) == r || return "the package directory is $(repr(d)), not $(repr(r))"
    isdefined(mod, probe) || return "$(nameof(mod)).$probe is not defined"
    src = joinpath(r, "src") * "/"
    ms = collect(methods(getfield(mod, probe)))
    isempty(ms) && return "$(nameof(mod)).$probe has no method"        # an empty list would pass the loop below
    for m in ms
        f = String(m.file)
        f = isfile(f) ? realpath(f) : abspath(f)
        startswith(f, src) ||
            return "$(nameof(mod)).$probe is defined in $(repr(f)), not under $(repr(src))"
    end
    return nothing
end

"""
    pkgtest_way_loaded(pkgname) -> Bool

Whether the root module `pkgname` is loaded in this process (a plain `using` would bind it as it is).
"""
function pkgtest_way_loaded(pkgname::AbstractString)
    id = Base.identify_package(String(pkgname))
    return id !== nothing && Base.root_module_exists(id)
end

"""
    pkgtest_way_reexec(script, args) -> Union{}

Runs `script args...` in a fresh process with LOGICKERNEL_PKGTEST_WAY_NO_STALE=1 (no stale load at all there: it
loads normally and builds this checkout's own cache) and EXITS with its exit code. Cannot loop: the child returns
`:normal` at the first line of `pkgtest_way_load`.
"""
function pkgtest_way_reexec(script::AbstractString, args::AbstractVector{<:AbstractString})
    env = Dict{String, String}(ENV)
    env["LOGICKERNEL_PKGTEST_WAY_NO_STALE"] = "1"
    cmd = `$(Base.julia_cmd()) --project=$(dirname(Base.active_project())) --startup-file=no $script $args`
    exit(run(ignorestatus(setenv(cmd, env))).exitcode)
end

"""
    pkgtest_way_load(pkgname, root, probe, script, args) -> Symbol

Start from the last cache as `tools/warm_session.jl` does (a plain `using` of a checkout whose cache is stale
re-precompiles: 18 min measured in a fresh worktree), but only if that cache is this checkout's. Returns `:stale`
(loaded from the last cache and revised), `:normal` (no stale load, NOTHING loaded: the override, or the cache could
not be loaded at all — the caller's `using` loads or builds the cache). It FAILS CLOSED about a loaded module: when
`stale_load` throws AFTER the package is loaded (the revision step: a `Revise.StaleCacheError` because another process
rewrote the cache, a failed evaluation), the old module stays loaded and is what the caller's `using` would bind
(D-1311 (6)): answering `:normal` there compared nothing. Like the refusal of another checkout's cache, that case runs
`script args...` in a fresh process with the override set and EXITS with its exit code; the caller never sees either
case.
"""
function pkgtest_way_load(
    pkgname::AbstractString, root::AbstractString, probe::Symbol,
    script::AbstractString, args::AbstractVector{<:AbstractString}
)
    get(ENV, "LOGICKERNEL_PKGTEST_WAY_NO_STALE", "") == "1" && return :normal
    mod = nothing
    try
        revise = Base.require(Main, :Revise)
        mod = Base.invokelatest(revise.stale_load, pkgname; throw=true)
    catch e
        if pkgtest_way_loaded(pkgname)
            println(
                stderr, "pkgtest-way: stale_load failed AFTER loading ", pkgname, " (",
                Base.invokelatest(sprint, showerror, e),     # the world of the error's own showerror (Revise is loaded NOW)
                ") — the loaded module is the old cache; running again in a fresh process that loads normally"
            )
            pkgtest_way_reexec(script, args)
        end
        println(
            stderr, "pkgtest-way: stale_load not possible (",
            Base.invokelatest(sprint, showerror, e),
            ") — loading normally"
        )
        return :normal
    end
    why = pkgtest_way_foreign(mod, root, probe)
    why === nothing && return :stale
    println(
        stderr, "pkgtest-way: REFUSED the last cache of ANOTHER checkout (", why,
        ") — building this checkout's own cache in a fresh process"
    )
    pkgtest_way_reexec(script, args)
end
