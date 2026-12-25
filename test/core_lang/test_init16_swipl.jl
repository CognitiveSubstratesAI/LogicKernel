# ORIGINAL: INIT16's gate: the table of canonical directories and the random generator of pl-os.c (src/os/pl-os.jl), swipl-devel 18168e629eab.
# test/core_lang/test_init16_swipl.jl — dir_key, lookupCanonicalDir, lookupCanonicalDirFromId, createCanonicalDir, deleteCanonicalDir, verify_entry,
# canonicaliseDir_sync, canonicaliseDir, initExpand!, cleanupExpand!, cleanupOs, setRandom, _PL_Random.
#   * EXPECTED VALUES: none of these is reachable from a predicate (swipl 10.1.20 cannot be asked), so every value is derived from the C at the pin
#     (src/os/pl-os.c: dir_key 1026, lookupCanonicalDir 1033, lookupCanonicalDirFromId 1049, createCanonicalDir 1069, deleteCanonicalDir 1095,
#     cleanupExpand 1121, verify_entry 1152, canonicaliseDir_sync 1177, canonicaliseDir 1228, initExpand 982, setRandom 522, _PL_Random 554) and each
#     row says so. The bucket numbers are MurmurHash2 of the name's bytes from the seed 0x1a3be34a (pl-hash.h MURMUR_SEED), masked with 31 (+1 for
#     Julia's index), computed by an independent implementation of MurmurHash2 (Python), not by `MurmurHashAligned2`. The generator's values are
#     glibc's `srandom(1)` sequence (1804289383, 846930886, 1681692777, 1714636915, 1957747793, 424238335, 719885386, 1649760492), the combination
#     `l = r1 ^ r2<<15 ^ r3<<30 ^ r4<<45` computed by hand.
# UNVERIFIED on the kernel: gate decides (nothing was run when this file was written).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
const _I16 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database and a local data of it, its canonical directory table empty."
function _i16_dbs()
    gd = LK.PL_global_data{_I16}()
    ld = LK.PL_local_data{_I16}(gd)
    # a booted database has entries already (initExpand, pl-os.c): the rows below start from `size == 0`
    LK.cleanupExpand!(gd)
    return gd, ld
end

"The device and inode of a stat object, as the table's functions take them (`UInt`, `UInt`)."
_i16_id(st) = (UInt(st.device), UInt(st.inode))

"The bucket of the table of `gd` that holds the names, as a vector of the names (head first)."
_i16_names(gd, k) = [cd.name for cd in gd.os_dir_table[k]]

@testset "dir_key (pl-os.c:1026): MurmurHash2 of the name, masked to the table size (0-based, as upstream)" begin
    # values: independent MurmurHash2 (see the header): hash & 31 and hash & 63 (the bucket index is 0-based, as upstream; the table's Vector index adds 1)
    @test LK.dir_key("", 32) == 31
    @test LK.dir_key("/", 32) == 30
    @test LK.dir_key("/tmp", 32) == 26
    @test LK.dir_key("/a/b", 32) == 31
    @test LK.dir_key("x/y", 32) == 15
    @test LK.dir_key("abc", 32) == 6
    @test LK.dir_key("/usr/lib/x", 32) == 3
    @test LK.dir_key("", 64) == 63
    @test LK.dir_key("/", 64) == 62
    @test LK.dir_key("x/y", 64) == 47
    @test LK.dir_key("/usr/lib/x", 64) == 35
    @test LK.OS_DIR_TABLE_SIZE == 32
end

