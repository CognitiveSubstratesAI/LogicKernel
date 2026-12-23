# ZIP1 (mapping of pl-zip.c): handoff

Lane clone: ~/code/lk-lane-zip1, branch `wip/zip1-map` (the name `wip/zip1` was taken by another line, worktree ~/code/lk-zip1,
see "Deviations"), base 202366c80 (the lane line; src/pl-zip.jl exists there). EDIT-ONLY: nothing was formatted, checked, run or
pushed. Pin: swipl-devel 18168e629eab, src/pl-zip.c.

## What is written (one step: map_file and unmap_file; b = 2 functions, plus the typedef and the MAP_FAILED macro)

| C name (pin lines) | Julia (src/pl-zip.jl) | test rows (test/core_lang/test_zip1.jl) | mutants (tools/mutants/ZIP1MAP.py) |
|---|---|---|---|
| `mapped_file` typedef (45-52) | `struct mapped_file` (marker at 297) | testset "pins" | MAP_FAILED/field rows below (field order not mutated: see the file header) |
| `MAP_FAILED` macro (1203-1205) | `const MAP_FAILED` (306) | "pins", "libc's five calls", the real failures | ZIP1MAP-MAP_FAILED-not-minus-one |
| `map_file` (1207-1301; POSIX arm 1211-1249) | `map_file(name, api=MAPFILE_LIBC)` (366) | "map_file ... real files", "... real failures", "... injected calls" | open-fd-zero-refused, open-test-inverted, open-other-name, fstat-size-zero-refused, fstat-test-inverted, mmap-length-one-more, end-is-start, end-one-past, descriptor-not-closed, close-only-after-fstat-success, failure-test-inverted, failure-is-null, start-before-open-is-null, end-initial-not-null (EQUIVALENT) |
| `unmap_file` (1303-1320; prototype 54) | `unmap_file(mf, api=MAPFILE_LIBC)` (387) | "unmap_file" (fake), "map_file ... real files" (the region leaves /proc/self/maps) | unmap-test-inverted, unmap-tests-end-not-start, unmap-or-not-and, unmap-length-negated, munmap-does-nothing |

ORIGINAL (no C name, the seam): `MapFileApi` (the five calls as fields: open, fstat, mmap, close, munmap), `MAPFILE_LIBC`, `_mapfile_open`,
`_mapfile_fstat`, `_mapfile_mmap`, `_mapfile_close`, `_mapfile_munmap`, `MAPFILE_O_RDONLY`, `MAPFILE_PROT_READ`, `MAPFILE_MAP_SHARED`. Mutants:
O_RDONLY-is-O_WRONLY, PROT_READ-with-write, MAP_SHARED-neither-shared-nor-private, MAP_SHARED-is-MAP_PRIVATE (EQUIVALENT), mmap-offset-one,
close-does-nothing, fstat-failure-answers-zero, fstat-size-one-more, fstat-status-error-ignored (EQUIVALENT). 29 rows, 2 declared equivalent.

Seam: the kernel has no mmap or file-descriptor layer. Its precedent is `ccall((:name, LIBC), ...)` (src/os/pl-files.jl) and `stat(RawFD(fd))`
(Sfdopen, src/os/pl-stream.jl), so the default `MAPFILE_LIBC` is libc's own five calls (real mapping, not a Julia `read`); the fields let a
test fail each call. The pin's other file functions in pl-zip.c use minizip, not these.

## DIVERGES (all in the file header of src/pl-zip.jl, item 5, and on each definition)
1. Only the POSIX arm of `#ifdef HAVE_MMAP`; the Windows arm (`CreateFileW`, `CreateFileMapping`, `MapViewOfFile`, `hfile`, `hmap`) and
   the arm without mmap are not compiled on Linux/macOS; the `#if SIZEOF_VOIDP < 8` size_t test (1224-1230) is not compiled for the 64-bit kernel.
2. `mapped_file` is an immutable value with `start` and `stop` (C `end` is a keyword); `map_file` answers `nothing` where C answers NULL;
   no malloc failure; `free(mf)` is the garbage collector's (the value stays readable after `unmap_file`).
