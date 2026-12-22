# S13AQ handoff: zip_file_info_/3 and zip_clone/2 (pl-zip.c 1143-1175, 640-672)

State: edit-only, NOTHING RUN (no Julia, no warm.sh, no fmt, no check). Branch wip/s13aq over wip/s13ap ba8ffb09c. The agent hit the context cap after the two code pieces:
tests, mutants and the ZIP1 cleanup are NOT written. The next agent is a new one.

## Committed
1. dea4f5a6e ADDED zip_file_info_/3: `pl_zip_file_info3_va` (pl-zip.c 1143-1175) = get_zipper; no reader -> `PL_warningX("Not open for reading")`, false;
   `unzGetCurrentFileInfo64` over zero-filled buffers (name PATH_MAX+1, extra 1025, comment 1025); `unzGetOffset64`; name `PL_unify_chars(PL_ATOM|REP_UTF8)` of the bytes up to the first NUL;
   then the NEW ORIGINAL helper `_unify_zip_info6(ld, t, csize, usize, extra, comment, time, offset)` (PL_unify_term order: functor info/6, then the six arguments; extra = atom, comment = string,
   time = `zget_time(info)` float, sizes and offset int64). The zipper is NOT acquired (no state move). A file header line "S13AQ" is added.

## UNCOMMITTED in the working tree (src/pl-zip.jl), stage and commit FIRST (`ADDED: zip_clone/2 ...`)
- `pl_zip_clone2_va` is the body of pl-zip.c 640-672: get_zipper; `z.reader === nothing || z.input_type != ZIP_MEMORY` -> `PL_permission_error(ld, "clone", "zipper", A1)`; else
  `clone = typeof(z)(z.path, UInt64(0), 0, z.writer, z.reader, z.input, z.input_type, z.state, z.flags, 0, 0, z.mapped_file)`; `clone.reader = unzClone(clone.reader)`; `clone.mapped_file = nothing`;
  `unify_zipper(ld, A2, clone)` (3-argument form: gives the clone its own number). A header note "S13AQ: zip_clone/2" is above the file_info one.
- A SMALL EDIT that did not get applied (the cap hook blocked it): in the file header, DIVERGES 1 of src/pl-zip.jl (~lines 53-54) still reads "and so does the code after a successful
  `get_zipper` where it needs a part of minizip still without code"; replace by "(since S13AQ no predicate stops after a successful `get_zipper`)". Check with `git diff` that the clone code is there.
- Scan every added line with the banned-wording script (python3 -I) before the commit; the two commits so far scan clean.

