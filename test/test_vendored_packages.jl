# ORIGINAL: the vendored package files (S13SLICE4, audit D-1671 item 3) — packages/<p> holds, beside the Julia ports, files of SWI-Prolog's packages at the pin, UNCHANGED; no swipl-devel counterpart.
# test/test_vendored_packages.jl — every file tools/package_blobs.txt lists is upstream's blob, every other file under packages/ is ours
# by name, and the list is the tree of the package commits swipl-devel's pin records. Same shape as test/test_vendored_plunit.jl, which
# holds packages/plunit (its own list, tools/plunit_blobs.txt).
#
# NO EDIT OF A VENDORED FILE: a fix goes in the port. tools/githooks/dterm.sh reads the same list (it pins the list's SHA-256), so a list
# that is not upstream's tree would exempt a file from the term scan: with an upstream checkout (`~/dev-zone/swipl-devel`, or
# LOGICKERNEL_UPSTREAM_SWIPL_DEVEL — in CI, ALWAYS: the workflows check swipl-devel out at the pin, with its submodules) the list is
# compared with `git ls-tree` of each package's commit. Files without a row in it: `_VK_NOROW` below, and those of
# tools/package_blobs_pending.txt, all of them there or none.
using Test
include("package_files.jl")

const _VK_ROOT = joinpath(@__DIR__, "..")
# files under packages/ that are neither Julia nor on the list: the two CHR files chrc writes in upstream's build, jquery.pl.in configured,
# test_ssl.pl, which is not the pin's blob (its three test keys are made at test time: docs/divergence_audit.md),
# three tables tools/gen_*.py write, and the rules of the xpce port
const _VK_OURS = [
    "packages/chr/chr_translate.pl",
    # S13PKGJ: semweb ad017be's tests as hunks
    "packages/semweb/test_rdf_db.pl",
    # S13PKGJ: pengines a7e3258 taken as hunks (the file changed otherwise upstream): no upstream blob
    "packages/pengines/pengines.pl",
    "packages/pengines/test_pengines.pl",
    # S13PKGFIXP: upstream's fixes after 11.1.0 taken as hunks (the file changed otherwise upstream): no upstream blob
    "packages/clib/udp_broadcast.pl",
    "packages/http/http_open.pl",
    "packages/http/test_http.pl",
    "packages/http/thread_httpd.pl",
    "packages/pldoc/doc_wiki.pl",
    "packages/protobufs/protobufs.pl",
    "packages/protobufs/test_protobufs.pl",
    "packages/chr/guard_entailment.pl",
    "packages/http/jquery.pl",
    "packages/semweb/unicode_map.txt",
    "packages/ssl/test_ssl.pl",
    "packages/utf8proc/uniname_data.bin",
    "packages/utf8proc/uts39_data.bin",
    "packages/xpce/CONVENTION.md",
    # S13XROWS: the rows beside the reference with xpce, their writer and the recorded answers
    "packages/xpce/test/s13xrows_gen.py",
    "packages/xpce/test/s13xrows_rows.pl",
    "packages/xpce/test/test_s13xrows3.out",
    "packages/xpce/test/test_s13xrows_calls_1_swipl.out",
    "packages/xpce/test/test_s13xrows_calls_2_swipl.out",
    "packages/xpce/test/test_s13xrows_calls_3_swipl.out",
    "packages/xpce/test/test_s13xrows_calls_4_swipl.out",
    "packages/xpce/test/test_s13xrows_goals_1_swipl.out",
    "packages/xpce/test/test_s13xrows_objects_1_swipl.out",
    "packages/xpce/test/test_s13xrows_objects_2_swipl.out",
    "packages/xpce/test/test_s13xrows_objects_3_swipl.out",
    "packages/xpce/test/test_s13xrows_objects_4_swipl.out",
    "packages/xpce/test/test_s13xrows_objects_5_swipl.out",
    "packages/xpce/test/test_s13xrows_objects_6_swipl.out",
    "packages/xpce/test/test_s13xrows_objects_7_swipl.out",
    "packages/xpce/test/test_s13xrows_objects_8_swipl.out",
    "packages/xpce/test/test_s13xrows_objects_9_swipl.out",
    "packages/xpce/test/test_s13xrows_reflect_1_swipl.out",
    "packages/xpce/test/test_s13xrows_reflect_2_swipl.out",
    "packages/xpce/test/test_s13xrows_reflect_3_swipl.out",
    "packages/xpce/test/test_s13xrows_reflect_4_swipl.out",
    "packages/xpce/test/test_s13xrows_reflect_5_swipl.out"
]
# THE NAMED DIFFERENCE (NOTICE): the packages whose files stand at a later commit than the pin's gitlink, `path => (the pin's gitlink, ours)`.
# tools/vendor_packages.sh holds the same pair.
const _VK_AHEAD = Dict(
    "packages/xpce" => (
        "5d3ebfc0075c15a9e2c99d131ec15b1c169c2ab8",
        "9f4ccff04eb5a47fb0b7d97cf5b2b4b5ab0e4d1c"
    )
)
# upstream's files that have no row on the list and are in every tree, each held to its blob here
const _VK_NOROW = [
    "packages/chr/Examples/bool.chr" => "fdc8e3b2b7fce14a2e7e50724e52aecba3a01f36",
    "packages/chr/Examples/chrdif.chr" => "fe248ae9c30c5b06c38a43e40222fa164126d241",
    "packages/chr/Examples/chrfreeze.chr" => "ad297c947f6a4605f22c4380e2800c5b4ccad076",
    "packages/chr/Examples/family.chr" => "c15b2c394e95f9b6ce350966e60b539e29110b33",
    "packages/chr/Examples/fib.chr" => "1ddaf7f285ca959beb2c840619a1d72a9b72013b",
    "packages/chr/Examples/fibonacci.chr" => "16eb37a2428ab8ec65b44a03292a5e70f9c40cb1",
    "packages/chr/Examples/gcd.chr" => "4406c19e6f3951c4297b233458805b98518f01ef",
    "packages/chr/Examples/leq.chr" => "5002679a31d6737c997852962cf964bc7d58883f",
    "packages/chr/Examples/listdom.chr" => "09978c0a648eeeb13f6268a3b1c3b2bb0f86be9e",
    "packages/chr/Examples/primes.chr" => "7fa0ffb7af3f0d599472b4480f09f0b88737f1ec",
    "packages/chr/Tests/sandbox_debug.chr" => "8a46a30e695ed060f7860a0175a2bc264c9ea392",
    "packages/clib/cgi.pl" => "552a512dcfd33ec303fd008384568558c3181d8e",
    "packages/clib/crypt.pl" => "8ba51c75632fc595a77c3a9a1a5d8342a5014f3d",
    "packages/clib/desktop.pl" => "7a476ece65edff7135e082153a7be3d3154cf8a7",
    "packages/clib/hash_stream.pl" => "4a8883e88eb6644b502c317d93a38c17cb88a4c0",
    "packages/clib/mallocinfo.pl" => "7bb9e062b9aa624023df6e0f61b3298e730006c7",
    "packages/clib/md5.pl" => "40295924dbfe483408e1e0c2a0fc3cb8e7784351",
    "packages/clib/memfile.pl" => "3745a0c061e6e1c91ae341062c62f34e8bde740f",
    "packages/clib/process.pl" => "08bceb712867abb05727d9a9910bb721e66d4fa2",
    "packages/clib/prolog_server.pl" => "56e64766a3d89e75b6956a3272861cd28ee7efe8",
    "packages/clib/prolog_stream.pl" => "55e4b5ce63bedb62eabb185c2468fbedbdfae4e9",
    "packages/clib/rlimit.pl" => "504a250b4be1c5769f8db5d81cee8a3d9a095af8",
    "packages/clib/sched.pl" => "8731a897dbf6aebe76cf1ea710f2ba3a0762e8ca",
    "packages/clib/sha.pl" => "a542fc1e55c3b2910bc3bd77ec85e612106c78ac",
    "packages/clib/socket.pl" => "afa7562b25772cedad1ca390af50e7e735cd6b53",
    "packages/clib/streaminfo.pl" => "9cb49ba5ed1b68b049289f09c61b7f95f10e5840",
    "packages/clib/streampool.pl" => "ab24df5050c49f3d3c8eede5698d65778d1082a0",
    "packages/clib/syslog.pl" => "20e1e80487d0fa8621f56f0084973269b9d107f6",
    "packages/clib/time.pl" => "134e1c746a8da218969646daf03abefa23eb8ff9",
    "packages/clib/uid.pl" => "bb750132e387dabced2976293519c3b818b2987e",
    "packages/clib/unix.pl" => "356b325f409bb88acb2668ea3d15b44b098a8fc5",
    "packages/clib/uri.pl" => "5552371442ad35d125ffdad7f697902feea21a1a",
    "packages/clib/uuid.pl" => "4feead8b9d3504d07025b97f8da795154c934530",
    "packages/graphviz/graphviz.pl" => "1f1d2e89e7ff03b8f09d21bc7797ac97b0081a0a",
    "packages/graphviz/test_graphviz.pl" => "61f1e45cbbde34002111ab6a4dcde4dc090d453e",
    "packages/jpl/jpl_config.pl" => "679cd59b8ac11d6aff1b78ee2b64301a23d64e5a",
    "packages/pldoc/test_doc_access.pl" => "024ca44f0fe4f5437fbeaf2986fce0df4595e501",
    "packages/stomp/test_stomp.pl" => "0f17e1cb38ae5ecdd1d4ad0ec4a80da31f8aca61",
    "packages/xpce/Defaults.user" => "0caaef21b2a081ea2d12f21062a7923bf334a5fe"
]
const _VK_ROW = r"^(100644|100755) blob ([0-9a-f]{40})\t(packages/[^\t]+)(?:\t(packages/[^\t]+))?$"

