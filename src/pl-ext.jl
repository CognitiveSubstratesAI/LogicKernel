# UPSTREAM: swipl-devel src/pl-ext.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v
#
# REGISTERING THE BUILT-INS (pl-ext.c): `initBuildIns` registers each table of built-ins in the
# `system` module — pl-ext.c's own FRG table (`foreigns`, the `a1, a2, …` convention) first, then
# each file's `PRED_DEF` table (`PL_predicates_from_<file>`, the `t0, ac, ctx` convention) — giving
# each a foreign supervisor (`createForeignSupervisor`, src/pl-supervisor.jl): `I_FCALLDETVA f`, or
# `I_FCALLDET<arity> f I_FEXITDET`.
#
# NOT PORTED: `pl_crash` (`#if O_DEBUG`), which writes to address 0 to show how the system reacts.
#
# THE DISPATCH (ORIGINAL — decision 5; upstream stores a C function pointer in the operand). The
# operand `f` is the built-in's INDEX in the dispatch table of its call shape: `_FOREIGN_VA` for the
# `PRED_DEF` tables in registration order, `_FOREIGN_DET` for the FRG table; `_fcall_va` and
# `_fcall_det` are sorted branch trees whose every leaf is a STATIC call into the table.
# MEASURED 2026-10-05 against a typed function pointer — a `ccall` through a `@cfunction` made per
# term type when the database is created, FunctionWrappers.jl's mechanism written here (the memos'
# Q3: no new dependency) — as decision 5's condition 2 asks, on an idle machine (warm daemon):
#   * call overhead, `==/2` on two atoms through the table of 9: tree 99 ns, pointer 170 ns, a
#     direct call 99 ns (the harness's own closure call is ~70 ns of each); on a synthetic table of
#     785 stubs, upstream's size: tree 74/70/108 ns, pointer 83/86/84 ns at indices 1/393/785;
#   * JET: no report for either; AllocCheck: the tree is seen through to every built-in, the pointer
#     is "dynamic dispatch" — opaque — and at run time it ALLOCATES 192 bytes a call, the tree 0;
#   * compile: 785 tree leaves 10.8 s, 785 `@cfunction` pointers 19.3 s.
# The tree is as fast as a direct call at V5's size and the only one the allocation gate can judge;
# the pointer was removed. User registration (`PL_register_foreign`) will need its own design.

# PORT: pl-ext.c foreigns
# DIVERGES: the ported entries only, in upstream's order (upstream's table has 56, pl-ext.c:98-190);
# since R1e's write/1 family, write/1,2, writeq/1,2, writeln/1,2, print/1,2 and write_canonical/1,2;
# since V9f fail/0, true/0 and `$fail/0` (pl-prims.c); since NF4
# repeat/0 (pl-prims.c), the first NDET entry, before fail/0 as upstream's (pl-ext.c:135); since MOD2
# context_module/1 (pl-modul.c; `META` is `PL_FA_TRANSPARENT`, pl-ext.c:90), after prolog_current_frame/1; since BOOTPRED
# `$garbage_collect/1` (pl-gc.c, after context_module/1 as pl-ext.c:168), thread_self/1 (pl-thread.c) and with_mutex/2
# (pl-mutex.c), the last two at the end of the table (pl-ext.c:186-187). Since PR1 abolish/1,2 (pl-proc.c, before
# repeat/0 as pl-ext.c:125-126), `$c_current_predicate`/2 (pl-ext.c:132, after them) and garbage_collect_clauses/0 (after `$garbage_collect/1` as pl-ext.c:171).
# Since S13BH `$require`/1 (pl-proc.c) after `$c_current_predicate`/2, pl-ext.c:133.
# Since DWIM1 dwim_match/3 and `$dwim_predicate`/2 (pl-dwim.c) between prolog_current_frame/1 and context_module/1, pl-ext.c:155-156.
# Since RD1 read/1 and `$raw_read/1,2` (pl-read.c) after print/1 and read/2 after `$garbage_collect/1`, at upstream's places (pl-ext.c:116-118, 175).
# Since S13DK current_functor/2, !/0, `$spy/1` and `$nospy/1` (pl-ext.c:119, 123, 143, 144).
# Since READ2 char_conversion/2 and current_char_conversion/2 (pl-read.c) after `$raw_read/2`, pl-ext.c:120-121.
# Since CLAATOM `$atom_hashstat/2` (pl-atom.c) before `$garbage_collect/1`, pl-ext.c:167.
# Since Q10 garbage_collect_atoms/0 (pl-atom.c) between `$garbage_collect/1` and garbage_collect_clauses/0, pl-ext.c:170.
# Since S13AZ current_flag/1 (pl-flag.c `pl_current_flag`, NDET) after garbage_collect_clauses/0 and before read/2, pl-ext.c:173.
"pl-ext.c's own registration table of FRG built-ins (`foreigns[]`): the ported entries."
const foreigns = (
    _WINDOWS_FOREIGNS...,                                           # S13WIN1: win_exec/2, win_module_file/2 (pl-ext.c:102-105)
    PL_extension("write_canonical", 1, pl_write_canonical, PL_FA_ISO),
    PL_extension("write", 1, pl_write, PL_FA_ISO),
    PL_extension("writeq", 1, pl_writeq, PL_FA_ISO),
    PL_extension("writeln", 1, pl_writeln, 0x00),
    PL_extension("print", 1, pl_print, 0x00),
    PL_extension("read", 1, pl_read, PL_FA_ISO),                    # RD1 (pl-ext.c:116)
    PL_extension("\$raw_read", 1, pl_raw_read, 0x00),                # RD1 (pl-ext.c:117)
    PL_extension("\$raw_read", 2, pl_raw_read2, 0x00),               # RD1 (pl-ext.c:118)
    # pl-ext.c:119
    PL_extension("current_functor", 2, pl_current_functor, PL_FA_NONDETERMINISTIC),
    PL_extension("char_conversion", 2, pl_char_conversion, PL_FA_ISO),                  # READ2 (pl-ext.c:120)
    PL_extension(                                                               # NDET|ISO (READ2, pl-ext.c:121)
        "current_char_conversion", 2, pl_current_char_conversion,
        PL_FA_NONDETERMINISTIC | PL_FA_ISO
    ),
    # (pl-ext.c:123)
    PL_extension("!", 0, pl_metacut, PL_FA_ISO),
    PL_extension("abolish", 1, pl_abolish1, PL_FA_TRANSPARENT | PL_FA_ISO),     # META|ISO (PR1, pl-ext.c:125)
    PL_extension("abolish", 2, pl_abolish, PL_FA_TRANSPARENT),                  # META (PR1, pl-ext.c:126)
    PL_extension(                                                               # NDET|META (PR1, pl-ext.c:132)
        "\$c_current_predicate", 2, pl_current_predicate,
        PL_FA_TRANSPARENT | PL_FA_NONDETERMINISTIC
    ),
    PL_extension("\$require", 1, pl_require, PL_FA_TRANSPARENT),         # META (S13BH, pl-ext.c:133)
    PL_extension("repeat", 0, pl_repeat, PL_FA_NONDETERMINISTIC | PL_FA_ISO),
    PL_extension("fail", 0, pl_fail, PL_FA_ISO),
    PL_extension("true", 0, pl_true, PL_FA_ISO),
    PL_extension("\$fail", 0, pl_fail, PL_FA_NOTRACE),
    PL_extension("trace", 0, pl_trace, PL_FA_NOTRACE),                          # THR-A9 workers, registered (pl-ext.c:140)
    PL_extension("notrace", 0, pl_notrace, PL_FA_NOTRACE),                      # (pl-ext.c:141)
    PL_extension("tracing", 0, pl_tracing, PL_FA_NOTRACE),                      # (pl-ext.c:142)
    # META (pl-ext.c:143)
    PL_extension("\$spy", 1, pl_spy, PL_FA_TRANSPARENT),
    # META (pl-ext.c:144)
    PL_extension("\$nospy", 1, pl_nospy, PL_FA_TRANSPARENT),
    PL_extension("\$leash", 2, pl_leash, PL_FA_NOTRACE),                         # (pl-ext.c:145)
    PL_extension("\$visible", 2, pl_visible, PL_FA_NOTRACE),                     # (pl-ext.c:146)
    PL_extension("\$debuglevel", 2, pl_debuglevel, 0x00),                        # (pl-ext.c:147)
    PL_extension("prolog_current_frame", 1, pl_prolog_current_frame, 0x00),
    PL_extension("dwim_match", 3, pl_dwim_match, 0x00),                         # DWIM1 (pl-ext.c:155)
    PL_extension("\$dwim_predicate", 2, pl_dwim_predicate, PL_FA_NONDETERMINISTIC),   # DWIM1 (pl-ext.c:156)
    PL_extension("context_module", 1, pl_context_module, PL_FA_TRANSPARENT),   # META (MOD2)
    PL_extension("\$atom_hashstat", 2, pl_atom_hashstat, 0x00),                # CLAATOM (pl-ext.c:167)
    PL_extension("\$garbage_collect", 1, pl_garbage_collect, 0x00),            # BOOTPRED (pl-ext.c:168)
    PL_extension("garbage_collect_atoms", 0, pl_garbage_collect_atoms0, 0x00),     # Q10 (pl-ext.c:170)
    PL_extension("garbage_collect_clauses", 0, pl_garbage_collect_clauses0, 0x00),  # PR1 (pl-ext.c:171)
    PL_extension("current_flag", 1, pl_current_flag, PL_FA_NONDETERMINISTIC),       # S13AZ (pl-ext.c:173; pl-flag.c)
    PL_extension("read", 2, pl_read2, PL_FA_ISO),                   # RD1 (pl-ext.c:175)
    PL_extension("write", 2, pl_write2, PL_FA_ISO),
    PL_extension("writeln", 2, pl_writeln2, 0x00),
    PL_extension("writeq", 2, pl_writeq2, PL_FA_ISO),
    PL_extension("print", 2, pl_print2, 0x00),
    PL_extension("write_canonical", 2, pl_write_canonical2, PL_FA_ISO),
    PL_extension("thread_self", 1, pl_thread_self, PL_FA_ISO),      # BOOTPRED (pl-ext.c:186)
    PL_extension("with_mutex", 2, pl_with_mutex, PL_FA_TRANSPARENT | PL_FA_ISO)   # META|ISO (pl-ext.c:187)
)

