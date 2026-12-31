# ORIGINAL: time and memory of this kernel beside swipl on the workloads of tools/res_table.pl, to find what a comparison of answers
# cannot show. `julia --project=. --threads=4,1 tools/res_table.jl [--swipl=PATH] [--out=FILE] [--sizes=small|big|both] [workload ...]`.
# Columns: system, workload, size, round, ms, rss_kb after the goal, rss_kb after the collections, peak_kb, live_kb after the goal,
# live_kb after the collections and a full collection of Julia (the last two: this kernel only).
# live_kb is `Base.gc_live_bytes`, Julia's own counter: it rises by some 48 bytes per new object made and collected while a heap
# snapshot shows the same objects and bytes (31 December 2026). A rise there alone is not memory held: compare rss_kb and a snapshot.
using LogicKernel
const LK = LogicKernel

function status_kb(key::String)::Int
    for l in eachline("/proc/self/status")
        startswith(l, key) && return parse(Int, split(l)[2])
    end
    return -1
end

"Start the peak resident size again (Linux)."
reset_peak()::Nothing = (write("/proc/self/clear_refs", "5"); nothing)

function run_goal(gd, ld, user::Int, text::String)::Bool
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    ok =
        LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) &&
        LK.callProlog(gd, ld, user, t, LK.PL_Q_NORMAL)
    LK.PL_discard_foreign_frame(ld, fid)
    return ok
end

function ours(io, names, sizes)::Nothing
    gd, ld, ok = LK.PL_initialise!(
        LK.DefaultTerm, ["swipl", "-f", "none", "--no-packs", "-q"]
    )
    ok || error("the kernel did not start")
    user = LK.MODULE_user(gd).index
    go(s) = run_goal(gd, ld, user, s)
    go("consult('" * joinpath(@__DIR__, "res_table.pl") * "')") || error("consult")
    for name in names, n in sizes[name]
        small = max(10, n ÷ 100)
        try
            go(
                "res_setup($name, $small), res_goal($name, $small), res_setup($name, $n), res_collect"
            ) ||
                (println(io, "ours\t$name\t$n\t0\tWARMUP FAILED"); continue)
            GC.gc(true)
            for r in 1:3
                reset_peak()
                t0 = time_ns()
                done = go("res_goal($name, $n)")
                ms = (time_ns() - t0) ÷ 1_000_000
                rss0, live0 = status_kb("VmRSS"), Base.gc_live_bytes() ÷ 1024
                go("res_collect")
                GC.gc(true)
                GC.gc(true)
                println(
                    io,
                    join(
                        ("ours", name, n, r, done ? ms : "FAILED", rss0, status_kb("VmRSS"),
                            status_kb("VmHWM"), live0, Base.gc_live_bytes() ÷ 1024), '\t')
                )
                flush(io)
            end
        catch e
            println(
                io,
                "ours\t$name\t$n\t0\tERROR ",
                first(split(sprint(showerror, e), '\n'), 3)
            )
        end
        flush(io)
    end
    return nothing
end

function theirs(io, swipl, names, sizes)::Nothing
    file = joinpath(@__DIR__, "res_table.pl")
    for name in names, n in sizes[name]
        cmd = `$swipl -f none --no-packs -q -g res_table:res_main -t halt $file -- $name $n`
        try
            print(io, read(pipeline(cmd; stdin=devnull), String))
        catch e
            println(io, "swipl\t$name\t$n\t0\tERROR ", sprint(showerror, e))
        end
        flush(io)
    end
    return nothing
end

function res_table(args)::Nothing
    swipl, out, which, names = "swipl", "", "both", String[]
    for a in args
        if startswith(a, "--swipl=")
            swipl = a[9:end]
        elseif startswith(a, "--out=")
            out = a[7:end]
        elseif startswith(a, "--sizes=")
            which = a[9:end]
        else
            push!(names, a)
        end
    end
    table = Dict{String, Vector{Int}}()
    order = String[]
    for l in eachline(joinpath(@__DIR__, "res_table.pl"))
        m = match(r"^res_workload\((\w+),\s*(\d+),\s*(\d+)\)", l)
        m === nothing && continue
        push!(order, m[1])
        small, big = parse(Int, m[2]), parse(Int, m[3])
        table[m[1]] = if which == "small"
            [small]
        elseif which == "big"
            [big]
        else
            [small, big]
        end
    end
    isempty(names) && (names = order)
    io = isempty(out) ? stdout : open(out, "a")
    swipl == "none" || theirs(io, swipl, names, table)
    ours(io, names, table)
    isempty(out) || close(io)
    return nothing
end

res_table(ARGS)
