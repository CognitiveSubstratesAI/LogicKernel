# ORIGINAL: the unit test of the pl-os.c canonical directory cache (src/os/pl-os.jl: dir_key, lookupCanonicalDir,
# lookupCanonicalDirFromId, createCanonicalDir, deleteCanonicalDir, cleanupExpand!, verify_entry, canonicaliseDir_sync,
# canonicaliseDir, initExpand!) and of canonicalisePath's use of it (pl-os.c:1503-1516).
#
# EXPECTED VALUES. The answer sequences below were RECORDED from swipl 10.1.20 (`swipl -q driver.pl`, absolute_file_name/2 of
# `<B>/<row>` for a fresh process per sequence, `working_directory/2`, `delete_file/1` and `link_file/3` for the fixture changes;
# B is the realpath of the fixture directory, printed here as `B`). pl-os.c is byte-identical at V10.1.20 and at the pin 18168e62.
# The fixture (made by `_fixture` below, the same layout swipl was run on):
#     B/real/sub/f   B/real/other/   B/link -> real   B/link2 -> link   B/real/inner -> sub   B/real/other2 -> other
# THE ALGORITHM IS A FIRST-SEEN-NAME CACHE: a symbolic link in the LAST component of the directory part is resolved only when an
# earlier entry has the same device and inode (`lookupCanonicalDirFromId`); the symbolic links in its parents are resolved by the
# recursion. So the same directory is answered under the name that was seen FIRST (sequence 1 and 2 show both orders), and an
# entry is verified when it is used (sequences 3 and 4). Sequence 4 pins a quirk of upstream as it is: when `B/link` was re-pointed to
# another directory, `verify_entry` of the stale entry accepts the new inode (it only updates it), so the first query through
# the other name still answers the old name; the second one is right.
# test/core_lang/test_os_dir_cache.jl — NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _OS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _fixture(b::String)
    mkpath(joinpath(b, "real", "sub"))
    mkpath(joinpath(b, "real", "other"))
    touch(joinpath(b, "real", "sub", "f"))
    symlink("real", joinpath(b, "link"))
    symlink("link", joinpath(b, "link2"))
    symlink("sub", joinpath(b, "real", "inner"))
    symlink("other", joinpath(b, "real", "other2"))
    return b
end

# `f(B)` with B the realpath of a fresh fixture directory (mktempdir: the test tmp convention of test_lb2b_swipl.jl)
_withfixture(f) = mktempdir() do d
    f(_fixture(realpath(d)))
end

function _db()
    gd = LK.PL_global_data{_OS}()
    ld = LK.PL_local_data{_OS}(gd)
    ld.GD = gd
    return gd, ld
end

# AbsoluteFile of `B/row`, with B printed as `B`
function _abs(ld, b::String, row::String)
    r = LK.AbsoluteFile(ld, b * "/" * row)
    return r === nothing ? nothing : replace(r, b => "B")
end

_nentries(gd) = sum(length, gd.os_dir_table; init=0)

@testset "canonicalisePath resolves the directory part: swipl's answers, first seen name wins" begin
    _withfixture() do b
        gd, ld = _db()
        seq1 = [
            ("link/sub/x", "B/link/sub/x"),
            ("link/inner/x", "B/link/sub/x"),       # inner -> sub: the same id as the entry made one row up
            ("link/sub/x", "B/link/sub/x"),
            ("link2/sub/x", "B/link/sub/x"),
            ("link2/inner/y", "B/link/sub/y"),
            ("real/sub/x", "B/link/sub/x"),         # the parent `real` has the id of the entry `link`
            ("real/inner/x", "B/link/sub/x"),
            ("link/other2/z", "B/link/other2/z"),   # `other2` is a link in the LAST component of the directory part: kept
            ("link/nowhere/q", "B/link/nowhere/q"), # a directory that does not exist is kept as written
            ("link", "B/link"),
            ("link/", "B/link/"),
            ("link/sub", "B/link/sub"),
            ("link/inner", "B/link/inner"),
            ("link2/real/../sub/w", "B/link/sub/w")
        ]
        for (row, want) in seq1
            @test _abs(ld, b, row) == want
        end
        start = pwd()
        try                                         # swipl: working_directory(_, B), absolute_file_name('link/inner/x', A)
            @test LK.ChDir(ld, b) == 0
            @test replace(LK.AbsoluteFile(ld, "link/inner/x"), b => "B") == "B/link/sub/x"
            @test LK.ChDir(ld, "link/sub") == 0     # swipl: working_directory(W, W) is B/link/sub/, not the real directory
            @test replace(LK.PL_cwd(ld), b => "B") == "B/link/sub/"
            @test replace(LK.AbsoluteFile(ld, "x"), b => "B") == "B/link/sub/x"
        finally
            cd(start)
            LK.PL_changed_cwd(ld)
        end
    end