# NO SOURCE OF A MANUAL IS IN THIS REPOSITORY (the guard below). These rows of tools/package_blobs.txt name files that are upstream's
# and are NOT here; the rows stay because tools/githooks/dterm.sh pins the list's SHA-256.
const _VK_MANUAL = [
    "packages/cql/cql.plx",
    "packages/pldoc/pldoc.plx",
    "packages/redis/redis.plx",
    "packages/semweb/rdflib.plx",
    "packages/semweb/semweb.plx",
    "packages/ssl/crypto.plx",
    "packages/ssl/ssl.plx",
    "packages/xpce/prolog/lib/draw/doc.plx",
    "packages/xpce/prolog/lib/trace/doc/implementation.plx"
]

"The commit the vendored files were copied from (vendor/swipl-devel/PIN, as tools/vendor_packages.sh reads it), or `\"\"`."
function _vk_pin()::String
    for l in eachline(joinpath(_VK_ROOT, "vendor", "swipl-devel", "PIN"))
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
        m = match(r"^100644 blob ([0-9a-f]{40})\t(packages/[^\t]+/(?:CLASS)?INDEX\.pl)$", l)
        m === nothing && error("tools/package_index_blobs.txt: an unexpected line: $l")
        out[String(m[2])] = String(m[1])
    end
    return out