# ORIGINAL: the tables of packages/xpce/swipl (pcecall.jl, interface.jl), which are in the module XPCE (packages/xpce/CONVENTION.md).
const xpce_pcecall_extension = XPCE.pcecall_extension
const xpce_pl2xpce_extension = XPCE.pl2xpce_extension

# The PRED_DEF tables, in `initBuildIns`' order (pl-ext.c:501-574: arith, bag, comp, index, list, module, prims, variant,
# copyterm, prologflag, trace, pro, read, thread (THREAD-EXIT), wic (LB3), file (S1), files, glob (LB2b), ctype (CT1a: setlocale/3), setup (pl-setup.c: $set_prolog_stack/4, trim_stacks/0, $on_signal/4, prolog_alert_signal/2; TRIMST and R2), proc, srcfile (LB2), write, system, op, term (pl-term.c, the tty_* predicates), rec (D1: erase/1; D2: the recorded database), attvar — AV2, Y1; gvar — G1; debug (S13DL), dict — BOOTPRED (pl-ext.c:536-574: locale, before debug, is appended below); term,
# termhash and bisim (lane F), between op and attvar upstream, sit after error/event here; strings (T2), tabling and wrap, then ctype_pred (CT1b: char_type/2, code_type/2, in src/os/pl-ctype-pred.jl), then tai (TAI1: stamp_date_time/3, date_time_stamp/2, format_time/3,4, in src/os/pl-tai.jl), then locale (CT1 LOCALE: locale_property/2, locale_create/3, locale_destroy/1, set_locale/1, current_locale/1, in src/os/pl-locale.jl) then coverage (lane F: the $cov_* predicates, in src/pl-coverage.jl), then profile (lane F: pl-prof.c, in src/pl-prof.jl) then zip (ZIP1: the zip predicates, in src/pl-zip.jl), gc, then flag (FL1: get_flag/2, set_flag/2, in src/pl-flag.jl; upstream's place is between comp and init), then load (FILESEX-1: `$activate_static_extension`/1, in src/pl-load.jl; upstream's list is pl-load.c's dlopen, whose place in pl-ext.c initBuildIns is between format and system) are appended last); and the two dispatch tables. A comment, not a docstring,
# as for every module-level constant the global-state lint reads. Since THR-T13 `PL_predicates_from_mutex` (src/pl-mutex.jl) sits after tabling, upstream's place (pl-ext.c:481-483).
# Since S13WIN1 the tables of a Windows build (`REG_PLIST(win)`, `REG_PLIST(dde)`, pl-ext.c:547-550), after them all; since S13PLAT7
# that of a macOS build (`REG_PLIST(apple)`, :551-553) in their place; none elsewhere.
@static if Sys.iswindows()
    const _WINDOWS_PRED_TABLES = (PL_predicates_from_win, dde_predicates_va)
    const _WINDOWS_VA = (PL_predicates_from_win..., dde_predicates_va...)
elseif Sys.isapple()
    const _WINDOWS_PRED_TABLES = (PL_predicates_from_apple,)
    const _WINDOWS_VA = (PL_predicates_from_apple...,)
else
    const _WINDOWS_PRED_TABLES = ()
    const _WINDOWS_VA = ()
