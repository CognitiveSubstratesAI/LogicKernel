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

## src/pl-segstack.c (10 rows): ALL SKIPPED, no edit (second agent). capability_search.sh (the stack-chunk spellings): no Julia type
exists (no segstack/segchunk struct); every user in src/*.jl is a Vector with push!/pop!/last/empty! (pl-bag.jl, pl-copyterm.jl, pl-prims.jl,
pl-arith.jl, pl-tabling.jl, pl-write.jl, pl-comp.jl, pl-termwalk.jl ...). Per row:
- next_chunk_size, pushSegStack_, popSegStack_, popTopOfSegStack_, topOfSegStack, clearSegStack_, free_segstack_chunks: the chunk list
  (tmp_malloc/tmp_free, raw top/base/max pointer arithmetic) was a plain Vector when written. CORRECTED 2026-12-22: src/pl-segstack.jl has segchunk and segstack now.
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

## Third agent (2026-12-08, tip after 30f2020d5; edit-only, NOTHING run)
- Task 1 DONE, 42d31ea3c FIXED: test_os_rows.jl used the 4-argument PL_current_prolog_flag(gd, ld, name, t), which answers FT_TERM flags
  only (src/os/pl-prologflag.jl:776), so the cpu_count check read nothing; now `setupProlog(_OR)` + the typed
  `PL_current_prolog_flag(gd, name, :integer)`. OsError() uses Base.Libc.errno. Verified by reading: (a) putSlotValue!(ld, t+i, v) puts
  term reference t+i-1 (slot t+i; PL_new_term_refs sets slots[t+1..]; same idiom test_body_code_swipl.jl:1809); (b) MODULE_user(gd) =
  gd.modules_user, a MUTABLE module_t (== is identity) and lookupModule(gd, user) returns the registered one (isCurrentModule first);
  every other helper name in both test files exists (PL_get_char_ex, pl_get_uint64, PL_get_uint64_ex, PL_get_arg_ex, evaluation_error,
  printMessage/printMessagev, _query_gd, lk_answer, current_prolog_flag_atom, setOSPrologFlags, ...).
- Test additions (d2564bba8, e55bd0265): nb_linkval + nb_delete on a compound reads gvar_grefs 1 then 0 (test_gvar_destroy.jl; uses
  foreign_context{T}(FRG_FIRST_CALL, UInt(0), nothing) as test_attvar_store.jl:448); qp_statistics(:memory/:core) == [0,-1];
  ERR_AR_OVERFLOW/UNDERFLOW/RAT_OVERFLOW rows; OsError() after Base.Libc.errno(2)/(13).
- Task 2 DONE, fcc768a1f ADDED tools/mutants/LEFTROWS7.py: 53 mutants, every `old` counted once by a python3 -I script, 4 declared
  equivalent (V8, E3, E7, O5) with reasons in the file. Gap noted in the header: no caller of the new pl-error functions yet (state question 3).
- Task 3 PARTLY DONE, NOT COMMITTED (forced hand-back at the 150k cap): STAGED in the lane index: src/os/pl-os.jl (the big function renamed
  `cwd_unlocked` with `# PORT: pl-os.c cwd_unlocked`, plus a thin `PL_cwd(ld) = cwd_unlocked(ld)` with `# PORT: pl-os.c PL_cwd`, DIVERGES:
  PL_LOCK(L_OS) not taken) and test/static_analysis_manifest.jl (row `(LK.cwd_unlocked, Tuple{LD}, false)` added on the PL_cwd line, 115
  columns: wrap it as `(LK.PL_changed_cwd, Tuple{LD}, false), (LK.cwd_unlocked, Tuple{LD}, false),` / `(LK.PL_cwd, Tuple{LD}, false),` if
  `warm.sh fmt` complains). Only 2 callers of PL_cwd in src (src/os/pl-files.jl:760, src/os/pl-os.jl:548 AbsoluteFile) plus
  test/db/test_gd_template.jl:284-294; behaviour identical (C differs only by the lock, which Julia has nowhere). NEXT AGENT: `git status`,
  commit the staged pair as `MODIFIED: pl-os.c PL_cwd split from cwd_unlocked` (category prefix, Co-Authored-By line), no other work left in
  this lane step except the dispatcher's questions.

## Fourth agent (2026-12-08; edit-only, NOTHING run; forced hand-back at the 150k cap)
Dispatcher decisions: PL_cwd split kept; question 1 = YES (port the dir cache).
- 8c9de4713 CLEANUP: the cwd_unlocked manifest row wrapped onto three lines (done).
- dafb1f72a ADDED: the canonical directory cache. STRUCT CHANGE: new field `os_dir_table::Vector{Vector{canonical_dir}}` on PL_global_data
  (src/pl-global.jl, after os_temp_counter; positional constructor in src/pl-setup.jl): THE WARM DAEMON RESTARTS BY ITSELF. New struct
  `canonical_dir` (name, canonical, device, inode). src/os/pl-os.jl: OS_DIR_TABLE_SIZE, dir_key, _stat_id (helper: Julia stat, no ccall),
  lookupCanonicalDir, lookupCanonicalDirFromId(gd, device, inode), createCanonicalDir, deleteCanonicalDir, cleanupExpand!, verify_entry,
  canonicaliseDir_sync (returns the String), canonicaliseDir (PL_LOCK(gd, L_OSDIR): the kernel HAS a lock table, src/pl-thread.jl), initExpand!
  (CANONICAL_PATHS, HOME, PWD, CWD; called from setupProlog after initPrologFlags!). canonicalisePath resolves the directory part when `ld.GD`
  is set (C :1503-1516), else leaves it (DIVERGES). Bucket chain = Vector, newest first (id lookup order is upstream's). Manifest rows added
  (and `GD = LK.PL_global_data{T}` in _manifest_lb2b).
  Template copy: the field is deep-copied (entries are verified at every use); the test_gd_template alias/digest rows should still hold.
- 7f8df5d81 TEST test/core_lang/test_os_dir_cache.jl (NOT RUN). Expected values RECORDED from swipl 10.1.20 (pl-os.c identical at V10.1.20 and
  the pin): four sequences through a symlinked fixture. FINDING worth knowing: upstream is a FIRST-SEEN-NAME cache (a link in the LAST
  component of the directory part is resolved only by an id match with an earlier entry), and verify_entry ACCEPTS a changed inode, so after
  re-pointing a link the first query through the other name still answers the old name (pinned, sequence 4; confirmed with strace).
- NOT DONE: the mutant file. Write tools/mutants/LEFTROWS7D.py (format of LEFTROWS7.py: dict id/file/old/new/targets/equivalent; `old`
  exactly once, check with a `python3 -I` script). Mutants worth writing: dir_key `& (size-1)` -> `& size`; lookupCanonicalDir `==` -> `!=`;
  lookupFromId swapped device/inode, `&&` -> `||`; createCanonicalDir pushfirst! -> push!; deleteCanonicalDir; verify_entry the update branch
  and the `false` result; canonicaliseDir_sync `d.name != d.canonical` test, the by-id return, `e > 1` -> `e > 0`, `e > 0` -> `e >= 0`,
  recursion dropped; canonicalisePath guard `gd !== nothing` / `!isempty(p)`, the `e > 0` scan; initExpand! trailing-`:` handling, PWD/CWD
  loop; setupProlog's initExpand! call. TARGETS: test/core_lang/test_os_dir_cache.jl (OD) + test/test_type_discipline.jl +
  test/db/test_gd_template.jl (PL_cwd/ChDir, copy) + test/files/test_lb2b_swipl.jl (absolute_file_name, working_directory rows) +
  test/files/test_open_close_swipl.jl; the unfinished reading: which other test files call `PL_get_file_name(ld, t, flags)` with
  PL_FILE_ABSOLUTE or '$absolute_file_name' (callers in src/os/pl-files.jl:279, :749, :776 only; the last grep was cut off by the cap):
  check test/files/*.jl and test/core_text/test_read_stream_swipl.jl with `grep -l "absolute_file_name\|working_directory"` on a file list.
- Also unchecked: that no existing test pins a path through a symlinked directory in its OLD (unresolved) form; `tools/warm.sh fmt` may
  rewrap long signatures in the new code.

## Fifth agent (2026-12-08; edit-only, NOTHING run; forced hand-back at the 150k cap)
- 933990e0c DOC (the fourth agent's state). a0706c3c3 TEST: test_os_dir_cache.jl rows for the mutant gaps (dir_key seed/bytes over 60 names,
  a canonical name in another bucket, (device, inode) order of recursion and root entries, one L_OSDIR lock per canonicaliseDir and per
  canonicalisePath, a NUL name, a stale entry found by name and by id, CANONICAL_PATHS without a colon, HOME/PWD/CWD one by one, setupProlog
  row with its own HOME). NOT RUN.
- STARTUP BEHAVIOUR CHANGE the gate step must watch (dispatcher ruling 1: `initExpand!` from `setupProlog` ACCEPTED, C-faithful): every
  booted database now runs stat(2) on CANONICAL_PATHS, HOME, PWD, CWD and their parents at setupProlog. Tests that count stats/syscalls or
  assert an empty `os_dir_table` after setupProlog would see it (none found by reading test/*/*.jl; the gate run decides).
