# CLAATOM state (class-A rows of pl-atom.c, D-1304 (2)c / D-1305). Branch wip/cla-atom, worktree ~/code/lk-cla-atom.
Pin 18168e62. Edit-only: NOTHING RUN.

## Row decisions (queue class A, 10 rows)
- `$atom_references`: port (pl-fli.jl, FRG-less PRED_IMPL in PL_predicates_from_atom) -- piece 3.
- `AGC_wanted`: BLOCKED on `GD->atoms.non_garbage`, `type->gc_margin`/`unregistered`/`non_garbage` (PL_blob_t is an immutable Julia value without them; atoms_t has no `non_garbage`, see pl-atom.jl atoms_t comment).
- `PL_agc_hook`: BLOCKED on `GD->atoms.gc_hook` field and `PL_agc_hook_t` type.
- `atom_space`: port (pl-atom.jl) -- piece 1; wiring into swi_statistics = piece 5 (separate commit).
- `compareMatch`: BLOCKED on `struct match`/`Match` (atom-completion's, with `$atom_completions`, B) and on a strcmp over atom names.
- `is_identifier_text`: port (src/os/pl-text.jl: needs PL_chars_t, loaded after pl-atom.jl) -- piece 4.
- `is_volatile_atom`: port (pl-atom.jl) -- piece 1.
- `pl_atom_hashstat`: port (pl-fli.jl + `$atom_hashstat/2` in `foreigns`, pl-ext.c:167) -- piece 2.
- `releaseReservedAtoms`: BLOCKED on `LD->atoms.reserved` (per-thread batch slot reservation, ATOM_RESERVE_BATCH, owner ATOM1: reserveAtom here reserves one slot at a time).
- `tracking`: NEEDS A RULING: compiled only under O_DEBUG_ATOMGC (cmake Debug builds: BuildType.cmake:135; the release reference swipl has none), and needs `t_tracking`, `atomLogFd` and `track_atom/2` (B) which do not exist.

## Progress (commits on wip/cla-atom, LOCAL, nothing pushed, NOTHING RUN)
- piece 1 5c1800341: is_volatile_atom, atom_space (ORIGINAL constants ATOM_STRUCT_SIZE=48, ATOM_POINTER_SIZE=8), ATOM_REF_COUNT(_MASK); manifest rows. pl-atom.jl.
- piece 2 2d0ff6483: pl_atom_hashstat (pl-fli.jl) + `$atom_hashstat/2` in `foreigns` (pl-ext.jl) + manifest row (Tuple{LD,Int,Int}).
- piece 3 12655fbbc: pl_atom_references2_va (`$atom_references/2`, pl-fli.jl, PL_predicates_from_atom) + manifest row.
- piece 4 b0eeb0a09: is_identifier_text (src/os/pl-text.jl, before the "T1 (R2)" comment, after textToAtom) + manifest row (after textToAtom). Re-checked against the C (pl-atom.c:2375-2411): length 0 false; Latin-1 and WCHAR branches; default assert(0). Same logic, ported as written.
- tests c3b67cd2d: test/core_lang/test_atom_table.jl, end of file (testsets "CLAATOM"): ATOM_REF_COUNT, is_volatile_atom, atom_space (independent formula `_at_space`), $atom_hashstat (sweep of all buckets direct + through the system procedure), $atom_references (direct, through the system procedure, type_error(atom,f(x)) and instantiation_error read as swipl's, asked of swipl 10.1.20), is_identifier_text (Latin-1, WCHAR, UTF-8 asserts). NOT RUN. Registration is tested by looking the two procedures up in MODULE_system (`_at_call2`), not by editing test_builtins_swipl.jl.
- piece 5 48ecb74f7: statistics(atom_space) -> atom_space(ld.atoms) in src/pl-prims.jl swi_statistics, DIVERGES sentence edited.
- manifest flags (step 3, reviewed against the manifest header: `true` = AllocCheck `check_allocs` must find NOTHING; `false` is always safe):
  * ATOM_REF_COUNT true: one `&` on a UInt32 constant mask.
  * is_volatile_atom true: indexAtom (true), a field read, fetchAtomArray (true row), a UInt32 compare; no String/Vector/tuple.
  * atom_space false: loops over the blocks with a `b::Vector{atom}` assertion; not proven alloc-free by reading, so no claim.
  * is_identifier_text false: `_wchar_at` builds a view + ReinterpretArray per char and the `@assert false "msg"` branch holds a String: no claim.
  * pl_atom_hashstat false: PL_get_long (Union return), PL_unify_integer.
  * pl_atom_references2_va false: PL_get_atom_ex (PL_error allocates), _atom_word!, PL_unify_integer.
  If the static gate shows atom_space or is_identifier_text alloc-free it may be flipped to true; a `false` never fails.
- UNRUN: everything (tools/warm.sh file test/core_lang/test_atom_table.jl x3 types, test_type_discipline.jl, warm.sh check, pkgtest_way, static analysis for the manifest rows, test_sys_swipl for piece 5).

## Declared divergences (D-1303 (3) sentences)
- atom_space (MEMORY): reports the C layout's byte counts (48-byte struct atom, 8-byte pointer, the texts' lengths) from the table's own counts, not Julia's heap; second thread: reads the table with no lock as upstream does (single-threaded kernel, nothing replaces the table under it); GC: Julia's GC owns the atoms and their names, the figure is notional and counts exactly the atoms the table holds.
- `$atom_references` (GC): count is the `references` word the table keeps (1 looked-up, 0 built-in) because register_atom/unregister_atom bookkeeping is left out; second thread: a plain read of one word; GC: nothing is ever freed, so the word never falls to 0 for a live atom.
- `$atom_hashstat`: acquire_atom_table is a plain read; second thread: none (no rehash concurrent with the walk in the single-threaded kernel); GC: none.
- is_volatile_atom: plain reads; no thread/GC divergence beyond the kernel header's (nothing is collected).

## RUN phase (CLAATOM-RUN, 2026-12-08, Sonnet; daemon slot: none was running at start, `pgrep julia` showed only earlyoom)
- step 1 `tools/warm.sh fmt`: "no changed .jl file" (fmt looks at the diff vs HEAD; the 8 commits are all committed). Format is judged by `check`.
- step 2 `tools/warm.sh check --summary`: started (log .warm/summary_check.log).
- step 4 swipl 10.1.20 queried: `$atom_hashstat`(-1,_) no, (a,_) no, (0,N) yes; `$atom_references` f(x) -> type_error(atom,f(x)), unbound -> instantiation_error, "s" -> type_error(atom,"s"); code_type table for 0'a,'A,'_,'1,' ',0x101,0xE9,0xC9 = y-y,n-y,n-y,n-y,n-n,y-y,y-y,n-y: ALL equal the test file's comments.
- check #1 FAIL (498s incl. daemon start): (a) Pkg.test-way: `home/boot/init.pl is missing` -- a fresh worktree has no home tree (gitignored); built with build_home via `warm.sh send` (home/ now exists), not a code defect; (b) Format: test_atom_table.jl not Blue -> commit 65a1d0857 (format only).
- check #2 FAIL: port_check MARKER-FILE-UNKNOWN src/os/pl-text.jl:332 (pl-atom.c not an UPSTREAM file of pl-text.jl), INVENTORY/COVERAGE/CODE-GRAPH drift -> commit 10b5d65a7: `# UPSTREAM: ... src/pl-atom.c` header line in pl-text.jl, architecture.md row, `warm.sh inventory` (also adds the generated edge `pl_fli --> pl_tabling` to the code graph: the generator's output, not mine).
- check #3 PASS (782s; format, port_check, manifest, term scopes, meta files, inert guard, source greps). The Pkg.test-way run of test_atom_table.jl inside check: clean (no swipl, pipes), peak 439 MiB. Daemon pid is this worktree's own.
- step 3 per-file runs (daemon, this worktree), no SKIP/Warning/broken lines in any (grep count 0):
  * test/core_lang/test_atom_table.jl: PASS 1215/1215, 18.6s, first run, no fix needed. The file is NOT term-generic (it includes no ../term_under_test.jl, builds `T = LK.DefaultTerm` itself; warm.sh refuses an impl run), so it runs once on the reference type; "all three term types" is not applicable to it (unchanged property).
  * test/test_type_discipline.jl: PASS 45/45, 5m55s.
  * test/core_lang/test_sys_swipl.jl (not changed, but statistics(atom_space) is piece 5 and test_sys_swipl.pl t4 lists atom_space): PASS 432/432 = 144 x {reference, alt, alt_interned}, 21m07s.
- step 4 swipl re-verification: all queried rows equal the file's comments (see above); the `$atom_references` count and statistics(atom_space) numbers are declared not comparable (DIVERGES) and are not asserted against swipl.
- step 6: no src struct changed (git diff origin/main..HEAD has no `struct`/`@enum` line); the Pkg.test-way run of test_atom_table.jl ran inside `check` (clean, 360-439 MiB peak).
- step 7 `workflows/lk_gate_evidence.sh ~/code/lk-cla-atom` (capped scope, on branch wip/cla-atom at 9786f49a3): exit 0, "test_marker: PASS recorded for lk-cla-atom (gate-light ...)". It did NOT refuse the wip/ branch. 1/3 check PASS (301s), 2/3 test_atom_table 1215/1215 and test_type_discipline 45/45, 3/3 scans clean. The marker is valid for the tree as of 9786f49a3 (this state-file commit follows it; src/test are unchanged).
- NOT RUN: the static-analysis gate (JET/Aqua/AllocCheck, `warm.sh static`; D-0220 forbids a local static run), so the manifest flags of the new rows (`true` for ATOM_REF_COUNT, is_volatile_atom) are unproven by AllocCheck; mutation battery; alloc bench; test_builtins_swipl.jl; the full suite. No push.

## REBASE phase (RB1, 2026-12-09, Sonnet, edit-only: no Julia run)
- Rebased the 13 commits (6ef672048..ea6e9d078) onto origin/main a442a9c618203c5ebbd74ba245c523698023676f (c1 + b12 landed) with `git rebase --onto`: linear, 13 commits, messages unchanged. This state-file commit is the 14th and last. NOT pushed.
- Conflicts and resolutions:
  * src/pl-atom.jl (piece 1): header "LEFT OUT" comment: main's text (adds "Ported since: PL_find_blob_type, add_type_live") with `pl_atom_hashstat` and `atom_space` struck from the left-out list as c2 had it (CLAATOM note kept); main's `const LINESIZ = 1024` kept (c2's side had none there).
  * src/pl-fli.jl (piece 2): both added at the end of the atom block: main's current_atom/blob/... functions and `_PL_debug_*` stay, c2's `pl_atom_hashstat` follows after the `end` that closed main's last function.
  * src/pl-fli.jl (piece 3): `PL_predicates_from_atom`: main's table (current_atom, blob, blob_released, `$complete_atom`) plus c2's `$atom_references`, placed after blob_released and before `$complete_atom` (upstream's BeginPredDefs(atom) order, read in swipl-devel pl-atom.c:4272-4291); the DIVERGES comment merged (main's text minus the now-false "`$atom_references/2` is the dict step's", plus a CLAATOM note).
  * docs/architecture.md, docs/port_inventory.md (commit 10b5d65a7): GENERATED, took main's side. They MUST be regenerated at the gate with `warm.sh inventory` (the pl-text.jl `# UPSTREAM: ... pl-atom.c` header line is kept; the architecture row and the coverage rows for CLAATOM are NOT in them now).
  * test/db/test_boot_image_swipl.jl (last commit): main's comment history kept in full (up to "184 -> 150 c1 STACK"); c2's pin line replaced by a 150 -> 148 note. DERIVATION: c2 measured 187 -> 185 (two rows: `$atom_hashstat/2` registered in src/pl-ext.jl, `$atom_references/2` in PL_predicates_from_atom); `git grep` on a442a9c61 finds no registration of either name, so the sets are disjoint and the pin is 150 - 2 = 148. DERIVED, NOT MEASURED: PIN NEEDS A WARM RUN (first run's `PIN (_BI_KERNEL_MISSING_FOREIGN)` line decides). The commit subject still reads "187 -> 185" (message unchanged by instruction).
  * Auto-merged without conflict (read the result at the gate): src/pl-ext.jl, src/pl-prims.jl, src/os/pl-text.jl, test/static_analysis_manifest.jl (rows of both sides).
- Checks done by reading: no conflict marker (`git diff --check` clean); every `# PORT:` line of the original stack's changed src files and of main's versions is present in the rebased files (set comparison per file, pl-atom.jl, pl-fli.jl, pl-prims.jl: nothing missing).
- TO RUN at the gate (all serialized, one Julia at a time): `tools/warm.sh fmt`, `tools/warm.sh inventory` (regenerates docs/architecture.md and docs/port_inventory.md; commit them), `tools/warm.sh check` (includes the Pkg.test-way run), per-file runs of test/core_lang/test_atom_table.jl (reference type only: not term-generic) and test/db/test_boot_image_swipl.jl on all three term types (decides the 148 pin), test/core_lang/test_sys_swipl.jl x3, test/test_type_discipline.jl, `tools/pkgtest_way.sh test/core_lang/test_atom_table.jl` and `tools/pkgtest_way.sh test/db/test_boot_image_swipl.jl` one at a time; then the branch-gate and the D-0164 term grep and the gate/ push. Mutants for CLAATOM: TARGETS must list test_atom_table.jl plus every file that exercises the mutated code (D-0238).

## GATE-C2a (2026-12-09, Sonnet; first half of the gate; NO `check`, NO pkgtest_way: they wait for SL8)
- Daemon: THIRD slot of this checkout (`LOGICKERNEL_WARM_THIRD=1`, unit logickernel-warm-84f89f35, pid 1817878, started 11:30Z; it exits by itself 3600 s after its last request). Logs: ~/backups/lk-reports/gc2a_*.log.
- `warm.sh fmt` only formats files that differ from HEAD (none on a committed stack): the 8 changed .jl files of a442a9c61..HEAD were run through JuliaFormatter in the daemon: 0 rewritten (Blue clean) (gc2a_fmt2.log).
- `warm.sh inventory` (gc2a_inventory.log, gc2a_inventory2.log): first run FAILED port_check (WHATS-HERE-UPSTREAM: the docs/architecture.md row of src/os/pl-text.jl named [pl-text.c, pl-text.h], the header now also carries `src/pl-atom.c` for `is_identifier_text`); fixed in the row (upstream column + one clause), second run: port_check clean (453 files). Committed as b1b931086 (DOC). Regenerated counts: coverage total 3437 upstream functions / 5689 / 2027 ported (was 3432 / 5689 / 2022: +5); `pl-atom.c` rows 30 / 78 / 21 over src/os/pl-text.jl (1 of 1), src/pl-atom.jl (17, 10), src/pl-fli.jl (17, 12).
- `home/` (gitignored, a tree of relative links, tools/build_home.jl) is ABSENT in a fresh worktree: the first boot-image run failed with "boot_global_data: .../home/boot/init.pl is missing" and burned 30 min (TIMEOUT 1800 s, 9 errors, gc2a_boot_image_out.log). Built through the daemon (`build_home()`, gc2a_home.log), then re-run: GREEN. (The pkgtest_way run in GATE-C2b needs the same tree: it exists now.)
- MEASURED (warm, all green, no SKIP/Warning/Test Failed line in any log):
  * test/db/test_boot_image_swipl.jl, three term types: 76 + 76 + 76 = 228 pass, 0 fail (reference 26 s, alt 2m25, alt_interned 2m04): `missing_foreign == _BI_KERNEL_MISSING_FOREIGN` holds on all three with the pin 148 as derived: NO PIN CHANGE (gc2a_boot_image2.log). A passing run prints no `PIN` line.
  * test/core_lang/test_sys_swipl.jl x3: 144 + 144 + 144 pass (gc2a_sys_swipl.log).
  * test/core_lang/test_atom_table.jl, reference type only: 1215 pass (gc2a_atom_table.log).
  * test/test_type_discipline.jl: 45 pass (8m10 s, gc2a_type_discipline.log).
- Read of the four auto-merged files (diff a442a9c61..HEAD, gc2a_automerged.diff): both sides' rows present: pl-ext.jl `$atom_hashstat` row before `$garbage_collect` (pl-ext.c:167) beside Q10's garbage_collect_atoms; pl-prims.jl `atom_space` key now `atom_space(ld.atoms)` with the DIVERGES text updated; pl-text.jl `is_identifier_text`; manifest rows for `pl_atom_hashstat`, `pl_atom_references2_va`, `is_volatile_atom`, `atom_space`, `ATOM_REF_COUNT`, `is_identifier_text` next to main's rows.
- LEFT for GATE-C2b (after SL8's pkgtest series ends): `tools/warm.sh check` (includes the Pkg.test-way run); `tools/pkgtest_way.sh test/core_lang/test_atom_table.jl` and `tools/pkgtest_way.sh test/db/test_boot_image_swipl.jl`, one at a time at LOGICKERNEL_INERT_MEM_MAX=5G; push `mutants/CLAATOM` at the WIP SHA with the TARGETS list (test_atom_table.jl plus every file that exercises pl-atom.jl, pl-fli.jl atom block, `$atom_hashstat`/`$atom_references`, `statistics(atom_space)`, `is_identifier_text`: D-0238); the D-0164 term grep over the diff and messages; the gate-light marker via `bash workflows/lk_gate_evidence.sh <checkout>`; then `gate/claatom...` and `mutants/CLAATOM` at the SAME SHA.

## GATE-C2b (2026-12-09, Sonnet; second half of the gate; NOTHING pushed)
- Tip before this note: 84b75236a (FIXED: duplicate manifest row). Logs: ~/backups/lk-reports/gc2b_*.log.
- `tools/warm.sh check` FIRST RUN FAILED (gc2b_check.log, 1682 s: the format stage waited behind a concurrent compile): the manifest listed `LK.ATOM_REF_COUNT, Tuple{UInt32}` twice. Main's ATOM-API chunk already carries the row (`_DISPATCH_MANIFEST_TUPLE`, line 6410); c2 had added it again beside `is_volatile_atom`/`atom_space`. A rebase merge fault, not a port fault. Fixed in 84b75236a (the c2 copy dropped). The two `Failed to format` warnings are `evidence/F1B/sf_template.jl` and `evidence/F2/push_template.jl` (template files with `@@CASES@@`; not c2's, present on main).
- `tools/warm.sh check` SECOND RUN: PASS in 388 s (gc2b_check2.log): Blue clean, port_check clean (453 files), manifest covers every method (7162 entries), term scopes valid, meta files, inert guard, source greps. Its own Pkg.test-way step was "over budget (estimate 951 s)", so the two files were run by hand below.
- `tools/pkgtest_way.sh`, one at a time, `LOGICKERNEL_INERT_MEM_MAX=5G`, each in its own capped scope, no SKIP/Warning/Test Failed line:
  * test/core_lang/test_atom_table.jl: passed the way Pkg.test runs it, peak 602 MiB, oom_kill 0 (gc2b_pk_test_atom_table.log).
  * test/db/test_boot_image_swipl.jl: passed the way Pkg.test runs it, peak 2113 MiB, oom_kill 0 (gc2b_pk_test_boot_image_swipl.log).
- Per-file runs of GATE-C2a (above) were on commits whose only later change is the manifest row (a test/static_analysis_manifest.jl line) and this note; no src/ or test .jl behaviour changed.
- MUTANT TARGETS (D-0238: every test file that exercises the mutated code). Mutated code: src/pl-atom.jl (`is_volatile_atom`, `atom_space`, `ATOM_STRUCT_SIZE`/`ATOM_POINTER_SIZE`), the atom block of src/pl-fli.jl (`pl_atom_hashstat`, `pl_atom_references2_va`, the `$atom_references` extension row), src/pl-ext.jl (`$atom_hashstat` row), src/pl-prims.jl (`statistics(atom_space)` key), src/os/pl-text.jl (`is_identifier_text`). Found by grepping test/ for each symbol:
  1. test/core_lang/test_atom_table.jl (the step's own file: every new function)
  2. test/db/test_boot_image_swipl.jl (`$atom_hashstat`, `$atom_references`; its `missing_foreign == _BI_KERNEL_MISSING_FOREIGN` pin 148 moves if a row is mutated away)
  3. test/core_lang/test_sys_swipl.jl (runs test_sys_swipl.pl: `statistics(atom_space)`)
  4. test/core_lang/test_atom_api_swipl.jl (`ATOM_REF_COUNT`, the atom reference counts the new predicates report)
  5. test/core_lang/test_atom_words.jl and test/core_lang/test_fli_cla_wb.jl (neighbours: atom-table reads through `ld.atoms` and `PL_new_atom_nchars` in pl-fli.jl; they do not name the new symbols, listed so a mutant that breaks atom creation or the table layout is seen)
  Not term-generic: test_atom_table.jl is REFERENCE-only (state above); the others per their own term scope.
- D-0164 term grep over `git diff a442a9c61..HEAD` (added lines) and every commit message of the range: the withheld pattern file ~/backups/lk-tools/withheld7.pat (18 patterns) has no match; the D-0164 term list has no match in the added lines or the messages (the dispatcher's pubscan run on the range is posted in the channel).
- LEFT: push `mutants/CLAATOM` at the WIP SHA with the TARGETS above; `bash workflows/lk_gate_evidence.sh <checkout>` (gate-light marker); then `gate/claatom...` and `mutants/CLAATOM` at the SAME SHA. All dispatcher/agent steps that push: not done here.