end
const _PRED_TABLES = (
    PL_predicates_from_atom, PL_predicates_from_arith, PL_predicates_from_bag,
    PL_predicates_from_comp, PL_predicates_from_index, PL_predicates_from_init,
    PL_predicates_from_list, PL_predicates_from_module,
    PL_predicates_from_prims, PL_predicates_from_variant, PL_predicates_from_copyterm,
    PL_predicates_from_prologflag,
    PL_predicates_from_trace, PL_predicates_from_pro, PL_predicates_from_read,
    PL_predicates_from_thread, PL_predicates_from_wic, PL_predicates_from_file,
    PL_predicates_from_files,
    PL_predicates_from_glob, PL_predicates_from_ctype, PL_predicates_from_setup,
    PL_predicates_from_proc,
    PL_predicates_from_srcfile, PL_predicates_from_write,
    PL_predicates_from_redirect,
    PL_predicates_from_format,
    PL_predicates_from_system, PL_predicates_from_op, PL_predicates_from_term,
    PL_predicates_from_rec,
    PL_predicates_from_attvar, PL_predicates_from_gvar, PL_predicates_from_debug,
    PL_predicates_from_dict, PL_predicates_from_btree,
    PL_predicates_from_strings,
    PL_predicates_from_error, PL_predicates_from_event,
    PL_predicates_from_termhash, PL_predicates_from_bisim, PL_predicates_from_trie,
    PL_predicates_from_tabling,
    PL_predicates_from_mutex,
    PL_predicates_from_wrap, PL_predicates_from_transaction, PL_predicates_from_undo,
    PL_predicates_from_alloc,
    PL_predicates_from_ctype_pred,
    PL_predicates_from_tai,
    PL_predicates_from_locale,
    PL_predicates_from_coverage,
    PL_predicates_from_profile,
    PL_predicates_from_zip,
    PL_predicates_from_gc,
    PL_predicates_from_flag,
    PL_predicates_from_load,
    _WINDOWS_PRED_TABLES...
)
const _FOREIGN_VA = (
    PL_predicates_from_atom..., PL_predicates_from_arith..., PL_predicates_from_bag...,
    PL_predicates_from_comp..., PL_predicates_from_index...,
    PL_predicates_from_init...,
    PL_predicates_from_list..., PL_predicates_from_module..., PL_predicates_from_prims...,
    PL_predicates_from_variant..., PL_predicates_from_copyterm...,
    PL_predicates_from_prologflag..., PL_predicates_from_trace...,
    PL_predicates_from_pro...,
    PL_predicates_from_read..., PL_predicates_from_thread...,
    PL_predicates_from_wic..., PL_predicates_from_file...,
    PL_predicates_from_files..., PL_predicates_from_glob..., PL_predicates_from_ctype...,
    PL_predicates_from_setup..., PL_predicates_from_proc...,
    PL_predicates_from_srcfile..., PL_predicates_from_write...,
    PL_predicates_from_redirect...,
    PL_predicates_from_format...,
    PL_predicates_from_system...,
    PL_predicates_from_op..., PL_predicates_from_term...,
    PL_predicates_from_rec..., PL_predicates_from_attvar...,
    PL_predicates_from_gvar..., PL_predicates_from_debug...,
    PL_predicates_from_dict..., PL_predicates_from_btree..., PL_predicates_from_strings...,
    PL_predicates_from_error..., PL_predicates_from_event...,
    PL_predicates_from_termhash..., PL_predicates_from_bisim..., PL_predicates_from_trie...,
    PL_predicates_from_tabling...,
    PL_predicates_from_mutex...,
    PL_predicates_from_wrap..., PL_predicates_from_transaction...,
    PL_predicates_from_undo..., PL_predicates_from_alloc...,
    PL_predicates_from_ctype_pred...,
    PL_predicates_from_tai...,
    PL_predicates_from_locale...,
    PL_predicates_from_coverage...,
    PL_predicates_from_profile...,
    PL_predicates_from_zip...,
    PL_predicates_from_gc...,
    PL_predicates_from_flag...,
    PL_predicates_from_load...,
    _WINDOWS_VA...,
    clib_files_extension...,
    clib_unix_extension...,
    clib_time_extension...,
    clib_uri_extension...,
    clib_md5_extension...,
    clib_sha_extension...,
    clib_crypt_extension...,
    clib_hashstream_extension...,
    clib_process_extension...,
    clib_uid_extension...,
    clib_readutil_extension...,
    clib_memfile_extension...,
    clib_cgi_extension...,
    clib_prolog_stream_extension...,
    clib_rlimit_extension...,
    clib_syslog_extension...,
    clib_mallocinfo_extension...,
    clib_streaminfo_extension...,
    clib_uuid_extension...,
    clib_sched_extension...,
    clib_socket_extension...,
    sgml2pl_extension...,
    sgml_quote_extension...,
    sgml_xsd_extension...,
    http_stream_extension...,
    http_chunked_extension...,
    cgi_stream_extension...,
    stream_range_extension...,
    multipart_extension...,
    websocket_extension...,
    json_extension...,
    zlib4pl_extension...,
    protobufs_extension...,
    nlp_isub_extension...,
    nlp_porter_extension...,
    nlp_double_metaphone_extension...,
    order_extension...,
    archive4pl_extension...,
    pcre4pl_extension...,
    redis4pl_extension...,
    inclpr_extension...,
    ntriples_extension...,
    crypto4pl_extension...,
    unicode4pl_extension...,
    uniname4pl_extension...,
    unicode_security4pl_extension...,
    table_extension...,
    yaml4pl_extension...,
    bdb4pl_extension...,
    tipc_extension...,
    nlp_snowball_extension...,
    atom_map_extension...,
    chr_support_extension...,
    turtle_extension...,
    libedit4pl_extension...,
    ssl4pl_extension...,
    rdf_db_extension...,
    janus_extension...,
    odbc4pl_extension...,
    psfile_extension...,
    jpl_extension...,
    tex_extension...,
    sweep_extension...,
    pdt_console_extension...,
    plregtry_extension...,
    winconsole4pl_extension...,
    test_ffi_extension...,
    test_cpp_extension...,
    graphviz4pl_extension...,
    tcmalloc_extension...,
    xpce_pcecall_extension...,
    xpce_pl2xpce_extension...
)
# FILESEX-1: the static extensions' tables (src/pl-load.jl) sit in `_FOREIGN_VA` AFTER the built-ins and are
# not in `_PRED_TABLES`: `initBuildIns!` does not register them; an install function binds its table on demand, entry `k`
# at dispatch index `_EXT_<NAME>_FIRST + k`. `_N_BUILTIN_VA` is the number of built-in entries.
const _N_BUILTIN_VA =
    length(_FOREIGN_VA) - length(clib_files_extension) - length(clib_unix_extension) -
    length(clib_time_extension) - length(clib_uri_extension) -
    length(clib_md5_extension) - length(clib_sha_extension) -
    length(clib_crypt_extension) - length(clib_hashstream_extension) -
    length(clib_process_extension) - length(clib_uid_extension) -
    length(clib_readutil_extension) - length(clib_memfile_extension) -
    length(clib_cgi_extension) - length(clib_prolog_stream_extension) -
    length(clib_rlimit_extension) - length(clib_syslog_extension) -
    length(clib_mallocinfo_extension) - length(clib_streaminfo_extension) -
    length(clib_uuid_extension) - length(clib_sched_extension) -
    length(clib_socket_extension) -
    length(sgml2pl_extension) -
    length(sgml_quote_extension) - length(sgml_xsd_extension) -
    length(http_stream_extension) - length(http_chunked_extension) -
    length(cgi_stream_extension) - length(stream_range_extension) -
    length(multipart_extension) - length(websocket_extension) -
    length(json_extension) -
    length(zlib4pl_extension) -
    length(protobufs_extension) -
    length(nlp_isub_extension) -
    length(nlp_porter_extension) -
    length(nlp_double_metaphone_extension) -
    length(order_extension) -
    length(archive4pl_extension) -
    length(pcre4pl_extension) -
    length(redis4pl_extension) -
    length(inclpr_extension) -
    length(ntriples_extension) -
    length(crypto4pl_extension) -
    length(unicode4pl_extension) -
    length(uniname4pl_extension) -
    length(unicode_security4pl_extension) -
    length(table_extension) -
    length(yaml4pl_extension) -
    length(bdb4pl_extension) -
    length(tipc_extension) -
    length(nlp_snowball_extension) -
    length(atom_map_extension) -
    length(chr_support_extension) -
    length(turtle_extension) -
    length(libedit4pl_extension) -
    length(ssl4pl_extension) -
    length(rdf_db_extension) -
    length(janus_extension) -
    length(odbc4pl_extension) -
    length(psfile_extension) -
    length(jpl_extension) -
    length(tex_extension) -
    length(sweep_extension) -
    length(pdt_console_extension) -
    length(plregtry_extension) -
    length(winconsole4pl_extension) -
    length(test_ffi_extension) -
    length(test_cpp_extension) -
    length(graphviz4pl_extension) -
    length(tcmalloc_extension) -
    length(xpce_pcecall_extension) -
    length(xpce_pl2xpce_extension)