end

"The indexes without an entry, as in swipl's home."
const _VK_NOENTRY = (
    "packages/ssl/http/INDEX.pl",
    "packages/protobufs/protobufs/gen_pb/google/protobuf/INDEX.pl",
    "packages/protobufs/protobufs/gen_pb/google/protobuf/compiler/INDEX.pl"
)

"Git's blob id of each of `paths` (as `git hash-object` gives it), `\"\"` for a file that is not there."
function _vk_blobs(paths::Vector{String})::Vector{String}
    there = filter(isfile, paths)
    ids = isempty(there) ? String[] : readlines(`git hash-object --no-filters $there`)
    @assert length(ids) == length(there)
    byfile = Dict(zip(there, ids))
    return String[get(byfile, p, "") for p in paths]
end

"""
Every file under packages/ that is no Julia file and not in packages/plunit, relative to the root. A Julia process that ran with
coverage writes `<file>.jl.<pid>.cov` beside the source when it ends: an earlier process of this CI file group (test/ci_resume.jl)
or a child of an earlier test file has done so before this file runs. So does Python, whose import of packages/swipy/python by
an earlier janus test writes `__pycache__` beside the modules.
"""
function _vk_present()::Vector{String}
    present = String[]
    for (d, _, files) in walkdir(joinpath(_VK_ROOT, "packages")), f in files
        rel = relpath(joinpath(d, f), _VK_ROOT)
        startswith(rel, "packages/plunit/") && continue
        basename(d) == "__pycache__" && continue
        (endswith(rel, ".jl") || occursin(r"\.jl\.(\d+\.)?cov$", rel)) ||
            push!(present, rel)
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
    @test issubset(_VK_MANUAL, String[r[4] for r in rows])
    rows_here = filter(r -> !(r[4] in _VK_MANUAL), rows)
    got = _vk_blobs(String[joinpath(_VK_ROOT, r[4]) for r in rows_here])
    for (r, g) in zip(rows_here, got)
        @test (r[4], g) == (r[4], r[2])                 # a missing file gives "" and fails here too
    end
    # a row with a second path: the file lies at that path here (its blob is checked above, its upstream path below);
    # tools/githooks/dterm.sh exempts it there and nowhere else (audit D-1674 item 1)
    moved = Set((r[3], r[4]) for r in rows if r[3] != r[4])
    @test (
        "packages/pengines/web/js/pengines.js", "packages/pengines/http/web/js/pengines.js"
    ) in moved
    @test ("packages/swipy/janus/janus.pl", "packages/swipy/janus.pl") in moved
    listed = String[r[4] for r in rows_here]
    @test isempty(intersect(listed, _VK_OURS))
    # the indexes upstream's build writes: packages/plunit's is test/test_vendored_plunit.jl's
    indexes = filter(!startswith("packages/plunit/"), collect(keys(_vk_indexes())))
    # the pending files: all of them are there, each its blob, or none is
    pending = pk_pending_rows()
    @test allunique(r[3] for r in pending)
    @test isempty(intersect(String[r[3] for r in pending], vcat(listed, _VK_OURS, indexes)))
    @test pk_pending_whole()
    gone = pk_pending_missing()
    isempty(gone) ||
        @info "test_vendored_packages: $(length(gone)) files of tools/package_blobs_pending.txt are not in this tree"
    here = filter(r -> !(r[3] in gone), pending)
    norow = String[first(r) for r in _VK_NOROW]
    @test allunique(norow) && isempty(intersect(norow, vcat(listed, _VK_OURS, indexes)))
    @test _vk_blobs(String[joinpath(_VK_ROOT, f) for f in norow]) ==
        String[last(r) for r in _VK_NOROW]
    @test _vk_blobs(String[joinpath(_VK_ROOT, r[3]) for r in here]) ==
        String[r[2] for r in here]
    # nothing added, nothing missing (first the names on one side only, which a log shows whole)
    present = _vk_present()
    want = sort!(vcat(listed, _VK_OURS, norow, indexes, String[r[3] for r in here]))
    @test setdiff(present, want) == String[]
    @test setdiff(want, present) == String[]
    @test present == want
