# ORIGINAL: no swipl-devel counterpart. The files of tools/package_blobs_pending.txt: upstream's package files that have no row in
# tools/package_blobs.txt. A tree holds all of them or none. A test that needs one asks `pk_files_here`, the one place where such
# a test is skipped; test/test_vendored_packages.jl fails for a tree in which only some of them are missing.
using Test

const PK_ROOT = normpath(joinpath(@__DIR__, ".."))
const PK_PENDING_LIST = joinpath(PK_ROOT, "tools", "package_blobs_pending.txt")

"The rows `(mode, blob id, path)` of the list of pending package files; a line of another form is an error."
function pk_pending_rows(list::String=PK_PENDING_LIST)::Vector{NTuple{3, String}}
    rows = NTuple{3, String}[]
    for l in eachline(list)
        startswith(l, "#") && continue
        m = match(r"^(100644|100755) blob ([0-9a-f]{40})\t(packages/[^\t]+)$", l)
        m === nothing && error("$list: an unexpected line: $l")
        push!(rows, (String(m[1]), String(m[2]), String(m[3])))
    end
    isempty(rows) && error("$list: no rows")
    return rows
end

"The pending files that are missing below `root`."
function pk_pending_missing(root::String=PK_ROOT)::Vector{String}
    return String[r[3] for r in pk_pending_rows() if !isfile(joinpath(root, r[3]))]
end

"Whether the tree below `root` is one of the two allowed: no pending file is missing, or every one is."
function pk_pending_whole(root::String=PK_ROOT)::Bool
    return length(pk_pending_missing(root)) in (0, length(pk_pending_rows()))
end

"""
Whether the files `needed` of `what` are in the tree below `root`: a path of the pending list, or a directory ending in `/` for
all the list's files below it. False with a message and a skipped test when the tree holds none of the pending files. A path the
list does not have is an error, and a tree that holds only some of them is a failed test: no other file can be skipped here.
"""
function pk_files_here(what::String, needed::String...; root::String=PK_ROOT)::Bool
    listed = String[r[3] for r in pk_pending_rows()]
    missing_ = pk_pending_missing(root)
    gone = String[]
    for n in needed
        mine = filter(p -> endswith(n, "/") ? startswith(p, n) : p == n, listed)
        isempty(mine) && error("$n is not in tools/package_blobs_pending.txt")
        append!(gone, intersect(mine, missing_))
    end
    isempty(gone) && return true
    @test pk_pending_whole(root)
    @info "$what skipped: not in this tree: $(join(gone, ", "))"
    @test_skip isempty(gone)
    return false
end