const _EXT_FILES_FIRST = _N_BUILTIN_VA
const _EXT_UNIX_FIRST = _EXT_FILES_FIRST + length(clib_files_extension)
const _EXT_TIME_FIRST = _EXT_UNIX_FIRST + length(clib_unix_extension)
const _EXT_URI_FIRST = _EXT_TIME_FIRST + length(clib_time_extension)
const _EXT_MD5_FIRST = _EXT_URI_FIRST + length(clib_uri_extension)
const _EXT_SHA_FIRST = _EXT_MD5_FIRST + length(clib_md5_extension)
const _EXT_CRYPT_FIRST = _EXT_SHA_FIRST + length(clib_sha_extension)
const _EXT_HASHSTREAM_FIRST = _EXT_CRYPT_FIRST + length(clib_crypt_extension)
const _EXT_PROCESS_FIRST = _EXT_HASHSTREAM_FIRST + length(clib_hashstream_extension)
const _EXT_UID_FIRST = _EXT_PROCESS_FIRST + length(clib_process_extension)
const _EXT_READUTIL_FIRST = _EXT_UID_FIRST + length(clib_uid_extension)
const _EXT_MEMFILE_FIRST = _EXT_READUTIL_FIRST + length(clib_readutil_extension)
const _EXT_CGI_FIRST = _EXT_MEMFILE_FIRST + length(clib_memfile_extension)
const _EXT_PROLOG_STREAM_FIRST = _EXT_CGI_FIRST + length(clib_cgi_extension)
const _EXT_RLIMIT_FIRST = _EXT_PROLOG_STREAM_FIRST + length(clib_prolog_stream_extension)
const _EXT_SYSLOG_FIRST = _EXT_RLIMIT_FIRST + length(clib_rlimit_extension)
const _EXT_MALLOCINFO_FIRST = _EXT_SYSLOG_FIRST + length(clib_syslog_extension)
const _EXT_STREAMINFO_FIRST = _EXT_MALLOCINFO_FIRST + length(clib_mallocinfo_extension)
const _EXT_UUID_FIRST = _EXT_STREAMINFO_FIRST + length(clib_streaminfo_extension)
const _EXT_SCHED_FIRST = _EXT_UUID_FIRST + length(clib_uuid_extension)
const _EXT_SOCKET_FIRST = _EXT_SCHED_FIRST + length(clib_sched_extension)
const _EXT_SGML2PL_FIRST = _EXT_SOCKET_FIRST + length(clib_socket_extension)
const _EXT_HTTP_STREAM_FIRST =
    _EXT_SGML2PL_FIRST + length(sgml2pl_extension) + length(sgml_quote_extension) +
    length(sgml_xsd_extension)
const _EXT_HTTP_CHUNKED_FIRST =
    _EXT_HTTP_STREAM_FIRST + length(http_stream_extension)
const _EXT_CGI_STREAM_FIRST = _EXT_HTTP_CHUNKED_FIRST + length(http_chunked_extension)
const _EXT_STREAM_RANGE_FIRST = _EXT_CGI_STREAM_FIRST + length(cgi_stream_extension)
const _EXT_MULTIPART_FIRST = _EXT_STREAM_RANGE_FIRST + length(stream_range_extension)
const _EXT_WEBSOCKET_FIRST = _EXT_MULTIPART_FIRST + length(multipart_extension)
const _EXT_JSON_FIRST = _EXT_WEBSOCKET_FIRST + length(websocket_extension)
const _EXT_ZLIB4PL_FIRST = _EXT_JSON_FIRST + length(json_extension)
const _EXT_PROTOBUFS_FIRST = _EXT_ZLIB4PL_FIRST + length(zlib4pl_extension)
const _EXT_ISUB_FIRST = _EXT_PROTOBUFS_FIRST + length(protobufs_extension)
const _EXT_PORTER_FIRST = _EXT_ISUB_FIRST + length(nlp_isub_extension)
const _EXT_DOUBLE_METAPHONE_FIRST = _EXT_PORTER_FIRST + length(nlp_porter_extension)
const _EXT_ORDER_FIRST =
    _EXT_DOUBLE_METAPHONE_FIRST + length(nlp_double_metaphone_extension)