end

@testset "canonicalisePath: the other first-seen name (swipl's answers)" begin
    _withfixture() do b
        gd, ld = _db()
        for (row, want) in [
            ("real/inner/x", "B/real/inner/x"),
            ("link/sub/x", "B/real/inner/x"),
            ("link/inner/x", "B/real/inner/x"),
            ("real/sub/x", "B/real/inner/x")
        ]
            @test _abs(ld, b, row) == want
        end
    end
end

@testset "canonicalisePath: an entry whose directory is gone is dropped (swipl's answers)" begin
    _withfixture() do b
        gd, ld = _db()
        @test _abs(ld, b, "link/sub/x") == "B/link/sub/x"
        rm(joinpath(b, "link"))
        @test _abs(ld, b, "real/sub/x") == "B/real/sub/x"
        @test _abs(ld, b, "real/sub/x") == "B/real/sub/x"
    end
end

@testset "canonicalisePath: a re-pointed link, verify_entry accepts the new inode (swipl's answers)" begin
    _withfixture() do b
        gd, ld = _db()
        @test _abs(ld, b, "link/sub/x") == "B/link/sub/x"
        rm(joinpath(b, "link"))
        symlink("real/other", joinpath(b, "link"))          # swipl: link_file(B/real/other, B/link, symbolic)
        @test _abs(ld, b, "real/sub/x") == "B/link/sub/x"   # the stale entry is accepted: upstream's own answer
        @test _abs(ld, b, "real/sub/x") == "B/real/sub/x"   # the entry it updated is gone from the way now
    end
end

@testset "canonicalisePath: with no database nothing is resolved; empty, relative and root names" begin
    _withfixture() do b
        gd, ld = _db()
        @test _abs(ld, b, "link/sub/x") == "B/link/sub/x"
        ld.GD = nothing                                     # no query opened: there is no cache to ask
        @test LK.canonicalisePath(ld, b * "/real/sub/x") == b * "/real/sub/x"
        ld.GD = gd
        @test LK.canonicalisePath(ld, b * "/real/sub/x") == b * "/link/sub/x"
        @test LK.canonicalisePath(ld, "") == ""
        @test LK.canonicalisePath(ld, "foo") == "foo"       # no `/`: the directory part is empty
        @test LK.canonicalisePath(ld, "/") == "/"
        empty!(gd.os_dir_table)
        @test LK.canonicalisePath(ld, "/lk_nowhere_ab") == "/lk_nowhere_ab"
        @test _nentries(gd) == 0                            # pl-os.c:1633: the scan reaches the leading `/`; the directory part is "" (no stat, no entry)
        m = gd.mutexes[LK.L_OSDIR + 1]
        c0 = m.count
        @test LK.canonicalisePath(ld, b * "/real/sub/x") == b * "/real/sub/x"
        @test m.count == c0 + 1                             # canonicaliseDir takes L_OSDIR once per canonicalisePath
        ld.GD = nothing
        @test LK.canonicalisePath(ld, b * "/real/sub/x") == b * "/real/sub/x"
        @test m.count == c0 + 1                             # no database: no cache, no lock
        ld.GD = gd
    end
end

# NAMES that fall into one bucket of a 32-bucket table (the hash is MurmurHash2 of the bytes, pl-os.c dir_key)
function _same_bucket(n::Int)
    byk = Dict{Int, Vector{String}}()
    for i in 1:2000
        name = "/lk_dirkey_$i"
        v = get!(byk, LK.dir_key(name, LK.OS_DIR_TABLE_SIZE), String[])
        push!(v, name)
        length(v) == n && return v
    end
    error("no $n names in one bucket")
end