@testset "the table: createCanonicalDir, lookupCanonicalDir, lookupCanonicalDirFromId, deleteCanonicalDir (pl-os.c:1033-1119)" begin
    mktempdir() do dir
        gd, ld = _i16_dbs()
        st = stat(dir)
        @test isempty(gd.os_dir_table)                              # dir_table.size == 0
        @test LK.lookupCanonicalDir(gd, "d17") === nothing
        @test LK.lookupCanonicalDirFromId(gd, _i16_id(st)...) === nothing
        # the table is made at the first entry: 32 buckets, the entry at bucket dir_key("d17") = 2
        c17 = LK.createCanonicalDir(gd, "d17", "d17", _i16_id(st)...)
        @test length(gd.os_dir_table) == 32
        @test c17.name == "d17" && c17.canonical == "d17"
        @test c17.inode == UInt64(st.inode) && c17.device == UInt64(st.device)
        @test _i16_names(gd, 2) == ["d17"]
        @test LK.lookupCanonicalDir(gd, "d17") === c17
        @test LK.lookupCanonicalDir(gd, "d23") === nothing
        # two names of one bucket (d17, d23, d54 hash to bucket 2): the newest is the head
        c23 = LK.createCanonicalDir(gd, "d23", "/elsewhere", _i16_id(st)...)
        @test c23.canonical == "/elsewhere"
        @test _i16_names(gd, 2) == ["d23", "d17"]
        c54 = LK.createCanonicalDir(gd, "d54", "d54", _i16_id(st)...)
        @test _i16_names(gd, 2) == ["d54", "d23", "d17"]
        @test LK.lookupCanonicalDir(gd, "d23") === c23
        @test LK.lookupCanonicalDir(gd, "d17") === c17
        @test LK.lookupCanonicalDir(gd, "d54") === c54
        # by identity: the same bucket answers its head; the buckets are scanned in order
        @test LK.lookupCanonicalDirFromId(gd, _i16_id(st)...) === c54
        other = stat(dirname(dir))
        @test (other.inode, other.device) != (st.inode, st.device)
        @test LK.lookupCanonicalDirFromId(gd, _i16_id(other)...) === nothing
        c41 = LK.createCanonicalDir(gd, "d41", "d41", _i16_id(st)...)          # bucket 4
        @test _i16_names(gd, 4) == ["d41"]
        @test LK.lookupCanonicalDirFromId(gd, _i16_id(st)...) === c54          # bucket 2 before bucket 4
        c13 = LK.createCanonicalDir(gd, "d13", "d13", _i16_id(other)...)        # bucket 5
        @test LK.lookupCanonicalDirFromId(gd, _i16_id(other)...) === c13
        # a device that differs is no match, an inode that differs is none
        c13.device += 1
        @test LK.lookupCanonicalDirFromId(gd, _i16_id(other)...) === nothing
        c13.device -= 1
        c13.inode += 1
        @test LK.lookupCanonicalDirFromId(gd, _i16_id(other)...) === nothing
        c13.inode -= 1
        @test LK.lookupCanonicalDirFromId(gd, _i16_id(other)...) === c13
        # delete: the head, a middle one, the last one of a chain
        @test LK.deleteCanonicalDir(gd, c54) === nothing
        @test _i16_names(gd, 2) == ["d23", "d17"]
        @test LK.lookupCanonicalDir(gd, "d54") === nothing
        c54b = LK.createCanonicalDir(gd, "d54", "d54", _i16_id(st)...)
        @test _i16_names(gd, 2) == ["d54", "d23", "d17"]
        LK.deleteCanonicalDir(gd, c23)
        @test _i16_names(gd, 2) == ["d54", "d17"]
        LK.deleteCanonicalDir(gd, c17)
        @test _i16_names(gd, 2) == ["d54"]
        # an entry that is not in the table: assert(cd)
        @test_throws AssertionError LK.deleteCanonicalDir(gd, c17)
        @test _i16_names(gd, 2) == ["d54"]
        @test c54b !== c54
    end
end

