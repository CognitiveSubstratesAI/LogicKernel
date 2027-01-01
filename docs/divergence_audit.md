# The sampled divergence audit (2026-10-06)

The project owner asked for this audit (2026-10-06) once the four milestones were reached, before R1
adds a large new file. A sample of the kernel's `# DIVERGES` markers was re-read against upstream,
to find markers that are wrong or stale, and to classify them all. The classification shows how the
markers split overall: is the high divergence share a problem, or the cost of immutable terms and
slot positions?

## Method

* **Population.** Every `# DIVERGES` marker in `src/`: 336, in 28 files. Two backticked mentions
  of the marker in prose are not counted.
* **Sample.** 40 markers, stratified by file. Every file gives one, and the other ten go to files in
  proportion to their counts (`pl-wam.jl` gives four). The draw uses Python's
  `random.Random(20261006)`, so it can be reproduced.
* **Each marker** was re-read beside the code it annotates and beside upstream's code at
  `bae881a2`, and judged on five points:
  * **real:** does the code differ as the comment says?
  * **needed:** could it now follow upstream as is?
  * **reason:** is the stated reason accurate and complete?
  * **pinned:** does a test exercise the divergent behaviour?
  * **class**, one of:
    * FORCED: the representation requires it (immutable terms without cells or tagged words, slot
      positions instead of pointers, no atom or functor table);
    * PERFORMANCE;
    * EXTENSION: kernel-only features with no SWI counterpart;
    * INTERIM: a later step or a parked question removes it;
    * DEFECT-FIX;
    * OTHER.
* **Verdict:** JUSTIFIED, REWORD (the divergence is right but its comment is not), UNJUSTIFIED
  (the code should follow upstream) or MISSING-TEST.
* **How the work was done.** Four reviewers read ten markers each. Every negative finding was then
  re-checked against both sources before anything was changed.

## Results

* **Verdicts:**
  * JUSTIFIED: 18;
  * REWORD: 19;
  * MISSING-TEST: 3;
  * **UNJUSTIFIED: 0.**

  No marker hides code that could simply follow upstream.
* **Classes in the sample:** FORCED 25, OTHER 8, INTERIM 5, EXTENSION 2. There was no PERFORMANCE
  or DEFECT-FIX marker in the sample.
* **Over all 336** (each file weighted by its count):
  * FORCED about 68% (about 229 markers);
  * OTHER about 20%;
  * INTERIM about 8%;
  * EXTENSION about 3%.

  The sample's own FORCED share, 25/40, has a 95% interval of 47% to 76% (Wilson; one-marker
  strata make the weighted figure approximate).
* **The OTHER eight:**
  * subsystems the kernel has not ported and no step schedules: transactions, wrappers, threads'
    locks (4);
  * the no-module-level-state design rule (1);
  * code organisation, so the static gates can check the work (1);
  * markers that describe no divergence: a duplicate on a function that follows upstream, and an
    LP64 check that can never fire (2).

**Reading:** the divergence share is mostly the COST OF THE REPRESENTATION, not drift. About two in
three markers are forced by immutable terms, slot positions and the absence of SWI's tables. The
interim ones name the step or question that removes them. Extensions are few.

**The problem the audit found is the COMMENTS: 19 of 40 were inaccurate or incomplete,** and four
of those had gone STALE. Each was true when written and was overtaken by a later chunk:
* S02 waited for "V5" after V5b had shipped;
* S26 said built-ins do not exist (they do since V5a2);
* S29 said there was no argument stack (there is since V4a);
* S09 gave two reasons that were not upstream's.

A marker's reason rots when the code around it moves on.

## What was changed

* **The 19 REWORD comments** (and S03, whose second sentence described no divergence), rewritten
  to say what is true. The duplicate marker on `pl_variant2_va` (S35) is gone. `LOAD_REGISTERS`
  gains the marker its twin `SAVE_REGISTERS` had (S37).
* **A false inline remark** in `compare_descend` (S25) is corrected: the loop does compare the head.
  So is the `atomic_compare` docstring (noted at S28): kernel-only values sort before atoms, not
  after.
* **Two of the three missing tests added:**
  * S38: `PL_close_query` and `PL_cut_query` on a closed handle, with another query open and with
    none (test/foreign/test_query.jl).
  * S16: `MurmurHashAligned2` against upstream's own aligned function, compiled from pl-hash.c at
    `bae881a2`. All 492 known answers match: every length 0 to 40, at four alignments and three
    seeds (test/core_lang/test_termhash.jl).
* **The third, S13, is NOT TESTABLE YET, and why:** clause GC's walk over a LIVE VM frame of a
  predicate with erased clauses (`markPredicatesInEnvironments!`).
  * Clause GC runs only when Julia calls it: the tests call it between or inside `clause/2` and
    `retract/1` enumerations, which run outside the VM.
  * Reaching the frame walk needs GC to run WHILE a VM frame executes such a predicate. That takes
    a built-in calling it from a clause body, `garbage_collect_clauses/0`, not ported, or
    `retract/1` on the VM, which V9 brings.
  * The test is added with whichever comes first. Until then the frame walk is exercised by no test.

