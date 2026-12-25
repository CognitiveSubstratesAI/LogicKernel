# ORIGINAL: the vendored package files (S13SLICE4, audit D-1671 item 3) — packages/<p> holds, beside the Julia ports, files of SWI-Prolog's packages at the pin, UNCHANGED; no swipl-devel counterpart.
# test/test_vendored_packages.jl — every file tools/package_blobs.txt lists is upstream's blob, every other file under packages/ is ours
# by name, and the list is the tree of the package commits swipl-devel's pin records. Same shape as test/test_vendored_plunit.jl, which
# holds packages/plunit (its own list, tools/plunit_blobs.txt).
#
# NO EDIT OF A VENDORED FILE: a fix goes in the port. tools/githooks/dterm.sh reads the same list (it pins the list's SHA-256), so a list
# that is not upstream's tree would exempt a file from the term scan: with an upstream checkout (`~/dev-zone/swipl-devel`, or
# LOGICKERNEL_UPSTREAM_SWIPL_DEVEL — in CI, ALWAYS: the workflows check swipl-devel out at the pin, with its submodules) the list is
# compared with `git ls-tree` of each package's commit.
using Test

const _VK_ROOT = joinpath(@__DIR__, "..")
# files under packages/ that are neither Julia nor on the list: two tables tools/gen_*.py write, and filesex.pl, which is not the pin's
# blob 03b29b0fcf936c3584734f77efdf6cb95d5f941b (packages-clib 1bf95202fc6b) but the sync target's, 9d5f97c9833ac8804e316bfcd0f84fa4446b5788
# (packages-clib 5b42736): a named difference that ends with the move of the pin
const _VK_OURS = [
    "packages/clib/filesex.pl",
    "packages/semweb/unicode_map.txt",
    "packages/utf8proc/uniname_data.bin"
]
const _VK_ROW = r"^(100644|100755) blob ([0-9a-f]{40})\t(packages/[^\t]+)(?:\t(packages/[^\t]+))?$"

"The commit tools/SWIPL_VERSION pins, or `\"\"`."
function _vk_pin()::String
    for l in eachline(joinpath(_VK_ROOT, "tools", "SWIPL_VERSION"))
        startswith(l, "commit:") && return String(strip(l[(length("commit:") + 1):end]))
    end
    return ""
end

"tools/package_blobs.txt: its commit, `package => commit`, and its rows (mode, blob id, upstream's path, the path here)."
function _vk_manifest()::Tuple{String, Dict{String, String}, Vector{NTuple{4, String}}}
    commit = ""
    links = Dict{String, String}()
    rows = NTuple{4, String}[]
    for l in eachline(joinpath(_VK_ROOT, "tools", "package_blobs.txt"))
        if startswith(l, "#")
            m = match(r"swipl-devel ([0-9a-f]{40})", l)
            m === nothing || (commit = String(m[1]))
            s = match(r"^# SUBMODULE (packages/\S+) ([0-9a-f]{40})$", l)
            s === nothing || (links[String(s[1])] = String(s[2]))
            continue
        end
        m = match(_VK_ROW, l)
        m === nothing && error("tools/package_blobs.txt: an unexpected line: $l")
        here = m[4] === nothing ? m[3] : m[4]
        push!(rows, (String(m[1]), String(m[2]), String(m[3]), String(here)))
    end
    return (commit, links, rows)
end

"The autoload indexes tools/gen_package_index.sh wrote, `path => blob id` (tools/package_index_blobs.txt)."
function _vk_indexes()::Dict{String, String}
    out = Dict{String, String}()
    for l in eachline(joinpath(_VK_ROOT, "tools", "package_index_blobs.txt"))
        startswith(l, "#") && continue
        m = match(r"^100644 blob ([0-9a-f]{40})\t(packages/[^\t]+/INDEX\.pl)$", l)
        m === nothing && error("tools/package_index_blobs.txt: an unexpected line: $l")
        out[String(m[2])] = String(m[1])
    end
    return out
end

"Git's blob id of each of `paths` (as `git hash-object` gives it), `\"\"` for a file that is not there."
function _vk_blobs(paths::Vector{String})::Vector{String}
    there = filter(isfile, paths)
    ids = isempty(there) ? String[] : readlines(`git hash-object --no-filters $there`)
    @assert length(ids) == length(there)
    byfile = Dict(zip(there, ids))
    return String[get(byfile, p, "") for p in paths]
end

