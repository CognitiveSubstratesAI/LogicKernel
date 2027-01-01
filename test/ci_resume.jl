# ORIGINAL: a CI file group goes on after a file that ended the process — no swipl-devel counterpart.
# test/ci_resume.jl — a file group of CI (LOGICKERNEL_FILE_GROUP, test/ci_slices.jl) is one process. A file that ends the process
# (a fatal error of the engine, as upstream's `fatalError` does; a memory kill) hid every file after it: in the second run of the
# joined tree about two thirds of the files never started. test/runtests.jl therefore runs a group as a CHILD process that notes each unit
# it starts and finishes in a progress file. When the child ends inside a unit, that unit is named and counted, and a new child
# runs the units with no note yet. THE VERDICT IS NEVER BETTER FOR IT: a group in which a unit ended the process exits non-zero,
# whatever the later units answer, and it writes no unit list (LOGICKERNEL_UNITS_OUT), so the Verdict table cannot read it as whole.
# A FILE THAT STANDS STILL held its job until the job's own time limit, and hid the files after it the same way (seven files of the
# third run of the joined tree, about an hour each). The parent therefore also watches how long a unit is open (`lk_status_watched`):
# past its limit the child gets SIGTERM, and SIGKILL when it is still there after the grace time; the unit counts as one that ended
# its process, with the limit named.
# A PROCESS THAT GROWS TOO LARGE HANDS OVER: one process keeps all the code it compiled for hundreds of units on three term types. In
# the sixth run of the joined tree two jobs of 16 GB lost the runner itself after about 40 min, at a small unit. After a unit has
# ended, a child above `lk_resident_limit` therefore notes "handover", stops as after its last unit (its summary, its coverage
# files, which carry its process id) and the parent starts a new child for the rest. That is no failure: the group's status is the first
# one that is not 0, and the last child writes the unit list of all of them (`lk_keep_rows`, `lk_joined_rows`).

"The units of the progress file `path`: `(finished, open)`, `open` being those started and neither finished nor counted as ended."
function lk_progress(path::AbstractString)::Tuple{Set{String}, Vector{String}}
    finished, open_units = Set{String}(), String[]
    isfile(path) || return (finished, open_units)
    text = read(path, String)                               # the child may be writing: a last line without its end is not read yet
    for l in eachsplit(
        SubString(text, 1, something(findlast('\n', text), 0)), '\n'; keepempty=false
    )
        what, label = split(l, '\t'; limit=2)
        if what == "handover"                               # (its text is a size, no unit)
            continue
        elseif what == "start"
            push!(open_units, label)
        else                                                # "done", "ended"
            filter!(!=(label), open_units)
            push!(finished, label)
        end
    end
    return (finished, open_units)
end

"Append `what<TAB>label` to the progress file; nothing without one."
lk_note(path::AbstractString, what::AbstractString, label::AbstractString)::Nothing =
    isempty(path) ? nothing : open(io -> println(io, what, '\t', label), path, "a")

"The resident size of this process in bytes: the second number (pages) of `statm`; without such a file the largest size it had."
function lk_resident(statm::AbstractString="/proc/self/statm")::Int
    isfile(statm) || return Int(Sys.maxrss())
    return parse(Int, split(read(statm, String))[2]) * Int(ccall(:getpagesize, Cint, ()))
end

"""
The resident size in bytes above which a child hands over: LOGICKERNEL_RESIDENT_LIMIT (in MB), else half of the machine's memory.
Half, 8 GB of a runner's 16: the size is only looked at between two units, so the rest must hold what ONE unit adds (the longest
compiles for 300 s; about 40 min of units filled the machine, so some 2 GB), the processes a unit starts (swipl, a second
Julia or two of 1 to 2 GB each) and the runner's own.
"""
function lk_resident_limit()::Int
    s = get(ENV, "LOGICKERNEL_RESIDENT_LIMIT", "")
    isempty(s) && return Int(Sys.total_memory() ÷ 2)
    n = tryparse(Int, s)
    n !== nothing && n > 0 ||
        error("LOGICKERNEL_RESIDENT_LIMIT=$(repr(s)): expected a positive number of MB")
    return n * 2^20
end

"""
Whether this child stops here, a unit having ended and others being left: its size is above `limit`, also after a full
collection. It is noted in the progress file; a process without one (no parent to go on) never hands over.
"""
function lk_hand_over(
    path::AbstractString, limit::Int; resident::F=lk_resident
)::Bool where {F}
    (isempty(path) || resident() <= limit) && return false
    GC.gc()
    now = resident()
    now > limit || return false
    lk_note(path, "handover", string(now ÷ 2^20, " MB"))
    return true
end

"Whether the last note of the progress file `path` is a handover."
lk_handed_over(path::AbstractString)::Bool =
    isfile(path) && startswith(last(readlines(path), 1) |> join, "handover\t")

"Whether a unit of the progress file `path` ended its process."
lk_any_ended(path::AbstractString)::Bool =
    isfile(path) && any(startswith("ended\t"), eachline(path))

"Keep the unit-list lines `rows` of this child beside the progress file `path`, for the child that writes the list."
lk_keep_rows(path::AbstractString, rows::Vector{String})::Nothing =
    open(io -> foreach(r -> println(io, r), rows), path * ".rows", "a")

"The kept lines of all children: the `ran` lines in order, then one `stats` line, the sum of theirs."
function lk_joined_rows(path::AbstractString)::Vector{String}
    rows = readlines(path * ".rows")
    sums = zeros(Int, 3)
    for r in rows
        startswith(r, "stats\t") && (sums .+= parse.(Int, split(r, '\t')[2:4]))
    end
    return push!(filter(!startswith("stats\t"), rows), "stats\t" * join(sums, '\t'))