const _EXT_ARCHIVE4PL_FIRST = _EXT_ORDER_FIRST + length(order_extension)
const _EXT_PCRE_FIRST = _EXT_ARCHIVE4PL_FIRST + length(archive4pl_extension)
const _EXT_REDIS4PL_FIRST = _EXT_PCRE_FIRST + length(pcre4pl_extension)
const _EXT_INCLPR_FIRST = _EXT_REDIS4PL_FIRST + length(redis4pl_extension)
const _EXT_NTRIPLES_FIRST = _EXT_INCLPR_FIRST + length(inclpr_extension)
const _EXT_CRYPTO4PL_FIRST = _EXT_NTRIPLES_FIRST + length(ntriples_extension)
const _EXT_UNICODE4PL_FIRST = _EXT_CRYPTO4PL_FIRST + length(crypto4pl_extension)
const _EXT_UNINAME4PL_FIRST = _EXT_UNICODE4PL_FIRST + length(unicode4pl_extension)
const _EXT_UNICODE_SECURITY4PL_FIRST = _EXT_UNINAME4PL_FIRST + length(uniname4pl_extension)
const _EXT_TABLE_FIRST =
    _EXT_UNICODE_SECURITY4PL_FIRST + length(unicode_security4pl_extension)
const _EXT_YAML4PL_FIRST = _EXT_TABLE_FIRST + length(table_extension)
const _EXT_BDB4PL_FIRST = _EXT_YAML4PL_FIRST + length(yaml4pl_extension)
const _EXT_TIPC_FIRST = _EXT_BDB4PL_FIRST + length(bdb4pl_extension)
const _EXT_SNOWBALL_FIRST = _EXT_TIPC_FIRST + length(tipc_extension)
const _EXT_ATOM_MAP_FIRST = _EXT_SNOWBALL_FIRST + length(nlp_snowball_extension)
const _EXT_CHR_SUPPORT_FIRST = _EXT_ATOM_MAP_FIRST + length(atom_map_extension)
const _EXT_TURTLE_FIRST = _EXT_CHR_SUPPORT_FIRST + length(chr_support_extension)
const _EXT_LIBEDIT4PL_FIRST = _EXT_TURTLE_FIRST + length(turtle_extension)
const _EXT_SSL4PL_FIRST = _EXT_LIBEDIT4PL_FIRST + length(libedit4pl_extension)
const _EXT_RDF_DB_FIRST = _EXT_SSL4PL_FIRST + length(ssl4pl_extension)
const _EXT_JANUS_FIRST = _EXT_RDF_DB_FIRST + length(rdf_db_extension)
const _EXT_ODBC4PL_FIRST = _EXT_JANUS_FIRST + length(janus_extension)
const _EXT_PSFILE_FIRST = _EXT_ODBC4PL_FIRST + length(odbc4pl_extension)
const _EXT_JPL_FIRST = _EXT_PSFILE_FIRST + length(psfile_extension)
const _EXT_TEX_FIRST = _EXT_JPL_FIRST + length(jpl_extension)
const _EXT_SWEEP_FIRST = _EXT_TEX_FIRST + length(tex_extension)
const _EXT_PDT_CONSOLE_FIRST = _EXT_SWEEP_FIRST + length(sweep_extension)
const _EXT_PLREGTRY_FIRST = _EXT_PDT_CONSOLE_FIRST + length(pdt_console_extension)
const _EXT_WINCONSOLE4PL_FIRST = _EXT_PLREGTRY_FIRST + length(plregtry_extension)
const _EXT_TEST_FFI_FIRST = _EXT_WINCONSOLE4PL_FIRST + length(winconsole4pl_extension)
const _EXT_TEST_CPP_FIRST = _EXT_TEST_FFI_FIRST + length(test_ffi_extension)
const _EXT_GRAPHVIZ4PL_FIRST = _EXT_TEST_CPP_FIRST + length(test_cpp_extension)
const _EXT_TCMALLOC_FIRST = _EXT_GRAPHVIZ4PL_FIRST + length(graphviz4pl_extension)
const _EXT_PCECALL_FIRST = _EXT_TCMALLOC_FIRST + length(tcmalloc_extension)
const _EXT_PL2XPCE_FIRST = _EXT_PCECALL_FIRST + length(xpce_pcecall_extension)
const _FOREIGN_DET = foreigns

"A registration table's entries as `(name, arity, flags)` — what `registerBuiltins!` reads of them."
# (generated, unrolled per entry: static; a `map` over a tuple of 32 or more entries — Base's `Any32`
# method — runs a loop with a dynamic call per entry, measured on pl-prims' table at 32, L1d step 7a)
@generated function _extension_sigs(table::Tuple)::Vector{Tuple{String, Int, UInt8}}
    ex = [
        :((table[$i].predicate_name, table[$i].arity, table[$i].flags))
        for i in 1:fieldcount(table)
    ]
    return :(Tuple{String, Int, UInt8}[$(ex...)])
end

# DIVERGES: a Julia helper for `initBuildIns!`'s REG_PLIST sequence: the entries of all the tables of `_PRED_TABLES`, in upstream's order,
# in one tuple with one element type, made when the package is built. Walking the tables themselves costs a compiled method for each
# table's type (66 s of the first engine's compile). `getfield`: no method per entry type.
"The `(name, arity, flags)` of every entry of `_PRED_TABLES`, in order: entry `k` has dispatch index `k`."
const _PRED_TABLE_SIGS = Tuple(
    Tuple{String, Int, UInt8}[
        (getfield(e, :predicate_name), getfield(e, :arity), getfield(e, :flags)) for
        t in _PRED_TABLES for e in t
    ]
)

# THE EXTENSIONS CHAIN (pl-ext.c:205-296): `PL_register_extensions()` called *before* `PL_initialise()` adds its table to a chain;
# right after the system registers its own predicates, the chain is bound. `struct extension_cell` is `ExtensionCell`; the
# C macros `ext_head`, `ext_tail` and `extensions_loaded` (`GD->foreign._ext_head`, `_ext_tail`, `_loaded`) are the fields of the
# caller-owned `ExtensionChain`: `PL_global_data` carries no `foreign` record and tools/lint_globals.jl refuses module-level
# mutable state. The chain is not read by `initBuildIns!` (no `bindExtensions` loop, see below).
# DIVERGES: a `PL_extension` has a `String` name (never NULL) and a table is a Julia tuple or vector that knows its length, so
# the terminating entry upstream's loops look for (`predicate_name == NULL`) is not there; `PL_malloc`/`PL_free` are the Julia
# heap (`cleanupExtensions` drops the references the C text frees).
"A cell of the extensions chain: a copy of a table and of the module name it was registered for (pl-ext.c `struct extension_cell`)."
mutable struct ExtensionCell
    extensions::Union{Nothing, Vector{PL_extension}}
    module_::Union{Nothing, String}
    next::Union{Nothing, ExtensionCell}
end

"The chain of extensions registered before the system extension is loaded (pl-ext.c `ext_head`, `ext_tail`, `extensions_loaded`)."
mutable struct ExtensionChain
    head::Union{Nothing, ExtensionCell}
    tail::Union{Nothing, ExtensionCell}
    loaded::Bool
    ExtensionChain() = new(nothing, nothing, false)
end