- READING (step b): the code reaching canonicalisePath/canonicaliseDir is AbsoluteFile (src/os/pl-os.jl:752) and cwd_unlocked (:787): callers
  '$absolute_file_name'/2 (src/os/pl-files.jl:749), '$chdir'/1 (:776), PL_cwd ('$cwd'/1 :760, AbsoluteFile); PL_get_file_name with
  PL_FILE_ABSOLUTE has NO src caller (only test_open_close_swipl.jl:880, on a database whose ld.GD is unset: does not reach the cache).
  Test files reaching it: test/files/test_lb2b_swipl.jl (+ .pl/.out rows t193-t222, recorded from swipl), test/db/test_gd_template.jl:274-298
  (realpath fixtures, PL_cwd), test/core_lang/test_os_dir_cache.jl; every file that boots a database reaches initExpand!.
  NO existing test pins a path through a symlinked directory in its OLD unresolved form: test_lb2b_swipl.pl rows with `lk_lb2b_dlink`
  (t59 read_link, t72/t86 exists_*, t110 same_file, t221 `$chdir`, t293 directory_files, t321 expand_file_name) keep the link in the LAST
  component or do not canonicalise (flags 0); t221's answer `lk_lb2b_dlink/` is a link in the last component (kept by the cache too);
  the .out answers were recorded from swipl, so the cache can only bring Julia nearer to them.