end

"""
Run `child(progress)::Int` (it returns the exit status) until one ends outside a unit without a handover, and at most `most` times.
Returns the status of the group and the units that ended their process: a status of 0 only when no unit did, every child
answered 0 and the last one was through. `cut` holds the units that `lk_status_watched` ended, each with its limit in seconds.
"""
function lk_run_resuming(
    child::F, progress::AbstractString; most::Int=60, io::IO=stdout,
    cut::Dict{String, Float64}=Dict{String, Float64}()
)::Tuple{Int, Vector{String}} where {F}
    ended = String[]
    status, failed, through = 1, 0, false
    for _ in 1:most
        before = lk_notes(progress)
        status = child(progress)
        open_units = lk_progress(progress)[2]
        if isempty(open_units)
            # (a child that died before its first note leaves the handover of the one before it as the last note)
            through = !(lk_notes(progress) > before && lk_handed_over(progress))
            through && break
            failed == 0 && (failed = status)
            println(
                io, "  HANDOVER at ", split(last(readlines(progress)), '\t')[2],
                " (status ", status, "): a new process runs the units that are left"
            )
            flush(io)
            continue
        end
        for label in open_units
            push!(ended, label)
            lk_note(progress, "ended", label)
            if haskey(cut, label)
                println(
                    io, "  [unit] ", label, "  ENDED BY THE TIME LIMIT (", cut[label], " s)"
                )
            else
                println(io, "  [unit] ", label, "  ENDED THE PROCESS (status ", status, ")")
            end
        end
        flush(io)
    end
    failed == 0 && (failed = status)
    failed == 0 && !through && (failed = 1)                 # `most` children and units left
    isempty(ended) && return (failed, ended)
    println(
        io,
        "  ",
        length(ended),
        " unit(s) ended the process; the group fails: ",
        join(ended, ", ")
    )
    return (failed == 0 ? 1 : failed, ended)
end

"The exit status of the ended process `p`, 128 + the signal when one ended it (as a shell says it)."
lk_status(p::Base.Process)::Int =
    p.termsignal != 0 ? 128 + p.termsignal : Int(p.exitcode)

"""
The seconds the unit `label` may be open: `usual` (LOGICKERNEL_UNIT_LIMIT, 600), more for the first unit of a process, which
compiles the start-up (`first`, 1500), and never less than twice what the costs table says of its file (all term types
together): test_g1c_wiring_swipl.jl alone took 2812 s in an Evidence job and 1151 s a term type in a Pkg.test job.
"""
function lk_unit_limit(
    label::AbstractString, isfirst::Bool, costs::AbstractDict{String, Float64};
    usual::Float64=600.0, first::Float64=1500.0
)::Float64
    file = String(Base.first(split(label, " ["; limit=2)))
    return max(usual, isfirst ? max(usual, first) : usual, 2.0 * get(costs, file, 0.0))
end

"`LOGICKERNEL_UNIT_LIMIT` in seconds, 600 when it is unset or empty; anything but a positive number is an error."
function lk_usual_limit()::Float64
    s = get(ENV, "LOGICKERNEL_UNIT_LIMIT", "")
    isempty(s) && return 600.0
    n = tryparse(Float64, s)
    n !== nothing && isfinite(n) && n > 0 ||
        error("LOGICKERNEL_UNIT_LIMIT=$(repr(s)): expected a positive number of seconds")
    return n
end

"The number of notes in the progress file `path`."
lk_notes(path::AbstractString)::Int = isfile(path) ? countlines(path) : 0

"Whether `p` ended within `seconds`."
lk_ended_within(p::Base.Process, seconds::Float64)::Bool =
    timedwait(() -> process_exited(p), seconds; pollint=clamp(seconds, 0.001, 0.1)) === :ok

"""
Run `cmd`, a child that notes its units in `progress`, and return its exit status. `limit(label, isfirst)` is the time in seconds the
open unit may take, `isfirst` for the first one of this child; between two units and after the last one (label `""`) it bounds the
time to the next note or the end. Past it `cmd`'s process, and no other, gets SIGTERM (Julia then prints where each thread stands) and
after `grace` seconds SIGKILL; the unit goes into `cut`, and the status is never 0. The start-up before the first note has no limit.
"""
function lk_status_watched(
    cmd::Cmd, progress::AbstractString, limit::F, cut::Dict{String, Float64};
    grace::Float64=20.0, poll::Float64=1.0
)::Int where {F}
    before = lk_notes(progress)
    # (`wait=false` alone would give the child no output at all)
    p = run(ignorestatus(cmd), RawFD(0), RawFD(1), RawFD(2); wait=false)
    seen, since = before, time()
    while !lk_ended_within(p, poll)
        n = lk_notes(progress)
        if n != seen
            seen, since = n, time()
        end
        n == before && continue
        open_units = lk_progress(progress)[2]
        label = isempty(open_units) ? "" : last(open_units)
        most = limit(label, n == before + 1)
        time() - since > most || continue
        isempty(label) || (cut[label] = most)
        isempty(label) && println(
            "  no unit open, no exit: ENDED BY THE TIME LIMIT (", most, " s)"
        )
        kill(p, Base.SIGTERM)
        lk_ended_within(p, grace) || kill(p, Base.SIGKILL)
        wait(p)
        status = lk_status(p)
        return status == 0 ? 124 : status                   # (124: as timeout(1) says it)
    end
    return lk_status(p)
end
