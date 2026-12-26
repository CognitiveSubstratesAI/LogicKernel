# ORIGINAL: INIT16's mutant list — the table of canonical directories and the random generator of pl-os.c (src/os/pl-os.jl); no swipl-devel counterpart.
# tools/mutants/INIT16.py — the mutation battery of INIT16, run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as INIT12.py).
# NOTHING here has run on the kernel: each KILL names the testset of test/core_lang/test_init16_swipl.jl EXPECTED to kill the mutant (state: evidence/INIT16/handoff.md).
# Every `old` was checked (python3 -I text count) to occur EXACTLY once in its source file, ids unique, new != old, the TARGETS files present with @test.
# The `old` strings are in the repo's formatted style BEFORE `tools/warm.sh fmt`: RE-FIT any that fmt rewraps.
# TARGETS (audit D-0238, re-aimed at the S11 stack, evidence/INIT-S11D): the canonical-directory table (dir_key, lookupCanonicalDir,
# lookupCanonicalDirFromId, createCanonicalDir, deleteCanonicalDir, verify_entry, canonicaliseDir_sync, canonicaliseDir, initExpand!, cleanupExpand!) is
# main's (LEFTROWS7-era code, bucket 0-based in `dir_key`, `device` and `inode` as arguments), run by test/core_lang/test_os_dir_cache.jl and by
# test_init16_swipl.jl; test_init12_swipl.jl calls initExpand!, initOs, cleanupExpand! and cleanupOs (the rows of those list it too). The `old` text of
# the table rows is main's text, the lane's copy of it is deleted.
# EQUIVALENT / UNOBSERVABLE (not listed, with the code reason):
#   * `_c_random` through `rand` instead of `random`: glibc's rand() is random(), the same numbers.
#   * `canonicaliseDir`'s PL_LOCK dropped: one thread, the lock's taking is seen only by `holdsLock` while held (the unlock mutant below is listed).
#   * `lookupCanonicalDir` scanning the bucket reversed: two entries of one name in one bucket are never made by the functions here.
INIT16T = "test/core_lang/test_init16_swipl.jl"
INIT12T = "test/core_lang/test_init12_swipl.jl"
DIRT = "test/core_lang/test_os_dir_cache.jl"
TARGETS = [INIT16T, INIT12T, DIRT]
T = [INIT16T, DIRT]
T2 = [INIT16T, INIT12T, DIRT]
OS = "src/os/pl-os.jl"