- MUTANT FILE tools/mutants/LEFTROWS7D.py: WRITTEN (65 mutants D1-D65, 4 declared equivalent: D25, D30, D40, D43; ids LRD-Dn) COMMITTED
  UNCHECKED, together with this state (a DOC commit, the file is a WIP; the cap hit before the count check). NEXT AGENT: (1) read the file; (2) the old chk.py hard-codes LEFTROWS10.py
  and takes no argument: use /tmp/claude-1000/-home-shivaji1012-code-CognitiveSubstratesAI/8093d882-a509-4e44-a108-fd7cd398071c/scratchpad/chk7d.py
  if it exists (the Write of it was blocked: recreate it: for each mutant, open(m["file"]).read().count(m["old"]) must be 1, old != new,
  every target file exists, ids unique); fix any `old` that is not unique (likely suspects: D27 and D33 with their padded comments, D59
  `    initExpand!(gd) ` in src/pl-setup.jl, D17, D2/D3, D38 `return d.canonical`); (3) commit it `ADDED: tools/mutants/LEFTROWS7D.py, 65
  mutants for the canonical directory cache`; (4) final state update. TARGETS: DC = [test_os_dir_cache, test_lb2b_swipl, test_gd_template,
  test_type_discipline]; BOOT (initExpand!/setupProlog mutants) adds test_os_rows and test_boot_messages_swipl.
- Kill map in each id's text. GAPS found by reading and closed by the TEST commit above: dir_key seed/length (one name matched by luck),
  createCanonicalDir/deleteCanonicalDir keyed by canonical, id order of the root and recursion entries, verify by name and by id,
  last CANONICAL_PATHS element, CWD/PWD, the lock, NUL names, setupProlog with HOME unset. Not killable here: cleanupExpand!'s caller (none).