@testset "verify_entry (pl-os.c:1152): still safe / identity changed / directory gone" begin
    mktempdir() do dir
        gd, ld = _i16_dbs()
        st = stat(dir)
        d = LK.createCanonicalDir(gd, "d17", dir, _i16_id(st)...)
        @test LK.verify_entry(gd, d) === true                      # same inode and device
        @test LK.lookupCanonicalDir(gd, "d17") === d
        d.inode += 7
        @test LK.verify_entry(gd, d) === true                      # altered: updated, true
        @test d.inode == UInt64(st.inode) && d.device == UInt64(st.device)
        d.device += 7
        @test LK.verify_entry(gd, d) === true
        @test d.device == UInt64(st.device) && d.inode == UInt64(st.inode)
        @test LK.lookupCanonicalDir(gd, "d17") === d
        # the canonical name's directory is gone: the entry is deleted, false
        gone = LK.createCanonicalDir(gd, "d23", joinpath(dir, "no", "such"), _i16_id(st)...)
        @test LK.verify_entry(gd, gone) === false
        @test LK.lookupCanonicalDir(gd, "d23") === nothing
        @test LK.lookupCanonicalDir(gd, "d17") === d
    end
end

@testset "canonicaliseDir_sync, canonicaliseDir (pl-os.c:1177-1235)" begin
    mktempdir() do dir
        # a directory that does not exist: the path, no entry
        gd, ld = _i16_dbs()
        nowhere = joinpath(dir, "nowhere")
        @test LK.canonicaliseDir_sync(gd, nowhere) == nowhere
        @test isempty(gd.os_dir_table)

        # an existing one: entered with its parents, each canonical name is the parent's canonical name plus the last component
        sub = joinpath(dir, "sub1", "sub2")
        mkpath(sub)
        @test LK.canonicaliseDir_sync(gd, sub) == sub
        for p in (sub, dirname(sub), dir, dirname(dir))
            d = LK.lookupCanonicalDir(gd, p)
            @test d !== nothing
            d === nothing || @test d.canonical == p && d.inode == UInt64(stat(p).inode)
        end
        d = LK.lookupCanonicalDir(gd, "/")                           # the recursion ends at "/": created with its own name
        @test d !== nothing && d.canonical == "/"
        n = count(!isempty, gd.os_dir_table)
        @test LK.canonicaliseDir_sync(gd, sub) == sub               # now by lookup: no new entry
        @test count(!isempty, gd.os_dir_table) == n
        @test sum(length, gd.os_dir_table) == length(splitpath(sub))   # "/", "/tmp"...: one entry per prefix

        # the directory is removed: the entry is dropped and the path answered
        rm(sub)
        @test LK.canonicaliseDir_sync(gd, sub) == sub
        @test LK.lookupCanonicalDir(gd, sub) === nothing
        @test LK.lookupCanonicalDir(gd, dirname(sub)) !== nothing

        # a symbolic link to a directory seen later answers the name the directory was first seen under (found by id)
        real = joinpath(dir, "real")
        link = joinpath(dir, "link")
        mkdir(real)
        symlink(real, link)
        gd2, _ = _i16_dbs()
        @test LK.canonicaliseDir_sync(gd2, real) == real
        @test LK.canonicaliseDir_sync(gd2, link) == real
        @test LK.canonicaliseDir_sync(gd2, link) == real            # the second time the same way
        # found by id returns before createCanonicalDir (pl-os.c:1195-1200): no entry for the link
        @test LK.lookupCanonicalDir(gd2, link) === nothing
        # ... and the other way round: the link is seen first
        gd3, _ = _i16_dbs()
        @test LK.canonicaliseDir_sync(gd3, link) == link
        @test LK.canonicaliseDir_sync(gd3, real) == link
        @test LK.canonicaliseDir_sync(gd3, real) == link

        # a symbolic link in the PARENT: the entry of link/inner holds the canonical name of the parent plus "inner" (not the name it was asked as)
        mkdir(joinpath(real, "inner"))
        gd8, _ = _i16_dbs()
        @test LK.canonicaliseDir_sync(gd8, real) == real
        @test LK.canonicaliseDir_sync(gd8, joinpath(link, "inner")) ==
            joinpath(real, "inner")
        e8 = LK.lookupCanonicalDir(gd8, joinpath(link, "inner"))
        @test e8 !== nothing && e8.canonical == joinpath(real, "inner")
        @test LK.canonicaliseDir_sync(gd8, joinpath(link, "inner")) ==
            joinpath(real, "inner")   # by lookup

        # a relative path: the loop that looks for the last `/` ends at index 1, so "x/y" has the parent "x" and "ab" the parent "a"
        cd(dir) do
            gd4, _ = _i16_dbs()
            mkpath("x/y")
            @test LK.canonicaliseDir_sync(gd4, "x/y") == "x/y"
            @test LK.lookupCanonicalDir(gd4, "x") !== nothing
            @test LK.lookupCanonicalDir(gd4, "x/y") !== nothing
            mkdir("a")
            mkdir("ab")
            gd5, _ = _i16_dbs()
            @test LK.canonicaliseDir_sync(gd5, "ab") == "ab"
            @test LK.lookupCanonicalDir(gd5, "a") !== nothing      # the parent of "ab" is "a" (e > path + 1 stops the loop at index 1)
            @test sum(length, gd5.os_dir_table) == 2
            mkdir("q")
            gd6, _ = _i16_dbs()
            @test LK.canonicaliseDir_sync(gd6, "q") == "q"          # one character: no parent
            @test sum(length, gd6.os_dir_table) == 1
        end

        # canonicaliseDir: the same answers, the lock L_OSDIR released
        gd7, _ = _i16_dbs()
        @test LK.canonicaliseDir(gd7, real) == real
        @test LK.canonicaliseDir(gd7, link) == real
        @test !LK.holdsLock(gd7, LK.L_OSDIR)
        @test LK.canonicaliseDir(gd7, nowhere) == nowhere
        @test !LK.holdsLock(gd7, LK.L_OSDIR)
    end
