# ORIGINAL: the module entry file — includes and exports only; no upstream counterpart.
"""
    LogicKernel

A standalone logic-programming kernel: terms, unification, a clause database, argument
indexing, term tries, SLG tabling and a clause VM — with NO MeTTa semantics. Answers come back
in order with duplicates kept; deduplication and tabling modes are caller options.

The source layout mirrors swipl-devel (see `docs/architecture.md`). Implemented so far: `terms` — the term interface, the default term type
[`Term`](@ref), and SWI-Prolog's standard order of terms ([`compareStandard`](@ref)); `index` —
SWI-Prolog's just-in-time clause indexing (src/pl-index.jl), over the clause lists of
src/pl-incl.jl and src/pl-proc.jl. The index is internal until the clause database gives it a
public API.
"""
module LogicKernel

# ── includes, in dependency order ───────────────────────────────────────────────────────────────
# The layout MIRRORS swipl-devel (user, 2026-10-02): a port of swipl-devel `src/pl-x.c` is
# `src/pl-x.jl`, a port of `boot/x.pl` is `boot/x.jl`; code with no SWI counterpart is in `src/` with
# an `# ORIGINAL:` header. Subsystems are a grouping in docs/architecture.md, not directories.
# tools/port_check.jl enforces all of it.
include("term_interface.jl")   # ORIGINAL — the term interface (settled 2026-10-02)
include("default_term.jl")     # ORIGINAL — Term{G}, the reference implementation
include("pl-hash.jl")          # swipl-devel src/pl-hash.c — MurmurHash2
include("defatom.jl")         # swipl-devel src/defatom.c — cmp_file, the build tool's file comparison (ONES)
include("os/pl-utf8.jl")       # swipl-devel src/os/pl-utf8.c — UTF-8 over a byte buffer
include("pl-umap.jl")          # swipl-devel src/pl-umap.c — the Unicode map (generated: tools/gen_umap.jl)
include("os/pl-ctype.jl")      # swipl-devel src/os/pl-ctype.c — the ASCII character types
include("os/pl-string.jl")     # swipl-devel src/os/pl-string.c — digitValue
include("os/pl-stream.jl")     # swipl-devel src/os/pl-stream.c — the IOSTREAM subset (pl-incl, pl-global hold IOPOS)
include("pl-incl.jl")          # swipl-devel src/pl-incl.h — clause, clause list, index structs
include("../packages/clib/time_types.jl")   # swipl-devel packages/clib/time.c — the event and schedule records (S13CTIME)
include("SWI-Prolog.jl")       # swipl-devel src/SWI-Prolog.h — query flags and return codes
include("../packages/ltx2htm/tex_types.jl")   # swipl-devel packages/ltx2htm/tex.c — the records and statics (S13TEX1)
include("pl-atom.jl")          # swipl-devel src/pl-atom.c — the atom table (generated: tools/gen_atoms.jl; GD holds it)
include("pl-termwalk.jl")      # swipl-devel src/pl-termwalk.c — term agendas (the local data holds two)
include("pl-vmi.jl")           # swipl-devel src/pl-vmi.c — the VM instructions heads compile to (pl-index reads them)
include("pl-index.jl")         # swipl-devel src/pl-index.c — just-in-time clause indexing (LD holds its scratch)
include("pl-funct.jl")         # swipl-devel src/pl-funct.c — the control functors (GD holds them)
include("pl-global.jl")        # swipl-devel src/pl-global.h — the database state (GD, LD)
include("pl-modul.jl")         # swipl-devel src/pl-modul.c — a module's `unknown` flag
include("pl-inline.jl")        # swipl-devel src/pl-inline.h — visibility, generations, keys, bindings
include("pl-prims.jl")         # swipl-devel src/pl-prims.c — the standard order; unification
include("pl-ressymbol.jl")     # swipl-devel src/pl-ressymbol.c — reserved symbols (SWI-7's `[]`)
include("pl-comp.jl")          # swipl-devel src/pl-comp.c — compiling clause heads; clause/2
include("pl-variant.jl")       # swipl-devel src/pl-variant.c — =@=, variant checking
include("pl-termset.jl")       # swipl-devel src/pl-termset.c — term sets: an AA tree of term references ordered by cell address
include("pl-copyterm.jl")      # swipl-devel src/pl-copyterm.c — copy_term/2, copy_term_nat/2, duplicate_term/2
include("pl-rec.jl")           # swipl-devel src/pl-rec.c — recorded terms: compileTermToHeap, copyRecordToGlobal
include("pl-flag.jl")          # swipl-devel src/pl-flag.c — get_flag/2, set_flag/2 over the flag table (FL1; getKeyEx of pl-rec.jl)
include("pl-termhash.jl")      # swipl-devel src/pl-termhash.c — term_hash, variant_sha1/hash
include("pl-bisim.jl")         # swipl-devel src/pl-bisim.c — term_factorized, term_minimal, term_automaton (lane F)
include("pl-coverage.jl")      # swipl-devel src/pl-coverage.c — the '$cov_*' predicates (lane F)
include("pl-prof.jl")          # swipl-devel src/pl-prof.c — the profiler's call tree and '$prof_*' predicates (lane F; collection refuses by name, PROF1)
include("pl-thread.jl")        # swipl-devel src/pl-thread.c — predicate references
include("pl-gc.jl")            # swipl-devel src/pl-gc.c — generations in use, for clause GC; growing the local stack
include("pl-gcmark.jl")        # swipl-devel src/pl-gc.c — the mark phase (G1-3a: mark_variable, the term-reference roots)
include("pl-gcwalk.jl")        # swipl-devel src/pl-gc.c — the mark phase's walk and drivers (G1-3b; after pl-gcmark.jl of G1-3a)
include("pl-gctrail.jl")       # swipl-devel src/pl-gc.c — the trail half: tag_trail, compact_trail, early reset support (G1-4; after pl-gcwalk.jl)
include("pl-gcsweep.jl")       # swipl-devel src/pl-gc.c — the sweep phase and the relocation chains (G1-5; after pl-gcwalk.jl of G1-3b)
include("pl-gccompact.jl")     # swipl-devel src/pl-gc.c — the compaction: compact_global, collect_phase, unsweep_*, the join of the trail half and the sweep (G1-6)
include("pl-gcdriver.jl")      # swipl-devel src/pl-gc.c — the driver: garbageCollect, gcEnsureSpace, tight (G1-6c; AFTER walk, trail, sweep, compact)
include("pl-cont.jl")          # swipl-devel src/pl-cont.c — shift/1: collecting the continuation of a reset/3
include("pl-alloc.jl")         # swipl-devel src/pl-alloc.c — raising a stack overflow; the argument stack
include("pl-wam.jl")           # swipl-devel src/pl-wam.c — the local stack's operations; the query API and the run loop
include("pl-fli.jl")           # swipl-devel src/pl-fli.c — term references; raising an exception
include("pl-attvar.jl")        # swipl-devel src/pl-attvar.c — saveWakeup/restoreWakeup: the pending exception set aside
include("pl-rsort.jl")         # swipl-devel src/pl-rsort.c — sort_r, the reentrant sort with a context argument (SMALLGAP3) and sort_r_arg_swap (ONES)
include("pl-error.jl")         # swipl-devel src/pl-error.c — error terms (the occurs-check error)
include("pl-allocpool.jl")     # swipl-devel src/pl-allocpool.c — the allocation pool the table_space flag and the trie nodes charge (TAB1 TB0)
include("pl-idgset.jl")        # swipl-devel src/pl-idgset.c — the IDG edge sets and the registry of IDG nodes (TAB1 TB6)
include("pl-segstack.jl")      # swipl-devel src/pl-segstack.c — the chunked stack: chunks of raw memory, push/pop/scan/clear (SEGGAP1)
include("pl-dbref.jl")         # swipl-devel src/pl-dbref.c — database references: clause blobs (D1)
include("pl-gmp.jl")           # swipl-devel src/pl-gmp.c — numbers: read, written, promoted, compared
include("pl-arith.jl")         # swipl-devel src/pl-arith.c — evaluation, is/2, the comparisons
include("os/pl-codelist.jl")   # swipl-devel src/os/pl-codelist.c — the text of a code or character list
include("os/pl-option.jl")     # swipl-devel src/os/pl-option.c — option lists (PL_scan_options)
include("os/pl-prologflag.jl") # swipl-devel src/os/pl-prologflag.c — setBackQuotes (write_term's back_quotes)
include("pl-version.jl")        # swipl-devel src/pl-version.c — setGITVersion: the version_git flag (ONES)
include("os/pl-text.jl")       # swipl-devel src/os/pl-text.c — the text a term holds; a stream on it
include("os/pl-os.jl")         # swipl-devel src/os/pl-os.c — the clocks, the environment, Pause (Y1)
include("os/pl-files.jl")      # swipl-devel src/os/pl-files.c — the file name a term holds, delete_file/1 (Y1)
include("os/pl-glob.jl")       # swipl-devel src/os/pl-glob.c — wildcard_match, expand_file_name, directory_files (LB2b)
include("os/pl-cstack.jl")     # swipl-devel src/os/pl-cstack.c — the C-stack fallbacks, named refusals (lane F)
include("pl-assert.jl")        # swipl-devel src/pl-assert.c — __assert_fail, the C assert handler (UNAS1)
include("os/pl-table.jl")      # swipl-devel src/os/pl-table.c — the lock-free hash tables, word -> word (lane F; bucket order)
include("os/pl-file.jl")       # swipl-devel src/os/pl-file.c — the file an open stream reads (the loader); the output redirect, with_output_to/2 (O1B)
include("pl-zip.jl")          # swipl-devel src/pl-zip.c — zip archives: the argument checks, minizip refused by name (lane F, ZIP1)
include("swipl-ld.jl")         # swipl-devel src/swipl-ld.c — the path, option and quoting helpers of the linker driver (TOOLS2)
include("wrap-gcc.jl")        # swipl-devel src/wrap-gcc.c — the PGO compiler wrapper's main (PLAT8)
include("mkvmi.jl")            # swipl-devel src/mkvmi.c — the string and file helpers of the VMI-table reader (TOOLS2)
include("defatom-main.jl")     # swipl-devel src/defatom.c — update_file and main of the atom-table generator (PLAT14)
include("pl-setup.jl")         # swipl-devel src/pl-setup.c — emptying the stacks of a new LD
include("pl-proc.jl")          # swipl-devel src/pl-proc.c — predicates, assert, retract, clause GC
include("pl-srcfile.jl")       # swipl-devel src/pl-srcfile.c — source files: consulting a file (first load)
include("pl-supervisor.jl")    # swipl-devel src/pl-supervisor.c — the code a call enters first
include("pl-trace.jl")         # swipl-devel src/pl-trace.c — prolog_current_frame/1, prolog_current_choice/1
include("pl-pro.jl")           # swipl-devel src/pl-pro.c — callProlog, sig_atomic/1, abort/0
include("pl-init.jl")          # swipl-devel src/pl-init.c — PL_cleanup, the clean-up halt/1 ends with (HALT1)
include("pl-bf.jl")            # swipl-devel src/pl-bf.c — the allocation hooks of LibBF (MISC3, TAIL3)
include("pl-event.jl")         # swipl-devel src/pl-event.c — event lists, prolog_listen/2,3, prolog_unlisten/2, callEventHook
include("pl-transaction.jl")  # swipl-devel src/pl-transaction.c — transactions: commit, discard, $transaction/2,3, $snapshot/1 (TX1)
include("pl-undo.jl")         # swipl-devel src/pl-undo.c — undo/1: goals run when a trailed assignment is undone (TX1e)
include("pl-mutex.jl")         # swipl-devel src/pl-mutex.c — user mutexes, with_mutex/2 (THR-T12)
include("pl-bag.jl")           # swipl-devel src/pl-bag.c — the bags of findall/3
include("pl-gvar.jl")          # swipl-devel src/pl-gvar.c — global variables: b_setval, nb_setval, nb_current …
include("pl-list.jl")          # swipl-devel src/pl-list.c — is_list/1, '$length'/2, sort/2, msort/2, keysort/2
include("pl-dict.jl")          # swipl-devel src/pl-dict.c — is_dict/1,2, dict_create/3, put_dict/3, select_dict/3, get_dict/3
include("pl-btree.jl")         # swipl-devel src/pl-btree.c — '$btree_find_node'/5, the AVL search of library(assoc) (DICT-REC)
include("pl-tabling.jl")       # swipl-devel src/pl-tabling.c — '$tbl_trienode'/1, '$tbl_is_trienode'/1 (TAB1-min)
include("pl-wrap.jl")          # swipl-devel src/pl-wrap.c — the closure blob, '$c_wrap_predicate'/5 (TAB1-min)
include("pl-trie.jl")          # swipl-devel src/pl-trie.c — the trie, its children blocks, node chunks and blob (TAB1 TR1)
include("pl-op.jl")            # swipl-devel src/pl-op.c — the operator tables, op/3
include("pl-write.jl")         # swipl-devel src/pl-write.c — the NaN helpers and the quoting rules the reader needs
include("os/dtoa.jl")          # swipl-devel src/os/dtoa.c — Gay's dtoa: the Bigint helpers, hexadecimal floats (gethex), dtoa (DTOAGAP1)
include("pl-sys.jl")           # swipl-devel src/pl-sys.c — getenv/2, setenv/2, unsetenv/1, get_time/1, sleep/1 (Y1)
include("pl-dde.jl")           # swipl-devel src/pl-dde.c — the Windows DDE client and server over a seam (PLAT1; the DDEML calls refused by name)
include("pl-read.jl")          # swipl-devel src/pl-read.c — the scanner (R1c) and the parser (R1d): read_term, term_to_atom
include("pl-qlf.jl")           # swipl-devel src/pl-qlf.c — the boot compilation of a source file (LB3; no state file)
include("pl-string.jl")        # swipl-devel src/pl-string.c — the string predicates: atom_string/2, split_string/4, sub_string/5 (T2)
include("os/pl-fmt.jl")        # swipl-devel src/os/pl-fmt.c — format/2,3, format_predicate/2 (O1A)
include("pl-dwim.jl")          # swipl-devel src/pl-dwim.c — dwim_match/3, '$dwim_predicate'/2 (DWIM1)
include("os/pl-ctype-pred.jl") # swipl-devel src/os/pl-ctype.c — char_type/2, code_type/2 (CT1b; needs the FLI, so loaded after the kernel)
include("os/pl-libtai.jl")    # swipl-devel src/libtai/ — the calendar-time and leap-second pieces pl-tai.c uses (TAI1)
include("os/pl-tai.jl")       # swipl-devel src/os/pl-tai.c — stamp_date_time/3, date_time_stamp/2 (TAI1; needs the FLI, so loaded after the kernel)
include("os/pl-locale.jl")    # swipl-devel src/os/pl-locale.c — locale_create/3, locale_property/2, set_locale/1 (CT1 LOCALE; needs the FLI, so loaded after the kernel)
include("os/windows/uxnt.jl")      # swipl-devel src/os/windows/uxnt.c, utf8.c, ssl_applink.c (PLAT5)
include("../packages/clib/error.jl")   # swipl-devel packages/clib/error.c — pl_error, ERR_ERRNO only (FILESEX-1)
include("../packages/clib/files.jl")   # swipl-devel packages/clib/files.c — set_time_file/3, link_file/3, file_mode_/2, chmod_/2 (FILESEX-1)
include("pl-load.jl")          # swipl-devel src/pl-load.c — '$activate_static_extension'/1 and bindForeign (FILESEX-1)
include("zlib4pl.jl")          # packages/zlib/zlib4pl.c — the carrier binding: the typed ccall wrappers of libz (Zlib_jll), the z_stream/gz_header records (ZLIB1 piece Z1; reusable by the zip port; no UPSTREAM header: packages/zlib is a gitlink)
include("minizip/ioapi.jl")    # swipl-devel src/minizip/ioapi.c, ioapi.h and the three archive sources of src/pl-zip.c — the IO layer of the minizip hand port (ZIP1-1)
include("minizip/unzip.jl")    # swipl-devel src/minizip/unzip.c, unzip.h — the reader: structs, central-directory search, unzOpen2_64, unzClose, unzClone (ZIP1-1, part 1)
include("minizip/zip.jl")      # swipl-devel src/minizip/zip.c, zip.h — the writer, part 1: the structs, zipOpen2_64, zipOpenNewFileInZip4_64, the local header writer (ZIP1-4a)
include("../packages/nlp/snowball_runtime.jl")   # libstemmer_c/runtime: the run time of the stemmers (S13SNOW1)
include("../packages/nlp/stemmer/stem_UTF_8_danish.jl")   # generated by tools/snowball_c2jl.py
include("../packages/nlp/stemmer/stem_UTF_8_dutch.jl")   # generated by tools/snowball_c2jl.py
include("../packages/nlp/stemmer/stem_UTF_8_english.jl")   # generated by tools/snowball_c2jl.py
include("../packages/nlp/stemmer/stem_UTF_8_finnish.jl")   # generated by tools/snowball_c2jl.py
include("../packages/nlp/stemmer/stem_UTF_8_french.jl")   # generated by tools/snowball_c2jl.py
include("../packages/nlp/stemmer/stem_UTF_8_german.jl")   # generated by tools/snowball_c2jl.py
include("../packages/nlp/stemmer/stem_UTF_8_hungarian.jl")   # generated by tools/snowball_c2jl.py
include("../packages/nlp/stemmer/stem_UTF_8_italian.jl")   # generated by tools/snowball_c2jl.py
include("../packages/nlp/stemmer/stem_UTF_8_norwegian.jl")   # generated by tools/snowball_c2jl.py
include("../packages/nlp/stemmer/stem_UTF_8_porter.jl")   # generated by tools/snowball_c2jl.py
include("../packages/nlp/stemmer/stem_UTF_8_portuguese.jl")   # generated by tools/snowball_c2jl.py
include("../packages/nlp/stemmer/stem_UTF_8_romanian.jl")   # generated by tools/snowball_c2jl.py
include("../packages/nlp/stemmer/stem_UTF_8_russian.jl")   # generated by tools/snowball_c2jl.py
include("../packages/nlp/stemmer/stem_UTF_8_spanish.jl")   # generated by tools/snowball_c2jl.py
include("../packages/nlp/stemmer/stem_UTF_8_swedish.jl")   # generated by tools/snowball_c2jl.py
include("../packages/nlp/stemmer/stem_UTF_8_turkish.jl")   # generated by tools/snowball_c2jl.py
include("../packages/nlp/stemmer/modules_utf8.jl")   # generated: the module table
include("../packages/nlp/libstemmer.jl")   # libstemmer_c/libstemmer/libstemmer_utf8.c
include("../packages/nlp/isub.jl")   # packages/nlp/isub.c — the string similarity
include("../packages/sgml/sgmldefs.jl")   # packages/sgml/sgmldefs.h — ichar and the limits
include("../packages/sgml/utf8.jl")   # packages/sgml/utf8.c, utf8.h
include("../packages/sgml/util.jl")   # packages/sgml/util.c, util.h
include("../packages/sgml/model_h.jl")   # packages/sgml/model.h, the records of model.c
include("../packages/sgml/dtd.jl")   # packages/sgml/dtd.h — the constants and records of a DTD
include("../packages/sgml/charmap.jl")   # packages/sgml/charmap.c
include("../packages/sgml/model.jl")   # packages/sgml/model.c, model.h — the content-model state engine
include("../packages/sgml/xmlns_h.jl")   # packages/sgml/xmlns.h — a name space binding
include("../packages/sgml/parser_h.jl")   # packages/sgml/parser.h — the parser records
include("../packages/ssl/crypt_blowfish.jl")   # packages/ssl/crypt_blowfish.c — bcrypt
include("../packages/semweb/murmur.jl")   # packages/semweb/murmur.c, murmur.h
include("../packages/semweb/hash.jl")   # packages/semweb/hash.c — a set of pointers
include("../packages/sgml/xml_unicode.jl")   # packages/sgml/xml_unicode.c — XML character classes (generated)
include("../packages/semweb/turtle_chars.jl")   # packages/semweb/turtle_chars.c — the PN_CHARS classes
include("../packages/semweb/unicode_map.jl")   # packages/semweb/unicode_map.c — the collation table of the RDF database
include("pl-main.jl")          # swipl-devel src/pl-main.c — force_malloc_dependency, __asan_default_options (MISC3)
include("pl-main-win.jl")      # swipl-devel src/pl-main.c — the Windows names: consoleHandlerRoutine, claim_control_c, wmain (PLAT20)
include("../packages/utf8proc/uniname_types.jl")   # swipl-devel packages/utf8proc/uniname.h — the enumeration record
include("../packages/utf8proc/uniname.jl")   # packages/utf8proc/uniname.c — the name table
include("../packages/table/table_types.jl")   # swipl-devel packages/table/order.h — the records of library(table)
include("../packages/pcre/pcre4pl_types.jl")   # swipl-devel packages/pcre/pcre4pl.c — the compiled pattern records
include("../packages/bdb/bdb4pl_types.jl")   # swipl-devel packages/bdb/bdb4pl.h — the database and environment records
include("../packages/jpl/jpl_types.jl")   # swipl-devel packages/jpl/src/main/c/jpl.c — the records and statics
include("pl-ext.jl")           # swipl-devel src/pl-ext.c — registering the built-ins; their dispatch
include("gd_template.jl")       # ORIGINAL — the template database: a copy of a booted PL_global_data{T} per new database (LB4 b1, dormant)
include("boot_image.jl")       # ORIGINAL — the readers of a booted database: T1 predicates, T3 source files (LB4 b1-3)
include("precompile_workload.jl")  # ORIGINAL — the hot paths, compiled at precompile time (LAST)