## Questions for the owner

1. **S05, a key collision that gives a wrong answer.**
   * The kernel's list-cell key `FUNCTOR_dot2` is a fixed word, and an ordinary `name/2` key is a
     hash: distinct "but by chance, as any two keys" (the owner, 2026-10-04).
   * An index tolerates a chance collision; it only narrows less. But `listSupervisor` takes the key
     (and `ATOM_nil`'s) as identity. A predicate `p([]). p(foo(_,_)).` whose `foo/2` hashed to
     `FUNCTOR_dot2` would get `S_LIST`, which fails the call `p(foo(1,2))`. The odds are about
     2^-52 per name.
   * (a) Exclude the two reserved words by construction: a hashed key equal to one of them is
     perturbed, which costs one comparison per key. (b) Keep "by chance", with the comment now
     saying what a collision costs.
   * **Recommend (a).** It is small, it is pinned by a test that feeds the colliding hash, and it
     makes the identity exact as upstream's handles are.
2. **S33, the predicate-access stack's depth limit. DONE (S13DIVTHR4).**
   * `pushPredicateAccessObj!` raises `representation_error('predicate references')` from 2^20 − 1000
     references on, as upstream, and its callers fail with the error pending.
3. **A staleness check in port_check.**
   * Four stale markers in 40 suggest about 30 in the population.
   * The check: a `# DIVERGES` or `# NOT PORTED` comment that names a plan step (`V5`, `V9`, `R1`,
     …) which port_inventory marks DONE is flagged. Each chunk's preflight then lists the markers its
     own completion just made stale.
   * It needs two things: a step token the check can read, and a step that counts as done only
     when its row is wholly DONE (`V5` stays open while `V5c` is).
   * It catches the named-step kind (S02's). Rot like S26's and S29's, where a fact changed but no
     step was named, still needs each chunk to re-read the markers of the files it touches.
   * **Recommend: build it**, with the re-read as a step of each chunk's checklist.
4. **Separate "not yet ported" from "diverges".**
   * Part of the 20% OTHER are absences, not divergences: unscheduled subsystems (transactions,
     wrappers, threads' locks) and the two markers that describe nothing that differs.
   * The convention half exists: `NOT PORTED` appears on 39 lines, 10 of them standalone markers
     and 14 inside a `# DIVERGES` line.
   * The proposal: `# NOT PORTED: <what>, <why>` for an absence; `# DIVERGES` only where the kernel
     behaves, or is structured, differently from upstream. The DIVERGES share then means one thing.
   * (a) Adopt it now for new code, and migrate a file's markers when a chunk touches it,
     port_check counting the two markers apart. (b) A dedicated pass over all 336.
   * **Recommend (a)**: the staleness check (3) re-reads them as they are touched anyway.
5. **S10, a cleanup the audit made visible.** The unifier's occurs-check failure throws a Julia
   exception that a wrapper converts to `PL_error`. Upstream raises the error directly, and the
   kernel now can. **Recommend: do it** when the inline unification family comes next (it touches
   the same code).

## The follow-ups (decided by the owner, 2026-10-06)

1. **S05, by construction.** A hashed index key — an atom's, a grounded value's, a functor's — that
   equals `ATOM_nil` or `FUNCTOR_dot2` is moved off it (`_unreserved`, src/pl-index.jl), so the two
   words stand for `[]` and the list cell alone. **Every place that compares keys was checked**:
   * only `listSupervisor` takes key equality as identity;
   * the clause indexes (`cref_matches`, the list index walk, the buckets), the deep index's
     descent and determinism detection only gain candidates from a collision, which head
     unification rejects;
   * the assessments test a key's TAG, not its identity;
   * a supervisor's comparison compares codes, not keys.

   Tests feed the colliding hashes to each constructor and, through test-only interface types, to
   `indexOfWord`. A functor's own hash cannot be steered (Julia's `hash` mixes its seed), so that
   path is checked by structure.
2. **S33** stays NOT PORTED, with a line in V9's row.
3. **port_check's MARKER-STALE.** A `# DIVERGES` or `# NOT PORTED` comment that names a plan step
   the inventory marks DONE fails, unless it writes it as history, `since …`.
   * On its first run it flagged 16 mentions in 13 blocks, 5 of them stale: the body compiler
     "NOT PORTED (V2)", and four waits blamed on V5b that are the user's Q-B.
   * Marking V1 and V6 DONE (both were complete but unmarked) flagged 16 more history mentions and
     one stale note.
   * All are fixed, and port_check's own fixture plants one.
4. **The two markers.** `# NOT PORTED:` for absences, `# DIVERGES` for differences. port_check
   counts them apart, and the preflight prints the counts: today 336 `# DIVERGES` lines, 10
   `# NOT PORTED`, and 14 `# DIVERGES` lines still saying NOT PORTED.
5. **S10** goes in the next chunk, with the moved head unifications.

## The sample

Line numbers are as sampled, before this audit's rewrites.

| # | marker | class | verdict |
|---|---|---|---|
| S01 | `src/SWI-Prolog.jl:97` | FORCED | REWORD |
| S02 | `src/pl-alloc.jl:32` | INTERIM | REWORD |
| S03 | `src/pl-arith.jl:368` | OTHER | JUSTIFIED |
| S04 | `src/pl-arith.jl:779` | FORCED | JUSTIFIED |
| S05 | `src/pl-comp.jl:665` | FORCED | REWORD |
| S06 | `src/pl-comp.jl:1002` | FORCED | JUSTIFIED |
| S07 | `src/pl-comp.jl:1608` | INTERIM | REWORD |
| S08 | `src/pl-error.jl:16` | FORCED | REWORD |
| S09 | `src/pl-ext.jl:92` | INTERIM | REWORD |
| S10 | `src/pl-fli.jl:257` | EXTENSION | JUSTIFIED |
| S11 | `src/pl-fli.jl:282` | FORCED | JUSTIFIED |
| S12 | `src/pl-funct.jl:41` | FORCED | JUSTIFIED |
| S13 | `src/pl-gc.jl:14` | FORCED | MISSING-TEST |
| S14 | `src/pl-global.jl:12` | OTHER | REWORD |
| S15 | `src/pl-gmp.jl:57` | FORCED | JUSTIFIED |
| S16 | `src/pl-hash.jl:26` | FORCED | MISSING-TEST |
| S17 | `src/pl-incl.jl:250` | FORCED | JUSTIFIED |
| S18 | `src/pl-incl.jl:475` | FORCED | JUSTIFIED |
| S19 | `src/pl-index.jl:2157` | FORCED | JUSTIFIED |
| S20 | `src/pl-index.jl:2207` | FORCED | REWORD |
| S21 | `src/pl-inline.jl:60` | OTHER | REWORD |
| S22 | `src/pl-inline.jl:73` | INTERIM | JUSTIFIED |
| S23 | `src/pl-modul.jl:25` | INTERIM | JUSTIFIED |
| S24 | `src/pl-prims.jl:288` | FORCED | JUSTIFIED |
| S25 | `src/pl-prims.jl:405` | FORCED | REWORD |
| S26 | `src/pl-proc.jl:74` | OTHER | REWORD |
| S27 | `src/pl-proc.jl:265` | OTHER | REWORD |
| S28 | `src/pl-ressymbol.jl:54` | EXTENSION | JUSTIFIED |
| S29 | `src/pl-setup.jl:12` | FORCED | REWORD |
| S30 | `src/pl-supervisor.jl:53` | OTHER | JUSTIFIED |
| S31 | `src/pl-termhash.jl:523` | FORCED | JUSTIFIED |
| S32 | `src/pl-termwalk.jl:16` | FORCED | REWORD |
| S33 | `src/pl-thread.jl:26` | FORCED | REWORD |
| S34 | `src/pl-trace.jl:38` | FORCED | REWORD |
| S35 | `src/pl-variant.jl:359` | OTHER | REWORD |
| S36 | `src/pl-vmi.jl:363` | FORCED | REWORD |
| S37 | `src/pl-wam.jl:652` | OTHER | REWORD |
| S38 | `src/pl-wam.jl:956` | FORCED | MISSING-TEST |
| S39 | `src/pl-wam.jl:1319` | FORCED | JUSTIFIED |
| S40 | `src/pl-wam.jl:1635` | FORCED | JUSTIFIED |

Also noted, and left as is: S21, upstream's database starts at generation 1 and the kernel's at 0
(not observable from Prolog, now in the comment). S14, nothing enforces one local data per global
data, and clause GC marks the frames of the one it is given (now in the comment). S34, the dispatch
index qualified by its table would mirror upstream's function test more closely; the name test is
equivalent today.

## Known differences of the atom collector (S13G1A, 2026-12-23)

`pl_garbage_collect_atoms` (`src/pl-fli.jl`) differs from upstream at 18168e62 in the rows below. Each names
the step that removes it and the test that pins the kernel's answer.

| difference | upstream | the kernel | removed by | pinned in |
|---|---|---|---|---|
| Blobs that are no text (`_agc_may_free`) | freed when nothing refers to them; the type's `release` is called first and may refuse | the same for every kernel type | B1 | `test/core_lang/test_s13b1d_wb.jl`, `test/core_lang/test_s13b1a_wb.jl` |
| Other threads (`markAtomsCreatedThreads`) | their stacks are marked while they run; a thread that is created and not running is passed over | the same, and more is kept: the queue of a created thread is marked, and a message queued while a collection runs | S13GCLIFT2 | `test/core_lang/test_s13t1_wb.jl`, `test/core_lang/test_s13g1a_wb.jl`, `test/core_lang/test_s13b1a_wb.jl` |
| A second local data the host made with `PL_local_data{T}(gd)` (`markAtomsHostEngines`) | none: a thread has one local data, `PL_create_engine` makes a record for another | it shares the main thread's record; every such engine that still exists is marked (`gd.thread.host_engines`, held weakly; its standard streams keep a constructor-made engine alive). While two of them run with one record, the sweep frees no slot: the atoms stay in `invalid_atoms` for a later collection | none (forced by the constructor) | `test/core_lang/test_s13gclift3_wb.jl`, `test/core_lang/test_s13g1a_wb.jl` |
| The default margin (`do_init_atoms!`) | 10000: a collection starts by itself | 0: only `garbage_collect_atoms/0` collects | S13G1B | `test/core_lang/test_s13g1a_wb.jl` |

## References of a clause index (audit D-1707 item 1, 2026-12-25)

`clause.references` follows upstream at af9e2e7e for every holder but the cells of a predicate's own indexes. Upstream's cell takes a reference
(`newClauseRef`) and gives it back (`lingerClauseRef`); there it does neither. The cells of an index inside a list of a list index (a deep
index, `_is_deep_index`) do both, as upstream: clause GC does not clean such an index, so its cell points at an erased clause until the index
goes. Rows: 7, counted apart from the other tables. In each row the
same place keeps the clause: the clause list's reference, taken by `newClauseRef` in `assertDefinition_!` (`src/pl-proc.jl`) and given back
(`lingerClauseRef!`, `gcClauseRefs`) after `cleanDefinition!` took the clause, seen by no generation in use, out of the list and out of the
indexes of the predicate.

| row | upstream | the kernel (`src/pl-index.jl`), for a predicate's own index | pinned in `test/core_lang/test_s13hold_wb.jl` | the deep index |
|---|---|---|---|---|
| IR1 | `addToClauseList`, pl-index.c:1276 | `addToClauseList!`: the cell of a list | h11 hj | h14 |
| IR2 | `addClauseBucket`, pl-index.c:1441 | `addClauseBucket!`: the cell of a hash bucket | h11 hi | h11 hj, h13 |
| IR3 | `freeClauseListRef`, pl-index.c:1206 | `freeClauseListRef!` | h12 hj | h14 |
| IR4 | `unallocClauseIndexTableEntries`, pl-index.c:1243 | `unallocClauseIndexTableEntries!` | h12 hi | h12 hj, h13 |
| IR5 | `deleteClauseBucket`, pl-index.c:1558 | `deleteClauseBucket!` (no caller, as upstream) | h12 hi | h14 |
| IR6 | `gcClauseList`, pl-index.c:1601 | `gcClauseList!` | h11 hj | h14 |
| IR7 | `gcClauseBucket`, pl-index.c:1667 | `gcClauseBucket!` | h11 hi | h14 |

A program sees no difference: `statistics(erased_clauses, N)` counts what a deep index holds, as swipl 11.1.0 (row h13: 1 after one erased clause of
30 clauses `hj(f(I))` called with `hj(f(7))`, back when the index goes), and a predicate's own indexes hold nothing after a collection in either.

## packages/libedit: the system library in place of the bundled fork (S13EDIT4)

Upstream builds its bundled libedit fork unless `SYSTEM_LIBEDIT` is set; this port calls the system `libedit.so.2`
(`packages/libedit/libedit4pl.jl`). Six operations of the fork are not in it. Each row says what the C uses it for.

| Operation | Use in libedit4pl.c | Here |
|---|---|---|
| EL_WORDCHARS | `el_set(In, wordchars(Text))`: the characters that make up a word | the call fails with no message, as upstream's `SYSTEM_LIBEDIT` build |
| EL_ATTRS | `el_set(In, attrs(Off, On))`: the terminal attributes of the prompt | as EL_WORDCHARS |
| EL_ERASELINE | the wrapped output write takes the input line off the screen first | no Prolog request reaches it: output is written where the caret is and the line returns at the next key, as in upstream's `SYSTEM_LIBEDIT` build |
| EL_WCWIDTH | `el_wrap/5` gives libedit the column width function (`PL_wcwidth`, or the Epilog measure) | no Prolog request reaches it: libedit's own widths are used. The Epilog measure `epilog_wcwidth` stays out: upstream's default build brings its own libedit, ours calls the system's |
| EL_GETSZFN | Windows only: the terminal size function for an Epilog window | not reachable: the `__WINDOWS__` branches are not ported |
| EL_GETHANDLE | Windows only: the console handles | not reachable: on POSIX the C uses EL_GETFP, which the system library has |

## Package rows (audit D-1633 items 2 and 3)

| Item | Upstream | Here |
|---|---|---|
| packages/chr `chr_support.c` | neither compiles nor loads it: `packages/chr/CMakeLists.txt` builds no object of it, and the `load_foreign_library(chr_support)` line of `chr_hashtable_store.pl` is commented out | the C is ported (`packages/chr/chr_support.jl`) and stays, so the port covers the package's C file; no `static_extensions` row, so `use_foreign_library(foreign(chr_support))` finds no library and the directive succeeds, as in swipl. The raised term is swipl's, `error(shared_object(open, Message), context(system:open_shared_object/3, _))` (audit D-1637; before it, `existence_error(foreign_extension, chr_support)`, which is gone for every library no static extension names). Pinned by `t_no_such_library` and `t_directive_succeeds` in `test/library/test_s13chr_support.pl`; `install_chr_support` binds it for a caller in Julia |
| packages/libedit `el_sighandler`, `prepare_signals`, `restore_signals` | the handler is installed with `sigaction` and runs inside the interrupted code; SIGUSR2 is the default `el_signals[0]` | libuv handles take the signals and `el_sighandler` runs at the read loop's next turn (up to `EL_WAIT_SLICE`, 100 ms, later). A signal Julia keeps gets no handler: SIGUSR2, so the default `alert_signo` installs none. An old action that is a function is not called: the signal is sent again after `restore_signals`. A forced difference: a Julia function cannot be that handler. Pinned by `test/library/test_s13edsig_wb.jl` and `test/library/test_s13edit3_wb.jl` |
| packages/graphviz: the version of Graphviz | the C is compiled against the installed headers: `<types.h>`'s macros read the results | the offsets of one version are in `packages/graphviz/graphviz_offsets.jl` (Ubuntu's 2.42.2-9ubuntu0.1, whose library calls itself 2.43.0, build date 0); any other library is refused at load with `shared_object(open, Msg)`. The library names no package revision, so another 2.42.2 build with the same two answers is not told apart |
| packages/graphviz `open_plugin` | four places: beside graphviz4pl, below and beside libgvc, the path CMake found | the two places by libgvc: the port is no shared object and has no build path |
| packages/graphviz `unify_clusters` | at 339d59372 every cluster is read; 84c2fdf asks for its layout record first | as 84c2fdf: a cluster without the record is left out |
| packages/cpp | a C++ header interface to the foreign language interface: `SWI-cpp.h`, `SWI-cpp2.h`, `SWI-cpp2.cpp`, `SWI-cpp2-plx.h` and `SWI-cpp2-atommap.h` are installed for C++ code to build foreign predicates with (documented in `pl2cpp.plx`; `likes.cpp` is the example, `test_cpp.pl` and `test_ffi.pl` the tests of the headers) | the headers themselves are not here, a forced difference: C++ code cannot be built against a Julia kernel. What they do is `packages/cpp/SWI-cpp2.jl`, `SWI-cpp2-flags.jl` and `SWI-cpp2-atommap.jl`, for foreign predicates written in Julia; the example and the tests' predicates are `likes.jl`, `test_cpp.jl` and `test_ffi.jl` |
| packages/semweb `rdf_db.c` `rdf_print_predicate_cloud`: a first argument that names no predicate | the result -1 of `get_existing_predicate` counts as true, so the function goes on with a predicate that was not filled | the pending error is raised: there is no unfilled pointer to go on with. Pinned by the second test set of `test/library/test_s13divsem_debug_swipl.jl` |
| packages/ssl `test_ssl.pl`: three test keys | the file holds an EC private key and an Ed25519 private and public key as text (`ec_private_key_pem/1`, `ed25519_private_key_pem/1`, `ed25519_public_key_pem/1`) | the text is removed; the three predicates read `ec.key`, `ed25519.key` and `ed25519.pub` from the directory named by `LK_SSL_TEST_KEYS`, which the driver `test/library/ssl_test_keys.jl` makes with the openssl program in a temporary directory removed afterwards (no openssl: it fails, naming the program). The certificate files of the other units are made the same way, by a port of `mkcerts.pl.in` and the steps of upstream's `etc/README`, in a temporary directory with copies of `test_ssl.pl` and `https.pl`: no certificate or key file is committed. Pinned by `test/library/test_s13plt_ssl.jl` |
| packages/*/`*.plx`: the manual's sources | LaTeX text with predicate references; `pkg_doc` of `packages/cmake/PackageDoc.cmake` and `man/doc2tex.pl` make the HTML and PDF manual from it. No program reads one, and the installed tree has none | not here: the manual is upstream's (packages/graphviz has its own, which came with its directory) |
| packages/libedit `win_console.pl` | a test aid with `winconsole4pl.c`: `CMakeLists.txt` builds and installs the pair only on Windows and only with `LIBEDIT_DEBUG`, which is off | the .pl is not here; the C is packages/libedit/winconsole4pl.jl, compiled in with the same two conditions (`LIBEDIT_DEBUG` there) |
| packages/ltx2htm `ps2gif.pl` | no rule of `CMakeLists.txt` names it, and `latex2html.pl` has a `ps2gif/3` of its own | not here |
| packages/nlp `libstemmer_c/Makefile.pl` | a makefile, not a Prolog program (`libstemmer_c/README.SWIPL`) | not here: nothing is compiled |
| packages/jpl `jpl.c` `predspecs`, `install`: how Java reaches the natives | the JVM finds each native as an exported symbol of libjpl, which `Prolog.java` loads by name | jpl.c is ported into Julia: RegisterNatives with `@cfunction` entries in place of exported symbols. Pin: `test/foreign/test_s13jplp12_jpl.jl` (Java calls `get_syntax` and `thread_self`; mutant JPLP12-1 drops one registration) |
| packages/jpl `jpl.pl` `load_foreign_library(foreign(libjpl))` | `dlopen`s libjpl and runs its install function | there is no libjpl: `open_shared_object` answers the name "libjpl" with an entry for the ported code, whose install function `call_shared_object_function/2` runs; `Prolog.java`'s own load is given the libjvm already loaded (`JPL.setNativeLibraryPath`). Pin: the same file |
| packages/jpl `jpl.c` `jni_create_jvm_c`: the memory-fault handler when the process ends | the VM's handler stays to the end; no thread of upstream is stopped by a memory fault | Julia stops its threads by such a fault, also at the exit, and the VM hands it on through memory that libjvm's destructors free: the handler the VM found is put back by an `atexit` hook (`jpl_restore_at_exit`, packages/jpl/jpl_jvm.jl, difference (8)). Linux only. Pin: `test/foreign/test_s13exitseg_jpl.jl` |
| `src/pl-load.c` `open_shared_object`: the name of a static extension, `load_foreign_library(foreign(inclpr))` in library(inclpr) | `dlopen`s the package's shared object; without one the open raises `shared_object(open, _)` (pl-load.c:297-302) | the packages' C is ported, so there is no object: after `dlopen` has failed, a name of the table `static_extensions` gets an entry for the ported code, as "libjpl" does; every other name raises as in swipl. Pin: `test/library/test_s13ex3_swipl.jl` (mutants S13CIFIX22-1 and S13CIFIX22-4) |
| packages/odbc `odbc.c` 2162-2272 `clone_context`: what a copied parameter owns | the copy takes the value pointers and the source atoms of the original as they are | a copied parameter has no value buffer until the clone is given its own, and holds its own reference to each source atom, so the original and the clone each give back what they own, once. A caller of the odbc predicates sees the same answers. Place: `packages/odbc/odbc.jl` `_odbc_copy_parameter`. Pin: `test/library/test_s13rule1g_odbc_wb.jl` (mutants S13RULE1G-1 to -3) |
| `src/pl-proc.c` `lookupProcedure` (pl-proc.c:872-880 at af9e2e7e): two threads make the same new procedure, one is not added | `unallocProcedure` clears `def->module` first (pl-proc.c:1047), so the module's count of definitions is not lowered for it | `_lookup_procedure_add!` (`src/pl-proc.jl`) lowers the count: it stays the number of the module's definitions, and a temporary module is still given to module GC (audit D-1707 item 3). Pin: `test/core_lang/test_s13ruled1_wb.jl` (mutant S13RULED1-1) |
| `src/pl-tabling.c` `mdep_queue_answer` (pl-tabling.c:10480-10496): `'$mono_idg_changed'/2` with an answer that is no trie node and no clause reference | the type error is reported, the call succeeds, and the answer 0 is queued | the same, but the 0 is not queued: a reader of the queue takes a node by its id. The lazy table is marked as changed as in swipl; its next re-evaluation gets the real answers alone (audit D-1707 item 4). Pin: `test/library/test_s13pin5_swipl.jl` (rows `wrong`, `unbound`, `lazy_wrong` from swipl 11.1.0, `lazy_again` by hand; mutants S13PIN9-1, S13PIN9-2) |
| `src/pl-flag.c` `current_flag/1` | the answers come in the order of a hash table | in the order the flags were made; a flag made between two answers is still visited (`pl_current_flag`, `src/pl-flag.jl`). Pin: `test/core_lang/test_s13ruled1_wb.jl` (mutant S13RULED1-7) |
| `src/pl-rec.c` `ext_size`: a size above 2^63-1 in an external record | read as it is; the callers compare it with the bytes left | refused by the reader (`ext_size`, `src/pl-rec.jl`). Pin: the same file (mutant S13RULED1-8) |
| `src/pl-proc.c` `allocProcedure` (pl-proc.c:341-353) | a collected procedure is used again | never: its memory is Julia's (`destroyVolatileProcedure`, `freeOrphanProcedure`, `src/pl-proc.jl`). Pin: the same file (mutant S13RULED1-9) |
| `src/pl-proc.c` `lingerDefinition` | a compare-and-swap loop on `m->lingering` | the cell is linked under `L_MISC` (`lingerDefinition`, `src/pl-proc.jl`). Pin: the same file (mutant S13RULED1-10) |
| An enumeration of what is in a table, keys that are atoms or functors: `current_op/3`, `current_flag/1`, `current_module/1`, `current_key/1`, `recorded/2,3`, `module_property(M, exports(L))` | the order of a hash table (`src/os/pl-table.c`), which follows the words of the keys | the same order, from a table of the same size, hash and keys (S13ORDER2), for small integers, the atoms of `src/ATOMS` and the functors made of them. The number of any other atom or functor depends on what was read before it, so a key of that kind may come at another place. The set of answers is the same. `current_format_predicate/2` (keys: characters) and `current_arithmetic_function/1` answer in swipl's order. Pin: `test/library/test_s13order2_swipl.jl` (mutants S13ORDER2-1 to -10) |
| An enumeration of what is in a table, the others: `current_prolog_flag/2`, `mutex_property/2`, `message_queue_property/2`, `nb_current/2` (keys: atoms and blobs), `stream_property/2` (keys: addresses) | as above; for the streams the order follows the addresses of the run and cannot be had | the order the things were made in. The set of answers is the same. Pin: `test/core_lang/test_s13ruled2_wb.jl` (mutants S13RULED2-6 to -9) |

## Concurrent use of one object (S13RULED1, audit D-1707)

Seven kinds of concurrent use whose answer depends on how the threads meet were compared with the C at af9e2e7e line by
line. Two follow it with nothing added: the later answers of one `retract/1` (`pl-proc.c:4990-5010`, `pl_retract1_va`; row `g_retract`, from
swipl) and `trie_insert/3` of one key (`pl-trie.c:2716-2738` and `:2799-2868`, `set_trie_value_word` and `trie_insert`). In the other five the
kernel holds something more:

| Item | Upstream | Here |
|---|---|---|
| `src/pl-trie.c` `trie_delete` with pruning | the memory of a pruned node is freed | the node of a freed id stays a node until the id is given out again (`free_trie_node`, `src/pl-trie.jl`). Pin: `test/core_lang/test_s13ruled1_wb.jl` (mutant S13RULED1-3) |
| `src/pl-rec.c` `erase/1` of a record (pl-rec.c:2859-2885) | the reference is looked at before L_RECORD is taken | it is looked at again under the lock: one of two threads succeeds (`pl_erase1_va`, `src/pl-rec.jl`). Pin: the same file (mutant S13RULED1-4) |
| `src/os/pl-fmt.c` `format_predicate/2` (pl-fmt.c:276-277) | the table is made at the first call | it is made with the database (`pl_format_predicate2_va`, `src/os/pl-fmt.jl`). Pin: `test/core_lang/test_s13pklock2_wb.jl` K6 (mutant S13PKLOCK2-11) |
| `src/pl-wrap.c` `'$c_wrap_predicate'/5`, `unwrap_predicate/2` (pl-wrap.c:350-416, :513-546) | a supervisor is one pointer to code that holds its clause reference | code and clause references are two fields: they are replaced under `supervisor_lock`, and a reader finds the references by the code (`supervisor_crefs`, `src/pl-wrap.jl`). No lock covers a whole wrap or unwrap, as in the C. Pin: `test/core_lang/test_s13ruled1_wb.jl` (mutants S13RULED1-5, S13RULED1-6) |
| `src/pl-modul.c` `import_module/2` beside `delete_import_module/2` (pl-modul.c:1834-1847) | the list is followed while it may change | one call reads one list; between two answers both go on by position (`pl_import_module2_va`, `src/pl-modul.jl`). Pin: `test/core_lang/test_s13supers_wb.jl`, and row `g_import` of `test/core_lang/test_s13ruled1_wb.jl`, from swipl |

## Threads as tasks, and the end of the process (S13HALT2)

| place | upstream | here |
|---|---|---|
| `src/pl-thread.c` the threads (pl-thread.c:2620-2639 `pthread_create`): who takes the processor from a thread that computes | the system, at any instruction | a Prolog thread is a Julia task and Julia's scheduler takes nothing from a task: an engine whose database has other threads gives its Julia thread away every 10 ms, at the inference counter's safepoint (`thread_turn_due`, `src/pl-wam.jl`). A foreign call or a unification that makes no inference is not interrupted. Pin: `test/core_lang/test_s13halt2_wb.jl` |
| `src/pl-init.c` the end of a process that did not call `PL_cleanup` | `exit(3)` leaves the threads at work; nothing of Prolog runs | a thread of Julia's that compiles must not work on while the process ends, so an `atexit` hook asks the threads of each database to end, as `exitPrologThreads` does, and waits for their tasks, 10 seconds at most in all (`_exit_await_threads`, `src/pl-thread.jl`): clean-up handlers of those threads run, at_halt/1 goals do not. Pin: `test/core_lang/test_s13halt2_wb.jl` |
| `src/pl-atom.c` `pl_garbage_collect_atoms` (:1418-1477): the queue of a thread that is created and does not run yet | `forThreadLocalDataUnsuspended` passes over it: a message sent to it is not marked through its queue | marked too (`markAtomsCreatedThreads`, `src/pl-thread.jl:4240`), so a queued message's atom is not freed; more atoms are kept (D-1812 item 5). Pin: `test/core_lang/test_s13t1_wb.jl`, fault row GCL2-M2 |
| `src/pl-thread.c` `queue_message` while an atom collection runs | the message is left to the stacks of the sender | marked as it is queued (`src/pl-thread.jl:1884`): the collection may be past this queue already; more atoms are kept (D-1812 item 5). Pin: `test/core_lang/test_s13t1_wb.jl`, fault row GCL2-M4 |

## Library files loaded from source (S13LIBOPT, S13QLFHOME2, audit D-1813 item 3)

swipl installs its library (library/, app/, xpce/) as .qlf files compiled with -O and with library(apply_macros)'s expansion
(`qlf_make/0`, library/prolog_qlfmake.pl:76-87). A home without .qlf files (the default) loads the sources as
`swipl -D source=true` does: no flag is set and nothing is preloaded. `tools/build_home.jl --qlf` writes the .qlf files and
the home then answers as the installation. Tests: `test/library/test_s13libopt_swipl.jl` and
`test/library/test_s13qlfhome_swipl.jl`.

| Item | Upstream installation | Here, home without .qlf |
|---|---|---|
| library predicates on unusual arguments, error contexts, clause bodies | those of the optimised .qlf | those of `swipl -D source=true` |


## Stand-alone saved states (S13STANDALONE)

| Where | Upstream | Here |
| --- | --- | --- |
| `library/qsave.pl` `stand_alone(true)` | the header copied before the zip is the machine program, the flag `executable` | the flag `executable` is `home/bin/swipl`, a shell script: bin/swipl with the project folder written in (`tools/build_home.jl`). The made file needs Julia and that folder; without the folder it says so and ends with status 1. A script is no program of the format `elf`, so the flag `executable_format` does not exist in a process of the start command, and the state is written behind the header, not added with objcopy(1). Pin: `test/core_lang/test_s13standalone_swipl.jl` |
| `library/qsave.pl` `foreign(save)` | the shared objects of the loaded libraries are stored in the state | the static extensions have no object file (their C is Julia here): with one loaded, `foreign(save)` raises `existence_error(architecture_shlib(_), foreign(Name))`. A state made without the option loads them. Pin: the same file |

## Test rows that pin our own answer (S13KNOWN2)

Each was asked of swipl 11.1.0. These have no counterpart we can give.

| what | swipl 11.1.0 | here | why it is forced |
|---|---|---|---|
| `fork_/1` with one Prolog thread (`packages/clib/unix.jl`, DIVERGES (4)) | forks | `NotPortedError` | `fork(2)` copies only the calling thread: the child of a Julia process lacks the runtime's own threads and Julia has no supported way to start them again |
| the path of `libswipl` in `--dump-runtime-variables` (`src/os/pl-prologflag.jl` `set_libswipl`) | `lib/<arch>/libswipl.so.11` | `lib/libswipl.so` under the package | the kernel is a Julia package: there is no shared library and no architecture directory of a build |

## Rows that pin an answer of ours, forced (S13KNOWN1)

| Where | Upstream (swipl 11.1.0) | Here |
| --- | --- | --- |
| flag `resource_database` (`src/os/pl-prologflag.jl`) | the path of `boot.prc` | undefined: there is no resource archive to name, the boot files are read from the sources. Pin: `test/core_lang/test_s13divflag4_swipl.jl` |
| flag `libswipl`, its access (`set_libswipl`) | the path of `libswipl.so`, found by `dladdr`, read-only | no `libswipl.so` exists to find, so the C's own fallback branch runs: the name alone, writable. Pin: `test/core_lang/test_debug_flag_swipl.jl` |
| flag `executable` of a program run by Julia | the path of the `swipl` binary | the file of the running process, which is Julia's binary: the kernel is a library inside it. Pin: `test/core_lang/test_prolog_flag_swipl.jl` |
| `'$foreign_predicate_source'/2` (`src/pl-proc.jl`) | the text `addr2line` finds for the address of the compiled C function | fails: a Julia foreign predicate has no C address and no symbol file for `addr2line`. Pin: `test/core_lang/test_proc1_swipl.jl`, `test_export_import_swipl.jl` |
| standard order of two blobs of one type without a `compare` hook (D-0200) | by the address of the payload, the order in which `malloc` gave the memory | by creation: a Julia object has no address that stays. Pin: `test/core_lang/test_blob.jl` |

## The two inclpr rows (S13GOOD5, audit D-1814 item 3)

Rows 52 and 70 of `test/library/test_s13good2_13_swipl.jl`, which pins both answers of each. No precedent for other rows.

| Row | Upstream (swipl 11.1.0, the reference build) | Here |
| --- | --- | --- |
| 70: `{X >= 0, X =< 10, X*X - 2*X = 0}, solve` | no solution | both roots, `i(0.0,5.0e-324)` and `i(2.0,2.000000000000001)`: each bound is computed in the rounding mode of its statement in `inclpr.c` (`ia_sum`, `ia_difference`), where the reference build computes both bounds rounded up (`packages/inclpr/inclpr.jl`, DIVERGES (2)). The same C built with its rounding modes honoured answers as the kernel does |
| 52: `X + Y = 4, X - Y = 2` over `0..10` | `i(2.0,4.0)-i(0.0,2.0)` | the same. Not a rounding difference: the sign of a tie of `-0.0` and `0.0` in `fmin`, `fmax`, which C leaves open; ours takes the operand order of the reference build (`ia_union`, `ia_intersection`) |

## Vendored files with later commits of upstream (2026-12-31)

The pin is SWI-Prolog 11.1.0 (swipl-devel af9e2e7e). Some vendored files hold later commits of upstream on top of the pin's text; the
commits and the blob ids are the `# SYNCED` list of `tools/swipl_vendor_blobs.txt`, and for `packages/` the row of
`packages/pldoc/doc_library.pl` (730dceb9e) in `tools/vendor_packages.sh`. A test file of the pin that names the older behaviour takes
upstream's own later text (`tests/unprotected/test_sandbox.pl`).

One such commit is adopted in the code and stays without effect: 5e1598561 (11.1.3, `xref_public_list/3` of a module that reexports). It
needs `index((reexport,true), ...)` lines in `library/INDEX.pl`, and that file is the one swipl 11.1.0 writes, which has none. Known
difference of the 11.1.0 line; it ends when the pin moves to 11.1.3.
