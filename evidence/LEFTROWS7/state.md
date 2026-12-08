# LEFTROWS7 state (lane leftrows7, branch wip/lane-leftrows7, base ec694e9b4; edit-only, NOTHING RUN)

Pin 18168e62. Rows from ~/backups/lk-reports/progress_main/PORT_QUEUE.md. Forced hand-back at ~150k context.

## Done (commits on wip/lane-leftrows7)
- pl-flag.c (4 rows: cleanupFlags, freeFlagValue, initFlags, freeFlagSymbol): SKIPPED all, no edit. Reasons (already in the
  file header of src/pl-flag.jl): initFlags/cleanupFlags = the table is made empty by the database constructor
  (src/pl-setup.jl) and dies with it; freeFlagSymbol/freeFlagValue = PL_unregister_atom of an atom value, no atom GC.
- pl-gvar.c (4 rows): de576c41e ADDED destroyGlobalVars!, free_nb_linkval_name!, free_nb_linkval_value!, free_nb_linkval_symbol!
  (src/pl-gvar.jl; pl_nb_delete1_va now calls free_nb_linkval_value!, behaviour unchanged; manifest rows).
  885db2902 TEST test/core_lang/test_gvar_destroy.jl (term-generic, NOT RUN).
- pl-ressymbol.c (4 rows): fe3f5fcc1 ADDED _PL_atoms (+ const special_atoms), blob_write_reserved_symbol, new_reserved_symbol,
  textToReservedSymbol (src/pl-ressymbol.jl; pl-inline.jl _atom_word! calls new_reserved_symbol, behaviour unchanged; manifest rows).
  82c0215c6 TEST test/core_lang/test_ressymbol_rows.jl (NOT RUN; swipl 10.1.20 checked: write([]) = [], [] == '[]' fails, atom([]) false).