end

@testset "tools/package_blobs_pending.txt: a tree holds all its files or none; pk_files_here skips for no other file" begin
    paths = String[r[3] for r in pk_pending_rows()]
    mktempdir() do dir
        # none there: the skip is allowed
        @test length(pk_pending_missing(dir)) == length(paths)
        @test pk_pending_whole(dir)
        for p in paths
            mkpath(dirname(joinpath(dir, p)))
            write(joinpath(dir, p), "x")
        end
        # all there: nothing is skipped
        @test isempty(pk_pending_missing(dir))
        @test pk_pending_whole(dir)
        @test pk_files_here(
            "all", "packages/clpqr/", "packages/http/http_server_health.pl"; root=dir
        )
        # one removed: neither
        for p in paths
            rm(joinpath(dir, p))
            @test pk_pending_missing(dir) == [p]
            @test !pk_pending_whole(dir)
            write(joinpath(dir, p), "x")
        end
        # one left: neither
        foreach(p -> rm(joinpath(dir, p)), paths[2:end])
        @test !pk_pending_whole(dir)
        # a file or a directory the list does not have cannot be asked for, there or not
        @test_throws ErrorException pk_files_here("x", "packages/http/hub.pl"; root=dir)
        @test_throws ErrorException pk_files_here("x", "packages/zlib/"; root=dir)
        @test_throws ErrorException pk_files_here("x", "packages/clpqr"; root=dir)
    end