# ── exports ─────────────────────────────────────────────────────────────────────────────────────
# the term interface (src/term_interface.jl)
export Kind, VAR, SYM, GND, EXPR
export kind, term_type,
    nchildren, child, sym_key, sym_hash, var_key, gnd_key, gnd_equal, atomic_compare
export mk_var, mk_expr, is_ground, is_ground_walk, KERNEL_VAR_BASE
# …and its Prolog layer (Q1): symbols, grounded values, reserved symbols, numbers by kind
export mk_sym, mk_gnd, mk_reserved_symbol, is_reserved_symbol, mk_blob, is_blob, blob_type,
    blob_handle, blob_rank, mk_nil, is_nil, is_pair
export sym_text, sym_first_byte
export NumKind, NUM_NONE, NUM_INTEGER, NUM_RATIONAL, NUM_FLOAT, NUM_STRING, NUM_OTHER
export number_kind,
    integer_is_int64, int64_value, bigint_value, rational_value, float_value,
    string_value
# the standard order of terms — SWI-Prolog's name (src/pl-prims.jl) — and the leaf comparisons an
# implementation's `atomic_compare` is built from (it alone can see names and values)
export compareStandard
export compareAtoms,
    compareAtomsBlob, compareStrings, compare_neq_floats, compare_mixed_float_rational
export compareReservedSymbol
# the default term type (src/default_term.jl)
export Term, DefaultTerm, sym_term, gnd_term, var_term, gnd_value_key, sym_name, gnd_value
# running Prolog from Julia (README "Using it from Julia"): the query, stable from v0.1.0-pre.1
# (src/pl-wam.jl), and the loader (`load_file!`: boot/init.pl's load_files/2 since LB4 b2, src/pl-wam.jl)
export query_answers, PrologException, load_file!

end # module LogicKernel