## pl-error.c (11 rows): DONE by the second agent (nothing run)
- eaf6a796e ADDED src/pl-error.jl: PL_get_char_ex, pl_get_uint64, PL_get_uint64_ex, PL_get_arg_ex (n::Int, PL_put_integer; DIVERGES says
  PL_put_uint64 is not on this base), PL_get_module_ex, PL_representation_error, PL_existence_error, PL_permission_error,
  evaluation_error (PL_error(ld, id)'s evaluation branch calls it), printMessagev (the big function, renamed) + thin printMessage wrapper
  with its own marker (callers unchanged). Manifest rows added (test/static_analysis_manifest.jl, after PL_get_pointer_ex, and printMessagev).
- cf9044427 TEST test/core_lang/test_error_rows.jl (term-generic, NOT RUN; swipl 10.1.20 checked for char_type/2, '$set_source_module'/1).
- SKIPPED: API_STUB (class D): macro that makes the public non-LD entry of each _ex function; the Julia functions have no GET_LD split.
- NOT changed: the inline callers of the three new error functions (pl-fli.jl:1535, pl-locale.jl:364/743, pl-text.jl:481, pl-pro.jl:279,
  pl-fli.jl:638, `_PL_permission_error` in src/os/pl-file.jl:3034) still inline `PL_error(ld, ERR_..)`; they can call the new functions later.

## src/pl-segstack.c (10 rows): ALL SKIPPED, no edit (second agent). capability_search.sh segstack/stack_segment/SegStack: no Julia type
exists (no segstack/segchunk struct); every user in src/*.jl is a Vector with push!/pop!/last/empty! (pl-bag.jl, pl-copyterm.jl, pl-prims.jl,
pl-arith.jl, pl-tabling.jl, pl-write.jl, pl-comp.jl, pl-termwalk.jl ...). Per row:
- next_chunk_size, pushSegStack_, popSegStack_, popTopOfSegStack_, topOfSegStack, clearSegStack_, free_segstack_chunks: the chunk list
  (tmp_malloc/tmp_free, raw top/base/max pointer arithmetic) has no counterpart; a Vector is the whole structure (push!, pop!, last, empty!).
- pushRecordSegStack: `push!(bag.answers, r)` (src/pl-bag.jl:74) is it; the record pointer is a Julia value.
- scanSegStack, scan_chunk (class D, `(*func)()`): the atom-GC's concurrent walk of findall bags (markAtomsFindall); there is no atom GC.

## src/os/pl-os.c (38 rows): 5 ported (1cdcb4a0f ADDED, 160da894f TEST test/core_lang/test_os_rows.jl, NOT RUN)
Ported (no new ccall: test/test_type_discipline.jl's allowlist counts them): OsError (Libc.strerror), CpuCount (Sys.CPU_THREADS),
setOSPrologFlags(gd) (initPrologFlags! now calls it), UsedMemory (0), FreeMemory (-1, RLIM_INFINITY; swipl 10.1.20 statistics(memory,X) =
[0,-1]); pl-prims.jl qp_statistics calls UsedMemory()/FreeMemory(). Manifest rows added.
Skipped, reason per row:
- isDriveRelativePath, GetCurrentDriveLetter, isNetBIOSChar, skipNetBIOSName, xos_plain_name: Windows-only (drive letters, NetBIOS, O_XOS).
- _PL_Random, setRandom: the arithmetic random source is the Mersenne twister of pl-arith.jl (ld.random_state, seed_random); srandom/random are not used.
- clean_tmp_dir: the cache of the tmp_dir text it frees is not kept (tmp_dir's DIVERGES, src/os/pl-os.jl).
- cleanupOs, initOs: initOs sets the flag masks (done in initPrologFlags!, `the bits pl-os.c (:164-167)`) and calls initExpand/initEnviron;
  cleanupOs frees the canonical-dir table and tmp dir: nothing to free (see the dir cache below).
- initEnviron, growEnviron, setEntry: the table of a build without putenv/setenv; Setenv/Unsetenv call libc's (src/os/pl-os.jl).
- GetTtyState, SetTtyState, ResetTty, save_ctty, restore_ctty, adopt_ctty, Sread_terminal (class D, function pointer): terminal and controlling-terminal
  state (termios, ioctl, setsid); the kernel has no ttys (file header of src/os/pl-os.jl: PushTty/PopTty stay out). dup_cloexec: fcntl ccall, no caller here.
- findExecutable, okToExec, Which: finds the swipl binary from argv[0] / a program on PATH; no Julia caller.
- DIR CACHE, NOT DONE (design question 1): initExpand, cleanupExpand, lookupCanonicalDir, createCanonicalDir, deleteCanonicalDir, verify_entry,
  canonicaliseDir_sync, canonicaliseDir. C: a table (gd.os.dir_table, 32 buckets by MurmurHash2 of the name, entries name/canonical/device/inode)
  that canonicalisePath (C line 1511: `canonicaliseDir(dirname)`) uses to resolve symlinks of the DIRECTORY part. The Julia canonicalisePath
  (src/os/pl-os.jl:323) does NOT call it (a real difference). Julia can stat (`stat(path).device/.inode`, no ccall); a port needs a new field
  `os_dir_table::Dict{String, ...}` in PL_global_data (src/pl-global.jl struct + positional constructor: restarts the daemon) and changes
  canonicalisePath's results for any path through a symlinked directory (behaviour change: needs a run).
- PL_cwd (class C, lock wrapper): Julia has ONE function, marker `cwd_unlocked as PL_cwd` (src/os/pl-os.jl:565), as printMessage had. Same fix
  as printMessage (rename the big one `cwd_unlocked`, thin `PL_cwd` wrapper with its own marker) is mechanical but its callers' count was not
  measured: design question 2. canonicaliseDir (lock wrapper over canonicaliseDir_sync) is part of the dir cache.

## Design questions (numbered)
1. Port the canonical-dir cache (8 rows) and wire it into canonicalisePath? Needs a PL_global_data field and a run to prove the
   symlink behaviour against swipl. Recommend: yes, as its own step with a daemon (new field, test with a symlinked directory
   compared with swipl 10.1.20's absolute_file_name/3 and working_directory/2).
2. PL_cwd/cwd_unlocked split like printMessage? Recommend: yes, same decision, as its own small step (count callers first).
3. Make the inline callers of PL_representation_error/PL_existence_error/PL_permission_error call the new functions (7 sites)? Recommend: later,
   one cleanup commit with a run (behaviour identical).

## Notes
- Hooks hit: grep `| head` on file lists (blocked), edit + commit in one call (blocked; split). Commit messages end with the Co-Authored-By line.
- No daemon touched; no Julia run; a daemon is free for the dispatcher (this lane started none).