3. The five system calls are caller-owned callables (`MapFileApi`); `fstat` answers st_size or -1.
4. A name with a NUL byte is an ArgumentError at the ccall (C would read to the NUL).
5. The zipper has no `mapped_file` field in this tree (`zipper` is an empty struct, header DIVERGES 1), so the callers wait: release at
   504-506, the clone's `mapped_file = NULL` at 668, `zip_open_archive` 1340-1345 (still a named refusal). The header comment of pl-zip.jl
   no longer lists map_file/unmap_file as left out and names this.

## Merge neighbourhood
- src/pl-zip.jl: header lines 28-36 (the "left out" list), DIVERGES item 5 (after item 4), and the block between `Sseek_zip_entry`'s
  predecessor `rc_handle` and `# PORT: pl-zip.c zip_open_archive` (lines ~291-395). CONFLICT TO EXPECT: the branches `wip/zip1`,
  `wip/zip1-final`, `wip/zip1-r1b` (worktrees ~/code/lk-zip1, lk-zip1f, lk-zip1r) already carry a different `map_file(file::String)` that
  returns `read(file)` bytes (their DIVERGES 24) and no `unmap_file` function: two definitions of `map_file` with different results
  cannot both land. The dispatcher decides which wins; if the minizip line lands, its `mapped_file` zipper field wants this
  `mapped_file`/`MapFileApi` (a zipper reading `mf.start .. mf.stop`) and `zip_open_archive` becomes the caller at 1340-1345.
- test/static_analysis_manifest.jl: `_manifest_zip_plain` (line ~5247) grew from one row to ten; its caller (line ~6186) is the same.
- tools/mutants/ZIP1.py (77 rows, the zip predicates) is untouched.

## Deviations from the brief (numbered)
1. Branch `wip/zip1` already exists (another zip line, checked out at ~/code/lk-zip1), so the worktree is `wip/zip1-map` off 202366c80.
2. tools/mutants/ZIP1.py already exists at that base (77 mutants of test_zip1_swipl.jl), so this step's battery is tools/mutants/ZIP1MAP.py
   (the step name for `mutants/<STEP>` is ZIP1MAP). test/core_lang/test_zip1.jl is new (no clash with test_zip1_swipl.jl).
3. The commit that adds the mutants file also carries the read-only-when-mapped guards of the test file (they were
   staged together); the next commit corrects the C line numbers cited in comments.

## Owed gates (nothing below was run)
1. fmt (JuliaFormatter Blue, margin 92) over src/pl-zip.jl, test/core_lang/test_zip1.jl, test/static_analysis_manifest.jl. Hand-wrapped
   to 92 where code; the `MapFileApi{O, S, M, C, U}` struct and the `ccall` argument layout are the likeliest to be re-laid.
2. `tools/warm.sh check` (with the Pkg.test-way run).
3. test/core_lang/test_zip1.jl on all three term types (it builds no term; it includes term_under_test.jl as the template does) and
   test/test_type_discipline.jl.
4. `tools/pkgtest_way.sh test/core_lang/test_zip1.jl`, one at a time.
5. Push `mutants/ZIP1MAP` at the WIP SHA once fmt is done; branch-gate; the D-0164 term grep over diff and messages (done by hand on every
   piece: clean); then `gate/<step>` and `mutants/ZIP1MAP` at the SAME SHA.
6. Things the first run may show (written without running): `stat(RawFD(1_000_000))` should raise IOError (EBADF), which `_mapfile_fstat`
   answers -1 for (Base.checkstat); the directory row assumes mmap of a directory fails (ENODEV); the /proc/self/maps and /proc/self/fd rows
   are Linux-only and skip themselves elsewhere (`_nfds()`/`_mapped()` answer `nothing`). If the directory or fd-count row is unstable in
   CI, drop that row, not the fake rows.

## Owed rows (generated, never hand-edited)
- docs/port_inventory.md: four new PORT markers in src/pl-zip.jl (mapped_file, MAP_FAILED, map_file, unmap_file) against src/pl-zip.c;
  regenerate with the inventory tool on the gate branch.
- Cost TSV rows for the new names, from the cost tool, if the gate wants them.
- The architecture.md row for src/pl-zip.jl (line ~966) may mention the mapping.

## Upstream observations (neutral)
- pin 1238: `mf->end = mf->start + buf.st_size` is also computed when mmap returned MAP_FAILED (pointer arithmetic on (void *)-1); harmless, not used.

## Daemon
No daemon used or started by this agent (edit-only). lanes.conf untouched.