def m(id, old, new, targets=T, file=OS):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # ---- dir_key ----
    m("INIT16-A1 dir_key answers the 1-based bucket (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "return Int(k & UInt32(size - 1))\n", "return Int(k & UInt32(size - 1)) + 1\n"),
    m("INIT16-A2 dir_key masks with the size (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "return Int(k & UInt32(size - 1))\n", "return Int(k & UInt32(size))\n"),
    m("INIT16-A3 dir_key hashes from seed 0 (KILL 'dir_key')",
      "MurmurHashAligned2(codeunits(name), ncodeunits(name), MURMUR_SEED)", "MurmurHashAligned2(codeunits(name), ncodeunits(name), UInt32(0))"),
    m("INIT16-A4 dir_key hashes all but the last byte (KILL 'dir_key')",
      "MurmurHashAligned2(codeunits(name), ncodeunits(name), MURMUR_SEED)", "MurmurHashAligned2(codeunits(name), ncodeunits(name) - 1, MURMUR_SEED)"),
    m("INIT16-A5 the table has 64 buckets (KILL 'dir_key': OS_DIR_TABLE_SIZE == 32; 'the table')",
      "const OS_DIR_TABLE_SIZE = 32", "const OS_DIR_TABLE_SIZE = 64"),
    # ---- lookupCanonicalDir, lookupCanonicalDirFromId ----
    m("INIT16-B1 lookupCanonicalDir answers the first entry of another name (KILL 'the table': lookup d23)",
      "cd.name == name && return cd", "cd.name != name && return cd"),
    m("INIT16-B2 lookupCanonicalDir looks in the first bucket (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "for cd in tab[dir_key(name, length(tab)) + 1]",
      "for cd in tab[1]"),
    m("INIT16-B3 lookupCanonicalDirFromId takes either number (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "dn.inode == inode && dn.device == device && return dn", "(dn.inode == inode || dn.device == device) && return dn"),
    m("INIT16-B4 lookupCanonicalDirFromId ignores the device (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "dn.inode == inode && dn.device == device && return dn", "dn.inode == inode && return dn"),
    m("INIT16-B5 lookupCanonicalDirFromId ignores the inode (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "dn.inode == inode && dn.device == device && return dn", "dn.device == device && return dn"),
    m("INIT16-B6 lookupCanonicalDirFromId scans the buckets backwards (KILL 'the table': bucket 2 before bucket 4)",
      "    for bucket in gd.os_dir_table\n        for dn in bucket",
      "    for bucket in reverse(gd.os_dir_table)\n        for dn in bucket"),
    m("INIT16-B7 lookupCanonicalDirFromId scans a chain backwards (KILL 'the table': the head c54 of bucket 2)",
      "        for dn in bucket", "        for dn in reverse(bucket)"),
    # ---- createCanonicalDir, deleteCanonicalDir ----
    m("INIT16-C1 createCanonicalDir appends at the tail (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "pushfirst!(tab[dir_key(name, length(tab)) + 1], cd)", "push!(tab[dir_key(name, length(tab)) + 1], cd)"),
    m("INIT16-C2 createCanonicalDir makes one bucket too few (KILL 'the table': length == 32)",
      "for _ in 1:OS_DIR_TABLE_SIZE", "for _ in 1:(OS_DIR_TABLE_SIZE - 1)"),
    m("INIT16-C3 createCanonicalDir swaps the numbers (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "cd = canonical_dir(name, canonical, device, inode)", "cd = canonical_dir(name, canonical, inode, device)"),
    m("INIT16-C4 createCanonicalDir keeps the name as the canonical name (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "cd = canonical_dir(name, canonical, device, inode)", "cd = canonical_dir(name, name, device, inode)"),
    m("INIT16-C5 deleteCanonicalDir always removes the head (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "i = findfirst(x -> x === d, bucket)", "i = 1"),
    m("INIT16-C6 deleteCanonicalDir does not require the entry (KILL 'the table': the AssertionError)",
      "    @assert i !== nothing \"deleteCanonicalDir: the entry is not in its bucket\"\n", "    i === nothing && return nothing\n"),
    # ---- verify_entry ----
    m("INIT16-D1 verify_entry takes an altered device as the same (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "if d.inode == id[2] && d.device == id[1]", "if d.inode == id[2] || d.device == id[1]"),
    m("INIT16-D2 verify_entry does not update the numbers (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "        d.inode = id[2]                                         # inode/device altered\n"
         "        d.device = id[1]\n"
         "        return true\n",
      "        return true\n"),
    m("INIT16-D3 verify_entry answers false after an update (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "        d.device = id[1]\n"
         "        return true\n", "        d.device = id[1]\n"
         "        return false\n"),
    m("INIT16-D4 verify_entry keeps the entry of a directory that is gone (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "    deleteCanonicalDir(gd, d)                                   # no longer exists\n", "    nothing\n"),
    m("INIT16-D5 verify_entry answers true for a directory that is gone (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "    deleteCanonicalDir(gd, d)                                   # no longer exists\n"
         "    return false\n", "    deleteCanonicalDir(gd, d)                                   # no longer exists\n"
         "    return true\n"),
    # ---- canonicaliseDir_sync, canonicaliseDir ----
    m("INIT16-E1 canonicaliseDir_sync does not verify the entry it looked up (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "if d !== nothing && verify_entry(gd, d)\n"
         "        return d.name != d.canonical", "if d !== nothing\n"
         "        return d.name != d.canonical"),
    m("INIT16-E2 canonicaliseDir_sync answers the name of a looked-up entry (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "return d.name != d.canonical ? d.canonical : path", "return d.name != d.canonical ? d.name : path"),
    m("INIT16-E3 canonicaliseDir_sync answers the path of an entry found by id (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "            return d.canonical                                  # found by id\n", "            return path                                         # found by id\n"),
    m("INIT16-E4 canonicaliseDir_sync does not look by id (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "d = lookupCanonicalDirFromId(gd, id[1], id[2])", "d = nothing"),
    m("INIT16-E5 canonicaliseDir_sync takes the existing directory as missing (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "if id !== nothing\n"
         "        d = lookupCanonicalDirFromId", "if id === nothing\n"
         "        d = lookupCanonicalDirFromId"),
    m("INIT16-E6 canonicaliseDir_sync stops the search for '/' one early (KILL 'canonicaliseDir_sync': 'ab' has the parent 'a')",
      "while b[e + 1] != UInt8('/') && e > 1", "while b[e + 1] != UInt8('/') && e > 0"),
    m("INIT16-E7 canonicaliseDir_sync stops the search for '/' one late (KILL 'canonicaliseDir_sync': 'x/y')",
      "while b[e + 1] != UInt8('/') && e > 1", "while b[e + 1] != UInt8('/') && e > 2"),
    m("INIT16-E8 canonicaliseDir_sync gives a two-character name no parent (KILL 'canonicaliseDir_sync': 'ab' and the entry 'a')",
      "        if e > 0\n            parent = canonicaliseDir_sync", "        if e > 1\n            parent = canonicaliseDir_sync"),
    m("INIT16-E9 canonicaliseDir_sync drops the last component (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "parent = parent * String(b[(e + 1):end])", "parent = parent"),
    m("INIT16-E10 canonicaliseDir_sync enters the directory under its own name as canonical (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "createCanonicalDir(gd, path, parent, id[1], id[2])\n"
         "            return parent", "createCanonicalDir(gd, path, path, id[1], id[2])\n"
         "            return parent"),
    m("INIT16-E11 canonicaliseDir_sync does not enter a directory without a parent (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "createCanonicalDir(gd, path, path, id[1], id[2])\n"
         "            return path", "return path"),
    m("INIT16-E12 canonicaliseDir leaves the lock taken (KILL 'canonicaliseDir_sync': holdsLock)",
      "        PL_UNLOCK(gd, L_OSDIR)\n", "        nothing\n"),
    # ---- initExpand, cleanupExpand, cleanupOs ----
    m("INIT16-F1 initExpand reads no CANONICAL_PATHS (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "cpaths = getenv3(\"CANONICAL_PATHS\")", "cpaths = nothing", targets=T2),
    m("INIT16-F2 initExpand splits at ';' (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "e = findnext(==(UInt8(':')), b, i)", "e = findnext(==(UInt8(';')), b, i)", targets=T2),
    m("INIT16-F3 initExpand keeps the ':' in the element (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "canonicaliseDir(gd, String(b[i:(e - 1)]))", "canonicaliseDir(gd, String(b[i:e]))", targets=T2),
    m("INIT16-F4 initExpand skips a character after the ':' (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "i = e + 1\n", "i = e + 2\n", targets=T2),
    m("INIT16-F5 initExpand reads no CWD (KILL 'initExpand': d5)",
      'for var in ("HOME", "PWD", "CWD")', 'for var in ("HOME", "PWD")', targets=T2),
    m("INIT16-F6 initExpand reads no HOME (KILL 'initExpand': d3)",
      'for var in ("HOME", "PWD", "CWD")', 'for var in ("PWD", "CWD")', targets=T2),
    m("INIT16-F7 initExpand reads no PWD (KILL 'initExpand': d4)",
      'for var in ("HOME", "PWD", "CWD")', 'for var in ("HOME", "CWD")', targets=T2),
    m("INIT16-F8 initExpand does not enter the last element of the list (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "                canonicaliseDir(gd, String(b[i:end]))\n"
         "                break", "                break", targets=T2),
    m("INIT16-F9 cleanupExpand keeps the table (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "    empty!(gd.os_dir_table)\n"
         "    gd.paths_CWDdir = \"\"                                        # PL_changed_cwd()\n", "    gd.paths_CWDdir = \"\"                                        # PL_changed_cwd()\n", targets=T2),
    m("INIT16-F10 cleanupExpand keeps the cached directory (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "    gd.paths_CWDdir = \"\"                                        # PL_changed_cwd()\n", "", targets=T2),
    m("INIT16-F11 cleanupOs does not call cleanupExpand (KILL the matching testsets of test_os_dir_cache.jl and test_init16_swipl.jl)",
      "    gd === nothing || cleanupExpand!(gd)\n", "", targets=T2),
    # ---- setRandom, _PL_Random ----
    m("INIT16-G1 setRandom does not add the thread's number (KILL 'setRandom': setRandom(41) is srandom(42))",
      "    seed += PL_thread_self() % UInt32", "    seed += UInt32(0)"),
    m("INIT16-G2 setRandom adds the thread's number twice (KILL 'setRandom': setRandom(41); the pinned sequence)",
      "    seed += PL_thread_self() % UInt32", "    seed += UInt32(2)"),
    m("INIT16-G3 setRandom ignores the seed it is given (KILL 'setRandom': the pinned sequence)",
      "        seed = seedp\n", "        seed = UInt32(7)\n"),
    m("INIT16-G4 setRandom seeds from the seconds only (KILL 'setRandom': the time-of-day window)",
      "seed = (Int64(tp.sec) + Int64(tp.usec)) % UInt32", "seed = Int64(tp.sec) % UInt32"),
    m("INIT16-G5 setRandom subtracts the microseconds (KILL 'setRandom': the time-of-day window)",
      "seed = (Int64(tp.sec) + Int64(tp.usec)) % UInt32", "seed = (Int64(tp.sec) - Int64(tp.usec)) % UInt32"),
    m("INIT16-G6 _PL_Random does not seed at the first call (KILL 'setRandom': the time-of-day window)",
      "        setRandom(nothing)\n", "        nothing\n"),
    m("INIT16-G7 _PL_Random does not record the seeding (KILL 'setRandom': ld2.os_rand_initialised)",
      "ld.os_rand_initialised = true", "ld.os_rand_initialised = false"),
    m("INIT16-G8 _PL_Random seeds every time (KILL 'setRandom': the pinned sequence)",
      "if !ld.os_rand_initialised", "if true"),
    m("INIT16-G9 _PL_Random's second draw is shifted 16 (KILL 'setRandom': the pinned value)",
      "l ⊻= UInt64(_c_random()) << 15", "l ⊻= UInt64(_c_random()) << 16"),
    m("INIT16-G10 _PL_Random's third draw is shifted 31 (KILL 'setRandom': the pinned value)",
      "l ⊻= UInt64(_c_random()) << 30", "l ⊻= UInt64(_c_random()) << 31"),
    m("INIT16-G11 _PL_Random's fourth draw is shifted 44 (KILL 'setRandom': the pinned value)",
      "l ⊻= UInt64(_c_random()) << 45", "l ⊻= UInt64(_c_random()) << 44"),
    m("INIT16-G12 _PL_Random combines the second draw with or (KILL 'setRandom': the pinned value)",
      "l ⊻= UInt64(_c_random()) << 15", "l |= UInt64(_c_random()) << 15"),
    m("INIT16-G13 _PL_Random keeps no first draw (KILL 'setRandom': the pinned value)",
      "l = UInt64(_c_random())\n", "l = UInt64(0)\n"),
]