## Design questions (numbered)
1. Port the canonical-dir cache (8 rows) and wire it into canonicalisePath? Needs a PL_global_data field and a run to prove the
   symlink behaviour against swipl. Recommend: yes, as its own step with a daemon (new field, test with a symlinked directory
   compared with swipl 10.1.20's absolute_file_name/3 and working_directory/2).
2. PL_cwd/cwd_unlocked split like printMessage? Recommend: yes, same decision, as its own small step (count callers first).
3. Make the inline callers of PL_representation_error/PL_existence_error/PL_permission_error call the new functions (7 sites)? Recommend: later,
   one cleanup commit with a run (behaviour identical).
## NOT DONE (next agent), src/pl-error.c (11 rows), nothing written yet. Findings from the reading:
- PL_get_char_ex: Julia `PL_get_char` (src/pl-string.jl:471, marker pl-privitf.c) already raises type_error(character); add
  `PL_get_char_ex(ld, t, eof)` in src/pl-error.jl: `c = PL_get_char(...)`; `c === nothing || return c`; `PL_error(ld, ERR_TYPE, mk_sym(T,:character), t)` (does not overrule the pending exception: `_PL_error_open` returns nothing); return nothing. Marker `# PORT: pl-error.c PL_get_char_ex`.
- PL_get_uint64_ex, pl_get_uint64(ld, t, ex::Bool): copy the structure of PL_get_size_ex (src/pl-error.jl:~832, uses _deref_loc, isTaggedIntW,
  _value_term, integer_is_int64, bigint_value) with `ex` guarding every PL_error and "uint64_t" as the representation error; return Union{Nothing,UInt64}.
- PL_representation_error(ld, String), PL_existence_error(ld, String, t), PL_permission_error(ld, op::String, type::String, obj): add as functions
  (`PL_error(ld, ERR_REPRESENTATION, mk_sym(T,Symbol(s)))`, `ERR_EXISTENCE` (atom, term_t), `ERR_PERMISSION` (op, type, obj; see src/os/pl-file.jl:3034 `_PL_permission_error`, which can then call it)); DIVERGES: atom made from text, not registered. Callers inline them today (pl-fli.jl:1535, pl-locale.jl:364/743, pl-text.jl:481, pl-pro.jl:279, pl-fli.jl:638).
- PL_get_module_ex: `a = PL_get_atom(ld,t)`; nothing => `PL_error(ld, ERR_TYPE, mk_sym(T,:atom), t)`; else `lookupModule(_query_gd(ld), a)` (C PL_get_module = PL_get_atom + lookupModule, pl-fli.c:2588; still without code separately). [since written: PL_get_module, src/pl-fli.jl, and PL_get_module_ex, src/pl-error.jl; checked at cdef44bd6]
- PL_get_arg_ex(ld, n::Int, term, arg): C: `PL_get_arg(n,term,arg)` (bounded: compound and 0<n<=arity; still without code, `_PL_get_arg` src/pl-fli.jl:834 is the unbounded one) else domain_error(natural, n) via PL_put_uint64 (not on this base: use PL_put_integer). Use PL_get_name_arity(ld,term) for the arity check then `_PL_get_arg`. [PL_put_uint64 is since written, src/pl-fli.jl; PL_get_arg has no function of its own; checked at cdef44bd6]
- evaluation_error(formal, which): static helper; Julia has it inline in `PL_error(ld, id)` (src/pl-error.jl:~262, PL_cons_functor of `_err_functor(ld,:evaluation_error,1)`): add `evaluation_error(ld, formal, which)::Bool` with marker and make that branch call it.
- printMessage (varargs wrapper): the one Julia function carries `# PORT: pl-error.c printMessagev as printMessage` (src/pl-error.jl:1083), so the row `printMessage` has no marker of its own. tools/port_check.jl needs ONE definition after each marker before the next marker (MARKER-ORPHAN / DEF-MISMATCH), so two markers on one function do not work. Options: (a) rename the big function to `printMessagev` and add a thin `printMessage(ld, severity, msg) = printMessagev(...)` with its own marker (callers of `printMessage` must be renamed or keep the wrapper name: the wrapper keeps the name `printMessage`, so no caller edits; only the manifest row and the marker of the big function edit); recommend (a). Not counted yet: how many callers (the grep was blocked by the context cap).
- API_STUB (class D): macro wrapper `API_STUB(bool)(PL_x)(...)` that makes the public non-LD entry; SKIP when written. CORRECTED 2026-12-22: src/pl-fli.jl has `_api` stubs now.
- Manifest rows go in test/static_analysis_manifest.jl; tests in a new test/core_lang/test_error_rows.jl (term-generic, expected values from swipl 10.1.20 via catch/print of error terms).

## src/pl-segstack.c (10 rows): ALL SKIPPED, no edit (second agent). capability_search.sh segstack/SegStack (and the struct's long name in pl-segstack.h): no Julia type
exists (no segstack/segchunk struct); every user in src/*.jl is a Vector with push!/pop!/last/empty! (pl-bag.jl, pl-copyterm.jl, pl-prims.jl,
pl-arith.jl, pl-tabling.jl, pl-write.jl, pl-comp.jl, pl-termwalk.jl ...). Per row:
- next_chunk_size, pushSegStack_, popSegStack_, popTopOfSegStack_, topOfSegStack, clearSegStack_, free_segstack_chunks: the chunk list
  (tmp_malloc/tmp_free, raw top/base/max pointer arithmetic) was a plain Vector when written. CORRECTED 2026-12-22: src/pl-segstack.jl has segchunk and segstack now.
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
  `os_dir_table::Dict{String, ...}` in PL_global_data (src/pl-global.jl struct + positional constructor: restarts the daemon) and edits
  canonicalisePath's results for any path through a symlinked directory (behaviour edit: needs a run).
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