end

@testset "the list has no file whose own header names the GPL or the LGPL" begin
    script = joinpath(_VK_ROOT, "tools", "vendor_packages.sh")
    named = readlines(`bash $script gpl`)
    _, _, rows = _vk_manifest()
    @test !isempty(rows) && isempty(intersect(named, String[r[4] for r in rows]))
    @test named ==
        String[r[3] for r in pk_pending_rows() if isfile(joinpath(_VK_ROOT, r[3]))]
    # the script itself, over files of our own: the header counts, broken over two lines too, the text below it does not
    mktempdir() do d
        mkpath(joinpath(d, "tools"))
        mkpath(joinpath(d, "packages", "p"))
        mkpath(joinpath(d, "vendor", "swipl-devel"))
        cp(script, joinpath(d, "tools", "vendor_packages.sh"))
        write(joinpath(d, "vendor", "swipl-devel", "PIN"), "commit: ", "0"^40, "\n")
        for (f, text) in (
            "a.pl" => "/*  x\n\n    under the GNU General\n    Public License\n*/\n:- module(a, []).\n",
            "b.pl" => "% licence: LGPL-2.1\n:- module(b, []).\n",
            "c.pl" => "/* two-clause BSD */\n:- module(c, []).\n% the GPL is another licence\n",
            "d.pl" => "\n:- module(d, []).\n/* GNU General Public License */\n",
            "e.sh" => "#!/bin/sh\n#   GNU General\n#   Public License\ntrue\n",
            "f.jl" => "# GPL\n"
        )
            write(joinpath(d, "packages", "p", f), text)
        end
        s = joinpath(d, "tools", "vendor_packages.sh")
        @test readlines(`bash $s gpl`) ==
            ["packages/p/a.pl", "packages/p/b.pl", "packages/p/e.sh"]
        refuses(f) = begin
            err = IOBuffer()
            cmd = pipeline(
                `bash $s manifest`; stdin=IOBuffer(f * "\n"), stdout=devnull, stderr=err
            )
            !success(cmd) && occursin("no row: $f", String(take!(err)))
        end
        @test refuses("packages/p/a.pl") && !refuses("packages/p/c.pl")
    end
end