end

@testset "initExpand, cleanupExpand, cleanupOs (pl-os.c:982-1019, 1121)" begin
    mktempdir() do dir
        d1 = joinpath(dir, "c1")
        d2 = joinpath(dir, "c2")
        d3 = joinpath(dir, "home")
        d4 = joinpath(dir, "pwd")
        d5 = joinpath(dir, "cwd")
        for p in (d1, d2, d3, d4, d5)
            mkdir(p)
        end
        gd, ld = _i16_dbs()
        gd.paths_CWDdir = "/some/where/"
        # CANONICAL_PATHS is a ':' list (a trailing ':' ends it); HOME, PWD and CWD follow
        withenv(
            "CANONICAL_PATHS" => string(d1, ":", d2, ":"),
            "HOME" => d3,
            "PWD" => d4,
            "CWD" => d5
        ) do
            @test LK.initExpand!(gd) === nothing
        end
        @test gd.paths_CWDdir == ""
        for p in (d1, d2, d3, d4, d5)
            d = LK.lookupCanonicalDir(gd, p)
            @test d !== nothing
            d === nothing || @test d.canonical == p
        end
        @test LK.lookupCanonicalDir(gd, "") === nothing
        # a list of one, without a trailing ':'; the other variables unset
        gd1, _ = _i16_dbs()
        withenv(
            "CANONICAL_PATHS" => d1, "HOME" => nothing, "PWD" => nothing, "CWD" => nothing
        ) do
            LK.initExpand!(gd1)
        end
        @test LK.lookupCanonicalDir(gd1, d1) !== nothing
        @test LK.lookupCanonicalDir(gd1, d2) === nothing
        @test LK.lookupCanonicalDir(gd1, d3) === nothing
        # no list: HOME alone
        gd2, _ = _i16_dbs()
        withenv(
            "CANONICAL_PATHS" => nothing, "HOME" => d3, "PWD" => nothing, "CWD" => nothing
        ) do
            LK.initExpand!(gd2)
        end
        @test LK.lookupCanonicalDir(gd2, d3) !== nothing
        @test LK.lookupCanonicalDir(gd2, d1) === nothing
        # initOs runs initExpand: the table fills
        gd3, ld3 = _i16_dbs()
        withenv(
            "CANONICAL_PATHS" => nothing, "HOME" => nothing, "PWD" => d4, "CWD" => nothing
        ) do
            @test LK.initOs(gd3, ld3) === true
        end
        @test LK.lookupCanonicalDir(gd3, d4) !== nothing

        # cleanupExpand: the table freed (size 0), the cached directory forgotten; the table is made again at the next entry
        gd.paths_CWDdir = "/some/where/"
        @test !isempty(gd.os_dir_table)
        @test LK.cleanupExpand!(ld.GD) === nothing
        @test isempty(gd.os_dir_table)
        @test gd.paths_CWDdir == ""
        @test LK.lookupCanonicalDir(gd, d1) === nothing
        LK.createCanonicalDir(gd, d1, d1, _i16_id(stat(d1))...)
        @test length(gd.os_dir_table) == 32
        # cleanupOs does the same
        gd.paths_CWDdir = "/some/where/"
        @test LK.cleanupOs(ld) === nothing
        @test isempty(gd.os_dir_table) && gd.paths_CWDdir == ""
    end