"Every file under packages/ that is no Julia file and not in packages/plunit, relative to the root."
function _vk_present()::Vector{String}
    present = String[]
    for (d, _, files) in walkdir(joinpath(_VK_ROOT, "packages")), f in files
        rel = relpath(joinpath(d, f), _VK_ROOT)
        startswith(rel, "packages/plunit/") && continue
        endswith(rel, ".jl") || push!(present, rel)
    end
    return sort!(present)
end

@testset "packages/: the vendored files are upstream's at the pinned commit, unchanged" begin
    commit, links, rows = _vk_manifest()
    @test occursin(r"^[0-9a-f]{40}$", _vk_pin())
    @test commit == _vk_pin()
    @test !isempty(rows) && !isempty(links)
    @test allunique(r[4] for r in rows)
    @test Set(keys(links)) == Set(join(split(r[3], '/')[1:2], '/') for r in rows)
    got = _vk_blobs(String[joinpath(_VK_ROOT, r[4]) for r in rows])
    for (r, g) in zip(rows, got)
        @test (r[4], g) == (r[4], r[2])                 # a missing file gives "" and fails here too
    end
    # a row with a second path: the file lies at that path here (its blob is checked above, its upstream path below);
    # tools/githooks/dterm.sh exempts it there and nowhere else (audit D-1674 item 1)
    moved = Set((r[3], r[4]) for r in rows if r[3] != r[4])
    @test (
        "packages/pengines/web/js/pengines.js", "packages/pengines/http/web/js/pengines.js"
    ) in moved
    @test ("packages/swipy/janus/janus.pl", "packages/swipy/janus.pl") in moved
    listed = String[r[4] for r in rows]
    @test isempty(intersect(listed, _VK_OURS))
    # the indexes upstream's build writes: packages/plunit's is test/test_vendored_plunit.jl's
    indexes = filter(!startswith("packages/plunit/"), collect(keys(_vk_indexes())))
    @test _vk_present() == sort!(vcat(listed, _VK_OURS, indexes))   # nothing added, nothing missing
end

@testset "packages/*/INDEX.pl: the autoload indexes, each entry's file is there" begin
    indexes = _vk_indexes()
    @test length(indexes) == 32
    paths = sort!(collect(keys(indexes)))
    @test _vk_blobs(String[joinpath(_VK_ROOT, p) for p in paths]) ==
        String[indexes[p] for p in paths]
    for p in paths
        entries = 0
        for l in eachline(joinpath(_VK_ROOT, p))
            startswith(l, "index(") || continue
            m = match(r", ([A-Za-z0-9_]+)\)\.$", l)
            @test m !== nothing &&
                isfile(joinpath(_VK_ROOT, dirname(p), string(m[1], ".pl")))
            entries += 1
        end
        @test entries > 0
    end
    # the row test_qlf.pl of 11.1.0 needs: set_time_file/3 is autoloaded, not imported
    @test "index(set_time_file(?,?,?), files_ex, filesex)." in
        readlines(joinpath(_VK_ROOT, "packages", "clib", "INDEX.pl"))
end

const _VK_UP = get(
    ENV,
    "LOGICKERNEL_UPSTREAM_SWIPL_DEVEL",
    joinpath(homedir(), "dev-zone", "swipl-devel")
)
const _VK_CI = get(ENV, "CI", "") == "true"
if _VK_CI || isdir(joinpath(_VK_UP, ".git"))
    @testset "tools/package_blobs.txt is upstream's tree at the package commits the pin records" begin
        have_up = isdir(joinpath(_VK_UP, ".git"))
        have_up ||
            @error "test_vendored_packages: CI must check out swipl-devel at the pinned " *
                "commit (LOGICKERNEL_UPSTREAM_SWIPL_DEVEL = $_VK_UP): none there"
        @test have_up
        if have_up
            pin = _vk_pin()
            _, links, rows = _vk_manifest()
            tree = Set{String}()
            for (p, id) in links
                link = split(readchomp(`git -C $_VK_UP ls-tree $pin $p`))
                @test length(link) >= 3 && link[2] == "commit" && link[3] == id
                sub = joinpath(_VK_UP, p)
                for l in readlines(`git -C $sub ls-tree -r $id`)
                    entry, rel = split(l, '\t'; limit=2)
                    push!(tree, "$entry\t$p/$rel")
                end
            end
            @test length(tree) > length(rows)
            for (mode, blob, up, _) in rows
                @test "$mode blob $blob\t$up" in tree
            end
        end
    end
else
    @info "test_vendored_packages: no swipl-devel checkout here (a local run) — the blob ids are " *
        "checked, the list is not compared with upstream's tree (it is in CI)"
end
