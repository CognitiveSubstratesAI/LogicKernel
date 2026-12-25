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

"The units of the progress file `path`: `(finished, open)`, `open` being those started and neither finished nor counted as ended."
function lk_progress(path::AbstractString)::Tuple{Set{String}, Vector{String}}
    finished, open_units = Set{String}(), String[]
    isfile(path) || return (finished, open_units)
    for l in eachline(path)
        what, label = split(l, '\t'; limit=2)
        if what == "start"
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

"""
Run `child(progress)::Int` (it returns the exit status) until one ends outside a unit, and at most `most` times. Returns the
status of the group and the units that ended their process: a status of 0 only when no unit did. `cut` holds the units that
`lk_status_watched` ended, each with its limit in seconds.
"""
function lk_run_resuming(
    child::F, progress::AbstractString; most::Int=60, io::IO=stdout,
    cut::Dict{String, Float64}=Dict{String, Float64}()
)::Tuple{Int, Vector{String}} where {F}
    ended = String[]
    status = 1
    for _ in 1:most
        status = child(progress)
        open_units = lk_progress(progress)[2]
        isempty(open_units) && break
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
    isempty(ended) && return (status, ended)
    println(
        io,
        "  ",
        length(ended),
        " unit(s) ended the process; the group fails: ",
        join(ended, ", ")
    )
    return (status == 0 ? 1 : status, ended)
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