end

@testset "setRandom, _PL_Random (pl-os.c:522-577): srandom(seed + 1), then four draws shifted 0, 15, 30, 45" begin
    gd, ld = _i16_dbs()
    @test !ld.os_rand_initialised
    # srandom(0 + 1): glibc's srandom(1) sequence 1804289383, 846930886, 1681692777, 1714636915, then 1957747793, 424238335, 719885386, 1649760492
    @test LK.setRandom(UInt32(0)) === nothing
    ld.os_rand_initialised = true
    @test LK._PL_Random(ld) == UInt64(8070836631460398439)         # 1804289383 ^ 846930886<<15 ^ 1681692777<<30 ^ 1714636915<<45
    @test LK._PL_Random(ld) == UInt64(11648465561889758289)        # the next four
    # the thread's number 1 is added: setRandom(41) is srandom(42), by the C library's own answer
    LK.setRandom(UInt32(41))
    got = [LK._PL_Random(ld), LK._PL_Random(ld)]
    ccall(:srandom, Cvoid, (Cuint,), Cuint(42))
    r() = UInt64(ccall(:random, Clong, ()))
    want = UInt64[]
    for _ in 1:2
        l = r()
        l ⊻= r() << 15
        l ⊻= r() << 30
        l ⊻= r() << 45
        push!(want, l)
    end
    @test got == want
    @test got[1] != got[2]
    # the same seed, the same numbers
    LK.setRandom(UInt32(5))
    a = LK._PL_Random(ld)
    LK.setRandom(UInt32(5))
    @test LK._PL_Random(ld) == a
    LK.setRandom(UInt32(6))
    @test LK._PL_Random(ld) != a
    # the seed is added modulo 2^32: 2^32 - 1 + 1 is 0, which glibc's srandom takes as 1
    LK.setRandom(typemax(UInt32))
    @test LK._PL_Random(ld) == UInt64(8070836631460398439)

    # the first call seeds the generator (`setRandom(NULL)`, the time of day) and sets the flag; no seed leaves a draw of 64 bits
    _, ld2 = _i16_dbs()
    @test !ld2.os_rand_initialised
    t0 = Libc.TimeVal()
    x = LK._PL_Random(ld2)
    t1 = Libc.TimeVal()
    @test ld2.os_rand_initialised
    @test x isa UInt64
    # seeded with tv_sec + tv_usec + 1 of a moment between t0 and t1: find which, by srandom
    if t0.sec == t1.sec
        found = false
        for s in (t0.sec + t0.usec + 1):(t1.sec + t1.usec + 1)
            ccall(:srandom, Cvoid, (Cuint,), s % Cuint)
            l = r()
            l ⊻= r() << 15
            l ⊻= r() << 30
            l ⊻= r() << 45
            found |= l == x
        end
        @test found
    end
    # an initialised generator is not reseeded by the next call
    y = LK._PL_Random(ld2)
    @test y != x
    @test ld2.os_rand_initialised
end
