# ORIGINAL: LEFTROWS7D's mutant list — no swipl-devel counterpart.
# tools/mutants/LEFTROWS7D.py — the mutation battery of the pl-os.c canonical directory cache written on wip/lane-leftrows7
# (dafb1f72a, src/os/pl-os.jl): `OS_DIR_TABLE_SIZE`, `_stat_id`, `dir_key`, `lookupCanonicalDir`, `lookupCanonicalDirFromId`,
# `createCanonicalDir`, `deleteCanonicalDir`, `cleanupExpand!`, `verify_entry`, `canonicaliseDir_sync`, `canonicaliseDir`,
# `initExpand!`, the wiring in `canonicalisePath`, and the `initExpand!` call of `setupProlog` (src/pl-setup.jl).
# Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). A separate file from LEFTROWS7.py (dispatcher ruling).
# Format: tools/mutate_drive.py's (as tools/mutants/DICT.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, optional
# `equivalent` (the REASON, file:line).
# NOT RUN YET (written edit-only, 2026-12-08, NOTHING compiled or run): the KILLs are read off the rows of
# test/core_lang/test_os_dir_cache.jl (OD, at the commit that adds this file: the rows it added for these gaps are named in each id).
# Every `old` was counted EXACTLY once in its file at the wip/lane-leftrows7 tip by a python3 -I script (a text count, no Julia).
# RE-FIT any `old` that `tools/warm.sh fmt` rewraps.
# NOT LISTED (each with its reason):
#   * cleanupExpand!'s caller: there is none (the shutdown path is not ported); only OD runs it, directly (mutants D26, D27).
#   * the PL_global_data field `os_dir_table` and the struct `canonical_dir` (src/pl-global.jl): a field type is not a behaviour.
#   * the debug messages upstream prints (MSG_OS_DIR): not ported.
# EQUIVALENT (declared, with the code reason): D25 (the assert only guards an invariant), D40 (name == canonical text means path == d.canonical), D45 (e == 0 only for the root "/"
#   or a one-byte name: the recursion on "" stat-fails and gives the same canonical).
# TARGETS (audit D-0238): every mutant lists every test file that exercises its mutated code (callers read 2026-12-08):
#   * canonicalisePath is reached through AbsoluteFile (src/os/pl-os.jl: PL_FILE_ABSOLUTE of PL_get_file_name has no src caller; the
#     callers are '$absolute_file_name'/2 and '$chdir'/1 (src/os/pl-files.jl:749, :776), PL_cwd (:760 '$cwd'/1, and AbsoluteFile) and
#     cwd_unlocked): test/files/test_lb2b_swipl.jl (its .pl/.out rows t193-t222: `$absolute_file_name`, `$cwd`, `$chdir`; its answers
#     were recorded from swipl) and test/db/test_gd_template.jl (PL_cwd on a copy; copy_global_data copies the new field);
#     test/core_lang/test_os_rows.jl boots a database (setupProlog -> initExpand!).
#   * test/files/test_open_close_swipl.jl calls PL_get_file_name(.., PL_FILE_ABSOLUTE) on a database whose `ld.GD` is unset, so it does
#     not reach the cache: not listed.
#   * the setupProlog wiring (initExpand!) is reached by every file that boots a database; the list is the dir-cache files plus
#     test_boot_messages_swipl.jl (a booted database, as test_os_rows.jl).
# test/test_type_discipline.jl is in every list as DICT.py's.
OD = "test/core_lang/test_os_dir_cache.jl"
L2 = "test/files/test_lb2b_swipl.jl"
GT = "test/db/test_gd_template.jl"
OR = "test/core_lang/test_os_rows.jl"
BM = "test/db/test_boot_messages_swipl.jl"
TT = "test/test_type_discipline.jl"
DC = [OD, L2, GT, TT]
BOOT = [OD, L2, GT, OR, BM, TT]
TARGETS = [*BOOT]   # the baseline's targets (mutate_ci.py plan reads TARGETS): every file a mutant lists
PO = "src/os/pl-os.jl"
PS = "src/pl-setup.jl"
MUTANTS = [
    # ── OS_DIR_TABLE_SIZE, _stat_id, dir_key ──
    dict(id="LRD-D1 dir_key masks with `size - 2`, not `size - 1` (KILL OD dir_key rows: `== hash & 31`; `size` itself indexes bucket 33 at boot: no verdict)", file=PO, targets=DC,
         old="    return Int(k & UInt32(size - 1))\n",
         new="    return Int(k & UInt32(size - 2))\n"),
    dict(id="LRD-D2 dir_key hashes with seed 0 (KILL OD dir_key row over 60 names: `== MurmurHashAligned2(.., MURMUR_SEED) & 31`)", file=PO, targets=DC,
         old="MurmurHashAligned2(codeunits(name), ncodeunits(name), MURMUR_SEED)",
         new="MurmurHashAligned2(codeunits(name), ncodeunits(name), UInt32(0))"),
    dict(id="LRD-D3 dir_key hashes one byte less (KILL OD dir_key row over 60 names)", file=PO, targets=DC,
         old="MurmurHashAligned2(codeunits(name), ncodeunits(name), MURMUR_SEED)",
         new="MurmurHashAligned2(codeunits(name), ncodeunits(name) - 1, MURMUR_SEED)"),
    dict(id="LRD-D4 the table has 16 buckets (KILL OD `OS_DIR_TABLE_SIZE == 32`, `length(table) == 32`)", file=PO, targets=DC,
         old="const OS_DIR_TABLE_SIZE = 32\n",
         new="const OS_DIR_TABLE_SIZE = 16\n"),
    dict(id="LRD-D5 _stat_id lets a NUL name reach stat (KILL OD canonicaliseDir row `\"a\\0b\"`: stat raises, the row passes only when nothing is asked)", file=PO, targets=DC,
         old="    '\\0' in path && return nothing\n",
         new="    false && return nothing\n"),
    dict(id="LRD-D6 _stat_id answers an ids pair for a name that does not exist (KILL OD canonicaliseDir row: `_nentries == 0` for `real/nowhere`)", file=PO, targets=DC,
         old="    return ispath(st) ? (st.device, st.inode) : nothing\n",
         new="    return (st.device, st.inode)\n"),
    dict(id="LRD-D7 _stat_id answers (inode, device) (KILL OD verify_entry row `(e2.device, e2.inode) == (st.device, st.inode)`)", file=PO, targets=DC,
         old="(st.device, st.inode) : nothing",
         new="(st.inode, st.device) : nothing"),
    # ── lookupCanonicalDir, lookupCanonicalDirFromId ──
    dict(id="LRD-D8 lookupCanonicalDir answers nothing on a non-empty table (KILL OD `lookupCanonicalDir(gd, \"/a\") === d1`; `isempty` for `!isempty` made dir_key of size 0 raise at boot: no verdict)", file=PO, targets=DC,
         old="    if !isempty(tab)\n",
         new="    if false\n"),
    dict(id="LRD-D9 lookupCanonicalDir answers the entry of ANOTHER name (KILL OD `lookupCanonicalDir(gd, \"/a\") === d1` and `\"/b\" === nothing`)", file=PO, targets=DC,
         old="cd.name == name && return cd",
         new="cd.name != name && return cd"),
    dict(id="LRD-D10 lookupCanonicalDir reads the next bucket, wrapping at the end (KILL OD `lookupCanonicalDir(gd, \"/a\") === d1`; `+ 2` indexed bucket 33 at boot: no verdict)", file=PO, targets=DC,
         old="        for cd in tab[dir_key(name, length(tab)) + 1]\n",
         new="        for cd in tab[mod(dir_key(name, length(tab)) + 1, length(tab)) + 1]\n"),
    dict(id="LRD-D11 lookupCanonicalDirFromId matches inode OR device (KILL OD `lookupCanonicalDirFromId(gd, 7, 8) === nothing`)", file=PO, targets=DC,
         old="dn.inode == inode && dn.device == device && return dn",
         new="(dn.inode == inode || dn.device == device) && return dn"),
    dict(id="LRD-D12 lookupCanonicalDirFromId swaps device and inode (KILL OD `lookupCanonicalDirFromId(gd, 7, 9) === d1`)", file=PO, targets=DC,
         old="dn.inode == inode && dn.device == device && return dn",
         new="dn.inode == device && dn.device == inode && return dn"),
    dict(id="LRD-D13 lookupCanonicalDirFromId ignores the device (KILL OD `lookupCanonicalDirFromId(gd, 8, 9) === nothing`)", file=PO, targets=DC,
         old="dn.inode == inode && dn.device == device && return dn",
         new="dn.inode == inode && return dn"),
    dict(id="LRD-D14 lookupCanonicalDirFromId walks the buckets last to first (KILL OD dhi/dlo row: the lower bucket wins)", file=PO, targets=DC,
         old="    for bucket in gd.os_dir_table\n",
         new="    for bucket in Iterators.reverse(gd.os_dir_table)\n"),
    dict(id="LRD-D15 lookupCanonicalDirFromId walks a chain oldest first (KILL OD chain row: `FromId(1, 5) === dc`, the newest)", file=PO, targets=DC,
         old="        for dn in bucket\n",
         new="        for dn in Iterators.reverse(bucket)\n"),
    # ── createCanonicalDir ──
    dict(id="LRD-D16 the first entry makes 31 buckets (KILL OD `length(gd.os_dir_table) == 32`)", file=PO, targets=DC,
         old="        for _ in 1:OS_DIR_TABLE_SIZE\n",
         new="        for _ in 1:(OS_DIR_TABLE_SIZE - 1)\n"),
    # LRD-D17 (createCanonicalDir never makes the table) REMOVED as NO VERDICT (dir_key of size 0 raises at boot) and dominated by LRD-D16 and
    # LRD-D4, the other mutants of the table's creation site (the number of buckets: KILL OD `length(gd.os_dir_table) == 32`).
    dict(id="LRD-D18 createCanonicalDir appends to the chain (KILL OD chain row: `bucket[1] === dc`)", file=PO, targets=DC,
         old="    pushfirst!(tab[dir_key(name, length(tab)) + 1], cd)\n",
         new="    push!(tab[dir_key(name, length(tab)) + 1], cd)\n"),
    dict(id="LRD-D19 createCanonicalDir keys the entry by its canonical name (KILL OD chain row: the canonical name `cb` is in another bucket, `length(bucket) == 3`)", file=PO, targets=DC,
         old="    pushfirst!(tab[dir_key(name, length(tab)) + 1], cd)\n",
         new="    pushfirst!(tab[dir_key(canonical, length(tab)) + 1], cd)\n"),
    dict(id="LRD-D20 createCanonicalDir stores (inode, device) (KILL OD `lookupCanonicalDirFromId(gd, 7, 9) === d1`)", file=PO, targets=DC,
         old="    cd = canonical_dir(name, canonical, device, inode)\n",
         new="    cd = canonical_dir(name, canonical, inode, device)\n"),
    dict(id="LRD-D21 createCanonicalDir swaps the name and the canonical name (KILL OD `e.canonical == b/real/sub` of the canonicaliseDir row)", file=PO, targets=DC,
         old="    cd = canonical_dir(name, canonical, device, inode)\n",
         new="    cd = canonical_dir(canonical, name, device, inode)\n"),
    # ── deleteCanonicalDir, cleanupExpand! ──
    dict(id="LRD-D22 deleteCanonicalDir looks in the bucket of the canonical name (KILL OD chain row: the entry `db` is not in the bucket of `cb`, the @assert raises)", file=PO, targets=DC,
         old="    bucket = tab[dir_key(d.name, length(tab)) + 1]\n",
         new="    bucket = tab[dir_key(d.canonical, length(tab)) + 1]\n"),
    dict(id="LRD-D23 deleteCanonicalDir removes the head of the chain (KILL OD chain row: the delete from the middle leaves `dc`, `da`)", file=PO, targets=DC,
         old="    deleteat!(bucket, i)\n",
         new="    deleteat!(bucket, 1)\n"),
    dict(id="LRD-D24 deleteCanonicalDir removes nothing (KILL OD chain row `length(bucket) == 2` and the verify_entry gone row)", file=PO, targets=DC,
         old="    deleteat!(bucket, i)\n",
         new="    nothing\n"),
    dict(id="LRD-D25 deleteCanonicalDir without its assertion", file=PO, targets=DC,
         old="    @assert i !== nothing \"deleteCanonicalDir: the entry is not in its bucket\"\n",
         new="",
         equivalent="src/os/pl-os.jl:110-112 the assertion (upstream's assert(cd), pl-os.c:1236) only guards the invariant that an entry made by createCanonicalDir is in its bucket; without it `deleteat!(bucket, nothing)` raises in the same place"),
    dict(id="LRD-D26 cleanupExpand! keeps the table (KILL OD cleanupExpand! row: `isempty(gd.os_dir_table)`)", file=PO, targets=DC,
         old="    empty!(gd.os_dir_table)\n",
         new="    nothing\n"),
    dict(id="LRD-D27 cleanupExpand! keeps the cached working directory (KILL OD cleanupExpand! row: `paths_CWDdir == \"\"`)", file=PO, targets=DC,
         old="    gd.paths_CWDdir = \"\"                                        # PL_changed_cwd()\n",
         new="    nothing                                                     # PL_changed_cwd()\n"),
    # ── verify_entry ──
    dict(id="LRD-D28 verify_entry asks the NAME's directory, not the canonical one (KILL OD verify_entry row: the entry `d/x` -> `d` is updated, not dropped)", file=PO, targets=DC,
         old="    id = _stat_id(d.canonical)\n",
         new="    id = _stat_id(d.name)\n"),
    dict(id="LRD-D29 verify_entry keeps the old inode (KILL OD verify_entry row `(e2.device, e2.inode) == (st.device, st.inode)`)", file=PO, targets=DC,
         old="        d.inode = id[2]",
         new="        d.inode = d.inode"),
    dict(id="LRD-D30 verify_entry updates when the ids differ in BOTH (|| for &&)", file=PO, targets=DC,
         old="        if d.inode == id[2] && d.device == id[1]\n",
         new="        if d.inode == id[2] || d.device == id[1]\n"),    # NOT equivalent: caught by OD canonicalisePath, a re-pointed link (test_os_dir_cache.jl:122), battery STACK-LANES1 run 48329978786
    dict(id="LRD-D31 verify_entry keeps the old device (KILL OD verify_entry row `(e2.device, e2.inode) == (st.device, st.inode)`)", file=PO, targets=DC,
         old="        d.device = id[1]\n",
         new="        d.device = d.device\n"),
    dict(id="LRD-D32 verify_entry answers false for a changed id (KILL OD verify_entry row `verify_entry(gd, e2) === true`, and sequence 4)", file=PO, targets=DC,
         old="        d.device = id[1]\n        return true\n",
         new="        d.device = id[1]\n        return false\n"),
    dict(id="LRD-D33 verify_entry does not delete the entry of a directory that is gone (KILL OD verify_entry row: `lookupCanonicalDir(gd, gone) === nothing`, `_nentries == n - 1`)", file=PO, targets=DC,
         old="    deleteCanonicalDir(gd, d)                                   # no longer exists\n",
         new="                                                                # no longer exists\n"),
    dict(id="LRD-D34 verify_entry answers true for a directory that is gone (KILL OD verify_entry row `verify_entry(gd, e3) === false`, the stale-entry row)", file=PO, targets=DC,
         old="    deleteCanonicalDir(gd, d)                                   # no longer exists\n    return false\n",
         new="    deleteCanonicalDir(gd, d)                                   # no longer exists\n    return true\n"),
    # ── canonicaliseDir_sync ──
    dict(id="LRD-D35 canonicaliseDir_sync trusts an entry found BY NAME (KILL OD stale-entry row: `canonicaliseDir_sync(gd, x) == x`; sequence 3 does not reach it)", file=PO, targets=DC,
         old="    d = lookupCanonicalDir(gd, path)\n    if d !== nothing && verify_entry(gd, d)\n",
         new="    d = lookupCanonicalDir(gd, path)\n    if d !== nothing\n"),
    dict(id="LRD-D36 canonicaliseDir_sync trusts an entry found BY ID (KILL OD stale-entry row `canonicaliseDir_sync(gd2, x) == x`, sequence 3 `real/sub/x`)", file=PO, targets=DC,
         old="        if d !== nothing && verify_entry(gd, d)\n",
         new="        if d !== nothing\n"),
    dict(id="LRD-D37 canonicaliseDir_sync answers the path as written for an entry found by name (KILL OD canonicaliseDir row: `canonicaliseDir(b/link/sub)` by name == b/real/sub)", file=PO, targets=DC,
         old="        return d.name != d.canonical ? d.canonical : path\n",
         new="        return path\n"),
    dict(id="LRD-D38 canonicaliseDir_sync answers the path as written for an entry found by id (KILL OD canonicaliseDir row `canonicaliseDir(b/link) == b/real`, sequence 1 `link2/sub/x`)", file=PO, targets=DC,
         old="return d.canonical",
         new="return path"),
    dict(id="LRD-D39 canonicaliseDir_sync starts the scan at the first byte, so the parent is always the root (KILL OD canonicaliseDir rows through a link: `canonicaliseDir(b/link) == b/real`, sequence 1 `link2/sub/x`; `e = length(b)` raised BoundsError at boot: no verdict)", file=PO, targets=DC,
         old="        e = length(b) - 1\n        while b[e + 1]",
         new="        e = min(length(b) - 1, 1)\n        while b[e + 1]"),
    dict(id="LRD-D40 canonicaliseDir_sync answers the canonical name even when it is the name", file=PO, targets=DC,
         old="        return d.name != d.canonical ? d.canonical : path\n",
         new="        return d.canonical\n",
         equivalent="src/os/pl-os.jl:158-160 the entry was found by NAME, so path == d.name; when d.name == d.canonical the answer `path` is `d.canonical` (upstream's pl-os.c:1311 compares the pointers, which only skips a strcpy of the same text)"),
    dict(id="LRD-D41 canonicaliseDir_sync stops the scan for `/` one byte early (KILL OD canonicaliseDir row: `lookupCanonicalDir(gd, \"/\") !== nothing`, no root entry from `/tmp`)", file=PO, targets=DC,
         old="    while b[e + 1] != UInt8('/') && e > 1\n",
         new="    while b[e + 1] != UInt8('/') && e > 2\n"),
    dict(id="LRD-D42 canonicaliseDir_sync scans for `/` down to the first byte (KILL OD canonicaliseDir row: `/tmp` makes no root entry, `lookupCanonicalDir(gd, \"/\") !== nothing`)", file=PO, targets=DC,
         old="    while b[e + 1] != UInt8('/') && e > 1\n",
         new="    while b[e + 1] != UInt8('/') && e > 0\n"),
    dict(id="LRD-D43 canonicaliseDir_sync takes the parent branch for e == 0 too", file=PO, targets=DC,
         old="        if e > 0\n            parent = canonicaliseDir_sync",
         new="        if e >= 0\n            parent = canonicaliseDir_sync",
         equivalent="src/os/pl-os.jl:173-181 e == 0 only for \"/\" or a one-byte name: the recursion on the empty name stat-fails (_stat_id of \"\" is nothing) and returns \"\", so parent is path again and the entry is (path, path, ids) as the else branch makes it"),
    dict(id="LRD-D44 canonicaliseDir_sync takes the parent branch only from e == 2 (KILL OD canonicaliseDir row: the `/tmp` entry is made by the else branch, no root entry)", file=PO, targets=DC,
         old="        if e > 0\n            parent = canonicaliseDir_sync",
         new="        if e > 1\n            parent = canonicaliseDir_sync"),
    dict(id="LRD-D45 canonicaliseDir_sync does not canonicalise the parent (KILL OD canonicaliseDir row `canonicaliseDir(b/link/sub) == b/real/sub`, the `link/sub/x` rows)", file=PO, targets=DC,
         old="            parent = canonicaliseDir_sync(gd, String(b[1:e]))\n",
         new="            parent = String(b[1:e])\n"),
    dict(id="LRD-D46 canonicaliseDir_sync drops the last component (KILL OD canonicaliseDir rows, every canonicalisePath row)", file=PO, targets=DC,
         old="            parent = parent * String(b[(e + 1):end])\n",
         new="            parent = parent\n"),
    dict(id="LRD-D47 canonicaliseDir_sync remembers the path as its own canonical name (KILL OD canonicaliseDir row `e.canonical == b/real/sub`)", file=PO, targets=DC,
         old="            createCanonicalDir(gd, path, parent, id[1], id[2])\n",
         new="            createCanonicalDir(gd, path, path, id[1], id[2])\n"),
    dict(id="LRD-D48 canonicaliseDir_sync remembers (inode, device) of a directory with a parent (KILL OD canonicaliseDir row: `(e.device, e.inode) == stat(b/real)`)", file=PO, targets=DC,
         old="            createCanonicalDir(gd, path, parent, id[1], id[2])\n",
         new="            createCanonicalDir(gd, path, parent, id[2], id[1])\n"),
    dict(id="LRD-D49 canonicaliseDir_sync remembers (inode, device) of the root (KILL OD canonicaliseDir row: `(er.device, er.inode) == stat(\"/\")`)", file=PO, targets=DC,
         old="            createCanonicalDir(gd, path, path, id[1], id[2])\n",
         new="            createCanonicalDir(gd, path, path, id[2], id[1])\n"),
    # ── canonicaliseDir (the lock) ──
    dict(id="LRD-D50 canonicaliseDir takes no L_OSDIR at all, neither lock nor unlock (KILL OD canonicaliseDir row `m.count == c0 + 1`; only the lock dropped: the unlock asserts at boot, no verdict)", file=PO, targets=DC,
         old="    PL_LOCK(gd, L_OSDIR)\n    try\n        return canonicaliseDir_sync(gd, path)\n    finally\n        PL_UNLOCK(gd, L_OSDIR)\n    end\n",
         new="    return canonicaliseDir_sync(gd, path)\n"),
    # LRD-D51 (canonicaliseDir does not release L_OSDIR) REMOVED as NO VERDICT (the next canonicaliseDir at boot finds L_OSDIR locked by
    # this task) and dominated by LRD-D50, the other mutant of the same lock pair (the lock dropped whole).
    # ── initExpand! ──
    dict(id="LRD-D52 initExpand! keeps the cached working directory (KILL OD initExpand! row: `paths_CWDdir == \"\"` after \"/stale/\")", file=PO, targets=BOOT,
         old="    gd.paths_CWDdir = \"\"\n    cpaths = getenv3(\"CANONICAL_PATHS\")\n",
         new="    cpaths = getenv3(\"CANONICAL_PATHS\")\n"),
    dict(id="LRD-D53 initExpand! skips a byte after each colon (KILL OD initExpand! row: the second CANONICAL_PATHS element `b/link/sub` is not in the table)", file=PO, targets=BOOT,
         old="                i = e + 1\n",
         new="                i = e + 2\n"),
    dict(id="LRD-D54 initExpand! cuts a byte off each element before a colon (KILL OD initExpand! row: `b/link/sub` is not in the table)", file=PO, targets=BOOT,
         old="canonicaliseDir(gd, String(b[i:(e - 1)]))",
         new="canonicaliseDir(gd, String(b[i:(e - 2)]))"),
    dict(id="LRD-D55 initExpand! ignores the last CANONICAL_PATHS element (KILL OD no-colon row: `b/real/other` is in the table)", file=PO, targets=BOOT,
         old="                canonicaliseDir(gd, String(b[i:end]))\n",
         new="                nothing\n"),
    dict(id="LRD-D56 initExpand! ignores CWD (KILL OD initExpand! row: the CWD pass of the loop over the variables)", file=PO, targets=BOOT,
         old="    for var in (\"HOME\", \"PWD\", \"CWD\")\n",
         new="    for var in (\"HOME\", \"PWD\")\n"),
    dict(id="LRD-D57 initExpand! ignores PWD (KILL OD initExpand! row: the PWD pass)", file=PO, targets=BOOT,
         old="    for var in (\"HOME\", \"PWD\", \"CWD\")\n",
         new="    for var in (\"HOME\", \"CWD\")\n"),
    dict(id="LRD-D58 initExpand! ignores HOME (KILL OD initExpand! row, the HOME pass, and the setupProlog row)", file=PO, targets=BOOT,
         old="    for var in (\"HOME\", \"PWD\", \"CWD\")\n",
         new="    for var in (\"PWD\", \"CWD\")\n"),
    dict(id="LRD-D59 setupProlog does not call initExpand! (KILL OD setupProlog row: HOME is not in the table of a new database)", file=PS, targets=BOOT,
         old="    initExpand!(gd) ",
         new="    nothing ",
         ),
    # ── canonicalisePath ──
    dict(id="LRD-D60 canonicalisePath resolves the directory part even with no database (KILL OD: `gd === nothing` row, `canonicalisePath(ld, b/real/sub/x) == b/real/sub/x`)", file=PO, targets=DC,
         old="    if gd !== nothing && !isempty(p)",
         new="    if gd === nothing && !isempty(p)"),
    dict(id="LRD-D61 canonicalisePath scans the empty name (KILL OD `canonicalisePath(ld, \"\") == \"\"`: BoundsError)", file=PO, targets=DC,
         old="    if gd !== nothing && !isempty(p)",
         new="    if gd !== nothing"),
    dict(id="LRD-D62 canonicalisePath stops the scan one byte early (KILL OD row `canonicalisePath(ld, \"/lk_nowhere_ab\")`: `_nentries == 0`)", file=PO, targets=DC,
         old="        while bytes[e + 1] != UInt8('/') && e > 0\n",
         new="        while bytes[e + 1] != UInt8('/') && e > 1\n"),
    dict(id="LRD-D63 canonicalisePath asks about the directory with its closing slash (KILL OD canonicalisePath rows: `B/link/sub/x`)", file=PO, targets=DC,
         old="        dirname = canonicaliseDir(gd, String(bytes[1:e]))\n",
         new="        dirname = canonicaliseDir(gd, String(bytes[1:(e + 1)]))\n"),
    dict(id="LRD-D64 canonicalisePath drops the last component (KILL OD canonicalisePath rows, test_lb2b_swipl.jl `$absolute_file_name` rows)", file=PO, targets=DC,
         old="        p = dirname * String(bytes[(e + 1):end])\n",
         new="        p = dirname\n"),
    dict(id="LRD-D65 canonicalisePath asks the cache without the lock (KILL OD row: `m.count == c0 + 1` after canonicalisePath)", file=PO, targets=DC,
         old="        dirname = canonicaliseDir(gd, String(bytes[1:e]))\n",
         new="        dirname = canonicaliseDir_sync(gd, String(bytes[1:e]))\n"),
]