## NOT DONE (all of it)
1. Rows in test/core_lang/test_zip1_swipl.pl (and the .jl): remove kz0 and kz5 (refusal rows) and the testset "a zipper handed to zip_clone, zip_file_info_ is refused" (`_zp_names("kz")` becomes empty; the
   `_zp_is`, `_zp_is_full`, `refusal_of` helpers may stay if used elsewhere, else drop). New kernel-only rows, expected values from swipl 10.1.20 (queried, a scratch file with the .pl's helpers):
   - helpers: `mkzip3` (a.txt store time(1700000000) extra("xyz") comment("hello") bytes AB; b.txt level(9) time(1800000000) comment("h\u00e9llo") 50 bytes of 66; c.txt zip64(true) 1 byte, time option for
     determinism), `rzip3`, and a hand-made archive writer `hz(File, NameCodes, ExtraCodes, CommentCodes, DataCodes)` (one stored entry; local header 30+name, central header 46+name+extra+comment, end record 22;
     DOS date 20687 = 2020-06-15, time 0). The extra field MUST be well formed (id 2 bytes, size 2 bytes, data): `abc` as extra makes unz64local_GetCurrentFileInfoInternal fail and the predicate FAIL in swipl (queried).
   - swipl 10.1.20's answers (queried): a.txt -> info(2,2,'',"hello",1.7e9,139); b.txt -> info(6,50,'',"héllo",1.8e9,195); c.txt -> info(3,1,'',"",<now>,252); offsets are central-directory positions
     (139 = the `cdir/2` of the kg rows; the differences 56 and 57 = 46 + name 5 + comment 5 / 6); `extra("xyz")` of the WRITER never reaches the central directory (extra = ''); after `zipper_goto(Z,next)` past
     the end (fails) the info is still the LAST entry; no goto before: the FIRST entry; a writer zipper -> warning "Not open for reading" on stderr and FAILURE (swipl 10.1.20 with debug_on_error false;
     `err/2` answers `failed`); a closed zipper the same; hand-made extra [97,98,1,0,65] -> 'ab\u0001' (codes [97,98,1]), comment `cm` -> "cm"; extra [195,169,2,0,66,66] -> 'é\u0002'; UTF-8 name
     [195,164,46,116,120,116] -> 'ä.txt' (length 5); DOS date 2020-06-15 00:00:00 -> `stamp_date_time(T, date(2020,6,15,0,0,0.0,_,_,_), local)`.
     DO NOT pin: an extra field with no NUL (the C reads uninitialised stack after it: a sampled run showed `xéyAB`, the bytes of an earlier call), a comment or extra of 1024 bytes or more, a name of PATH_MAX or more.
   - suggested rows ki0..: writer (warning, failed); entry 1 without goto (name, sizes, extra, comment, float time, offset = cdir O); entry 2 after next; the three names/usize list; offsets minus cdir = [0,56,113];
     past the end; closed zipper; A2 bound (match yes, mismatch no, string "a.txt" no); A3 partly bound (info(2,2,_,_,_,_) yes, info(3,_,_,_,_,_) no); with an entry open (goto first, open_current): works, and afterwards
     `zipper_open_current` without goto is still permission_error (no zacquire); types r(atom,atom,string,float,integer); the hand-made extra, comment, UTF-8 name, date rows. Avoid floats in an answer (the harness's
     `enc` of a float is Julia's `1.7e9`, swipl's `1700000000.0`): compare with `=:=` and answer yes/no.
   - clone rows kn0..: writer zipper, reader over a stream, closed zipper -> `permission_error(clone, zipper, blob(zipper))` (swipl: queried the same way: query them). The SUCCESS path needs a ZIP_MEMORY zipper, which no
     Prolog goal makes (swipl: `'$rc_handle'(H), zip_clone(H, C)` succeeds with a distinct zipper blob): a .jl-only testset over a hand-built zipper: bytes of a 3-entry stored archive made by a small Julia helper,
     `z = LK.zipper{LK.PL_local_data{_TL}}("mem", UInt64(0), 0)`, `z.reader = LK.unzOpen2_64(LK.ZMemStream(bytes), LK.ZMemSource())`, `z.input = ZMemStream(bytes)`, `z.input_type = LK.ZIP_MEMORY`,
     `LK.unify_zipper(ld, a, z)`, `LK.pl_zip_clone2_va(ld, a, 2, ctx)`; check: clone !== z, clone.reader !== z.reader, a distinct blob (serial differs), owner 0, lock_count 0, path equal, mapped_file === nothing,
     state and flags copied, and that `zipper_goto next` on the clone leaves z's current entry alone (zip_file_info_ of each).
2. tools/mutants/ZIP1H.py in the style of ZIP1G.py (TARGETS: test_zip1_swipl.jl, test_zip1.jl, test_zipb_blob.jl, test_firstboot_swipl.jl, D-0238): rows for file_info (the reader test, buffer sizes, A2 unify dropped,
   each of the six info arguments swapped, the `reinterpret` casts, offset taken from the wrong call, `zget_time` replaced, extra/comment `_zip_cstr` dropped, UTF8 flag dropped from PL_ATOM|REP_UTF8) and clone
   (`z.reader === nothing ||` dropped, ZIP_MEMORY test inverted, `UInt64(0)` symbol kept as z.symbol, serial kept, owner/lock_count not reset, unzClone dropped, mapped_file kept). Each `old` occurs EXACTLY ONCE
   (python3 -I count), old != new, ids unique, py_compile; KILL text names rows.
3. ZIP1*.py cleanup: the rows of ZIP1.py whose `old` is the zip_clone / zip_file_info_ refusal bodies vanished with the code: ZIP1-G-zip_clone ..., ZIP1-G-zip_file_info_ ... (lines ~39-44), ZIP1-U-zip_clone,
   ZIP1-U-zip_file_info_ (~96-101); run a python3 -I script counting `old` of EVERY row of every ZIP1*.py in src/pl-zip.jl first and last; remove the rows with 0; state the counts in the commit message.
   The rows `ZIP1-T-zip_clone arity` and `ZIP1-T-zip_file_info_ arity` (PL_extension rows) stay.
4. evidence: the final handoff (this file) must list ported/tests/mutants/NOT RUN/per-file runs owed.

## Remaining refusals of src/pl-zip.jl (NotPortedError), in file order
1. `zip_open_archive(ld, file, flags)` (pl-zip.c `zip_open_archive`, the file reader: `map_file` + `unzOpen2_64` over `zmem_functions`, or `unzOpen2_64(path, &zfile_functions)`; RC_* flags): refusal ~line 1100.
2. `zip_open_archive_mem(ld, ...)` (pl-zip.c: a zipper over a memory region, `ZIP_MEMORY`): ~line 1115.
3. `SopenZIP(...)` (pl-zip.c: a stream on an archive entry by name, `rc_open`-style): ~line 1135.
All three are the entry points of the resource database. `zip_file_info_` and `zip_clone` were the last two predicates behind a refusal.

## What a faithful `$rc_handle` needs (DIVERGES 3 today: the predicate fails)
`'$rc_handle'(H)` unifies H with `GD->resources.DB`'s zipper (blob) if it is non-NULL. A faithful port needs: (a) a resource database in the global data (`gd.resources.DB`: the zipper of the executable's
archive, a field of `PL_global_data`), (b) `rc_open_archive` (pl-init.c) / `zip_open_archive` (above, with RC_RDONLY and the executable's path: for swipl 10.1.20 the boot archive is a ZIP_MEMORY zipper; `zip_clone`
works on it), (c) `SopenZIP` for `rc_open`/`open_resource` and the pl-rc.c style predicates (`$rc_open`), (d) a kernel boot archive to open. With `zip_open_archive` and `zip_open_archive_mem` written, (a)+(b) are
small (a field, a call at boot, none when no state file is given); (c) is a `ZipEntry` stream by name (`zipper_goto(file(Name))` + the entry stream already written); (d) is the real gap: the kernel has no boot
archive, so `'$rc_handle'` stays failing until `qsave_program`'s output is read by the kernel. Not written here.