# PORT: pl-ext.c dupStr
"A fresh copy of the string `str`, or `nothing` for `nothing` (pl-ext.c `dupStr`: `PL_malloc` and `memcpy`)."
function dupStr(str::Union{Nothing, String})::Union{Nothing, String}
    if str !== nothing
        len = ncodeunits(str)              # `strlen(str)+1` less the NUL, which a Julia string does not carry
        m = Vector{UInt8}(undef, len)      # PL_malloc(len)
        copyto!(m, 1, codeunits(str), 1, len)   # memcpy(m, str, len)
        return String(m)
    end
    return nothing
end

# PORT: pl-ext.c dupExtensions
"A copy of the table `e`: each entry's name is a fresh copy (`dupStr`), arity, function and flags are as they are (pl-ext.c)."
function dupExtensions(
    e::Union{Tuple, AbstractVector{<:PL_extension}}
)::Vector{PL_extension}
    dup = Vector{PL_extension}(undef, length(e))   # PL_malloc(len*sizeof(*e)), the table's own length
    for (i, x) in enumerate(e)
        dup[i] = PL_extension{Function}(            # the C's one entry type: the function is a plain pointer there
            dupStr(x.predicate_name)::String, x.arity, x.function_::Function, x.flags
        )
    end
    return dup
end

# PORT: pl-ext.c rememberExtensions
"Append a copy of the table `e` and of `module_` to the end of `chain` (pl-ext.c `rememberExtensions`)."
function rememberExtensions(
    chain::ExtensionChain, module_::Union{Nothing, String},
    e::Union{Tuple, AbstractVector{<:PL_extension}}
)::Nothing
    cell = ExtensionCell(dupExtensions(e), dupStr(module_), nothing)
    tail = chain.tail
    if tail !== nothing
        tail.next = cell
        chain.tail = cell
    else
        chain.head = chain.tail = cell
    end
    return nothing
end

# PORT: pl-ext.c cleanupExtensions
"Release every cell of `chain`: the module name and the table (the C text frees them), then empty the chain (pl-ext.c)."
function cleanupExtensions(chain::ExtensionChain)::Nothing
    c = chain.head
    while c !== nothing
        next = c.next
        if c.module_ !== nothing
            c.module_ = nothing             # PL_free(c->module)
        end
        if c.extensions !== nothing
            c.extensions = nothing          # PL_free of each name, then of the table
        end
        c = next                            # PL_free(c)
    end
    chain.head = chain.tail = nothing
    return nothing
end

# PORT: pl-ext.c builtin_pred_flags
"The predicate flags of a built-in registered with `regflags` (`PL_FA_*`) (pl-ext.c)."
function builtin_pred_flags(regflags::UInt8, defflags::UInt64)::UInt64
    flags = defflags | P_FOREIGN | HIDE_CHILDS | P_LOCKED
    (regflags & PL_FA_NOTRACE) != 0 && (flags &= ~TRACE_ME)
    (regflags & PL_FA_TRANSPARENT) != 0 && (flags |= P_TRANSPARENT)
    (regflags & PL_FA_NONDETERMINISTIC) != 0 && (flags |= P_NONDET)
    (regflags & PL_FA_VARARGS) != 0 && (flags |= P_VARARG)
    (regflags & PL_FA_CREF) != 0 && (flags |= P_FOREIGN_CREF)
    (regflags & PL_FA_ISO) != 0 && (flags |= P_ISO)
    (regflags & PL_FA_SIG_ATOMIC) != 0 && (flags |= P_SIG_ATOMIC)
    return flags
end

# PORT: pl-ext.c SIGNATURE_SEED
"The seed of `predicate_signature` (pl-ext.c; the same value as `MURMUR_SEED`)."
const SIGNATURE_SEED = UInt32(0x1a3be34a)

# PORT: pl-ext.c predicate_signature
# (the `signonly` pass of registerBuiltins XORs it into `GD->foreign.signature`: `_sign_builtins` below)
# DIVERGES: none in the value: the text `name/arity/0xFLAGS` is cut to the 255 bytes `char str[256]` holds, as `Ssnprintf` does, and hashed
# as bytes (the name's UTF-8 bytes where the C has the bytes of its `const char *`).
# DIVERGES (MEMORY, THREAD): the 256-byte stack buffer is a heap `Vector{UInt8}` of the text, freed by the GC; it is local to the call, nothing is shared between threads.
"""
    predicate_signature(name, arity, flags) -> UInt32

The signature of a built-in (pl-ext.c): MurmurHash2 from `SIGNATURE_SEED` of the text `name/arity/0xflags`, the flags in lower-case hexadecimal
without padding (`%s/%zd/0x%PRIx64`).
"""
function predicate_signature(name::AbstractString, arity::Int, flags::UInt64)::UInt32
    str = Vector{UInt8}(codeunits(string(name, "/", arity, "/0x", string(flags; base=16))))
    n = min(length(str), 255)                                   # char str[256]: Ssnprintf keeps 255 bytes and the NUL
    return MurmurHashAligned2(str, n, SIGNATURE_SEED)
end

# PORT: pl-ext.c registerBuiltins as _sign_builtins
# (the `signonly` arm: `GD->foreign.signature ^= predicate_signature(...)` over one table)
"XOR the signatures of the entries `sigs` into `sig` (pl-ext.c `registerBuiltins`, `signonly`)."
function _sign_builtins(sig::UInt32, sigs::Vector{Tuple{String, Int, UInt8}})::UInt32
    for (name, arity, regflags) in sigs
        defflags = startswith(name, '\$') ? UInt64(0) : TRACE_ME   # userpred ? TRACE_ME : 0
        sig ⊻= predicate_signature(name, arity, builtin_pred_flags(regflags, defflags))
    end
    return sig
end

# PORT: pl-ext.c initBuildIns as _foreign_signature
# DIVERGES: the value upstream keeps in `GD->foreign.signature` is computed on each call from the constant tables (no field,
# no `signonly` argument). The tables are the kernel's (`foreigns`, `_PRED_TABLES`), so the NUMBER differs from upstream's.
"The signature of the built-in predicate tables (pl-ext.c `initBuildIns(true)`, `GD->foreign.signature`)."
function _foreign_signature()::UInt32
    sig = _sign_builtins(UInt32(0), _extension_sigs(foreigns))
    return _sign_builtins(sig, collect(_PRED_TABLE_SIGS))
end

