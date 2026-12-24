# ORIGINAL: a CI file group goes on after a file that ended the process — no swipl-devel counterpart.
# test/ci_resume.jl — a file group of CI (LOGICKERNEL_FILE_GROUP, test/ci_slices.jl) is one process. A file that ends the process
# (a fatal error of the engine, as upstream's `fatalError` does; a memory kill) hid every file after it: in the second run of the
# joined tree about two thirds of the files never started. test/runtests.jl therefore runs a group as a CHILD process that notes each unit
# it starts and finishes in a progress file. When the child ends inside a unit, that unit is named and counted, and a new child
# runs the units with no note yet. THE VERDICT IS NEVER BETTER FOR IT: a group in which a unit ended the process exits non-zero,
# whatever the later units answer, and it writes no unit list (LOGICKERNEL_UNITS_OUT), so the Verdict table cannot read it as whole.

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
status of the group and the units that ended their process: a status of 0 only when no unit did.
"""
function lk_run_resuming(
    child::F, progress::AbstractString; most::Int=60, io::IO=stdout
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
            println(io, "  [unit] ", label, "  ENDED THE PROCESS (status ", status, ")")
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

"The exit status of `cmd`, 128 + the signal when one ended it (as a shell says it)."
function lk_status(cmd::Cmd)::Int
    p = run(ignorestatus(cmd))
    return p.termsignal != 0 ? 128 + p.termsignal : Int(p.exitcode)
end