@testset "packages/*/INDEX.pl: the autoload indexes, each entry's file is there" begin
    indexes = _vk_indexes()
    # an entry may name a pending file of a tree without them (the testset above: all of them or none)
    gone = pk_pending_missing()
    # 31 at 10.1.20, packages/graphviz's, and the four S13INDEX added: pengines, stomp and the two folders of protobufs' gen_pb;
    # the two of xpce's prolog/lib: CLASSINDEX.pl names a class and its file, `class(Name, Super, Comment, 'file.pl').`
    @test length(indexes) == 38
    paths = sort!(collect(keys(indexes)))
    @test _vk_blobs(String[joinpath(_VK_ROOT, p) for p in paths]) ==
        String[indexes[p] for p in paths]
    for p in paths
        entries = 0
        for l in eachline(joinpath(_VK_ROOT, p))
            startswith(l, basename(p) == "CLASSINDEX.pl" ? "class(" : "index(") || continue
            # the file as writeq/1 writes it: 'Xserver' has quotes, and a class index has the extension too
            m = match(r", (?:([A-Za-z0-9_]+)|'([^']+?)(?:\.pl)?')\)\.$", l)
            @test m !== nothing
            name = m === nothing ? "" : something(m[1], m[2])
            f = joinpath(dirname(p), string(name, ".pl"))
            @test isfile(joinpath(_VK_ROOT, f)) || f in gone
            entries += 1
        end
        # http_ssl_plugin.pl and protobufs' two generated files export nothing an index names: swipl's indexes there have no entry either
        @test (entries == 0) == (p in _VK_NOENTRY)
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
# files with a later repair of upstream, path => blob id of the repaired file (tools/vendor_packages.sh has the same rows):
# doc_library.pl: swipl-devel 730dceb9e = packages-pldoc 3abaaf9c6 (V11.1.3), the file of that commit byte for byte
const _VK_SYNCED = Dict(
    "packages/libedit/editline.pl" => "d70a428d926fac6aac2ee2ef7bee3b2a324fd061",
    "packages/ssl/ssl.pl" => "ded7563cf78bd181473dc6746ce238c7cefd9a32",
    "packages/ssl/tests/12.cnf" => "5f4b91437e69c6a43d4305de9619c7fa7371d6fe",
    "packages/ssl/tests/13.cnf" => "a11f62e81eb54c2101fa17e262883cfb36a5282d",
    "packages/ssl/tests/14_tail.cnf" => "cc4cdc3753e1c97681f8dbceef12be99181c3d4e",
    "packages/ssl/tests/15.cnf" => "5735a47394202f7b1e75b2e5ded2bf2921badaee",
    "packages/ssl/tests/16.cnf" => "5735a47394202f7b1e75b2e5ded2bf2921badaee",
    "packages/ssl/tests/17.cnf" => "1743f91e5f4bafe7d09ae7924c9f0e82a52f85a9",
    "packages/ssl/tests/18_tail.cnf" => "ce71e32382626243d22139c57b7af4131613ff6c",
    "packages/ssl/tests/19_tail.cnf" => "1751cce358f6b3e164a2ef488d7c2b3bda0614ad",
    "packages/ssl/tests/20_tail.cnf" => "af6122a7914639591c915aa88b2e010443f56870",
    "packages/ssl/tests/21_tail.cnf" => "b0ba211887aff178f7611feccfc47d2efbeb83ce",
    "packages/ssl/tests/22_tail.cnf" => "f2e3653e098392aab91711b690571dff375afa2c",
    "packages/ssl/tests/23.cnf" => "eff617b73eba59a361eaaf4b3f369feb835a4517",
    "packages/ssl/tests/24.cnf" => "eff617b73eba59a361eaaf4b3f369feb835a4517",
    "packages/ssl/tests/25_tail.cnf" => "6ca9db87d752c669901b1ea1f80c280189f0bc14",
    "packages/ssl/tests/26_tail.cnf" => "2d6260bf6d905a3d3ef5345facde7201c2f69ba1",
    "packages/ssl/tests/27_tail.cnf" => "d47596eab2065640aca987209e496cdf6a10dd0d",
    "packages/ssl/tests/server.cnf" => "e99c49b65ce5875fb6f99c564aa086e06ec8786e",
    "packages/xpce/prolog/lib/epilog_safe.pl" => "7cd4e4e6597e596f02972131ab733d818a46607a",
    "packages/clib/test_socket.pl" => "aa3011bf85a6a8fbc18f89d983dc4866958982ee",
    "packages/http/http_wrapper.pl" => "2d01c47b740c147b03fc23c1ac0ca3fe670d90c8",
    "packages/pldoc/doc_library.pl" => "2545ff40587177fc7caa83ba2ed7f3258e61eddf",
    "packages/chr/chr_swi.pl" => "faef9f24966b67d9b0489b157d6ee9f5e7f32635",
    "packages/clib/filesex.pl" => "7ab3fbec10e63c485afeeacef8a63645f335c259",
    "packages/clib/test_filesex.pl" => "b00c1c4369b649e10c0c882777b160bcf9c47e4b",
    "packages/clib/test_udp_sockets.pl" => "06708bc91d4876260d529346516d86e32849a120",
    "packages/cql/cql_database.pl" => "a42c20dbb123ac04405658784724889ea4c5c102",
    "packages/pldoc/doc_html.pl" => "75b01a0f99d2549ab4aa7230028f9c0d203c2cd4",
    "packages/pldoc/doc_htmlsrc.pl" => "dbebfd2b8793a2c1edd01832d1ee08cc50c4c008",
    "packages/pldoc/doc_http.pl" => "4b270a600473f251b9426452ced26740cfe6a04d",
    "packages/pldoc/doc_man.pl" => "6880109e1584ee45fc92b8dc549621f38380f36a",
    "packages/pldoc/doc_search.pl" => "7de8110d2b70763c69b90ecc1165f44932123752",
    "packages/pldoc/pllisting.css" => "06e8485e3d8cbc19b194194c8dc4375904e3c9ab",
    "packages/semweb/rdf_prefixes.pl" => "3e67fd20be29037e5920d7c3311a548361a8ab96",
    "packages/semweb/turtle.pl" => "df3d783ddfc52f43fc598e42c3443269c3356531",
    "packages/sgml/sgml_write.pl" => "3f144c071867b24afb342f28a6d7b5ff901e75d0",
    "packages/sgml/test_sgml_write.pl" => "a6e211bf4859df0c84d06ed934782a6911f7ebe5",
    "packages/xpce/prolog/boot/pce_principal.pl" => "cac52319c17513a7d042c3aac27f1e74fd0ae0cb"
)
# the same for files of `_VK_NOROW`, each the file of its commit byte for byte (V11.1.3):
# uuid.pl = packages-clib fc16309, cgi.pl = 1cdbe1c, uri.pl = 158284f, socket.pl = 1eb5348
const _VK_SYNCED_NOROW = Dict(
    "packages/clib/socket.pl" => "afa7562b25772cedad1ca390af50e7e735cd6b53",
    "packages/clib/uri.pl" => "5552371442ad35d125ffdad7f697902feea21a1a",
    "packages/clib/cgi.pl" => "552a512dcfd33ec303fd008384568558c3181d8e",
    "packages/clib/uuid.pl" => "4feead8b9d3504d07025b97f8da795154c934530"
)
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
            # a package without a row on the list (packages/graphviz) has no line there: its commit is the pin's
            alone = setdiff(
                Set(join(split(up, '/')[1:2], '/') for (up, _) in _VK_NOROW), keys(links)
            )
            @test alone == Set(["packages/graphviz"])
            for p in alone
                links[p] = String(split(readchomp(`git -C $_VK_UP ls-tree $pin $p`))[3])
            end
            for (p, id) in links
                link = split(readchomp(`git -C $_VK_UP ls-tree $pin $p`))
                pinned, ours = get(_VK_AHEAD, p, (id, id))
                @test length(link) >= 3 && link[2] == "commit" && link[3] == pinned
                @test id == ours
                sub = joinpath(_VK_UP, p)
                for l in readlines(`git -C $sub ls-tree -r $id`)
                    entry, rel = split(l, '\t'; limit=2)
                    push!(tree, "$entry\t$p/$rel")
                end
            end
            @test length(tree) > length(rows)
            for (mode, blob, up, _) in rows
                # an adopted repair of upstream: the row names the repaired blob, the pinned tree another one at that path
                if haskey(_VK_SYNCED, up)
                    @test blob == _VK_SYNCED[up]
                    @test !("$mode blob $blob\t$up" in tree)
                    @test any(endswith("\t$up"), tree)
                else
                    @test "$mode blob $blob\t$up" in tree
                end
            end
            @test issubset(keys(_VK_SYNCED), Set(r[3] for r in rows))
            for (up, blob) in _VK_NOROW
                there = any(m -> "$m blob $blob\t$up" in tree, ("100644", "100755"))
                if haskey(_VK_SYNCED_NOROW, up)
                    @test blob == _VK_SYNCED_NOROW[up]
                    @test !there
                    @test any(endswith("\t$up"), tree)
                else
                    @test there
                end
            end
            @test issubset(keys(_VK_SYNCED_NOROW), Set(first(r) for r in _VK_NOROW))
            for (mode, blob, up) in pk_pending_rows()
                @test "$mode blob $blob\t$up" in tree
            end
        end
    end
