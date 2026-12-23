# ORIGINAL: no swipl-devel twin — the load check of the cheap pre-push check (audit D-1621 item 7g).
"""
    julia --startup-file=no --compile=min -O0 --project=<env> tools/load_check.jl [PACKAGE_DIR]

Evaluate every top-level expression of a package, one at a time, and report EVERY one that throws. PACKAGE_DIR
(default: the checkout this file lives in) holds `Project.toml` with a `name`, and `src/<name>.jl`. `include`s and
modules are walked, so an error is reported at its own file and line, and the check goes on past it.

Output: `LOAD_CHECK BAD file:line: error` per bad expression, then `LOAD_CHECK expressions=N bad=M seconds=S`.
Exit status: 0 when N > 0 and M = 0; 1 when M > 0; 2 for a usage or set-up fault, which includes N = 0 (nothing was
evaluated, so nothing was checked). The `module` wrappers and the `include` lines themselves are not counted in N.

What it does NOT prove:
  - no method body is compiled or run: an undefined name, a wrong argument type or a missing method INSIDE a
    function is not seen (only what top-level code evaluates);
  - no test is run;
  - it is not `using <name>`: the modules are made here and filled expression by expression, so precompilation
    and a module's `__init__` are not exercised;
  - the package's dependencies are resolved in the ACTIVE project (`--project`), not in PACKAGE_DIR's: that
    project needs them installed (a `[deps]` entry it cannot load is a set-up fault, exit 2).
Its cases: tools/test_load_check.sh.
"""
module LoadCheck

using TOML: TOML

mutable struct Tally
    root::String
    expressions::Int
    bad::Int
end

function report(t::Tally, file::String, line::Int, e)
    t.bad += 1
    msg = replace(sprint(showerror, e), '\n' => ' ')
    println("LOAD_CHECK BAD ", relpath(file, t.root), ":", line, ": ", first(msg, 300))
    return nothing
end

is_include(a) =
    Meta.isexpr(a, :call, 2) && a.args[1] === :include && a.args[2] isa String

# the `module` expression `a` is, or documents; `nothing` when it is neither
function module_of(a)
    Meta.isexpr(a, :module) && return a
    Meta.isexpr(a, :macrocall) && Meta.isexpr(a.args[end], :module) && return a.args[end]
    return nothing
end

function child_module(m::Module, def::Expr)
    bare, name = def.args[1], def.args[2]
    return Core.eval(m, Expr(:toplevel, Expr(:module, bare, name, Expr(:block)), name))
end

# `top` is the already-made module standing for the package itself (`nothing` once used)
function run_block(t::Tally, m::Module, args, file::String, top)
    line = 1
    for a in args
        if a isa LineNumberNode
            line = a.line
            continue
        end
        try
            def = module_of(a)
            if Meta.isexpr(a, (:error, :incomplete))
                t.expressions += 1
                error("parse: ", join(a.args, " "))
            elseif is_include(a)
                run_file(t, m, joinpath(dirname(file), a.args[2]), top)
            elseif def !== nothing
                inner = if top !== nothing && def.args[2] === nameof(top)
                    top
                else
                    child_module(m, def)
                end
                run_block(t, inner, def.args[3].args, file, nothing)
            elseif Meta.isexpr(a, :toplevel)
                run_block(t, m, a.args, file, top)
            else
                t.expressions += 1
                Core.eval(m, Expr(:toplevel, LineNumberNode(line, Symbol(file)), a))
            end
        catch e
            e isa InterruptException && rethrow()
            report(t, file, line, e isa LoadError ? e.error : e)
        end
    end
    return nothing
end

function run_file(t::Tally, m::Module, file::String, top)
    ex = Meta.parseall(read(file, String); filename=file)
    run_block(t, m, ex.args, file, top)
    return nothing
end

# the parsed `root/Project.toml`, or `nothing` when it is not there, does not parse, or gives no package name
function project_of(root::String)
    file = joinpath(root, "Project.toml")
    isfile(file) || return nothing
    project = TOML.tryparsefile(file)
    project isa AbstractDict && get(project, "name", nothing) isa String || return nothing
    return project
end

# the first of the package's `[deps]` that the active project cannot load, or `nothing`
function missing_dependency(project)
    for name in sort!(collect(keys(get(project, "deps", Dict{String, Any}()))))
        id = Base.identify_package(name)
        (id === nothing || Base.locate_package(id) === nothing) && return name
    end
    return nothing
end

function fault(msg)
    println(stderr, "load_check: ", msg)
    return 2
end

function main(args)
    length(args) <= 1 || return fault("usage: julia tools/load_check.jl [PACKAGE_DIR]")
    root = isempty(args) ? dirname(@__DIR__) : abspath(args[1])
    project = project_of(root)
    project === nothing && return fault("no Project.toml with a name in $root")
    name = project["name"]
    entry = joinpath(root, "src", name * ".jl")
    isfile(entry) || return fault("no entry file $entry")
    dep = missing_dependency(project)
    dep === nothing || return fault(
        "dependency $dep of $root is not installed in the active project (--project): nothing was checked"
    )
    t = Tally(root, 0, 0)
    start = time()
    top = Core.eval(
        Main, Expr(:toplevel, Expr(:module, true, Symbol(name), Expr(:block)), Symbol(name))
    )
    run_file(t, top, entry, top)
    seconds = round(time() - start; digits=1)
    println("LOAD_CHECK expressions=", t.expressions, " bad=", t.bad, " seconds=", seconds)
    t.bad > 0 && return 1
    t.expressions > 0 || return fault("no expression was evaluated: nothing was checked")
    return 0
end

end # module LoadCheck

exit(LoadCheck.main(ARGS))
