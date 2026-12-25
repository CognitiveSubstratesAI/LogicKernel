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
| packages/cpp | a C++ header interface to the foreign language interface: `SWI-cpp.h`, `SWI-cpp2.h`, `SWI-cpp2.cpp`, `SWI-cpp2-plx.h` and `SWI-cpp2-atommap.h` are installed for C++ code to build foreign predicates with (documented in `pl2cpp.plx`; `likes.cpp` is the example, `test_cpp.pl` and `test_ffi.pl` the tests of the headers) | not ported, a forced difference: a C++ header interface has no meaning for a Julia kernel. Nothing here replaces it: there is no C++ interface to the kernel, and the headers' tests have no counterpart |
| packages/semweb `rdf_db.c` `rdf_print_predicate_cloud`: a first argument that names no predicate | the result -1 of `get_existing_predicate` counts as true, so the function goes on with a predicate that was not filled | the pending error is raised: there is no unfilled pointer to go on with. Pinned by the second test set of `test/library/test_s13divsem_debug_swipl.jl` |
| packages/ssl `test_ssl.pl`: three test keys | the file holds an EC private key and an Ed25519 private and public key as text (`ec_private_key_pem/1`, `ed25519_private_key_pem/1`, `ed25519_public_key_pem/1`) | the text is removed; the three predicates read `ec.key`, `ed25519.key` and `ed25519.pub` from the directory named by `LK_SSL_TEST_KEYS`, which the driver `test/library/ssl_test_keys.jl` makes with the openssl program in a temporary directory removed afterwards (no openssl: it fails, naming the program). The certificate files of the other units are made the same way, by a port of `mkcerts.pl.in` and the steps of upstream's `etc/README`, in a temporary directory with copies of `test_ssl.pl` and `https.pl`: no certificate or key file is committed. Pinned by `test/library/test_s13plt_ssl.jl` |
| packages/jpl `jpl.c` `predspecs`, `install`: how Java reaches the natives | the JVM finds each native as an exported symbol of libjpl, which `Prolog.java` loads by name | jpl.c is ported into Julia: RegisterNatives with `@cfunction` entries in place of exported symbols. Pin: `test/foreign/test_s13jplp12_jpl.jl` (Java calls `get_syntax` and `thread_self`; mutant JPLP12-1 drops one registration) |
| packages/jpl `jpl.pl` `load_foreign_library(foreign(libjpl))` | `dlopen`s libjpl and runs its install function | there is no libjpl: `open_shared_object` answers the name "libjpl" with an entry for the ported code, whose install function `call_shared_object_function/2` runs; `Prolog.java`'s own load is given the libjvm already loaded (`JPL.setNativeLibraryPath`). Pin: the same file |
| `src/pl-load.c` `open_shared_object`: the name of a static extension, `load_foreign_library(foreign(inclpr))` in library(inclpr) | `dlopen`s the package's shared object; without one the open raises `shared_object(open, _)` (pl-load.c:297-302) | the packages' C is ported, so there is no object: after `dlopen` has failed, a name of the table `static_extensions` gets an entry for the ported code, as "libjpl" does; every other name raises as in swipl. Pin: `test/library/test_s13ex3_swipl.jl` (mutants S13CIFIX22-1 and S13CIFIX22-4) |