else
    @info "test_vendored_packages: no swipl-devel checkout here (a local run) — the blob ids are " *
        "checked, the list is not compared with upstream's tree (it is in CI)"
end

# THE GUARD (the decision of 27 December 2026): no source of a manual and no built manual is a tracked file.
# swipl-devel's man/ is under CC BY-SA 3.0 and this repository under BSD, and the kernel needs none of them at run time.
const _VK_GUARD_TEXT = "a source of a manual is in the repository: swipl-devel's man/ is under CC BY-SA 3.0 and this repository under BSD, and the kernel needs no manual source at run time. tools/build_doc.jl reads them from a checkout of upstream and builds the manual on the user's machine."

# a manual source a Prolog program reads at run time, path => reason
const _VK_GUARD_READ = Dict(
    "packages/pldoc/pldoc.sty" => "PlDoc's LaTeX back end and latex2html read its \\urldef lines at run time (library('pldoc/pldoc.sty'))"
)
# a man/ folder whose Prolog files (.pl, nothing else) may be tracked, directory => reason; xpce's reference pages and help files are out
const _VK_GUARD_MAN = Dict(
    "packages/xpce/prolog/lib/man" => "library modules of xpce's manual browser, no manual text; example_summaries.pl and group_summaries.pl hold one-line titles and are loaded by v_module.pl and v_group.pl; xpce's README puts the package under the simplified BSD licence (the owner's decision of 31 December 2026)"
)