# PORT: pl-ext.c registerBuiltins as registerBuiltins!
# DIVERGES: no `signonly` here (it is `_sign_builtins`). `impl.foreign.function` and the
# supervisor's operand are the entry's index in its dispatch table, `first + k` for entry `k`; the name is a symbol with no reference of
# its own (upstream's `PL_new_atom` and `PL_unregister_atom` around `lookupFunctorDef`).
"Register the entries `sigs` of a table, the first at dispatch index `first + 1`, in the `system` module (pl-ext.c)."
function registerBuiltins!(
    gd::PL_global_data{T}, sigs::Vector{Tuple{String, Int, UInt8}}, first::Int
)::Nothing where {T}
    m = MODULE_system(gd)
    for (k, (name, arity, regflags)) in enumerate(sigs)
        defflags = startswith(name, '\$') ? UInt64(0) : TRACE_ME   # userpred ? TRACE_ME : 0
        flags = builtin_pred_flags(regflags, defflags)
        proc = lookupProcedure(mk_sym(T, Symbol(name)), arity, m)
        def = proc.definition
        @assert def.flags == defflags "registerBuiltins!: $name/$arity is not a new procedure"
        def.flags = flags
        def.impl_foreign_function = first + k
        createForeignSupervisor!(def, first + k)
    end
    return nothing
end

# PORT: pl-ext.c initBuildIns as initBuildIns!
# DIVERGES: the tables ported (see `foreigns`, `_PRED_TABLES`), in upstream's order. `initProcedures`
# creates `GD->procedures.dirty`, which the kernel creates with the global data (`procedures_dirty`,
# src/pl-global.jl). NOT PORTED: the extensions' binding loop (`bindExtensions`,
# `extensions_loaded`: no `PL_register_extensions`).
"Register the built-ins in the database whose global data is `gd` (pl-ext.c `initBuildIns`)."
function initBuildIns!(gd::PL_global_data{T})::Nothing where {T}
    registerBuiltins!(gd, _extension_sigs(foreigns), 0)
    @assert length(_PRED_TABLE_SIGS) == _N_BUILTIN_VA
    registerBuiltins!(gd, collect(_PRED_TABLE_SIGS), 0)     # REG_PLIST(prims), REG_PLIST(variant), …
    setBuiltinPredicateProperties!(gd)
    return nothing
end

# PORT: pl-ext.c setBuiltinPredicateProperties as setBuiltinPredicateProperties!
# NOT PORTED: every `LOOKUPPROC` but `equals2`, `dcall1` (the goal clauses' predicate, since
# V9e-2; `HIDE_CHILDS|TRACE_ME` cleared, `P_DYNAMIC|P_LOCKED` set), `catch3` (since V9f),
# `dwakeup1` (the VM's wakeup call, since AV3), `arg3` (the slow route of the inline `arg/3`, since ARGINL),
# `is2`, `strict_equal2` and `not_strict_equal2` (the `vmi_builtin=false` calls of A_ADD_FC, B_EQ_* and
# B_NEQ_*, since VMIA1) and `print_message2` (printMessage's, since LB4 b2),
# `reset3`, `dtbl_reset6`, `call_continuation1` and `dmeta_call1` (continuations, since CONT1) — the
# procedures nothing reads yet (`true/0`, `fail/0`, …: I_TRUE and I_FAIL look theirs up per call, as
# upstream's `lookupDefinition(FUNCTOR_true0, MODULE_system)`), each when its first reader is ported;
# `$c_call_prolog/0` is created with the global data (src/pl-global.jl); `call/1`'s
# flags and the meta-predicate declarations (no meta-call, V9).
"Cache the system procedures the VM calls directly in the global data (pl-ext.c)."
function setBuiltinPredicateProperties!(gd::PL_global_data{T})::Nothing where {T}
    m = MODULE_system(gd)
    gd.procedures_equals2 = lookupProcedure(mk_sym(T, :(=)), 2, m)   # LOOKUPPROC(equals2)
    # ATOM_dcall's text is `<meta-call>` (src/ATOMS: `A dcall "<meta-call>"`), not `$call`
    gd.procedures_dcall1 = lookupProcedure(mk_sym(T, Symbol("<meta-call>")), 1, m)  # LOOKUPPROC(dcall1)
    d = gd.procedures_dcall1.definition                 # allow debugging in call/1
    clear(d, HIDE_CHILDS | TRACE_ME)
    set(d, P_DYNAMIC | P_LOCKED)
    gd.procedures_dgarbage_collect1 = lookupProcedure(  # LOOKUPPROC(dgarbage_collect1)
        mk_sym(T, Symbol("\$garbage_collect")), 1, m
    )
    gd.procedures_catch3 = lookupProcedure(mk_sym(T, :catch), 3, m)   # LOOKUPPROC(catch3)
    gd.procedures_dwakeup1 = lookupProcedure(mk_sym(T, Symbol("\$wakeup")), 1, m)  # LOOKUPPROC(dwakeup1)
    gd.procedures_is2 = lookupProcedure(mk_sym(T, :is), 2, m)   # LOOKUPPROC(is2): A_ADD_FC's call (vmi_builtin false)
    gd.procedures_strict_equal2 = lookupProcedure(mk_sym(T, :(==)), 2, m)   # LOOKUPPROC(strict_equal2): debug_eq_vv's
    gd.procedures_not_strict_equal2 = lookupProcedure(mk_sym(T, Symbol("\\==")), 2, m)  # LOOKUPPROC(not_strict_equal2): debug_neq_vv's
    gd.procedures_arg3 = lookupProcedure(mk_sym(T, :arg), 3, m)   # LOOKUPPROC(arg3): the slow route of B_ARG_CF/B_ARG_VF
    gd.procedures_print_message2 = lookupProcedure(mk_sym(T, :print_message), 2, m)  # LOOKUPPROC(print_message2)
    gd.procedures_heartbeat0 = lookupProcedure(     # GD->procedures.heartbeat0 = lookupProcedure(FUNCTOR_heartbeat0, ...)
        mk_sym(T, :heartbeat), 0, lookupModule(gd, mk_sym(T, :prolog))
    )
    # PROCEDURE_exception_hook5 = PL_predicate("prolog_exception_hook", 5, "prolog") (pl-ext.c:383-384 at af9e2e7e)
    gd.procedures_exception_hook5 = lookupProcedure(
        mk_sym(T, :prolog_exception_hook), 5, lookupModule(gd, mk_sym(T, :prolog))
    )
    # PROCEDURE_tune_gc3 = PL_predicate("tune_gc", 3, "prolog") (pl-ext.c:385-386 at the pin 18168e62; ALLOC-FIX f)
    gd.procedures_tune_gc3 = lookupProcedure(
        mk_sym(T, :tune_gc), 3, lookupModule(gd, mk_sym(T, :prolog))
    )
    gd.procedures_reset3 = lookupProcedure(mk_sym(T, :reset), 3, m)   # LOOKUPPROC(reset3)
    gd.procedures_dtbl_reset6 = lookupProcedure(mk_sym(T, Symbol("\$tbl_reset")), 6, m)  # LOOKUPPROC(dtbl_reset6)
    gd.procedures_call_continuation1 = lookupProcedure(mk_sym(T, :call_continuation), 1, m)  # LOOKUPPROC(call_continuation1)
    gd.procedures_dmeta_call1 = lookupProcedure(mk_sym(T, Symbol("\$meta_call")), 1, m)  # LOOKUPPROC(dmeta_call1)
    # `:- dynamic user:exception/3` (boot/init.pl:945), here before init.pl is loaded: pl-gvar.c's
    # auto_define_gvar calls the hook through `PL_call_predicate` (G1, design D8; the repeat in init.pl is harmless)
    exception3 = lookupProcedure(mk_sym(T, :exception), 3, MODULE_user(gd))
    setDynamicDefinition!(gd, exception3.definition, true)
    # PL_meta_predicate(PL_predicate(Name, Arity, "system"), Spec) (pl-ext.c:391-421 at the pin; the
    # `P_TRANSPARENT` half since MOD2, `P_META` and the masks since MOD4), in upstream's order. DIVERGES:
    # only the predicates the kernel defines — `PL_predicate` would create the others (an entry whose
    # predicate is not ported is skipped; it applies when that predicate is). The foreign ones get no
    # `S_MQUAL` (`createForeignSupervisor` is not chained, as upstream's): the masks are for
    # predicate_property/2, `P_TRANSPARENT` for their context module.
    for (name, arity, spec) in (
        ("assert", 1, ":"), ("asserta", 1, ":"), ("assertz", 1, ":"), ("assert", 2, ":-"),
        ("asserta", 2, ":-"), ("assertz", 2, ":-"), ("retract", 1, ":"),
        ("retractall", 1, ":"),
        ("clause", 2, ":?"), ("format", 2, "+:"), ("format", 3, "++:"),
        ("format_predicate", 2, "+0"), ("notrace", 1, "0"), ("with_mutex", 2, "+0"),
        ("with_output_to", 2, "+0"), ("thread_create", 3, "0?+"), ("thread_idle", 2, "0+"),
        ("thread_signal", 2, "+0"), ("thread_wait", 2, "0:"), ("thread_update", 2, "0:"),
        ("prolog_frame_attribute", 3, "++:"), ("compile_predicates", 1, ":"),
        ("op", 3, "++:"),
        ("current_op", 3, "++:"), ("unwrap_predicate", 2, ":?"), ("prolog_listen", 2, "+:"),
        ("prolog_listen", 3, "+:+"), ("prolog_unlisten", 2, "+:"), ("with_tty_raw", 1, "0"),
        ("sig_atomic", 1, "0")
    )
        proc = isCurrentProcedure(sym_key(mk_sym(T, Symbol(name))), arity, m)
        proc === nothing || PL_meta_predicate(GET_LD(gd), proc, spec)
    end
    return nothing
