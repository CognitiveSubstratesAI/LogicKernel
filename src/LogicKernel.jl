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
include("os/pl-osnum.jl")        # ORIGINAL — the numbers of the C headers on Linux and macOS (S13PLAT)
include("pl-hash.jl")          # swipl-devel src/pl-hash.c — MurmurHash2
include("defatom.jl")         # swipl-devel src/defatom.c — cmp_file, the build tool's file comparison (ONES)
include("os/pl-utf8.jl")       # swipl-devel src/os/pl-utf8.c — UTF-8 over a byte buffer
include("pl-umap.jl")          # swipl-devel src/pl-umap.c — the Unicode map (generated: tools/gen_umap.jl)
include("os/pl-ctype.jl")      # swipl-devel src/os/pl-ctype.c — the ASCII character types
include("os/pl-string.jl")     # swipl-devel src/os/pl-string.c — digitValue
include("os/pl-stream.jl")     # swipl-devel src/os/pl-stream.c — the IOSTREAM subset (pl-incl, pl-global hold IOPOS)
include("pl-incl.jl")          # swipl-devel src/pl-incl.h — clause, clause list, index structs
include("../packages/clib/time_types.jl")   # swipl-devel packages/clib/time.c — the event and schedule records (S13CTIME)
include("../packages/table/table_types.jl")  # swipl-devel packages/table/order.h — the order table record (S13TAB)
include("../packages/bdb/bdb4pl_types.jl")   # swipl-devel packages/bdb/bdb4pl.h — the database and environment records (S13BDB)
include("../packages/pcre/pcre4pl_types.jl")   # swipl-devel packages/pcre/pcre4pl.c — the compiled pattern records
include("../packages/yaml/yaml4pl_types.jl")   # swipl-devel packages/yaml/yaml4pl.c — what libyaml hands to the handlers (S13SYNCP)
include("../packages/utf8proc/uniname_types.jl")   # swipl-devel packages/utf8proc/uniname.h — the enumeration record
include("../packages/jpl/jpl_types.jl")   # swipl-devel packages/jpl/src/main/c/jpl.c — the records and statics (S13JPL1)
include("SWI-Prolog.jl")       # swipl-devel src/SWI-Prolog.h — query flags and return codes
include("../packages/ltx2htm/tex_types.jl")   # swipl-devel packages/ltx2htm/tex.c — the records and statics (S13TEX1)
include("pl-atom.jl")          # swipl-devel src/pl-atom.c — the atom table (generated: tools/gen_atoms.jl; GD holds it)
include("pl-termwalk.jl")      # swipl-devel src/pl-termwalk.c — term agendas (the local data holds two)
include("pl-vmi.jl")           # swipl-devel src/pl-vmi.c — the VM instructions heads compile to (pl-index reads them)
include("pl-index.jl")         # swipl-devel src/pl-index.c — just-in-time clause indexing (LD holds its scratch)
include("pl-funct.jl")         # swipl-devel src/pl-funct.c — the control functors (GD holds them)
include("os/pl-buffer.jl")     # swipl-devel src/os/pl-buffer.c — growable byte buffers, the stack of string buffers (BUF1)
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
include("pl-prof.jl")          # swipl-devel src/pl-prof.c — the profiler: call tree, clocks, sampling, '$prof_*' predicates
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
include("pl-segstack.jl")      # swipl-devel src/pl-segstack.c — the chunked stack: chunks of raw memory, push/pop/scan/clear (SEGGAP1)
include("pl-idgset.jl")        # swipl-devel src/pl-idgset.c — the IDG edge sets and the registry of IDG nodes (TAB1 TB6)
include("pl-dbref.jl")         # swipl-devel src/pl-dbref.c — database references: clause blobs (D1)
include("pl-gmp.jl")           # swipl-devel src/pl-gmp.c — numbers: read, written, promoted, compared
include("pl-arith.jl")         # swipl-devel src/pl-arith.c — evaluation, is/2, the comparisons
include("os/pl-codelist.jl")   # swipl-devel src/os/pl-codelist.c — the text of a code or character list
include("os/pl-option.jl")     # swipl-devel src/os/pl-option.c — option lists (PL_scan_options)
include("os/pl-prologflag.jl") # swipl-devel src/os/pl-prologflag.c — setBackQuotes (write_term's back_quotes)
include("pl-version.jl")        # swipl-devel src/pl-version.c — setGITVersion: the version_git flag (ONES)
include("os/pl-text.jl")       # swipl-devel src/os/pl-text.c — the text a term holds; a stream on it
include("os/pl-os.jl")         # swipl-devel src/os/pl-os.c — the clocks, the environment, Pause (Y1)
include("os/pl-spawn.jl")      # ORIGINAL — posix_spawn and waitpid for System, Sopen_pipe and library(process) (S13SHELL)
include("os/pl-files.jl")      # swipl-devel src/os/pl-files.c — the file name a term holds, delete_file/1 (Y1)
include("os/pl-glob.jl")       # swipl-devel src/os/pl-glob.c — wildcard_match, expand_file_name, directory_files (LB2b)
include("os/pl-cstack.jl")     # swipl-devel src/os/pl-cstack.c — the C-stack fallbacks and CStackSize (lane F)
include("pl-assert.jl")        # swipl-devel src/pl-assert.c — __assert_fail, the C assert handler (UNAS1)
include("os/pl-table.jl")      # swipl-devel src/os/pl-table.c — the lock-free hash tables, word -> word (lane F; bucket order)
include("os/pl-file.jl")       # swipl-devel src/os/pl-file.c — the file an open stream reads (the loader); the output redirect, with_output_to/2 (O1B)
include("pl-setup.jl")         # swipl-devel src/pl-setup.c — emptying the stacks of a new LD
include("pl-proc.jl")          # swipl-devel src/pl-proc.c — predicates, assert, retract, clause GC
include("pl-srcfile.jl")       # swipl-devel src/pl-srcfile.c — source files: consulting a file (first load)
include("pl-main.jl")          # swipl-devel src/pl-main.c — force_malloc_dependency, __asan_default_options (MISC3)
include("pl-main-win.jl")      # swipl-devel src/pl-main.c — the Windows names: consoleHandlerRoutine, claim_control_c, wmain (PLAT20)
include("pl-supervisor.jl")    # swipl-devel src/pl-supervisor.c — the code a call enters first
include("pl-trace.jl")         # swipl-devel src/pl-trace.c — prolog_current_frame/1, prolog_current_choice/1
include("pl-util.jl")          # swipl-devel src/pl-util.c — isUserSystemPredicate, notImplemented
include("pl-pro.jl")           # swipl-devel src/pl-pro.c — callProlog, sig_atomic/1, abort/0
include("pl-debug.jl")         # swipl-devel src/pl-debug.c — the debug topics, prolog_debug/1, prolog_nodebug/1 (S13DL, MISC1)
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
include("pl-btree.jl")         # swipl-devel src/pl-btree.c — '$btree_avl_put'/4, '$btree_avl_get'/3: the AVL trees of library(assoc) in the kernel
include("pl-tabling.jl")       # swipl-devel src/pl-tabling.c — '$tbl_trienode'/1, '$tbl_is_trienode'/1 (TAB1-min)
include("pl-wrap.jl")          # swipl-devel src/pl-wrap.c — the closure blob, '$c_wrap_predicate'/5 (TAB1-min)
include("pl-trie.jl")          # swipl-devel src/pl-trie.c — the trie, its children blocks, node chunks and blob (TAB1 TR1)
include("pl-op.jl")            # swipl-devel src/pl-op.c — the operator tables, op/3
include("pl-write.jl")         # swipl-devel src/pl-write.c — the NaN helpers and the quoting rules the reader needs
include("os/dtoa.jl")          # swipl-devel src/os/dtoa.c — Gay's dtoa: the Bigint helpers, hexadecimal floats (gethex), dtoa (DTOAGAP1)
include("pl-sys.jl")           # swipl-devel src/pl-sys.c — getenv/2, setenv/2, unsetenv/1, get_time/1, sleep/1 (Y1)
include("pl-dde.jl")           # swipl-devel src/pl-dde.c — the Windows DDE client and server over a seam (PLAT1; the DDEML calls refused by name)
include("pl-ntconsole.jl")     # swipl-devel src/pl-ntconsole.c — the Windows console: the ANSI-escape machine and the stream functions over a seam (PLAT3)
include("pl-read.jl")          # swipl-devel src/pl-read.c — the scanner (R1c) and the parser (R1d): read_term, term_to_atom
include("pl-qlf.jl")           # swipl-devel src/pl-qlf.c — the boot compilation of a source file (LB3; no state file)
include("pl-string.jl")        # swipl-devel src/pl-string.c — the string predicates: atom_string/2, split_string/4, sub_string/5 (T2)
include("os/pl-fmt.jl")        # swipl-devel src/os/pl-fmt.c — format/2,3, format_predicate/2 (O1A)
include("pl-dwim.jl")          # swipl-devel src/pl-dwim.c — dwim_match/3, '$dwim_predicate'/2 (DWIM1)
include("os/pl-ctype-pred.jl") # swipl-devel src/os/pl-ctype.c — char_type/2, code_type/2 (CT1b; needs the FLI, so loaded after the kernel)
include("os/pl-libtai.jl")    # swipl-devel src/libtai/ — the calendar-time and leap-second pieces pl-tai.c uses (TAI1)
include("os/pl-tai.jl")       # swipl-devel src/os/pl-tai.c — stamp_date_time/3, date_time_stamp/2 (TAI1; needs the FLI, so loaded after the kernel)
include("os/pl-locale.jl")    # swipl-devel src/os/pl-locale.c — locale_create/3, locale_property/2, set_locale/1 (CT1 LOCALE; needs the FLI, so loaded after the kernel)
include("pl-term.jl")         # swipl-devel src/pl-term.c — the tty_* predicates (S13DQ)
include("pl-nt.jl")           # swipl-devel src/pl-nt.c — the MS-Windows platform layer: Win32 calls as injected callables (PLAT2, PLAT4)
include("os/windows/uxnt.jl")      # swipl-devel src/os/windows/uxnt.c, utf8.c, ssl_applink.c (PLAT5)
include("os/windows/win32.jl")     # ORIGINAL — the Win32 API as typed foreign calls, behind Sys.iswindows() (S13WIN0)
include("os/windows/win32_nt.jl")  # ORIGINAL — the Win32 API calls of pl-nt.c, pl-stream.c and pl-main.c, behind Sys.iswindows() (S13WIN1)
include("os/windows/uxnt-win.jl")  # swipl-devel src/os/windows/uxnt.c — its Win32 and CRT calls, behind Sys.iswindows() (S13WIN1)
include("os/windows/pl-files-win.jl")   # swipl-devel src/os/pl-files.c — the O_XOS branches, and the POSIX names of uxnt.h (S13PLAT7)
include("os/windows/pl-stream-win.jl")   # swipl-devel src/os/pl-stream.c — the Windows names: Swinhandle, Swinsock, ... (S13WIN1)
include("os/windows/pl-ntconsole-win.jl")   # swipl-devel src/pl-ntconsole.c — its Win32 calls and the standard streams, behind Sys.iswindows() (S13PLAT5)
include("os/windows/pl-os-win.jl") # swipl-devel src/os/pl-os.c — the O_XOS and O_HASDRIVES branches (S13WIN1)
include("../packages/clib/error.jl")   # swipl-devel packages/clib/error.c — pl_error, ERR_ERRNO only (FILESEX-1)
include("../packages/clib/win_error.jl")   # swipl-devel packages/clib/win_error.c — WinError, win_error, behind Sys.iswindows() (S13REST1)
include("../packages/clib/files.jl")   # swipl-devel packages/clib/files.c — set_time_file/3, link_file/3, file_mode_/2, chmod_/2 (FILESEX-1)
include("../packages/clib/form.jl")   # swipl-devel packages/clib/form.c — the data of a WWW form (S13CCGI)
include("../packages/clib/cgi.jl")   # swipl-devel packages/clib/cgi.c — cgi_get_form/1 (S13CCGI)
include("../packages/clib/unix.jl")   # swipl-devel packages/clib/unix.c — the foreign half of library(unix); fork_/1 refused (S13CUNIX)
include("../packages/clib/time.jl")    # swipl-devel packages/clib/time.c — alarm/3,4, current_alarms/5 (S13CTIME)
include("../packages/clib/uri.jl")    # swipl-devel packages/clib/uri.c — the foreign half of library(uri) (S13CURI)
include("../packages/clib/md5.jl")   # swipl-devel packages/clib/md54pl.c, md5.c — library(md5) (S13CHASH)
include("../packages/clib/sha.jl")   # swipl-devel packages/clib/sha4pl.c, sha1/ — library(sha) (S13CSHA)
include("../packages/clib/md5passwd.jl")   # swipl-devel packages/clib/md5passwd.c — the $1$ password hash (S13CCRY)
include("../packages/clib/bsd-crypt.jl")   # swipl-devel packages/clib/bsd-crypt.c — DES crypt(3) where libcrypt is missing (S13CLIBC)
include("../packages/clib/crypt.jl")   # swipl-devel packages/clib/crypt.c — library(crypt) (S13CCRY)
include("../packages/clib/hash_stream.jl")   # swipl-devel packages/clib/hash_stream.c — library(hash_stream) (S13CCRY)
include("../packages/clib/process.jl")   # swipl-devel packages/clib/process.c — the foreign half of library(process)
include("../packages/clib/uid.jl")    # swipl-devel packages/clib/uid.c — the foreign half of library(uid) (S13CUID)
include("../packages/clib/readutil.jl")   # swipl-devel packages/clib/readutil.c — read_line_to_codes/2,3, read_stream_to_codes/2,3 (S13CREAD)
include("../packages/clib/memfile.jl")   # swipl-devel packages/clib/memfile.c — library(memory_file) (S13CMEMF)
include("../packages/clib/prolog_stream.jl")   # swipl-devel packages/clib/prolog_stream.c — open_prolog_stream/4 (S13CPSTR)
include("../packages/clib/rlimit.jl")   # swipl-devel packages/clib/rlimit.c — rlimit/3, library(rlimit) (S13CRLIM)
include("../packages/clib/syslog.jl")   # swipl-devel packages/clib/syslog.c — library(syslog) (S13CRLIM)
include("../packages/clib/mallocinfo.jl")   # swipl-devel packages/clib/mallocinfo.c — library(mallocinfo) (S13CRLIM)
include("../packages/clib/streaminfo.jl")   # swipl-devel packages/clib/streaminfo.c — the foreign half of library(streaminfo) (S13CSTRI)
include("../packages/clib/uuid.jl")   # swipl-devel packages/clib/uuid.c — ossp_uuid/2 over libossp-uuid (S13CSTRI)
include("../packages/clib/sched.jl")   # swipl-devel packages/clib/sched.c — library(sched) (S13CSCHD)
include("../packages/clib/nonblockio.jl")   # swipl-devel packages/clib/nonblockio.c — the TCP/IPv4 calls (S13CSOCK)
include("../packages/clib/socket.jl")   # swipl-devel packages/clib/socket.c, sockcommon.c — the foreign half of library(socket), TCP/IPv4 (S13CSOCK)
include("../packages/http/websocket.jl")   # swipl-devel packages/http/websocket.c — the foreign half of library(http/websocket) (S13H2)
include("../packages/table/error.jl")     # swipl-devel packages/table/error.c — the warnings of library(table) (S13TAB)
include("../packages/table/order.jl")     # swipl-devel packages/table/order.c — order tables and string comparison (S13TAB)
include("../packages/table/table.jl")     # swipl-devel packages/table/table.c — external tables (S13TAB2)
include("../packages/inclpr/inclpr.jl")   # swipl-devel packages/inclpr/inclpr.c — the interval arithmetic of library(inclpr) (S13INCL)
# swipl-devel packages/sgml: the SGML/XML library (S13SG1, S13SG2)
include("../packages/sgml/sgmldefs.jl")   # packages/sgml/sgmldefs.h — ichar and the limits
include("../packages/sgml/utf8.jl")   # packages/sgml/utf8.c, utf8.h
include("../packages/sgml/util.jl")   # packages/sgml/util.c, util.h
include("../packages/sgml/model_h.jl")   # packages/sgml/model.h, the records of model.c
include("../packages/sgml/dtd.jl")   # packages/sgml/dtd.h — the constants and records of a DTD
include("../packages/sgml/charmap.jl")   # packages/sgml/charmap.c
include("../packages/sgml/model.jl")   # packages/sgml/model.c, model.h — the content-model state engine
include("../packages/sgml/xmlns_h.jl")   # packages/sgml/xmlns.h — a name space binding
include("../packages/sgml/parser_h.jl")   # packages/sgml/parser.h — the parser records
include("../packages/sgml/xmlns.jl")   # packages/sgml/xmlns.c — xmlns_find, xmlns_free
include("../packages/sgml/xml_unicode.jl")   # packages/sgml/xml_unicode.c (generated)
include("../packages/sgml/error.jl")   # packages/sgml/error.c — sgml2pl_error
include("../packages/sgml/quote.jl")   # packages/sgml/quote.c
include("../packages/sgml/catalog.jl")   # packages/sgml/catalog.c, catalog.h
include("../packages/sgml/parser.jl")   # packages/sgml/parser.c — the SGML/XML parser (S13SPJ)
include("../packages/sgml/xsd.jl")   # packages/sgml/xsd.c — xsd_number_string/2, xsd_time_string/3 (S13SG3)
include("../packages/sgml/sgml2pl.jl")   # packages/sgml/sgml2pl.c — install_sgml2pl (before pl-load.jl)
include("../packages/sgml/sgml.jl")   # packages/sgml/sgml.c — the standalone program (sgml_main)
include("../packages/sgml/prolog.jl")   # packages/sgml/prolog.c, dtd2pl.c — a DTD as Prolog facts
# swipl-devel packages/http: the foreign library http_stream (S13H1)
include("../packages/http/http_stream.jl")   # packages/http/http_stream.c — the types and install_http_stream (before pl-load.jl)
include("../packages/http/http_chunked.jl")   # packages/http/http_chunked.c — the chunked transfer encoding filter
include("../packages/http/cgi_stream.jl")   # packages/http/cgi_stream.c — the CGI stream (S13H3)
include("../packages/http/stream_range.jl")   # packages/http/stream_range.c — stream_range_open/3
include("../packages/archive/archive4pl.jl")   # packages/archive/archive4pl.c — library(archive) (S13ARCH)
include("../packages/bdb/bdb4pl.jl")        # packages/bdb/bdb4pl.c — Berkeley DB (S13BDB)
include("../packages/redis/redis4pl.jl")    # packages/redis/redis4pl.c — the RESP protocol on a stream (S13REDIS)
# swipl-devel packages/swipy/janus: library(janus), Python through libpython (S13JANUS1-10); in this order, before pl-load.jl
include("../packages/swipy/janus.jl")             # janus.c — the blob, errors and names
include("../packages/swipy/hash.jl")              # hash.c — the module table
include("../packages/swipy/janus_from_prolog.jl") # janus.c — Prolog to Python
include("../packages/swipy/janus_unify.jl")       # janus.c — Python to Prolog
include("../packages/swipy/janus_call.jl")        # janus.c — evaluation and py_call
include("../packages/swipy/mod_swipl.jl")         # mod_swipl.c — calls from Python into Prolog
include("../packages/swipy/mod_swipl_module.jl")  # mod_swipl.c — queries, engines, the _swipl module
include("../packages/swipy/janus_init.jl")        # janus.c — initialisation, records, module import, the GIL
include("../packages/swipy/janus_run.jl")         # janus.c — py_iter, py_run, install_janus
include("../packages/semweb/turtle_chars.jl")   # packages/semweb/turtle_chars.c — RDF character classes (S13RDF1)
include("../packages/semweb/ntriples.jl")   # packages/semweb/ntriples.c — library(semweb/rdf_ntriples) (S13RDF1)
include("../packages/ssl/cryptolib.jl")      # packages/ssl/cryptolib.c — the helpers of the ssl package (S13SSL1)
include("../packages/ssl/crypt_blowfish.jl")  # packages/ssl/crypt_blowfish.c — bcrypt (S13SSL4)
include("../packages/ssl/crypto4pl.jl")      # packages/ssl/crypto4pl.c — library(crypto), libcrypto through ccall (S13SSL1)
include("../packages/ssl/ssl4pl.jl")        # packages/ssl/ssl4pl.c — library(ssl), first part (S13SSL3)
include("../packages/ssl/ssl4pl_config.jl") # packages/ssl/ssl4pl.c — library(ssl), the context configuration (S13SSL8)
include("../packages/ssl/ssl4pl_io.jl")     # packages/ssl/ssl4pl.c — library(ssl), setup, handshake, read and write (S13SSL10)
include("../packages/ssl/ssl4pl_preds.jl")  # packages/ssl/ssl4pl.c — the foreign predicates (S13SSL9)
include("../packages/ssl/ssl4pl_install.jl") # packages/ssl/ssl4pl.c — registration of the static extension ssl4pl (S13SSL11)
include("../packages/odbc/odbc.jl")          # packages/odbc/odbc.c — library(odbc), libodbc looked up at run time (S13ODBC1)
include("../packages/odbc/odbc_exec.jl")     # packages/odbc/odbc.c — statement execution (S13ODBC4)
include("../packages/odbc/odbc_data.jl")     # packages/odbc/odbc.c — library(odbc), parameters, execution and result rows (S13ODBC5)
include("../packages/odbc/odbc_install.jl")  # packages/odbc/odbc.c — install_odbc4pl, the static extension (S13ODBC6)
include("../packages/ltx2htm/psfile.jl")    # packages/ltx2htm/psfile.c — get_ps_parameters/3 (S13LTX)
include("../packages/ltx2htm/tex_read.jl")   # packages/ltx2htm/tex.c 1-850 — the input stack and the command tables (S13TEX1)
include("../packages/ltx2htm/tex_parse.jl")   # packages/ltx2htm/tex.c 851-1513 — the parser (S13TEX2A)
include("../packages/ltx2htm/tex_write.jl")   # packages/ltx2htm/tex.c 1496-2766 — the writer and the put_* predicates (S13TEX3)
include("../packages/ltx2htm/tex_build.jl")   # packages/ltx2htm/tex.c 2061-2420 — the token list, \prolog (S13TEX2B)
include("../packages/ltx2htm/tex_install.jl")   # packages/ltx2htm/tex.c install_tex: the static extension `tex` (S13TEX4)
include("../packages/yaml/yaml4pl.jl")       # packages/yaml/yaml4pl.c — library(yaml) over libyaml (S13YAML2)
# swipl-devel packages/semweb: the parts of the foreign library rdf_db that need no database (S13RDF2)
include("../packages/semweb/murmur.jl")   # packages/semweb/murmur.c, murmur.h
include("../packages/semweb/hash.jl")   # packages/semweb/hash.c — a set of pointers
include("../packages/semweb/skiplist.jl")   # packages/semweb/skiplist.c — the ordered set of the literals
include("../packages/semweb/unicode_map.jl")   # packages/semweb/unicode_map.c — the collation table
include("../packages/semweb/atom.jl")   # packages/semweb/atom.c — comparing, hashing and matching texts
include("../packages/semweb/xsd.jl")   # packages/semweb/xsd.c — numeric types (after packages/sgml/xsd.jl)
include("../packages/semweb/rdf_db_types.jl")   # packages/semweb/rdf_db.h, deferfree.h, memory.h — the records (S13RDF4)
include("../packages/semweb/debug.jl")   # packages/semweb/debug.c, rdf_db.c DEBUG SUPPORT — rdf_debug/1 and the printers (S13DIVSEM)
include("../packages/semweb/rdf_db.jl")   # packages/semweb/rdf_db.c, deferfree.h — the database (S13RDF5)
include("../packages/semweb/rdf_db_hash.jl")   # packages/semweb/rdf_db.c — graphs, literals, triples, triple hash (S13RDF16)
include("../packages/semweb/rdf_db_gc.jl")   # packages/semweb/rdf_db.c — GC, linking and matching (S13RDF17)
include("../packages/semweb/error.jl")   # packages/semweb/error.c — errors and the cache of expanded prefixes
include("../packages/semweb/resource.jl")   # packages/semweb/resource.c — the resources (S13RDF13)
include("../packages/semweb/snapshot.jl")   # packages/semweb/snapshot.c — the snapshots (S13RDF13)
include("../packages/semweb/query.jl")   # packages/semweb/query.c — the generation names; queries later (S13RDF13)
include("../packages/semweb/rdf_db_args.jl")   # packages/semweb/rdf_db.c — arguments, duplicates, assert (S13RDF19)
include("../packages/semweb/turtle_types.jl")   # packages/semweb/turtle.c — the records of the Turtle reader (S13TTL1)
include("../packages/semweb/turtle.jl")   # packages/semweb/turtle.c — the Turtle and TriG parser (S13TTL1, S13TTL2)
include("../packages/semweb/atom_map.jl")   # packages/semweb/atom_map.c — the literal index maps (S13RDF11)
include("../packages/semweb/rdf_db_save.jl")   # packages/semweb/rdf_db.c — MD5 and atom locking (S13RDF18)
include("../packages/semweb/rdf_db_search.jl")   # packages/semweb/rdf_db.c — search, update, retract, monitor (S13RDF20)
include("../packages/semweb/rdf_db_admin.jl")   # packages/semweb/rdf_db.c — properties, statistics, reset (S13RDF21)
include("../packages/semweb/rdf_db_load.jl")   # packages/semweb/rdf_db.c — loading a saved database (S13RDF22)
include("../packages/semweb/rdf_db_cursor.jl")   # packages/semweb/rdf_db.c — the search state of rdf/3 (S13RDF23)
include("../packages/semweb/rdf_db_info.jl")   # packages/semweb/rdf_db.c — statistics, settings, reset (S13RDF25)
include("../packages/semweb/rdf_db_query.jl")   # packages/semweb/rdf_db.c — rdf/3,4, rdf_has, the literals (S13RDF24)
include("../packages/semweb/rdf_db_collect.jl")   # packages/semweb/rdf_db.c — reindexing, GC, GC thread (S13RDF26)
include("../packages/semweb/rdf_db_install.jl")   # packages/semweb/rdf_db.c — the registration (S13RDF27)
include("../packages/http/multipart.jl")     # packages/http/multipart.c — the multipart/form-data stream (S13H3B)
# swipl-devel packages/json: the foreign library json (S13JSON)
include("../packages/json/json.jl")   # packages/json/json.c (before pl-load.jl)
# swipl-devel packages/zlib: the foreign library zlib4pl (S13ZY)
include("../packages/zlib/zlib4pl.jl")   # packages/zlib/zlib4pl.c — the zlib stream filter, zopen/3, zdebug/1 (before pl-load.jl)
include("../packages/protobufs/protobufs.jl")   # packages/protobufs/protobufs.c — the conversion predicates of library(protobufs) (S13PROTO)
# swipl-devel packages/nlp: the foreign libraries isub, porter_stem, double_metaphone (S13NLP)
include("../packages/nlp/isub.jl")   # packages/nlp/isub.c — the string similarity
include("../packages/nlp/pl-isub.jl")   # packages/nlp/pl-isub.c — '$isub'/5 (before pl-load.jl)
include("../packages/nlp/porter_stem.jl")   # packages/nlp/porter_stem.c — stemmer and tokenizer (before pl-load.jl)
include("../packages/nlp/double_metaphone.jl")   # packages/nlp/double_metaphone.c (before pl-load.jl)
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
include("../packages/nlp/libstemmer_c/examples/stemwords.jl")   # libstemmer_c/examples/stemwords.c (S13CLIBC)
include("../packages/nlp/snowball.jl")   # packages/nlp/snowball.c (before pl-load.jl)
# swipl-devel packages/pcre: the foreign library pcre4pl
include("../packages/pcre/pcre4pl.jl")       # packages/pcre/pcre4pl.c — library(pcre) (before pl-load.jl)
include("../packages/utf8proc/unicode4pl.jl")   # packages/utf8proc/unicode4pl.c — library(unicode) (S13UTF8)
include("../packages/utf8proc/uniname.jl")   # packages/utf8proc/uniname.c — the name table
include("../packages/utf8proc/uniname4pl.jl")   # packages/utf8proc/uniname4pl.c — library(uniname) (S13UNI)
include("../packages/utf8proc/unicode_security4pl.jl")   # packages/utf8proc/unicode_security4pl.c — library(unicode_security) (S13USEC)
include("../packages/tipc/tipc.jl")   # packages/tipc/tipc.c — library(tipc/tipc) (S13TIPC)
include("../packages/tipc/tipcutils/tipc-config.jl")   # packages/tipc/tipcutils/tipc-config.c (S13CLIBC2)
include("../packages/jpl/jpl.jl")   # packages/jpl/src/main/c/jpl.c — library(jpl), piece 1 of jpl_plan (S13JPL1)
include("../packages/jpl/jpl_convert.jl")   # packages/jpl/src/main/c/jpl.c — term <-> JNI conversions (S13JPL2)
include("../packages/jpl/jpl_refs.jl")   # packages/jpl/src/main/c/jpl.c — the jref blob, references, strings (S13JPL3)
include("../packages/jpl/jpl_buffers.jl")   # packages/jpl/src/main/c/jpl.c, lines 1482-1851 (S13JPL4)
include("../packages/jpl/jpl_jvm.jl")   # packages/jpl/src/main/c/jpl.c, lines 1852-2100 (S13JPL4)
include("../packages/jpl/jpl_void.jl")   # packages/jpl/src/main/c/jpl.c — jni_void_3 and jni_void_4 (S13JPL6)
include("../packages/jpl/jpl_func.jl")   # packages/jpl/src/main/c/jpl.c — jni_func_0, _1 and _2 (S13JPL6)
include("../packages/jpl/jpl_func2.jl")   # jpl.c 2631-2856 — jni_func_3_plc, jni_func_4_plc (S13JPL7)
include("../packages/jpl/jpl_init.jl")   # jpl.c 2857-3210 — the initialisation of JPL and the engine (S13JPL7)
include("../packages/jpl/jpl_natives.jl")   # packages/jpl/src/main/c/jpl.c — library(jpl), P9: the init natives, holders, registration (S13JPL9)
include("../packages/jpl/jpl_fli.jl")   # packages/jpl/src/main/c/jpl.c — the Java-wrapped FLI natives (S13JPL10)
include("../packages/jpl/jpl_pool.jl")   # jpl.c 4591-4960 — the engine pool, Term/JRef, JVM options (S13JPL11)
include("../packages/jpl/jpl_install.jl")   # jpl.c 4964-5011 — predspecs, install_jpl (S13JPLP12)
include("../packages/sweep/sweep.jl")   # packages/sweep/sweep.c — the Emacs module (S13SWEEP)
include("../packages/chr/chr_support.jl")   # packages/chr/chr_support.c — memberchk_eq, lookup_ht1 (S13CHR)
# swipl-devel packages/libedit: libedit4pl (S13EDIT1-3): library(editline) (before pl-load.jl)
include("../packages/libedit/libedit4pl.jl")   # packages/libedit/libedit4pl.c — the el_context table, el_wrapped, el_unwrap, el_source, el_bind
# swipl-devel packages/graphviz: library(graphviz) (S13GVIZ) (before pl-load.jl)
include("../packages/graphviz/graphviz_offsets.jl")   # the structure offsets of the one Graphviz version that is accepted
include("../packages/graphviz/graphviz4pl.jl")   # packages/graphviz/graphviz4pl.c — graphviz_layout_dot/4, engines/1, has_engine/1
# swipl-devel packages/PDT: library(pdt_console) (S13PDT) (before pl-load.jl)
include("../packages/PDT/pdt_console.jl")   # packages/PDT/pdt_console.c — the console wrapper of user_input/user_output
include("../packages/PDT/pdt_console_install.jl")   # packages/PDT/pdt_console.c install_pdt_console
# swipl-devel packages/windows: library(registry), built on Windows only (S13WIN0) (before pl-load.jl)
include("../packages/windows/plregtry.jl")   # packages/windows/plregtry.c — the registry predicates over a seam
include("../packages/libedit/winconsole4pl.jl")   # packages/libedit/winconsole4pl.c — the win_console_* predicates of a Windows build with LIBEDIT_DEBUG (S13PKNAMES)
include("../packages/windows/plregtry_install.jl")   # packages/windows/plregtry.c install_plregtry and its Win32 calls, behind Sys.iswindows()
# swipl-devel packages/cpp: the C++ interface, the test plugins test_ffi and test_cpp (S13CPPX) (before pl-load.jl)
include("../packages/cpp/SWI-cpp2.jl")   # packages/cpp/SWI-cpp2.h, SWI-cpp2.cpp — the C++ interface (S13CPPX2)
include("../packages/cpp/SWI-cpp2-flags.jl")   # packages/cpp/SWI-cpp2-flags.h — PlOptionsFlag (S13CPPX3)
include("../packages/cpp/SWI-cpp2-atommap.jl")   # packages/cpp/SWI-cpp2-atommap.h — AtomMap (S13CPPX3)
include("../packages/cpp/test_ffi.jl")   # packages/cpp/test_ffi.c
include("../packages/cpp/test_cpp.jl")   # packages/cpp/test_cpp.cpp — the test plugin of the C++ interface (S13CPPT)
include("../packages/cpp/likes.jl")   # packages/cpp/likes.cpp — the example program of the C++ interface (S13CPPT)
include("os/windows/pl-thread-win.jl")   # swipl-devel src/pl-thread.c — its __WINDOWS__ arms (S13PLAT2)
include("../packages/xpce/src/XPCE.jl")   # packages/xpce — xpce, a module of its own; library(pce)'s pl2xpce (before pl-load.jl and pl-ext.jl; it uses the names above) (S13XJOIN)
include("pl-nt-win.jl")        # swipl-devel src/pl-nt.c — its Win32 calls and the predicates of a Windows build, behind Sys.iswindows() (S13WIN1)
include("os/pl-apple.jl")      # swipl-devel src/os/pl-apple.c — apple_current_locale_identifier/1, registered behind Sys.isapple() (S13PLAT7)
include("pl-dde-win.jl")       # swipl-devel src/pl-dde.c — DDEML and the dde predicates of a Windows build, behind Sys.iswindows() (S13WIN1)
include("../packages/clib/process-win.jl")   # swipl-devel packages/clib/process.c — its Windows arm (S13PLAT)
include("../packages/clib/nonblockio-win.jl")   # packages/clib/nonblockio.c — its Windows arm (S13PLAT, S13PLAT2)
include("../packages/libedit/libedit4pl-win.jl")   # packages/libedit/libedit4pl.c — its Windows arm (S13PLAT, S13PLAT2)
include("pl-load.jl")          # swipl-devel src/pl-load.c — '$activate_static_extension'/1 and bindForeign (FILESEX-1)
include("zlib4pl.jl")          # packages/zlib/zlib4pl.c — the carrier binding: the typed ccall wrappers of libz (Zlib_jll), the z_stream/gz_header records (ZLIB1 piece Z1; reusable by the zip port; no UPSTREAM header: packages/zlib is a gitlink)
include("minizip/ioapi.jl")    # swipl-devel src/minizip/ioapi.c, ioapi.h and the three archive sources of src/pl-zip.c — the IO layer of the minizip hand port (ZIP1-1)
include("minizip/unzip.jl")    # swipl-devel src/minizip/unzip.c, unzip.h — the reader: structs, central-directory search, unzOpen2_64, unzClose, unzClone (ZIP1-1, part 1)
include("minizip/zip.jl")      # swipl-devel src/minizip/zip.c, zip.h — the writer, part 1: the structs, zipOpen2_64, zipOpenNewFileInZip4_64, the local header writer (ZIP1-4a)
include("pl-zip.jl")          # swipl-devel src/pl-zip.c — the zipper, its locks, the argument checks and the entry streams over the minizip port (lane F, ZIP1; after minizip/*.jl: the zipper holds their types)
include("swipl-ld.jl")         # swipl-devel src/swipl-ld.c — the path, option and quoting helpers of the linker driver (TOOLS2)
include("wrap-gcc.jl")        # swipl-devel src/wrap-gcc.c — the PGO compiler wrapper's main (PLAT8)
include("mkvmi.jl")            # swipl-devel src/mkvmi.c — the string and file helpers of the VMI-table reader (TOOLS2)
include("defatom-main.jl")     # swipl-devel src/defatom.c — update_file and main of the atom-table generator (PLAT14)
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
    blob_handle, blob_rank, mk_text_blob, is_text_blob, text_blob_handle, mk_nil, is_nil,
    is_pair
export sym_text, sym_first_byte
export NumKind, NUM_NONE, NUM_INTEGER, NUM_RATIONAL, NUM_FLOAT, NUM_STRING, NUM_OTHER
export number_kind,
    integer_is_int64, int64_value, bigint_value, rational_value, float_value,
    is_pointer_integer, mk_pointer,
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