@testset "dir_key and the table: buckets, lookup by name and by id, newest first, delete" begin
    @test LK.OS_DIR_TABLE_SIZE == 32
    keys_ = [LK.dir_key("/lk_dirkey_$i", 32) for i in 1:200]
    @test all(k -> 0 <= k < 32, keys_) && length(unique(keys_)) > 8      # spread over the table, not one bucket
    @test LK.dir_key("/a", 32) == LK.dir_key("/a", 32)
    @test LK.dir_key("/a", 32) ==
        (LK.MurmurHashAligned2(codeunits("/a"), 2, LK.MURMUR_SEED) & 31)
    for i in 1:60                                           # the seed and the byte count, over names of many lengths (one name matches by luck, 1 in 32)
        nm = "/lk_dirkey_$i"
        @test LK.dir_key(nm, 32) ==
            (LK.MurmurHashAligned2(codeunits(nm), ncodeunits(nm), LK.MURMUR_SEED) & 31)
    end

    gd = LK.PL_global_data{_OS}()
    empty!(gd.os_dir_table)                                 # size 0: before the first entry
    @test LK.lookupCanonicalDir(gd, "/a") === nothing
    @test LK.lookupCanonicalDirFromId(gd, UInt(7), UInt(9)) === nothing
    d1 = LK.createCanonicalDir(gd, "/a", "/a", UInt(7), UInt(9))
    @test length(gd.os_dir_table) == 32                     # made at the first entry
    @test length(gd.os_dir_table[LK.dir_key("/a", 32) + 1]) == 1
    @test LK.lookupCanonicalDir(gd, "/a") === d1
    @test LK.lookupCanonicalDir(gd, "/b") === nothing
    @test LK.lookupCanonicalDirFromId(gd, UInt(7), UInt(9)) === d1
    @test LK.lookupCanonicalDirFromId(gd, UInt(9), UInt(7)) === nothing  # device and inode are not interchangeable
    @test LK.lookupCanonicalDirFromId(gd, UInt(7), UInt(8)) === nothing
    @test LK.lookupCanonicalDirFromId(gd, UInt(8), UInt(9)) === nothing

    a, b2, c = _same_bucket(3)                              # three names of one bucket: chain order is newest first
    gd = LK.PL_global_data{_OS}()
    empty!(gd.os_dir_table)
    da = LK.createCanonicalDir(gd, a, a, UInt(1), UInt(5))
    cb = "/canon_b"                                         # a canonical name of ANOTHER bucket: the entry is keyed by its NAME (dir_key(name))
    while LK.dir_key(cb, 32) == LK.dir_key(a, 32)
        cb *= "x"
    end
    db = LK.createCanonicalDir(gd, b2, cb, UInt(1), UInt(5))
    dc = LK.createCanonicalDir(gd, c, c, UInt(1), UInt(5))
    bucket = gd.os_dir_table[LK.dir_key(a, 32) + 1]
    @test length(bucket) == 3 && bucket[1] === dc && bucket[2] === db && bucket[3] === da
    @test LK.lookupCanonicalDirFromId(gd, UInt(1), UInt(5)) === dc      # the first of the chain
    @test LK.deleteCanonicalDir(gd, db) === nothing         # from the middle
    @test length(bucket) == 2 && bucket[1] === dc && bucket[2] === da
    @test LK.lookupCanonicalDir(gd, b2) === nothing
    @test LK.deleteCanonicalDir(gd, dc) === nothing         # from the head
    @test length(bucket) == 1 && bucket[1] === da
    @test LK.lookupCanonicalDirFromId(gd, UInt(1), UInt(5)) === da
    @test LK.deleteCanonicalDir(gd, da) === nothing
    @test _nentries(gd) == 0

    # the id lookup walks the buckets in order: the lower bucket wins, whichever was made first
    k1, k2 = "/lk_dirkey_1", "/lk_dirkey_2"
    while LK.dir_key(k1, 32) == LK.dir_key(k2, 32)
        k2 *= "x"
    end
    lo, hi = LK.dir_key(k1, 32) < LK.dir_key(k2, 32) ? (k1, k2) : (k2, k1)
    gd = LK.PL_global_data{_OS}()
    empty!(gd.os_dir_table)
    dhi = LK.createCanonicalDir(gd, hi, hi, UInt(3), UInt(3))
    dlo = LK.createCanonicalDir(gd, lo, lo, UInt(3), UInt(3))
    @test LK.lookupCanonicalDirFromId(gd, UInt(3), UInt(3)) === dlo
    @test dhi !== dlo
end