## New helper functions (static-analysis manifest rows owed)
`_unify_zip_info6(ld, t, csize, usize, extra, comment, time, offset)` in src/pl-zip.jl (new, ORIGINAL). `pl_zip_file_info3_va` and `pl_zip_clone2_va` are in `_manifest_zip` already (test/static_analysis_manifest.jl:6109);
the clone body builds `typeof(z)(...)` with 12 positional fields (a JET row may report a dynamic constructor call on the union field types).

## Doubts
- `PL_warningX` for PL_warning (prints and fails without a debugger?). The zero-filled extra buffer vs the C's uninitialised stack (see above). `typeof(z)(...)` 12-field constructor: first run owed.
- `PATH_MAX` is defined in src/os/pl-files.jl; check it is visible in src/pl-zip.jl's include order (used only inside a function body, so a runtime lookup).
- Blue style unchecked (run `tools/warm.sh fmt` after the next Julia lane step).

## Per-file runs owed (all three term types), then the gates
test/core_lang/test_zip1_swipl.jl (after the row edits), test_zip1.jl, test_zipb_blob.jl, test_firstboot_swipl.jl, test/test_type_discipline.jl, `tools/pkgtest_way.sh` on test_zip1_swipl.jl; fmt; check.

## S13AR: done / NOT RUN (edit-only, branch wip/s13ar over 677b577ee)
Commits: 4941f8e75 TEST (kz0, kz5 and the "is refused" testset replaced by ki0-ki15, kn0-kn3, the hand-built ZIP_MEMORY clone testset; DIVERGES 1 of the src/pl-zip.jl header edited),
2f9605d59 TEST (ki16, ki17), 2403a4103 ADDED tools/mutants/ZIP1H.py (54 rows, one marked equivalent), 249563b41 CLEANUP (ZIP1.py: 4 rows dropped; ZIP1G-10, ZIP1G-19: old text made unique).
DONE: rows ki0-ki17 and kn0-kn3 in test_zip1_swipl.pl (every expected value queried from swipl 10.1.20 with the .pl's own rows loaded; list answers avoided: l/3 and r/N compounds, atoms for the
extra and name); the .jl expectations (counts checked with python3 -I: 18 ki, 4 kn, names lists in the testsets); `refusal_of` and `_zp_is_full` dropped (their only user was the kz testset), `_zp_is` stays
(the three Julia-level refusals at the end of the file); a state testset for zip_file_info_/3 (no zacquire: ki1, ki9 idle, ki2 scan, ki4 idle); the .jl-only clone testset (`_zp_memzip` builds a
3-entry stored archive; the clone is checked field by field, its blob and number, owner 0, lock_count 0, mapped_file nothing, own reader: `next` on the clone leaves z at a.txt; a ZIP_FILE zipper and a
ZIP_MEMORY zipper with no reader are refused with the exception pending).
Counts of `old` per row over every tools/mutants/ZIP1*.py: first 885 rows, 6 not exactly once; last 881 rows, all exactly once.
NOT RUN: Julia, warm.sh, fmt, check, the per-file runs, the Pkg.test-way run, the mutants. Owed (all three term types): test_zip1_swipl.jl, test_zip1.jl, test_zipb_blob.jl, test_firstboot_swipl.jl,
test/test_type_discipline.jl, tools/pkgtest_way.sh on test_zip1_swipl.jl; fmt; check; the manifest rows for `_unify_zip_info6`.
FIRST THINGS TO READ if a testset fails: the compressed sizes of b.txt (6) and c.txt (3) in ki2-ki4/ki7/ki16 (the kernel's deflate against zlib's); ki14 (`stamp_date_time` of the DOS date, local zone);
ki17 (the kernel's minizip must refuse the extra field whose size reads into the comment); the 12-field `typeof(z)(...)` constructor of the clone; `LK.PL_exception(ld, 0)` in the clone testset
(qid 0, as test_arith_limits_swipl.jl uses it); `_zp_cur_name` passes a 0-length-safe buffer set to unzGetCurrentFileInfo64.
Doubts: the writer-less rows (ki0, ki5) print the warning on stderr in swipl and in the kernel (not compared). ki2 uses `first` then `next` (a `next` alone is not a row).