"The paths of `tracked` that are a manual source or a built manual."
function _vk_manual_files(tracked::Vector{String})::Vector{String}
    bad(p) =
        !haskey(_VK_GUARD_READ, p) && (
            occursin(r"\.(plx|doc|tex|bib|sty)$", p) ||
            startswith(p, "vendor/swipl-devel/man/") ||
            startswith(p, "packages/xpce/appl-help/") ||
            (
                occursin(r"(^|/)man/", p) &&
                !(endswith(p, ".pl") && dirname(p) in keys(_VK_GUARD_MAN))
            ) ||
            occursin(r"(^|/)doc/Manual(/|$)|(^|/)manindex\.db$", p)
        )
    return filter(bad, tracked)
end

"The files git tracks below `root`."
_vk_tracked(root::String)::Vector{String} =
    String.(split(read(`git -C $root ls-files -z`, String), '\0'; keepempty=false))

@testset "no source of a manual is tracked" begin
    tracked = _vk_tracked(_VK_ROOT)
    @test length(tracked) > 1000 && "packages/pldoc/pldoc.sty" in tracked
    found = _vk_manual_files(tracked)
    isempty(found) || println(stderr, _VK_GUARD_TEXT, "\n  ", join(found, "\n  "))
    @test found == String[]
    # the guard sees a planted file of each kind, in a repository of its own
    planted = sort!([
        "packages/x/x.plx",
        "packages/x/x.doc",
        "packages/x/x.tex",
        "packages/x/pl.bib",
        "packages/x/pl.sty",
        "vendor/swipl-devel/man/intro.md",
        "man/x.html",
        "packages/x/man/y.md",
        "build/doc/Manual/index.html",
        "doc/manindex.db",
        "packages/xpce/man/refmanual/x.md",
        "packages/xpce/prolog/lib/man/x.md",
        "packages/xpce/prolog/lib/man/ref/x.pl",
        "packages/xpce/appl-help/x.hlp"
    ])
    kept = sort!([
        "packages/pldoc/pldoc.sty",
        "packages/xpce/prolog/lib/man/v_x.pl",
        "packages/x/x.pl",
        "packages/x/README.md"
    ])
    mktempdir() do dir
        run(`git -C $dir init -q`)
        for p in vcat(planted, kept)
            mkpath(dirname(joinpath(dir, p)))
            write(joinpath(dir, p), "x")
        end
        run(`git -C $dir add -f -A`)
        @test sort!(_vk_manual_files(_vk_tracked(dir))) == planted
    end
end