@testset "cleanupExpand! empties the table and forgets the working directory" begin
    gd = LK.PL_global_data{_OS}()
    LK.createCanonicalDir(gd, "/a", "/a", UInt(1), UInt(1))
    gd.paths_CWDdir = "/somewhere/"
    @test LK.cleanupExpand!(gd) === nothing
    @test isempty(gd.os_dir_table)
    @test gd.paths_CWDdir == ""
    @test LK.lookupCanonicalDir(gd, "/a") === nothing
    @test LK.cleanupExpand!(gd) === nothing                 # empty again: nothing to free (size 0)
    @test isempty(gd.os_dir_table)
end

@testset "verify_entry: same id, changed id, directory gone" begin
    mktempdir() do d0
        d = realpath(d0)
        gd = LK.PL_global_data{_OS}()
        empty!(gd.os_dir_table)
        st = stat(d)
        e = LK.createCanonicalDir(gd, d, d, st.device, st.inode)
        @test LK.verify_entry(gd, e) === true
        @test (e.device, e.inode) == (st.device, st.inode)
        e2 = LK.createCanonicalDir(gd, d * "/x", d, UInt(0), UInt(0))     # a stale id: the entry is updated, not dropped
        @test LK.verify_entry(gd, e2) === true
        @test (e2.device, e2.inode) == (st.device, st.inode)
        @test LK.lookupCanonicalDir(gd, d * "/x") === e2
        gone = joinpath(d, "gone")
        mkdir(gone)
        st3 = stat(gone)
        e3 = LK.createCanonicalDir(gd, gone, gone, st3.device, st3.inode)
        rm(gone)
        n = _nentries(gd)
        @test LK.verify_entry(gd, e3) === false             # the directory is gone: the entry is deleted
        @test LK.lookupCanonicalDir(gd, gone) === nothing
        @test _nentries(gd) == n - 1
    end
end

@testset "canonicaliseDir: nothing for a name that does not exist; the parents are remembered; the root" begin
    _withfixture() do b
        gd, ld = _db()
        empty!(gd.os_dir_table)
        @test LK.canonicaliseDir(gd, b * "/real/nowhere") == b * "/real/nowhere"
        @test _nentries(gd) == 0                            # nothing to remember
        @test LK.canonicaliseDir(gd, "") == ""
        @test LK.canonicaliseDir(gd, b * "/real") == b * "/real"
        e = LK.lookupCanonicalDir(gd, b * "/real")
        @test e !== nothing && e.name == e.canonical == b * "/real"
        st_real = stat(b * "/real")                         # the entry carries (device, inode) in that order, read before any verify_entry
        @test (e.device, e.inode) == (st_real.device, st_real.inode)
        @test LK.lookupCanonicalDir(gd, b) !== nothing      # the parent was canonicalised on the way
        @test LK.lookupCanonicalDir(gd, "/") !== nothing
        @test LK.lookupCanonicalDir(gd, "/").canonical == "/"
        st_root = stat("/")                                 # the root entry (the e == 0 branch) carries (device, inode) in that order too
        er = LK.lookupCanonicalDir(gd, "/")
        @test (er.device, er.inode) == (st_root.device, st_root.inode)
        @test LK.canonicaliseDir(gd, "/") == "/"
        n = _nentries(gd)
        @test LK.canonicaliseDir(gd, b * "/real") == b * "/real"          # found by name: no new entry
        @test _nentries(gd) == n
        @test LK.canonicaliseDir(gd, b * "/link") == b * "/real"          # the id of `real`: by id, a symlink resolved
        @test LK.lookupCanonicalDir(gd, b * "/link") === nothing           # (found by id: upstream makes no entry then)
        @test LK.canonicaliseDir(gd, b * "/link/sub") == b * "/real/sub"   # parent resolved by the recursion
        e = LK.lookupCanonicalDir(gd, b * "/link/sub")
        @test e !== nothing && e.name == b * "/link/sub" && e.canonical == b * "/real/sub"
        @test LK.canonicaliseDir(gd, b * "/link/sub") == b * "/real/sub"  # now by name: d.name != d.canonical, the canonical
        @test LK.holdsLock(gd, LK.L_OSDIR) == false         # the lock is released
        m = gd.mutexes[LK.L_OSDIR + 1]
        c0 = m.count
        @test LK.canonicaliseDir(gd, b * "/real/other") == b * "/real/other"     # a call that recurses (to `real`, by name)
        @test m.count == c0 + 1                             # ONE PL_LOCK(L_OSDIR) per canonicaliseDir, none per recursion step
        @test LK.holdsLock(gd, LK.L_OSDIR) == false
        n = _nentries(gd)
        @test LK.canonicaliseDir(gd, "a\0b") == "a\0b"      # file DIVERGES: a name with a NUL byte is a directory that does not exist
        @test _nentries(gd) == n
    end