end

# ── the dispatch: generated trees ────────────────────────────────────────────────────────────────
# A sorted branch tree over the indices `lo:hi`, each leaf `leaf(k)` (built when the macro expands).
function _foreign_tree(i::Symbol, lo::Int, hi::Int, leaf)::Expr
    lo == hi && return leaf(lo)
    mid = (lo + hi) ÷ 2
    return :(
        if $i <= $mid
            $(_foreign_tree(i, lo, mid, leaf))
        else
            $(_foreign_tree(i, mid + 1, hi, leaf))
        end
    )
end

# A static extension's entry (`k > _N_BUILTIN_VA`) is upstream's function in a shared object, reached through a pointer once the library is
# loaded. Its leaf is one dynamic call, so that the first engine does not compile every package: with static leaves the start of the kernel
# with all packages took 29 minutes. A built-in's leaf stays static.
"The leaf of `_fcall_va`'s tree for entry `k`: a built-in's function called statically, never inlined; a static extension's by `Base.invokelatest`."
_va_leaf(k::Int)::Expr =
    if k > _N_BUILTIN_VA
        :(return Base.invokelatest(_FOREIGN_VA[$k].function_, ld, h0, ac, ctx)::foreign_t)
    else
        :(return @noinline _FOREIGN_VA[$k].function_(ld, h0, ac, ctx))
    end

"Whether FRG entry `k` is non-deterministic (`PL_FA_NONDETERMINISTIC`): its function takes the context last."
_frg_ndet(k::Int)::Bool = (_FOREIGN_DET[k].flags & PL_FA_NONDETERMINISTIC) != 0

"The leaf of `_fcall_det`'s tree for entry `k`: its function, on its arity's term references."
_det_leaf(k::Int)::Expr =
    if _frg_ndet(k)
        :(error($("_fcall_det: FRG entry $k is non-deterministic (_fcall_ndet)")))
    else
        :(
            return @noinline _FOREIGN_DET[$k].function_(
                ld, $((:(h0 + $j) for j in 0:(_FOREIGN_DET[k].arity - 1))...)
            )
        )
    end

# ORIGINAL (NF4): the non-deterministic `a1, a2, …` call, `(*f)(h0, h0+1, …, &FNDET_CONTEXT)` (pl-vmi.c FCALL_NDETN).
# `h0 == 0` is discardForeignFrame's FRG_CUTTED call, whose arguments are all 0 (pl-wam.c CALL_FCUTTED).
"The leaf of `_fcall_ndet`'s tree for entry `k`: its function, on its arity's term references and the context."
_ndet_leaf(k::Int)::Expr =
    if !_frg_ndet(k)
        :(error($("_fcall_ndet: FRG entry $k is deterministic (_fcall_det)")))
    else
        :(
            return @noinline _FOREIGN_DET[$k].function_(
                ld, $((:(h0 == 0 ? 0 : h0 + $j) for j in 0:(_FOREIGN_DET[k].arity - 1))...),
                ctx
            )
        )
    end

"The tree over `_FOREIGN_VA`."
macro _fcall_va_body()
    return esc(_foreign_tree(:i, 1, length(_FOREIGN_VA), _va_leaf))
end

"The tree over `_FOREIGN_DET`."
macro _fcall_det_body()
    return esc(_foreign_tree(:i, 1, length(_FOREIGN_DET), _det_leaf))
end

"The tree over `_FOREIGN_DET`'s non-deterministic entries (NF4)."
macro _fcall_ndet_body()
    return esc(_foreign_tree(:i, 1, length(_FOREIGN_DET), _ndet_leaf))
end

"Call `PRED_DEF` built-in `i` with the `t0, ac, ctx` convention — the generated tree."
function _fcall_va(
    i::Int, ld::PL_local_data{T}, h0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    @assert 1 <= i <= length(_FOREIGN_VA)
    @_fcall_va_body
end

"Call FRG built-in `i` on the term references from `h0` — the generated tree."
function _fcall_det(i::Int, ld::PL_local_data{T}, h0::term_t)::foreign_t where {T}
    @assert 1 <= i <= length(_FOREIGN_DET)
    @_fcall_det_body
end

"Call non-deterministic FRG built-in `i` on the term references from `h0` (0: all 0) and `ctx` — the generated tree."
function _fcall_ndet(
    i::Int, ld::PL_local_data{T}, h0::term_t, ctx::control_t{T}
)::foreign_t where {T}
    @assert 1 <= i <= length(_FOREIGN_DET)
    @_fcall_ndet_body
end