end

@testset "canonicaliseDir_sync verifies the entry it finds, by name and by id (a stale entry is dropped, not answered)" begin
    mktempdir() do d0
        d = realpath(d0)
        x = joinpath(d, "x")
        mkdir(x)
        st = stat(x)
        gone = d * "/lk_gone_canonical"                     # does not exist: verify_entry deletes the entry that names it as canonical
        gd = LK.PL_global_data{_OS}()
        empty!(gd.os_dir_table)
        stale = LK.createCanonicalDir(gd, x, gone, st.device, st.inode)          # found BY NAME
        @test LK.canonicaliseDir_sync(gd, x) == x
        e = LK.lookupCanonicalDir(gd, x)
        @test e !== nothing && e !== stale && e.canonical == x
        gd2 = LK.PL_global_data{_OS}()
        empty!(gd2.os_dir_table)
        LK.createCanonicalDir(gd2, d * "/lk_other_name", gone, st.device, st.inode)   # found BY ID (another name, the id of x)
        @test LK.canonicaliseDir_sync(gd2, x) == x
        @test LK.lookupCanonicalDir(gd2, d * "/lk_other_name") === nothing       # dropped by verify_entry
        e2 = LK.lookupCanonicalDir(gd2, x)
        @test e2 !== nothing && e2.canonical == x
    end
end

@testset "initExpand! warms the table from CANONICAL_PATHS, HOME, PWD and CWD" begin
    _withfixture() do b
        gd, ld = _db()
        empty!(gd.os_dir_table)
        gd.paths_CWDdir = "/stale/"
        withenv(
            "CANONICAL_PATHS" => b * "/real:" * b * "/link/sub:",     # the trailing `:` ends the list
            "HOME" => b * "/real/other",
            "PWD" => nothing,
            "CWD" => nothing
        ) do
            @test LK.initExpand!(gd) === nothing
        end
        @test gd.paths_CWDdir == ""                         # GD->paths.CWDdir = NULL
        @test LK.lookupCanonicalDir(gd, b * "/real") !== nothing
        @test LK.lookupCanonicalDir(gd, b * "/real/other") !== nothing    # HOME
        e = LK.lookupCanonicalDir(gd, b * "/link/sub")      # the second CANONICAL_PATHS element: resolved by the first
        @test e !== nothing && e.canonical == b * "/real/sub"
        @test LK.lookupCanonicalDir(gd, "") === nothing
        @test LK.canonicaliseDir(gd, b * "/link/sub") == b * "/real/sub"
    end
end

@testset "initExpand!: the last CANONICAL_PATHS element has no colon; HOME, PWD and CWD are each canonicalised" begin
    _withfixture() do b
        gd, ld = _db()
        empty!(gd.os_dir_table)
        withenv(
            "CANONICAL_PATHS" => b * "/real/other",
            "HOME" => nothing,
            "PWD" => nothing,
            "CWD" => nothing
        ) do
            @test LK.initExpand!(gd) === nothing
        end
        e = LK.lookupCanonicalDir(gd, b * "/real/other")    # the loop's `else` arm (pl-os.c:1134-1137): no `:` left
        @test e !== nothing && e.canonical == b * "/real/other"
        for var in ("HOME", "PWD", "CWD")
            empty!(gd.os_dir_table)
            vars = Dict{String, Union{Nothing, String}}(
                v => nothing for v in ("CANONICAL_PATHS", "HOME", "PWD", "CWD")
            )
            vars[var] = b * "/real/sub"
            withenv(collect(vars)...) do
                @test LK.initExpand!(gd) === nothing
            end
            @test LK.lookupCanonicalDir(gd, b * "/real/sub") !== nothing     # pl-os.c:1141-1143, one line per variable
        end
    end
end

@testset "a new database starts with HOME in its table (setupProlog -> initExpand!)" begin
    mktempdir() do h0
        h = realpath(h0)
        gd = withenv(
            "HOME" => h, "PWD" => nothing, "CWD" => nothing, "CANONICAL_PATHS" => nothing
        ) do
            LK.setupProlog(_OS)
        end
        @test LK.lookupCanonicalDir(gd, h) !== nothing
        @test gd.paths_CWDdir == ""
    end
end
